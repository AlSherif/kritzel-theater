// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'ai_failure.dart';
import 'ai_model.dart';
import 'ai_ports.dart';
import 'ai_request.dart';
import 'ai_result.dart';
import 'cost_gate.dart';
import '../../safety/safety_model.dart'
    show
        AiAudience,
        AudienceRules,
        AudienceSetting,
        FineWords,
        FixedAudience,
        WordCheck,
        WordListSource,
        WordLists;
import 'output_check.dart';
import 'request_limits.dart';

/// How long the gateway keeps the provider's model list for choosing the output mode.
const modelListTtl = Duration(minutes: 30);

/// The gate's policy in front of the provider (ADR-0016), in this order: for every audience but
/// grown-ups (the little ones and kids: every listed word; big kids and teens: slurs only;
/// ADR-0039) the word check of the whole outgoing package first ([AiUnsuitableInput]: every labelled
/// text, the parent's extra rules and, as a backstop, the request's complete text; local, before
/// anything is asked or sent; plan language-check); no current consent, no
/// request ([AiNoConsent], checked before the key is read or anything is sent); no key,
/// [AiNotConnected]; a request beyond the limits throws an [ArgumentError] before sending; the
/// slot's model, which must meet the slot's [SlotRequirements] and, for a provider whose
/// definition allows none, be no free model ([AiModelUnsupported]); the output mode from the
/// model's capabilities (a strict JSON Schema where the provider's model list reports structured
/// outputs, otherwise JSON mode with the schema in the instructions; a model the list doesn't
/// name gets the strict schema); the system message starts with the preamble of the audience
/// the parent chose ([AudienceSetting], read for each request; plan audience-setting), its extra
/// rules after the fixed ones, and the result says which audience it was ([AiResult.audience]); the
/// answer must pass [checkOutput] with the request's field limits ([AiInvalidOutput]) and then
/// the consumer's [AiRequest.check]. On a problem with a check the gateway sends **one** repair
/// (the answer and its problems; for an answer it couldn't read, the request once more): the one
/// send-check-repair loop of every consumer (plan provider-port, D3). The provider adds the
/// privacy settings of its definition (`data_collection: deny`). Last, for the same audiences,
/// the word check of every string of the answer: one word retry naming the words, then
/// [AiUnsuitableContent] with the answer kept. At most three sends per request (the send, the
/// repair, the word retry). A text request ([AiRequest.text], plan writer-slot) takes the same
/// path: no response format and no schema, the output check is [checkTextOutput] with the
/// request's character cap, the word check reads the whole text, and the loop runs even without
/// a consumer's check, so a cut-off or unreadable text is asked once more (and an answer over the
/// cap is asked once for a shorter one; never cut). What a paid send cost is added to today's spend in [costs] (the cost
/// gate's total), also when its answer is then refused: it was paid.
final class PolicyGateway implements AiGateway {
  PolicyGateway({
    required ConsentCheck consent,
    required KeyStore keys,
    required ModelChoice models,
    required AiProvider provider,
    CostGateStore? costs,
    AudienceSetting? audience,
    WordListSource? words,
    FineWords? fineWords,
    DateTime Function()? clock,
  })  : _consent = consent,
        _words = words,
        _fineWords = fineWords,
        _keys = keys,
        _models = models,
        _provider = provider,
        _costs = costs,
        _audience = audience ?? FixedAudience(AudienceRules.child),
        _clock = clock ?? DateTime.now;

  final ConsentCheck _consent;
  final KeyStore _keys;
  final ModelChoice _models;
  final AiProvider _provider;
  final CostGateStore? _costs;
  final AudienceSetting _audience;
  final WordListSource? _words;
  final FineWords? _fineWords;
  final DateTime Function() _clock;
  Future<List<AiModelInfo>>? _modelList;
  DateTime? _modelListAt;

  /// Throws an [AiFailure]; an [ArgumentError] for a request beyond the limits (a consumer bug);
  /// a [StateError] only when the bundled defaults lack the slot (a build error, caught by
  /// `model_settings_test`).
  @override
  Future<AiResult> complete(AiRequest request) async {
    final rules = await _rules();
    final words = await _wordCheck(rules.audience);
    if (words != null) {
      final findings = inputFindings(request, rules, words);
      if (findings.isNotEmpty) {
        throw AiUnsuitableInput(findings, audience: rules.audience);
      }
    }
    if (!await _consent.hasCurrentConsent()) throw const AiNoConsent();
    final key = await _keys.read();
    if (key == null) throw const AiNotConnected();
    checkRequestLimits(request);
    final model = await _models.modelFor(request.slot);
    final definition = await _provider.definition();
    if (!definition.allowsFreeModels && isFreeModel(model)) {
      throw const AiModelUnsupported();
    }
    final info = await _infoOf(model);
    if (info != null &&
        !(SlotRequirements.of(request.slot).sendable(info,
                allowsFreeModels: definition.allowsFreeModels) &&
            answers(info, request))) {
      throw const AiModelUnsupported();
    }
    final run = _Run(this, key, model, _modeOf(info), rules, request);
    final check = request.check ?? (request.isText ? _anyText : null);
    final result = check == null
        ? (await run.send(request)).result
        : await run.checked(check);
    return words == null ? result : run.wordChecked(result, words);
  }

  /// The check of a text request without the consumer's: every text that passed the output
  /// check passes, so the loop only asks again for a cut-off, unreadable or too long one.
  static AnswerVerdict _anyText(Map<String, Object?> _) => AnswerVerdict.passed;

  /// Whether [model] can give [request]'s kind of answer: any model gives text; a structured
  /// answer needs a strict schema or JSON mode (the slot `writer` doesn't require either of its
  /// models, so a structured request in it is checked here).
  static bool answers(AiModelInfo model, AiRequest request) =>
      request.isText || model.structuredOutputs || model.jsonMode;

  /// The word check for [audience] with the parent's fine words; null for an audience that isn't
  /// checked (grown-ups) and for a gateway built without lists. Lists that can't be read check nothing (they are bundled with the app,
  /// and a test reads them; the audience's preamble still applies), fine words that can't be read
  /// count as none.
  Future<WordCheck?> _wordCheck(AiAudience audience) async {
    final source = _words;
    if (source == null || !WordCheck.checks(audience)) return null;
    WordLists lists;
    try {
      lists = await source.load();
    } on Object {
      lists = WordLists.empty;
    }
    List<String> fine;
    try {
      fine = await (_fineWords?.read() ?? Future.value(const <String>[]));
    } on Object {
      fine = const [];
    }
    return WordCheck(lists, fine: fine);
  }

  /// What the word check finds in [request]'s outgoing package for [rules]' audience (plan
  /// language-check): per labelled text its words, the parent's extra rules
  /// ([AiTextOrigin.extraRules]) and, as a backstop over the instructions and every text part,
  /// the words no labelled text already holds ([AiTextOrigin.unlabelled]). One finding per
  /// origin, in the request's order.
  static List<InputFinding> inputFindings(
      AiRequest request, AudienceRules rules, WordCheck words) {
    final audience = rules.audience;
    final byOrigin = <AiTextOrigin, List<String>>{};
    final entries = <String>{};
    void add(AiTextOrigin origin, String text) {
      for (final hit in words.check(text, audience)) {
        entries.add(hit.entry);
        final list = byOrigin.putIfAbsent(origin, () => []);
        if (!list.contains(hit.word)) list.add(hit.word);
      }
    }

    for (final part in request.outgoingText) {
      add(part.origin, part.text);
    }
    if (rules.extraRules case final extra?) {
      add(AiTextOrigin.extraRules, extra);
    }
    final whole = [
      request.instructions,
      for (final part in request.parts)
        if (part is AiText) part.text,
    ].join('\n');
    final unlabelled = [
      for (final hit in words.check(whole, audience))
        if (!entries.contains(hit.entry)) hit.word,
    ];
    if (unlabelled.isNotEmpty) {
      byOrigin[AiTextOrigin.unlabelled] = unlabelled;
    }
    return [
      for (final MapEntry(:key, :value) in byOrigin.entries)
        InputFinding(key, value),
    ];
  }

  /// The words of [answer] (every string in it, at any depth) blocked for [audience].
  static List<String> answerWords(
      Map<String, Object?> answer, WordCheck words, AiAudience audience) {
    final strings = <String>[];
    void walk(Object? value) {
      switch (value) {
        case final String s:
          strings.add(s);
        case final Map<Object?, Object?> m:
          m.values.forEach(walk);
        case final List<Object?> l:
          l.forEach(walk);
      }
    }

    walk(answer);
    return [
      for (final hit in words.check(strings.join('\n'), audience)) hit.word
    ];
  }

  /// The word retry's request: [request] with a last part naming [words] (plan language-check,
  /// Decision 4; the answer itself isn't sent back).
  static AiRequest wordRetryOf(
          AiRequest request, AiAudience audience, List<String> words) =>
      request.copyWith(parts: [
        ...request.parts,
        AiText('\n\nYour previous answer used words not suitable for '
            '${switch (audience) {
          AiAudience.little => 'very young children',
          AiAudience.teen => 'teens',
          _ => 'young children',
        }}: ${words.map((w) => '"$w"').join(', ')}. Write it again without '
            'them, as the whole ${request.isText ? 'text' : 'JSON object'}.'),
      ]);

  /// The audience's rules in force now; the child rules when the setting can't be read.
  Future<AudienceRules> _rules() async {
    try {
      return await _audience.rules();
    } on Object {
      return AudienceRules.child;
    }
  }

  /// The model list's entry for [model], or null when the list can't be had or doesn't name it.
  Future<AiModelInfo?> _infoOf(String model) async {
    try {
      for (final info in await _modelInfos()) {
        if (info.id == model) return info;
      }
    } on Object {
      // Unknown capabilities: the strict schema, as before.
    }
    return null;
  }

  /// The provider's model list, kept for [modelListTtl]; a failed fetch isn't kept.
  Future<List<AiModelInfo>> _modelInfos() {
    final now = _clock();
    final at = _modelListAt;
    final kept = _modelList;
    if (kept != null && at != null && now.difference(at) <= modelListTtl) {
      return kept;
    }
    _modelListAt = now;
    final fetch = _modelList = _provider.models();
    fetch.then((_) {}, onError: (Object _) {
      if (identical(_modelList, fetch)) _modelList = null;
    });
    return fetch;
  }

  static AiOutputMode _modeOf(AiModelInfo? info) =>
      info == null || info.structuredOutputs
          ? AiOutputMode.strictSchema
          : AiOutputMode.jsonObject;

  /// Adds what one send cost to today's spend: the provider's reported cost, else the upper
  /// estimate from the model's prices (nothing when they can't be read); a free model costs
  /// nothing. Only the number is kept; a store that fails never costs the answer.
  Future<void> _addSpent(String model, AiRequest sent, AiUsage usage) async {
    final costs = _costs;
    if (costs == null || isFreeModel(model)) return;
    var cost = usage.costUsd;
    if (cost == null) {
      try {
        for (final info in await _modelInfos()) {
          if (info.id == model) cost = estimateCost(sent, info).maxUsd;
        }
      } on Object {
        // The spend stays as it is: an unknown cost.
      }
    }
    try {
      if (cost != null) await costs.addSpent(cost);
    } on Object {
      // Never lose a paid answer over its bookkeeping.
    }
  }

  /// [request] as it is sent in [mode]: the audience's preamble ([rules]) before the consumer's
  /// instructions, and in JSON mode the schema after them (a text request has none).
  static AiRequest _prepared(
          AiRequest request, AiOutputMode mode, AudienceRules rules) =>
      request.copyWith(
          instructions: rules.systemMessage(switch (mode) {
        _ when request.isText => request.instructions,
        AiOutputMode.strictSchema => request.instructions,
        AiOutputMode.jsonObject => '${request.instructions}\n\n'
            'Answer with one JSON object, and nothing else, that matches this '
            'JSON Schema exactly:\n${jsonEncode(request.jsonSchema)}',
      }));

  /// The gateway's own repair request for [answer] with [problems]: the first request with the
  /// answer (a text request's as its text) and the problems after its parts.
  static AiRequest repairOf(AiRequest request, Map<String, Object?> answer,
          List<String> problems) =>
      request.copyWith(parts: [
        ...request.parts,
        AiText('\n\nYour answer:\n'
            '${request.isText ? textOfAnswer(answer) ?? '' : jsonEncode(answer)}'
            '\n\n'
            'Problems:\n${problems.map((p) => '- $p').join('\n')}\n\n'
            'Answer again with the whole corrected '
            '${request.isText ? 'text' : 'JSON object'}.'),
      ]);

  @override
  Future<CostEstimate?> estimate(AiRequest request) async {
    // The model list is public, but no consumer path contacts the provider before consent
    // (the parent's settings may: the key check and the model list, without kids' data).
    // A request beyond the limits fails here too, so no cost is shown for it.
    checkRequestLimits(request);
    if (!await _consent.hasCurrentConsent()) return null;
    if (await _keys.read() == null) return null;
    try {
      final id = await _models.modelFor(request.slot);
      final rules = await _rules();
      // The word retry: another full send for an audience the word check runs for.
      final retry = _words != null && WordCheck.checks(rules.audience) ? 1 : 0;
      for (final model in await _modelInfos()) {
        if (model.id != id) continue;
        final single =
            estimateCost(_prepared(request, _modeOf(model), rules), model);
        // A text request is asked once more when it comes back cut off, like a checked one.
        if (request.check == null && !request.isText) {
          return CostEstimate(
              minUsd: single.minUsd, maxUsd: (1 + retry) * single.maxUsd);
        }
        // The repair: up to another full send, its input larger by the answer it sends back.
        return CostEstimate(
            minUsd: single.minUsd,
            maxUsd: (2 + retry) * single.maxUsd +
                request.maxOutputTokens * model.promptUsdPerToken);
      }
      return null;
    } on AiFailure {
      return null;
    } on StateError {
      return null;
    } on FormatException {
      return null;
    }
  }
}

/// One answer that came back and passed the output check, with the consumer's verdict.
typedef _Answer = ({AiResult result, AnswerVerdict verdict});

/// One `complete` with its sends: the key, the model and its mode, and the usage so far.
final class _Run {
  _Run(this._gateway, this._key, this._model, this._mode, this._rules,
      this._request);

  final PolicyGateway _gateway;
  final String _key;
  final String _model;
  final AiOutputMode _mode;

  /// The audience's rules of every send of this `complete` (read once, so a repair is sent
  /// under the same rules as the first send).
  final AudienceRules _rules;
  final AiRequest _request;
  var _sends = 0;
  var _inputTokens = 0;
  var _outputTokens = 0;
  double? _cost;

  AiUsage get _usage => AiUsage(
      inputTokens: _inputTokens, outputTokens: _outputTokens, costUsd: _cost);

  /// Sends [request] once and runs the output check: the answer, or [AiInvalidOutput] (cut off,
  /// unreadable, or over the output check with the answer kept).
  Future<({AiResult result})> send(AiRequest request) async {
    final sent = PolicyGateway._prepared(request, _mode, _rules);
    _sends++;
    final AiResult result;
    try {
      result = await _gateway._provider
          .send(apiKey: _key, model: _model, request: sent, mode: _mode);
    } on AiInvalidOutput {
      // Cut off at the token cap or not readable: the provider charged it all the same, at an
      // unknown cost; the upper estimate counts.
      await _gateway._addSpent(
          _model, sent, const AiUsage(inputTokens: 0, outputTokens: 0));
      rethrow;
    }
    await _gateway._addSpent(_model, sent, result.usage);
    _inputTokens += result.usage.inputTokens;
    _outputTokens += result.usage.outputTokens;
    if (result.usage.costUsd case final c?) _cost = (_cost ?? 0) + c;
    return (
      result: AiResult(
          json: switch (_request.maxAnswerCharacters) {
            final cap? when _request.isText =>
              checkTextOutput(result.json, maxCharacters: cap),
            _ => checkOutput(result.json, fieldLimits: _request.fieldLimits),
          },
          model: result.model,
          usage: result.usage,
          audience: _rules.audience,
          hasExtraRules: _rules.hasExtraRules,
          kind: _request.kind)
    );
  }

  Future<_Answer> _checkedSend(AiRequest request, AnswerCheck check) async {
    final (:result) = await send(request);
    return (result: result, verdict: check(result.json));
  }

  AiInvalidOutput _invalid(Map<String, Object?>? answer, List<String> problems,
          {Map<String, Object?>? other}) =>
      AiInvalidOutput(
          answer: answer,
          problems: problems,
          otherAnswer: other,
          sends: _sends,
          costUsd: _cost);

  AiResult _resultOf(_Answer answer, AiRepair repair,
          {Map<String, Object?>? other}) =>
      AiResult(
        json: answer.result.json,
        model: answer.result.model,
        usage: _usage,
        sends: _sends,
        problems: answer.verdict.problems,
        repair: repair,
        otherAnswer: other,
        audience: _rules.audience,
        hasExtraRules: _rules.hasExtraRules,
        kind: _request.kind,
      );

  /// The loop with [check]: the first answer when it passes; otherwise one repair (or, for an
  /// answer that couldn't be read, the request once more). An answer with only problems that
  /// don't block is kept when the repair can't be sent, fails or comes back worse.
  Future<AiResult> checked(AnswerCheck check) async {
    _Answer? first;
    AiInvalidOutput? unread;
    try {
      first = await _checkedSend(_request, check);
    } on AiInvalidOutput catch (failure) {
      unread = failure;
    }
    if (first != null && first.verdict.passes) {
      return _resultOf(first, AiRepair.none);
    }
    final answer = first?.result.json ?? unread?.answer;
    final problems = first?.verdict.problems ?? unread?.problems ?? const [];
    final soft = first != null && !first.verdict.blocking;
    final second = answer == null
        ? _request
        : (_request.repair ?? _gatewayRepair)(answer, problems);
    try {
      checkRequestLimits(second);
    } on ArgumentError {
      if (soft) return _resultOf(first, AiRepair.notSent);
      throw _invalid(answer, [
        ...problems,
        'the repair request would be beyond the limits: no repair was sent',
      ]);
    }
    final _Answer again;
    try {
      again = await _checkedSend(second, check);
    } on AiInvalidOutput catch (failure) {
      if (soft) {
        return _resultOf(first, AiRepair.notTaken, other: failure.answer);
      }
      final repaired = failure.answer;
      if (first != null) {
        // The checked first answer stays the one to show; the repair's, over the output check,
        // is kept beside it (paid for, never dropped).
        throw _invalid(answer, [...problems, ...failure.problems],
            other: repaired);
      }
      throw _invalid(
          repaired ?? answer, repaired == null ? problems : failure.problems);
    } on AiFailure catch (failure) {
      if (soft) return _resultOf(first, AiRepair.failed);
      // The repair's own failure (its message and way out), with the paid answer, the sends and
      // their cost kept.
      throw failure.withRun(answer, sends: _sends, costUsd: _cost);
    }
    if (!again.verdict.blocking) {
      return _resultOf(again, AiRepair.repaired, other: answer);
    }
    if (soft) {
      return _resultOf(first, AiRepair.notTaken, other: again.result.json);
    }
    throw _invalid(again.result.json, again.verdict.problems);
  }

  AiRequest _gatewayRepair(
          Map<String, Object?> answer, List<String> problems) =>
      PolicyGateway.repairOf(_request, answer, problems);

  /// The word check of [result]'s answer (plan language-check, Decision 4): clean, it is
  /// returned; otherwise one retry naming the words (the checked package unchanged, the words in
  /// a last part). A clean retry that the consumer's check doesn't block is returned, with the
  /// flagged answer kept in [AiResult.flaggedAnswer]; anything else ends in
  /// [AiUnsuitableContent] with an answer kept: the retry's when it still holds words, else the
  /// first (the retry beyond the limits, failed, unreadable or broken).
  Future<AiResult> wordChecked(AiResult result, WordCheck words) async {
    final audience = _rules.audience;
    final hits = PolicyGateway.answerWords(result.json, words, audience);
    if (hits.isEmpty) return result;
    AiUnsuitableContent kept({Map<String, Object?>? other}) =>
        AiUnsuitableContent(hits, result.copyWith(sends: _sends, usage: _usage),
            otherAnswer: other, sends: _sends, costUsd: _cost);
    final retry = PolicyGateway.wordRetryOf(_request, audience, hits);
    try {
      checkRequestLimits(retry);
    } on ArgumentError {
      throw kept();
    }
    final AiResult again;
    try {
      (result: again) = await send(retry);
    } on AiInvalidOutput catch (failure) {
      throw kept(other: failure.answer);
    } on AiFailure {
      throw kept();
    }
    final verdict = _request.check?.call(again.json) ?? AnswerVerdict.passed;
    if (verdict.blocking) throw kept(other: again.json);
    final retried = AiResult(
      json: again.json,
      model: again.model,
      usage: _usage,
      sends: _sends,
      problems: verdict.problems,
      repair: result.repair,
      otherAnswer: result.otherAnswer,
      audience: _rules.audience,
      hasExtraRules: _rules.hasExtraRules,
      flaggedAnswer: result.json,
      flaggedWords: hits,
      kind: _request.kind,
    );
    final still = PolicyGateway.answerWords(again.json, words, audience);
    if (still.isNotEmpty) {
      throw AiUnsuitableContent(still, retried,
          otherAnswer: result.json, sends: _sends, costUsd: _cost);
    }
    return retried;
  }
}
