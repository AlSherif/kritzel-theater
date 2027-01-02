// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../domain/craft_deck.dart';
import '../domain/play.dart';
import '../domain/play_checks.dart';
import '../domain/play_commission.dart';
import '../domain/playwright_port.dart';
import '../domain/story_plan.dart';
import 'plan_text.dart';
import 'play_text.dart';
import 'prompts/play_prompts.dart';

/// The playwright on `ai_access`'s gateway (ADR-0038, decisions 2 and 5): text requests on the
/// slot `writer`, with its model and reasoning effort from the settings. The gateway checks
/// consent, the key and the limits, puts the chosen audience's preamble before every step's
/// instructions, checks every outgoing and incoming word and sends with
/// `data_collection: deny`; only text is sent. Each step passes its check and its repair
/// request to the gateway's one loop: an answer no play can be read from blocks; a lost own
/// line, a play too long or too many speakers is asked again once and kept when the
/// second answer is no better (never dropped). The prompts come from the craft [deck].
final class OpenRouterPlaywright implements Playwright {
  OpenRouterPlaywright(this._gateway,
      {required Future<CraftDeck> Function() deck})
      : _deck = deck;

  final AiGateway _gateway;
  final Future<CraftDeck> Function() _deck;

  /// The answer's token cap: a plan and a full-length play are about 1,500 tokens, a model's
  /// reasoning before them up to 4,000 (round 1 lost 18 of 104 plays to a cap of 4,000).
  static const maxOutputTokens = 10000;

  /// The longest answer kept, in characters: a plan and a short play are about 3,600, a full
  /// one about 6,000; an answer over the cap is refused, never cut.
  static int maxAnswerCharactersOf(PlayCommission commission) =>
      commission.askedLength == PlayLength.full ? 18000 : 12000;

  /// The largest material a commission is estimated with ([maxCostUsd]).
  static const maxMaterialCharacters = 12000;

  @override
  Future<PlannedPlay> planAndWrite(PlayCommission commission) async {
    final prompts = PlayPrompts(await _deck(), commission);
    final first = prompts.planAndPlay();
    final (:play, :before, :result, :problems) =
        await _play(commission, prompts, first);
    return PlannedPlay(
        before.isEmpty ? null : readPlan(before), play, _receipt(result),
        problems: problems);
  }

  @override
  Future<Planned> plan(PlayCommission commission) async {
    final prompts = PlayPrompts(await _deck(), commission);
    final first = prompts.plan();
    final result = await _send(_request(commission, prompts, first,
        check: (text) =>
            AnswerVerdict(problems: planProblems(readPlan(text)))));
    return Planned(readPlan(result.text ?? ''), _receipt(result));
  }

  @override
  Future<Played> write(PlayCommission commission, StoryPlan plan) async {
    final prompts = PlayPrompts(await _deck(), commission);
    final (:play, before: _, :result, :problems) =
        await _play(commission, prompts, prompts.play(plan));
    return Played(play, _receipt(result), problems: problems);
  }

  @override
  Future<Played> edit(
      PlayCommission commission, StoryPlan? plan, Play play) async {
    final prompts = PlayPrompts(await _deck(), commission);
    final (play: edited, before: _, :result, :problems) =
        await _play(commission, prompts, prompts.edit(play));
    return Played(edited, _receipt(result), problems: problems);
  }

  @override
  Future<Played> revise(PlayCommission commission, StoryPlan? plan, Play play,
      List<String> requests) async {
    final prompts = PlayPrompts(await _deck(), commission);
    final (play: revised, before: _, :result, :problems) = await _play(
        commission, prompts, prompts.revise(plan, play, requests),
        revising: true);
    return Played(revised, _receipt(result), problems: problems);
  }

  @override
  Future<double?> estimateCostUsd(PlayCommission commission,
      {required WriterSteps steps, bool revising = false}) async {
    if (steps.single) return 0;
    final prompts = PlayPrompts(await _deck(), commission);
    // The largest play and plan a later step can be handed: the answer cap's worth.
    final filler = Play('x', [
      [PlayLine(null, 'x' * (maxAnswerCharactersOf(commission) ~/ 3))],
    ]);
    final plan = StoryPlan(text: 'x' * 2000);
    return _estimate(commission, [
      if (revising)
        prompts.revise(plan, filler, const ['x'])
      else ...[
        if (steps.planAndPlayTogether)
          prompts.planAndPlay()
        else ...[prompts.plan(), prompts.play(plan)],
        if (steps.edit) prompts.edit(filler),
      ],
    ]);
  }

  @override
  Future<double?> maxCostUsd(String language,
      {required WriterSteps steps}) async {
    if (steps.single) return 0;
    final filler = language == 'de' ? 'ä' : 'a';
    return estimateCostUsd(
        PlayCommission(
            language: language, wish: filler * maxMaterialCharacters),
        steps: steps);
  }

  Future<double?> _estimate(
      PlayCommission commission, List<StepMessages> steps) async {
    var sum = 0.0;
    try {
      for (final step in steps) {
        // With a check: the gateway's estimate counts the repair.
        final estimate = await _gateway.estimate(AiRequest.text(
            slot: AiModelSlot.writer,
            instructions: step.instructions,
            parts: [AiText(step.user)],
            maxOutputTokens: maxOutputTokens,
            maxAnswerCharacters: maxAnswerCharactersOf(commission),
            check: (_) => AnswerVerdict.passed));
        if (estimate == null) return null;
        sum += estimate.maxUsd;
      }
    } on ArgumentError {
      return null;
    }
    return sum;
  }

  /// Asks for a play with [first] and reads it: the play, what stood before it in the answer
  /// (the plan, an edit's findings), and what its check still finds.
  Future<({Play play, String before, AiResult result, List<String> problems})>
      _play(PlayCommission commission, PlayPrompts prompts, StepMessages first,
          {bool revising = false}) async {
    // What the play's check finds in an answer's play part, the reader's guesses included.
    List<String>? problemsOf(String playText) {
      final ranOn = <String>[];
      final play = readPlay(playText, ranOn: ranOn);
      if (play == null) return null;
      return [
        ...playProblems(play, commission, revising: revising),
        if (ranOnProblem(ranOn) case final problem?) problem,
      ];
    }

    AnswerVerdict check(String text) {
      final problems = problemsOf(splitAtMarker(text).play);
      if (problems == null) {
        return const AnswerVerdict(problems: [noPlayProblem]);
      }
      return AnswerVerdict(problems: problems, block: false);
    }

    final AiResult result;
    try {
      result = await _send(_request(commission, prompts, first, check: check));
    } on PlaywrightUnsuitableAnswer catch (problem) {
      // Kept with the play it holds, for a parent who chooses to see the story.
      final split = splitAtMarker(problem.text ?? '');
      throw PlaywrightUnsuitableAnswer(problem.words,
          audience: problem.audience,
          play: readPlay(split.play),
          plan: split.before.isEmpty ? null : readPlan(split.before),
          text: problem.text,
          receipt: problem.receipt);
    }
    final text = result.text ?? '';
    final split = splitAtMarker(text);
    final play = readPlay(split.play);
    if (play == null) {
      throw PlaywrightInvalid(const [noPlayProblem],
          text: text, receipt: _receipt(result));
    }
    return (
      play: play,
      before: split.before,
      result: result,
      problems: problemsOf(split.play) ?? const [],
    );
  }

  AiRequest _request(
          PlayCommission commission, PlayPrompts prompts, StepMessages step,
          {required AnswerVerdict Function(String) check,
          bool repair = true}) =>
      AiRequest.text(
        slot: AiModelSlot.writer,
        instructions: step.instructions,
        parts: [AiText(step.user)],
        maxOutputTokens: maxOutputTokens,
        maxAnswerCharacters: maxAnswerCharactersOf(commission),
        check: check,
        repair: repair
            ? (answer, problems) => _request(
                commission, prompts, prompts.repair(step, answer, problems),
                check: check, repair: false)
            : null,
        outgoingText: [
          for (final t in commission.texts)
            if (t.text.trim().isNotEmpty)
              AiTextPart(t.text, AiTextOrigin(t.kind, t.ref)),
        ],
      );

  Future<AiResult> _send(AiRequest request) async {
    try {
      return await _gateway.complete(request);
    } on ArgumentError {
      // More than one request holds: nothing was sent.
      throw PlaywrightInvalid(const ['too much for one request']);
    } on AiUnsuitableInput catch (failure) {
      throw PlaywrightUnsuitableRequest([
        for (final f in failure.findings)
          (kind: f.origin.kind, ref: f.origin.ref, words: f.words),
      ], audience: failure.audience.id);
    } on AiUnsuitableContent catch (failure) {
      final kept = failure.result;
      throw PlaywrightUnsuitableAnswer(failure.words,
          audience: kept.audience.id,
          text: kept.text,
          receipt: StepReceipt(
              model: kept.model,
              costUsd: failure.costUsd,
              sends: failure.sends,
              audience: kept.audience.id,
              extraRules: kept.hasExtraRules));
    } on AiInvalidOutput catch (failure) {
      final receipt =
          StepReceipt(costUsd: failure.costUsd, sends: failure.sends);
      final text = _textOf(failure.answer);
      if (text == null) {
        throw PlaywrightAiFailed(PlaywrightAiProblem.invalidOutput,
            receipt: receipt);
      }
      throw PlaywrightInvalid(failure.problems, text: text, receipt: receipt);
    } on AiFailure catch (failure) {
      final (problem, resetsAt) = _problemOf(failure);
      throw PlaywrightAiFailed(problem,
          dailyLimitResetsAt: resetsAt,
          text: _textOf(failure.lastAnswer),
          receipt: StepReceipt(costUsd: failure.costUsd, sends: failure.sends));
    }
  }

  static StepReceipt _receipt(AiResult result) => StepReceipt(
        model: result.model,
        costUsd: result.usage.costUsd,
        sends: result.sends,
        audience: result.audience.id,
        extraRules: result.hasExtraRules,
      );

  /// The text of a kept text answer (the gateway keeps it as `{"text": …}`).
  static String? _textOf(Map<String, Object?>? answer) =>
      switch (answer?['text']) { final String text => text, _ => null };

  static (PlaywrightAiProblem, DateTime?) _problemOf(AiFailure failure) =>
      switch (failure) {
        AiNotConnected() => (PlaywrightAiProblem.notConnected, null),
        AiNoConsent() => (PlaywrightAiProblem.noConsent, null),
        AiInvalidKey() => (PlaywrightAiProblem.invalidKey, null),
        AiNoCredit() => (PlaywrightAiProblem.noCredit, null),
        AiRateLimited(freeModelBusy: true, dailyLimitResetsAt: null) => (
            PlaywrightAiProblem.freeModelBusy,
            null
          ),
        AiRateLimited(:final dailyLimitResetsAt) => (
            PlaywrightAiProblem.rateLimited,
            dailyLimitResetsAt
          ),
        AiOffline() => (PlaywrightAiProblem.offline, null),
        AiProviderUnavailable() => (
            PlaywrightAiProblem.providerUnavailable,
            null
          ),
        AiModelUnsupported() => (PlaywrightAiProblem.modelUnsupported, null),
        AiInvalidOutput() => (PlaywrightAiProblem.invalidOutput, null),
        AiUnsuitableInput() || AiUnsuitableContent() => (
            PlaywrightAiProblem.unsuitable,
            null
          ),
      };
}
