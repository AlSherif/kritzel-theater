// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../ai_wishes/ai_wishes_model.dart';
import '../../library/library.dart' show OwnLine, StoryAudience;
import '../../playwright/playwright_model.dart'
    show Play, PlayLength, misgivenProblem, playOf, saidByOf, spokenLinesKept;
import '../../script/script.dart';
import '../domain/own_lines.dart';
import '../domain/play_commission_source.dart' show askedLines;
import '../domain/script_author.dart';
import '../domain/sent_texts.dart';
import '../domain/story_request.dart';
import 'llm/line_references.dart';
import 'llm/story_llm_answer.dart';
import 'llm/story_llm_format.dart';
import 'llm/story_llm_instructions.dart';
import 'llm/story_llm_mapping.dart';
import 'stage_requests.dart';

/// The writer on `ai_access`'s gateway (plan script-author, Decisions 1, 2, 5), on the `story`
/// slot with its model and reasoning effort from the settings. The gateway checks consent, the
/// key and the limits, adds the chosen audience's preamble and sends with `data_collection: deny`; only
/// text is sent (the request's input, never an image). Flow c on the gateway's one loop (plan
/// provider-port, D3): the writer passes its check (the script's blocking issues and the
/// mapping's problems block; the staging hints and the look ids the request's vocabulary doesn't
/// hold, `unknownLookIds`, plan writer-looks, Decision 4, don't) and its repair request; the
/// gateway sends at most one repair, or the request once more when the answer is cut off or
/// unreadable, and keeps an answer with only hints when the repair can't be sent, fails or comes
/// back worse. On top the writer keeps its own domain repair: one send when the family's own
/// lines are lost (taken only when it breaks no rule). With the language check's word retry
/// (plan language-check) at most four sends per tap, which [estimateCostUsd] covers (review B7;
/// the gateway's estimate counts the word retry). After the rounds an unknown look id is kept (it plays as
/// its axis's neutral look) and counted in the story's needs, like a staging hint left.
final class OpenRouterScriptAuthor implements ScriptAuthor {
  OpenRouterScriptAuthor(this._gateway);

  final AiGateway _gateway;

  @override
  Future<AuthoredStory> write(StoryRequest request) {
    ({StoryScript script, MappedAnswer mapped}) map(DraftStory story) =>
        mapWrittenStory(story, request);
    AiRequest repair(Map<String, Object?> answer, List<String> problems) =>
        repairRequestOf(request, answer, problems);
    return _author(
      request,
      writeRequestOf(request,
          check: _checkOf(request, map, null), repair: repair),
      map: map,
      repair: repair,
    );
  }

  @override
  Future<AuthoredStory> stage(StoryRequest request, Play play) =>
      _stage(request, play, null, null);

  /// The stage step; with [restaging], for a story that plays already ([title] its title).
  Future<AuthoredStory> _stage(
      StoryRequest request, Play play, Restaging? restaging, String? title) {
    ({StoryScript script, MappedAnswer mapped}) map(DraftStory story) =>
        _keepingLines(mapWrittenStory(story, request), play);
    ResolvedLines lines(Map<String, Object?> answer) =>
        resolveLines(answer, play, title: title);
    AiRequest repair(Map<String, Object?> answer, List<String> problems) =>
        repairStageRequestOf(request, play, answer, problems,
            restaging: restaging, title: title);
    return _author(
      request,
      stageRequestOf(request, play,
          restaging: restaging,
          title: title,
          check: _checkOf(request, map, null, lines: lines),
          repair: repair),
      map: map,
      repair: repair,
      lines: lines,
      title: title ?? play.title,
      changes: restaging?.changes ?? const [],
    );
  }

  /// [made] with a blocking problem when its script doesn't say exactly [play]'s lines (a scene
  /// the answer dropped, a role over the cast's limit): no staging passes with a changed line.
  static ({StoryScript script, MappedAnswer mapped}) _keepingLines(
      ({StoryScript script, MappedAnswer mapped}) made, Play play) {
    if (!spokenLinesKept(play, made.script)) {
      made.mapped.problems.add('the staging doesn\'t say the play\'s lines as '
          'they are: every scene and every line stays, in the play\'s order, '
          'each said by a role of the cast or the narrator');
    }
    return made;
  }

  @override
  bool canStage(StoryRequest request, PlayLength length) =>
      stageFits(request, length);

  @override
  Future<double?> estimateStageUsd(StoryRequest request, PlayLength length,
      {StoryScript? changing, List<ChangeRequest> changes = const []}) {
    if (changing != null) {
      // The play is the story's own: the request as it will be sent.
      final play = playOf(changing, title: '');
      final Restaging restaging = (current: changing, changes: changes);
      try {
        return _estimate(
            stageRequestOf(request, play,
                restaging: restaging, check: _anyAnswer),
            stageRequestOf(request, play, restaging: restaging),
            ownLines: false);
      } on ArgumentError {
        return Future.value();
      }
    }
    final instructions = stageInstructions(task: stageTask);
    final sheet = request.describeForStage();
    // The play isn't written yet: its room, as far as the request leaves it.
    final room = requestLimit - instructions.length - sheet.length;
    final play = StageBudget.play(length).clamp(0, room < 0 ? 0 : room);
    AiRequest first({AnswerCheck? check}) =>
        storyAiRequest(instructions, '$sheet${'a' * play}', check: check);
    return _estimate(first(check: _anyAnswer), first(), ownLines: false);
  }

  @override
  Future<double?> maxStageUsd(String language) {
    final instructions = stageInstructions(task: stageTask);
    final filler = language == 'de' ? 'ä' : 'a';
    AiRequest first({AnswerCheck? check}) => storyAiRequest(
        instructions, filler * (requestLimit - instructions.length),
        check: check);
    return _estimate(first(check: _anyAnswer), first(), ownLines: false);
  }

  @override
  Future<AuthoredStory> change(
      StoryRequest request, StoryScript current, List<ChangeRequest> changes,
      {String? title, Play? play}) {
    if (play != null) {
      return _stage(request, play, (current: current, changes: changes), title);
    }
    ({StoryScript script, MappedAnswer mapped}) map(DraftStory story) =>
        mapChangedStory(story, request, current);
    AiRequest repair(Map<String, Object?> answer, List<String> problems) =>
        repairChangeRequestOf(request, current, changes, answer, problems,
            title: title);
    return _author(
      request,
      changeRequestOf(request, current, changes,
          title: title, check: _checkOf(request, map, current), repair: repair),
      map: map,
      repair: repair,
      title: title,
      current: current,
      changes: changes,
    );
  }

  /// The gateway's check, blocking when the script breaks a rule or the mapping found a
  /// problem. Lost own lines alone are the writer's own repair; when the gateway repairs for
  /// something else, its repair asks for them too.
  AnswerCheck _checkOf(
          StoryRequest request,
          ({StoryScript script, MappedAnswer mapped}) Function(DraftStory) map,
          StoryScript? current,
          {_Lines? lines}) =>
      (answer) {
        final checked = _check(request, answer, map, current, lines: lines);
        return AnswerVerdict(
            problems: checked.problemsBesideLost.isEmpty
                ? const []
                : checked.problems,
            block: checked.issues.isNotEmpty ||
                checked.mapped.problems.isNotEmpty);
      };

  @override
  Future<double?> estimateCostUsd(StoryRequest request,
      {StoryScript? changing, List<ChangeRequest> changes = const []}) async {
    AiRequest first({AnswerCheck? check}) => changing == null
        ? writeRequestOf(request, check: check)
        : changeRequestOf(request, changing, changes, check: check);
    return _estimate(first(check: _anyAnswer), first(),
        ownLines: request.ownLines.isNotEmpty);
  }

  @override
  Future<double?> maxCostUsd(String language) async {
    // The largest input the writer takes, in the language's letters (the instructions are the
    // same in every language).
    final filler = language == 'de' ? 'ä' : 'a';
    AiRequest first({AnswerCheck? check}) => storyAiRequest(
        storyInstructions(task: writeTask), filler * maxStoryInputCharacters,
        check: check);
    return _estimate(first(check: _anyAnswer), first(), ownLines: true);
  }

  /// The gateway's estimate of the first send with its repair ([checked]), plus one send
  /// ([single]) for the writer's own repair when the request has own lines: the repair's extra
  /// input (the answer) is far below one output cap's price.
  Future<double?> _estimate(AiRequest checked, AiRequest single,
      {required bool ownLines}) async {
    final CostEstimate? both, one;
    try {
      both = await _gateway.estimate(checked);
      one = ownLines ? await _gateway.estimate(single) : null;
    } on ArgumentError {
      return null;
    }
    if (both == null || (ownLines && one == null)) return null;
    return both.maxUsd + (one?.maxUsd ?? 0);
  }

  static AnswerVerdict _anyAnswer(Map<String, Object?> _) =>
      AnswerVerdict.passed;

  Future<AuthoredStory> _author(
    StoryRequest request,
    AiRequest first, {
    required ({StoryScript script, MappedAnswer mapped}) Function(DraftStory)
        map,
    required AiRequest Function(Map<String, Object?> answer, List<String>)
        repair,
    _Lines? lines,
    String? title,
    StoryScript? current,
    List<ChangeRequest> changes = const [],
  }) async {
    final AiResult result;
    try {
      result = await _gateway.complete(first);
    } on ArgumentError {
      // Beyond the gateway's limits (a change round on a long story, or a play far over its
      // length beside a large material): nothing was sent.
      throw AuthorInvalid(const [], [
        current == null
            ? 'the play and the family\'s material don\'t fit one request'
            : 'the story is too long to change',
      ]);
    } on AiUnsuitableInput catch (failure) {
      throw AuthorUnsuitableRequest(flaggedTextsOf(failure),
          audience: failure.audience.id);
    } on AiUnsuitableContent catch (failure) {
      // Kept (paid for, never dropped): the story it makes, for a parent who chooses to see it.
      final kept = failure.result;
      final checked = _check(request, kept.json, map, current, lines: lines);
      // Offered only when it keeps the family's own lines: "Show anyway" would otherwise store a
      // story without them and nobody would be told (the answer stays in the failure). Lines
      // said by somebody else are all there: the family is told with the offer.
      final valid = checked.issues.isEmpty &&
          checked.mapped.problems.isEmpty &&
          checked.lost.isEmpty;
      throw AuthorUnsuitableAnswer(failure.words,
          audience: kept.audience.id,
          misgiven: valid ? checked.misgiven : const [],
          story: valid
              ? _authored(request, checked, kept,
                  title: title,
                  asked: _askedOf(request, [checked],
                      title: title, changes: changes))
              : null,
          answer: kept.json,
          costUsd: failure.costUsd,
          sends: failure.sends);
    } on AiInvalidOutput catch (failure) {
      final answer = failure.answer;
      if (answer == null) {
        throw AuthorAiFailed(AuthorAiProblem.invalidOutput,
            costUsd: failure.costUsd, sends: failure.sends);
      }
      // Still breaking a rule after the gateway's repair (paid for, never dropped).
      final checked = _check(request, answer, map, current, lines: lines);
      throw AuthorInvalid(
          checked.issues,
          [
            ...checked.mapped.problems,
            for (final p in failure.problems)
              if (!checked.problems.contains(p)) p,
          ],
          answer: answer,
          costUsd: failure.costUsd,
          sends: failure.sends);
    } on AiFailure catch (failure) {
      final f = authorFailureOf(failure);
      throw AuthorAiFailed(f.problem,
          dailyLimitResetsAt: f.dailyLimitResetsAt,
          answer: failure.lastAnswer,
          costUsd: failure.costUsd,
          sends: failure.sends);
    }
    var sends = result.sends;
    var cost = result.usage.costUsd;
    var model = result.model;
    var answer = result.json;
    var rules = result;
    var checked = _check(request, answer, map, current, lines: lines);
    // Every answer that came back, for what the AI asked for.
    final seen = [
      if (result.otherAnswer case final other?)
        _check(request, other, map, current, lines: lines),
      checked,
    ];
    final needs = <String, int>{};
    switch (result.repair) {
      case AiRepair.notTaken:
        needs['a repair answer not taken (it broke a rule)'] = 1;
      case AiRepair.notSent:
        needs['no repair round (the story is too long)'] = 1;
      case AiRepair.failed:
        needs['no repair answer (the AI failed)'] = 1;
      case AiRepair.none || AiRepair.repaired:
        break;
    }
    if (checked.issues.isNotEmpty || checked.mapped.problems.isNotEmpty) {
      throw AuthorInvalid(checked.issues, checked.mapped.problems,
          answer: answer, costUsd: cost, sends: sends);
    }
    // The writer's own repair: the family's lines lost or said by somebody else; taken only
    // when it breaks no rule. Who says a line costs no repair in a change round: the family may
    // have asked for it, and is told below.
    if (current == null ? checked.missed : checked.lost.isNotEmpty) {
      try {
        final again = await _gateway.complete(repair(answer, checked.problems));
        sends += again.sends;
        if (again.usage.costUsd case final c?) cost = (cost ?? 0) + c;
        final repaired =
            _check(request, again.json, map, current, lines: lines);
        seen.add(repaired);
        if (repaired.issues.isEmpty && repaired.mapped.problems.isEmpty) {
          (answer, checked, model, rules) =
              (again.json, repaired, again.model, again);
        } else {
          needs['a repair answer not taken (it broke a rule)'] = 1;
        }
      } on ArgumentError {
        needs['no repair round (the story is too long)'] = 1;
      } on AiUnsuitableContent catch (failure) {
        // The repair still held words after its word retry: paid for, counted, and its
        // wishes read; the first answer stays the story (its lost lines are reported below).
        sends += failure.sends;
        if (failure.costUsd case final c?) cost = (cost ?? 0) + c;
        seen.add(
            _check(request, failure.result.json, map, current, lines: lines));
        needs['a repair answer not taken (the language check flagged it)'] = 1;
      } on AiFailure catch (failure) {
        sends += failure.sends > 0 ? failure.sends : 1;
        if (failure.costUsd case final c?) cost = (cost ?? 0) + c;
        needs['no repair answer (the AI failed)'] = 1;
      }
    }
    checked.mapped.needs.addAll(needs);
    // Kept as written (never dropped), counted in the answer record.
    if (checked.unknownLooks.isNotEmpty) {
      checked.mapped.needs['an unknown look id (kept)'] =
          checked.unknownLooks.length;
    }
    if (checked.mapped.hints.isNotEmpty) {
      checked.mapped.needs['a staging hint left after the repair'] =
          checked.mapped.hints.length;
    }
    final story = _authored(request, checked, rules,
        title: title,
        asked: _askedOf(request, seen, title: title, changes: changes),
        answer: answer,
        model: model,
        costUsd: cost,
        sends: sends);
    if (checked.missed) {
      throw AuthorOwnLinesLost(checked.lost,
          misgiven: checked.misgiven, story: story);
    }
    return story;
  }

  /// The story [checked] makes, written under [rules]' audience; [answer], [model], [costUsd] and
  /// [sends] default to [rules]' own.
  AuthoredStory _authored(
      StoryRequest request, _Checked checked, AiResult rules,
      {String? title,
      List<AiWish> asked = const [],
      Map<String, Object?>? answer,
      String? model,
      double? costUsd,
      int? sends}) {
    final script = checked.script;
    return AuthoredStory(
      script: script,
      title: checked.mapped.title.trim().isEmpty
          ? (title ?? '')
          : checked.mapped.title,
      language: request.language,
      outline: checked.mapped.outline,
      takenFromBackground: figuresTakenFromBackground(script, request),
      answer: answer ?? rules.json,
      needs: checked.mapped.needs,
      asked: asked,
      model: model ?? rules.model,
      costUsd: costUsd ?? rules.usage.costUsd,
      sends: sends ?? rules.sends,
      audience: storyAudienceOf(rules),
      extraRules: rules.hasExtraRules,
    );
  }

  /// [answer] read, mapped and checked: the script's blocking issues, the mapping's problems,
  /// the lost own lines and the unknown look ids, as the repair round's problem list. In a
  /// change round ([current]) only the answer's own look ids count: a scene kept as it was and
  /// the story's unchanged look are not the writer's to repair.
  _Checked _check(
      StoryRequest request,
      Map<String, Object?> answer,
      ({StoryScript script, MappedAnswer mapped}) Function(DraftStory) map,
      StoryScript? current,
      {_Lines? lines}) {
    // A staging names its lines: they are filled in from the play first. The play holds the
    // family's own lines (the play step checked them), so they are not asked for again.
    final resolved = lines?.call(answer);
    final (:script, :mapped) = map(readStory(resolved?.answer ?? answer));
    resolved?.needs.forEach((need, n) =>
        mapped.needs.update(need, (v) => v + n, ifAbsent: () => n));
    final issues = switch (validateScript(script)) {
      InvalidScript(:final issues) => [
          for (final i in issues)
            if (i.kind.blocking) i
        ],
      ValidScript() => const <ScriptIssue>[],
    };
    final lost = resolved == null
        ? lostOwnLines(script, request.ownLines)
        : const <OwnLine>[];
    // Who says them is the staged story's check (`WriteStory`); here, the single answer's.
    final asked = resolved == null ? askedLines(request) : const <AskedLine>[];
    final misgiven = misgivenOwnLines(script, asked);
    bool answered(UnknownLookId unknown) => switch ((current, unknown.scene)) {
          (null, _) => true,
          (final current?, null) => script.look != current.look ||
              script.opening != current.opening ||
              script.closing != current.closing,
          (final current?, final scene?) =>
            !current.scenes.any((s) => identical(s, script.scenes[scene])),
        };
    final unknownLooks = [
      for (final u in unknownLookIds(script, request.looks))
        if (answered(u)) u
    ];
    List<String> problems({required bool own}) => [
          ...describeProblems(
              issues, mapped.problems, script, own ? lost : const []),
          if (own && current == null)
            for (final line in misgiven)
              misgivenProblem(
                  line.text, saidByOf(line.names, line.anyone, 'narrator')),
          ...?resolved?.problems,
          ...mapped.hints,
          for (final u in unknownLooks) describeUnknownLook(u),
        ];
    return _Checked(
        script,
        mapped,
        issues,
        lost,
        [for (final line in misgiven) line.line],
        unknownLooks,
        problems(own: true),
        problems(own: false));
  }
}

/// What the AI asked for in [checks] (the first answer and the one kept), each distinct, through
/// the privacy filter (ADR-0029): a word is kept only when no text of the story (both answers'
/// names, lines, stage wishes, titles and outlines, and [title]), of the family's request
/// ([StoryRequest.familyTexts]) or of a change round's [changes] holds it.
List<AiWish> _askedOf(StoryRequest request, List<_Checked> checks,
    {String? title, List<ChangeRequest> changes = const []}) {
  final blocked = wordsOf(<String?>[
    title,
    ...request.familyTexts,
    for (final change in changes) change.text,
    for (final check in checks) ...[
      check.mapped.title,
      for (final o in check.mapped.outline) o.summary,
      for (final t in storyTexts(check.script)) t.text,
    ],
  ].nonNulls);
  return {
    for (final check in checks) ...[
      for (final (kind, word) in check.mapped.asked)
        wishOf(kind, word, blocked: blocked),
      for (final u in check.unknownLooks)
        wishOf(u.colour ? AiWishKind.colour : AiWishKind(u.axis.name), u.id.id,
            blocked: blocked),
    ],
  }.toList();
}

/// Fills in the lines a staging's answer names (`resolveLines` for its play).
typedef _Lines = ResolvedLines Function(Map<String, Object?> answer);

final class _Checked {
  _Checked(this.script, this.mapped, this.issues, this.lost, this.misgiven,
      this.unknownLooks, this.problems, this.problemsBesideLost);

  final StoryScript script;
  final MappedAnswer mapped;
  final List<ScriptIssue> issues;
  final List<OwnLine> lost;

  /// The own lines said word for word by somebody they were not given to.
  final List<OwnLine> misgiven;

  /// Whether an own line is lost or said by somebody else: the writer's own repair.
  bool get missed => lost.isNotEmpty || misgiven.isNotEmpty;
  final List<UnknownLookId> unknownLooks;
  final List<String> problems;

  /// [problems] without the lost and misgiven own lines: what the gateway's check reports.
  final List<String> problemsBesideLost;
}

/// The repair round's line for a look id the vocabulary doesn't hold.
String describeUnknownLook(UnknownLookId unknown) =>
    '${unknown.scene == null ? '' : 'scene ${unknown.scene! + 1}, '}'
    '${unknown.where}: "${unknown.id.id}" is no ${unknown.what} of the '
    'looks list; use one of its ids';

/// The story's audience for [result] (plan audience-setting): the audience whose rules the
/// gateway sent under, mapped by its id (`stories` keeps its own type, never `ai_access`'s).
StoryAudience storyAudienceOf(AiResult result) =>
    StoryAudience(result.audience.id);

/// The [AuthorAiFailed] for an [AiFailure], one to one.
AuthorAiFailed authorFailureOf(AiFailure failure) => switch (failure) {
      AiNotConnected() => const AuthorAiFailed(AuthorAiProblem.notConnected),
      AiNoConsent() => const AuthorAiFailed(AuthorAiProblem.noConsent),
      AiInvalidKey() => const AuthorAiFailed(AuthorAiProblem.invalidKey),
      AiNoCredit() => const AuthorAiFailed(AuthorAiProblem.noCredit),
      AiRateLimited(freeModelBusy: true, dailyLimitResetsAt: null) =>
        const AuthorAiFailed(AuthorAiProblem.freeModelBusy),
      AiRateLimited(:final dailyLimitResetsAt) => AuthorAiFailed(
          AuthorAiProblem.rateLimited,
          dailyLimitResetsAt: dailyLimitResetsAt),
      AiOffline() => const AuthorAiFailed(AuthorAiProblem.offline),
      AiProviderUnavailable() =>
        const AuthorAiFailed(AuthorAiProblem.providerUnavailable),
      AiModelUnsupported() =>
        const AuthorAiFailed(AuthorAiProblem.modelUnsupported),
      AiInvalidOutput() => const AuthorAiFailed(AuthorAiProblem.invalidOutput),
      AiUnsuitableInput() ||
      AiUnsuitableContent() =>
        const AuthorAiFailed(AuthorAiProblem.unsuitable),
    };

/// The places and words of [failure] in the writer's terms (its kinds are [SentTextKind]'s; a
/// place `ai_access` found itself keeps its own kind: the extra rules, an unlabelled text).
List<FlaggedText> flaggedTextsOf(AiUnsuitableInput failure) => [
      for (final f in failure.findings)
        (kind: f.origin.kind, ref: f.origin.ref, words: f.words),
    ];

/// [texts] as the gateway's labelled outgoing text.
List<AiTextPart> outgoingOf(Iterable<SentText> texts) => [
      for (final t in texts)
        if (t.text.trim().isNotEmpty)
          AiTextPart(t.text, AiTextOrigin(t.kind, t.ref)),
    ];

/// The texts of a stored story a change round or a translation sends: each of `storyTexts`
/// ([SentTextKind.storyLine] by its id) and the [title].
Iterable<SentText> storySentTexts(StoryScript script, String? title) sync* {
  for (final t in storyTexts(script)) {
    yield (kind: SentTextKind.storyLine, ref: t.id, text: t.text);
  }
  if (title != null) {
    yield (kind: SentTextKind.storyTitle, ref: null, text: title);
  }
}

/// The family's change requests of a round.
Iterable<SentText> changeSentTexts(List<ChangeRequest> changes) => [
      for (final c in changes)
        (kind: SentTextKind.changeRequest, ref: c.scene, text: c.text),
    ];

/// A request of the writer: text only, the story slot, its schema and stored limits; with
/// [check] and [repair] the gateway sends at most one repair (plan provider-port, D3).
AiRequest storyAiRequest(String instructions, String text,
        {AnswerCheck? check,
        RepairRequest? repair,
        Iterable<SentText> sent = const []}) =>
    AiRequest(
      slot: AiModelSlot.story,
      instructions: instructions,
      parts: [AiText(text)],
      schemaName: storySchemaName,
      jsonSchema: storySchema,
      maxOutputTokens: storyMaxOutputTokens,
      fieldLimits: storyFieldLimits,
      check: check,
      repair: repair,
      outgoingText: outgoingOf(sent),
    );

/// The first request: the whole story.
AiRequest writeRequestOf(StoryRequest request,
        {AnswerCheck? check, RepairRequest? repair}) =>
    storyAiRequest(storyInstructions(task: writeTask), request.inputText,
        check: check, repair: repair, sent: request.sentTexts);

/// The places and figures (by the request's ids) [answer] uses: its scenes', outline's, cast's,
/// start's and transformations' ids.
({Set<String> places, Set<String> figures}) idsUsedIn(
    Map<String, Object?> answer) {
  final places = <String>{}, figures = <String>{};
  Iterable<Map<Object?, Object?>> maps(Object? list) =>
      list is List ? list.whereType<Map<Object?, Object?>>() : const [];
  void steps(Object? list) {
    for (final s in maps(list)) {
      if (s['action'] == 'transform' && s['text'] is String) {
        figures.add(s['text']! as String);
      }
      steps(s['parts']);
    }
  }

  for (final c in maps(answer['cast'])) {
    if (c['figure'] case final String f) figures.add(f);
  }
  for (final o in maps(answer['outline'])) {
    if (o['place'] case final String p) places.add(p);
  }
  for (final scene in maps(answer['scenes'])) {
    if (scene['place'] case final String p) places.add(p);
    for (final s in maps(scene['start'])) {
      if (s['figure'] case final String f) figures.add(f);
    }
    steps(scene['steps']);
  }
  return (places: places, figures: figures);
}

String _changesText(StoryScript current, List<ChangeRequest> changes) {
  final number = {
    for (final (i, s) in current.scenes.indexed) s.id: i + 1,
  };
  return [
    for (final c in changes)
      switch (c.scene) {
        null => '- The whole story: ${c.text}',
        final id => '- Scene ${number[id] ?? '?'} (id "$id"): ${c.text}',
      },
  ].join('\n');
}

/// A change round: the current story (in the answer's shape) and the family's [changes].
AiRequest changeRequestOf(
    StoryRequest request, StoryScript current, List<ChangeRequest> changes,
    {String? title, AnswerCheck? check, RepairRequest? repair}) {
  final story = scriptAsAnswer(current, request, title: title);
  return storyAiRequest(
      storyInstructions(task: changeTask),
      '${request.describe(only: idsUsedIn(story))}\n'
      'The story:\n${jsonEncode(story)}\n\n'
      'Change requests:\n${_changesText(current, changes)}\n',
      check: check,
      repair: repair,
      sent: [
        ...request.sentTexts,
        ...storySentTexts(current, title),
        ...changeSentTexts(changes),
      ]);
}

/// The repair round after a first [answer] with [problems].
AiRequest repairRequestOf(StoryRequest request, Map<String, Object?> answer,
        List<String> problems) =>
    storyAiRequest(
        storyInstructions(task: repairTask),
        '${request.describe(only: idsUsedIn(answer))}\n'
        'The story:\n${jsonEncode(compactAnswer(answer))}\n\n'
        'Problems:\n${problems.map((p) => '- $p').join('\n')}\n',
        sent: request.sentTexts);

/// The repair round after a change round's [answer] with [problems]: the story as it was, the
/// changes asked and the answer.
AiRequest repairChangeRequestOf(
    StoryRequest request,
    StoryScript current,
    List<ChangeRequest> changes,
    Map<String, Object?> answer,
    List<String> problems,
    {String? title}) {
  final story = scriptAsAnswer(current, request, title: title);
  final used = idsUsedIn(story), more = idsUsedIn(answer);
  return storyAiRequest(
      storyInstructions(task: repairChangeTask),
      '${request.describe(only: (
            places: {...used.places, ...more.places},
            figures: {...used.figures, ...more.figures}
          ))}\n'
      'The story before the change:\n${jsonEncode(story)}\n\n'
      'Change requests:\n${_changesText(current, changes)}\n\n'
      'Your answer:\n${jsonEncode(compactAnswer(answer))}\n\n'
      'Problems:\n${problems.map((p) => '- $p').join('\n')}\n',
      sent: [
        ...request.sentTexts,
        ...storySentTexts(current, title),
        ...changeSentTexts(changes),
      ]);
}

/// [answer] as a repair round sends it back: every step's, part's and scene's field at its
/// unused value left out ("" text, 0, "none", "normal", [], false), as the change round's
/// story is sent (`scriptAsAnswer`). Since the staging fields, a long story's answer with every
/// field would take the repair request past the gateway's limit (plan writer-looks, T3).
Map<String, Object?> compactAnswer(Map<String, Object?> answer) {
  bool unused(Object? value) => switch (value) {
        '' || 'none' || 'normal' || false => true,
        final num n => n == 0,
        final List<Object?> l => l.isEmpty,
        _ => false,
      };
  const kept = {'scene', 'id', 'action', 'place'};
  Map<String, Object?> compact(Map<Object?, Object?> m) => {
        for (final MapEntry(:key, :value) in m.entries)
          if (kept.contains(key) || !unused(value))
            '$key': switch ((key, value)) {
              ('steps' || 'parts', final List<Object?> list) => [
                  for (final s in list)
                    if (s is Map) compact(s) else s,
                ],
              _ => value,
            },
      };
  return {
    ...answer,
    if (answer['scenes'] case final List<Object?> scenes)
      'scenes': [
        for (final scene in scenes)
          if (scene is Map) compact(scene) else scene,
      ],
  };
}

/// The repair round's problem list: the mapping's [problems], the script's blocking [issues]
/// (where, and a hint the writer understands) and the own lines it lost.
List<String> describeProblems(List<ScriptIssue> issues, List<String> problems,
    StoryScript script, List<OwnLine> lost) {
  final out = [...problems];
  for (final issue in issues) {
    final scene = issue.scene;
    final where = [
      if (scene != null)
        'scene ${scene + 1}'
            '${scene < script.scenes.length ? ' (id "${script.scenes[scene].id}")' : ''}',
      if (issue.part == ScenePart.timeline && issue.index != null)
        'step ${issue.index! + 1}',
      if (issue.part == ScenePart.onStage) 'start',
      if (issue.part == ScenePart.transition) 'transition',
      if (issue.role != null) 'role "${issue.role!.value}"',
    ].join(', ');
    out.add('${where.isEmpty ? '' : '$where: '}${_hint(issue.kind)}');
  }
  for (final line in lost) {
    out.add('the family\'s line "${line.text}" '
        '(${line.speaker}) is missing or changed: say it word '
        'for word, in its order');
  }
  return out;
}

String _hint(ScriptIssueKind kind) => switch (kind) {
      ScriptIssueKind.tooLong =>
        'the story is longer than ${ScriptLimits.maxLength.inSeconds} seconds: '
            'fewer or shorter lines, fewer steps',
      ScriptIssueKind.tooManyScenes => 'more than 6 scenes',
      ScriptIssueKind.tooManyCharacters => 'more than 6 roles',
      ScriptIssueKind.noScenes => 'no scene',
      ScriptIssueKind.emptyScene => 'a scene without steps',
      ScriptIssueKind.panWithoutPreviousScene =>
        'the first scene can\'t open with a pan',
      ScriptIssueKind.unknownRole => 'a role that is not in the cast',
      ScriptIssueKind.duplicatePlacement => 'a role placed twice in "start"',
      ScriptIssueKind.positionOutOfRange => 'x or y outside 0..1',
      ScriptIssueKind.roleAlreadyOnStage =>
        'the role enters but is already on stage',
      ScriptIssueKind.roleNotOnStage =>
        'the role acts but is not on stage (put it in "start" or let it enter first)',
      ScriptIssueKind.emptyLine => 'an empty line',
      ScriptIssueKind.durationOutOfRange => 'seconds outside 0..10',
      ScriptIssueKind.parameterOutOfRange =>
        'amount out of range (bounce 1-5, spin 1-3, grow and size 0.3-3)',
      ScriptIssueKind.togetherMultipleLines =>
        'two lines start together (at most one "say" in a together group)',
      ScriptIssueKind.togetherRoleConflict =>
        'one role does two things together (each part of a together group by another role)',
      ScriptIssueKind.textTooLong => 'a line, name or stage wish is too long',
      ScriptIssueKind.malformedEffectId =>
        'an effect id without the form category:word (lower case, at most 5 words)',
      ScriptIssueKind.peekOnStage =>
        'the role peeks in but is already on stage',
      ScriptIssueKind.duplicateRoleId => 'two roles with the same id',
      _ => kind.name,
    };
