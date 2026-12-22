// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../ai_wishes/ai_wishes_model.dart';
import '../../script/script.dart';
import '../domain/own_lines.dart';
import '../domain/script_author.dart';
import '../domain/story_request.dart';
import 'llm/story_llm_answer.dart';
import 'llm/story_llm_format.dart';
import 'llm/story_llm_instructions.dart';
import 'llm/story_llm_mapping.dart';

/// The writer on `ai_access`'s gateway (plan script-author, Decisions 1, 2, 5), on the `story`
/// slot with its model and reasoning effort from the settings. The gateway checks consent, the
/// key and the limits, adds the kid-safe preamble and sends with `data_collection: deny`; only
/// text is sent (the request's input, never an image). Flow c: one answer, one retry when it is
/// cut off at the token cap or unreadable (the gateway reports both as `AiInvalidOutput`), one
/// repair round when the mapped script breaks a rule or loses an own line; at most three sends
/// per tap, which [estimateCostUsd] covers (review B7). The repair round also gets the look ids
/// the request's vocabulary doesn't hold (`unknownLookIds`, plan writer-looks, Decision 4) and
/// the staging hints (a target the scene doesn't have); neither blocks: after the round such an
/// id is kept (it plays as its axis's neutral look) and counted in the story's needs.
final class OpenRouterScriptAuthor implements ScriptAuthor {
  OpenRouterScriptAuthor(this._gateway);

  final AiGateway _gateway;

  @override
  Future<AuthoredStory> write(StoryRequest request) => _author(
        request,
        writeRequestOf(request),
        map: (story) => mapWrittenStory(story, request),
        repair: (answer, problems) =>
            repairRequestOf(request, answer, problems),
      );

  @override
  Future<AuthoredStory> change(
      StoryRequest request, StoryScript current, List<ChangeRequest> changes,
      {String? title}) {
    final first = changeRequestOf(request, current, changes, title: title);
    return _author(
      request,
      first,
      map: (story) => mapChangedStory(story, request, current),
      repair: (answer, problems) => repairChangeRequestOf(
          request, current, changes, answer, problems,
          title: title),
      title: title,
      current: current,
    );
  }

  @override
  Future<double?> estimateCostUsd(StoryRequest request,
      {StoryScript? changing, List<ChangeRequest> changes = const []}) async {
    final first = changing == null
        ? writeRequestOf(request)
        : changeRequestOf(request, changing, changes);
    final CostEstimate? estimate;
    try {
      estimate = await _gateway.estimate(first);
    } on ArgumentError {
      return null;
    }
    // The first send, the retry and the repair, each up to the full output cap: the repair's
    // extra input (the answer) is far below one output cap's price.
    return estimate == null ? null : 3 * estimate.maxUsd;
  }

  @override
  Future<double?> maxCostUsd(String language) async {
    // The largest input the writer takes, in the language's letters (the instructions are the
    // same in every language).
    final filler = language == 'de' ? 'ä' : 'a';
    final CostEstimate? estimate;
    try {
      estimate = await _gateway.estimate(storyAiRequest(
          storyInstructions(task: writeTask),
          filler * maxStoryInputCharacters));
    } on ArgumentError {
      return null;
    }
    return estimate == null ? null : 3 * estimate.maxUsd;
  }

  Future<AuthoredStory> _author(
    StoryRequest request,
    AiRequest first, {
    required ({StoryScript script, MappedAnswer mapped}) Function(DraftStory)
        map,
    required AiRequest Function(Map<String, Object?> answer, List<String>)
        repair,
    String? title,
    StoryScript? current,
  }) async {
    var sends = 0;
    double? cost;
    String? model;
    // The last answer that came back: a problem after it carries it (paid for, never dropped).
    Map<String, Object?>? last;
    Future<Map<String, Object?>> send(AiRequest r, {bool retry = false}) async {
      for (var attempt = 0;; attempt++) {
        sends++;
        try {
          final result = await _gateway.complete(r);
          model = result.model;
          if (result.usage.costUsd case final c?) cost = (cost ?? 0) + c;
          return result.json;
        } on AiInvalidOutput {
          // Cut off at the token cap or unreadable: once more (Decision 5).
          if (retry && attempt == 0) continue;
          throw AuthorAiFailed(AuthorAiProblem.invalidOutput,
              answer: last, costUsd: cost, sends: sends);
        } on AiFailure catch (failure) {
          final f = authorFailureOf(failure);
          throw AuthorAiFailed(f.problem,
              dailyLimitResetsAt: f.dailyLimitResetsAt,
              answer: last,
              costUsd: cost,
              sends: sends);
        } on ArgumentError {
          // Beyond the gateway's limits (a follow-up with a long story): nothing was sent.
          sends--;
          rethrow;
        }
      }
    }

    Map<String, Object?> answer;
    try {
      answer = last = await send(first, retry: true);
    } on ArgumentError {
      // A change round on a long story beyond the gateway's limits: nothing was sent.
      throw AuthorInvalid(const [], const ['the story is too long to change']);
    }
    var checked = _check(request, answer, map, current);
    final firstChecked = checked;
    if (checked.problems.isNotEmpty) {
      // Only hints and unknown look ids (never blocking): the story is kept as written when
      // the repair can't be sent, fails or comes back worse (Decision 4; paid for, never
      // dropped).
      final first = (answer: answer, checked: checked);
      final soft = checked.blockingFree;
      try {
        answer = last = await send(repair(answer, checked.problems));
        checked = _check(request, answer, map, current);
        if (soft && !checked.blockingFree) {
          (answer: answer, checked: checked) = first;
          checked.mapped.needs['a repair answer not taken (it broke a rule)'] =
              1;
        }
      } on ArgumentError {
        if (!soft) {
          throw AuthorInvalid(
              checked.issues,
              [
                ...checked.mapped.problems,
                'the story is too long for a repair round',
              ],
              answer: answer,
              costUsd: cost,
              sends: sends);
        }
        checked.mapped.needs['no repair round (the story is too long)'] = 1;
      } on AuthorAiFailed {
        if (!soft) rethrow;
        checked.mapped.needs['no repair answer (the AI failed)'] = 1;
      }
    }
    if (checked.issues.isNotEmpty || checked.mapped.problems.isNotEmpty) {
      throw AuthorInvalid(checked.issues, checked.mapped.problems,
          answer: answer, costUsd: cost, sends: sends);
    }
    // Kept as written (never dropped), counted in the answer record.
    if (checked.unknownLooks.isNotEmpty) {
      checked.mapped.needs['an unknown look id (kept)'] =
          checked.unknownLooks.length;
    }
    if (checked.mapped.hints.isNotEmpty) {
      checked.mapped.needs['a staging hint left after the repair'] =
          checked.mapped.hints.length;
    }
    final script = checked.script;
    final story = AuthoredStory(
      script: script,
      title: checked.mapped.title.trim().isEmpty
          ? (title ?? '')
          : checked.mapped.title,
      language: request.language,
      outline: checked.mapped.outline,
      takenFromBackground: figuresTakenFromBackground(script, request),
      answer: answer,
      needs: checked.mapped.needs,
      asked: _askedOf(request, [firstChecked, checked], title: title),
      model: model,
      costUsd: cost,
      sends: sends,
    );
    if (checked.lost.isNotEmpty) {
      throw AuthorOwnLinesLost(checked.lost, story: story);
    }
    return story;
  }

  /// [answer] read, mapped and checked: the script's blocking issues, the mapping's problems,
  /// the lost own lines and the unknown look ids, as the repair round's problem list. In a
  /// change round ([current]) only the answer's own look ids count: a scene kept as it was and
  /// the story's unchanged look are not the writer's to repair.
  _Checked _check(
      StoryRequest request,
      Map<String, Object?> answer,
      ({StoryScript script, MappedAnswer mapped}) Function(DraftStory) map,
      StoryScript? current) {
    final (:script, :mapped) = map(readStory(answer));
    final issues = switch (validateScript(script)) {
      InvalidScript(:final issues) => [
          for (final i in issues)
            if (i.kind.blocking) i
        ],
      ValidScript() => const <ScriptIssue>[],
    };
    final lost = lostOwnLines(script, request.ownLines);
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
    return _Checked(script, mapped, issues, lost, unknownLooks, [
      ...describeProblems(issues, mapped.problems, script, lost),
      ...mapped.hints,
      for (final u in unknownLooks) describeUnknownLook(u),
    ]);
  }
}

/// What the AI asked for in [checks] (the first answer and the one kept), each distinct, through
/// the privacy filter (ADR-0029): a word is kept only when no text of the story (both answers'
/// names, lines, stage wishes, titles and outlines, and [title]) or of the family's request
/// (prompt, own lines, figure names and facts, stage set titles, settings and tags) holds it.
List<AiWish> _askedOf(StoryRequest request, List<_Checked> checks,
    {String? title}) {
  final blocked = wordsOf(<String?>[
    title,
    request.brief.prompt,
    for (final line in request.ownLines) ...[line.speaker, line.text],
    for (final figure in request.figures)
      if (figure.facts case final facts?) ...[
        facts.name,
        facts.what,
        facts.summary,
        facts.drawingTitle,
        ...facts.tags,
      ],
    for (final place in request.places) ...[
      place.stageSet.title,
      place.stageSet.setting,
      ...place.stageSet.tags,
    ],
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

final class _Checked {
  _Checked(this.script, this.mapped, this.issues, this.lost, this.unknownLooks,
      this.problems);

  final StoryScript script;
  final MappedAnswer mapped;
  final List<ScriptIssue> issues;
  final List<OwnLine> lost;
  final List<UnknownLookId> unknownLooks;
  final List<String> problems;

  /// No blocking issue, mapping problem or lost own line: what's left are hints and unknown
  /// look ids, which never stop a story.
  bool get blockingFree =>
      issues.isEmpty && mapped.problems.isEmpty && lost.isEmpty;
}

/// The repair round's line for a look id the vocabulary doesn't hold.
String describeUnknownLook(UnknownLookId unknown) =>
    '${unknown.scene == null ? '' : 'scene ${unknown.scene! + 1}, '}'
    '${unknown.where}: "${unknown.id.id}" is no ${unknown.what} of the '
    'looks list; use one of its ids';

/// The [AuthorAiFailed] for an [AiFailure], one to one.
AuthorAiFailed authorFailureOf(AiFailure failure) => switch (failure) {
      AiNotConnected() => const AuthorAiFailed(AuthorAiProblem.notConnected),
      AiNoConsent() => const AuthorAiFailed(AuthorAiProblem.noConsent),
      AiInvalidKey() => const AuthorAiFailed(AuthorAiProblem.invalidKey),
      AiNoCredit() => const AuthorAiFailed(AuthorAiProblem.noCredit),
      AiRateLimited(:final dailyLimitResetsAt) => AuthorAiFailed(
          AuthorAiProblem.rateLimited,
          dailyLimitResetsAt: dailyLimitResetsAt),
      AiOffline() => const AuthorAiFailed(AuthorAiProblem.offline),
      AiProviderUnavailable() =>
        const AuthorAiFailed(AuthorAiProblem.providerUnavailable),
      AiModelUnsupported() =>
        const AuthorAiFailed(AuthorAiProblem.modelUnsupported),
      AiInvalidOutput() => const AuthorAiFailed(AuthorAiProblem.invalidOutput),
    };

/// A request of the writer: text only, the story slot, its schema and stored limits.
AiRequest storyAiRequest(String instructions, String text) => AiRequest(
      slot: AiModelSlot.story,
      instructions: instructions,
      parts: [AiText(text)],
      schemaName: storySchemaName,
      jsonSchema: storySchema,
      maxOutputTokens: storyMaxOutputTokens,
      fieldLimits: storyFieldLimits,
    );

/// The first request: the whole story.
AiRequest writeRequestOf(StoryRequest request) =>
    storyAiRequest(storyInstructions(task: writeTask), request.inputText);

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
    {String? title}) {
  final story = scriptAsAnswer(current, request, title: title);
  return storyAiRequest(
      storyInstructions(task: changeTask),
      '${request.describe(only: idsUsedIn(story))}\n'
      'The story:\n${jsonEncode(story)}\n\n'
      'Change requests:\n${_changesText(current, changes)}\n');
}

/// The repair round after a first [answer] with [problems].
AiRequest repairRequestOf(StoryRequest request, Map<String, Object?> answer,
        List<String> problems) =>
    storyAiRequest(
        storyInstructions(task: repairTask),
        '${request.describe(only: idsUsedIn(answer))}\n'
        'The story:\n${jsonEncode(compactAnswer(answer))}\n\n'
        'Problems:\n${problems.map((p) => '- $p').join('\n')}\n');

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
      'Problems:\n${problems.map((p) => '- $p').join('\n')}\n');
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
        '(${line.speaker ?? 'narrator'}) is missing or changed: say it word '
        'for word, in its order');
  }
  return out;
}

String _hint(ScriptIssueKind kind) => switch (kind) {
      ScriptIssueKind.tooLong =>
        'the story is longer than 90 seconds: fewer or shorter lines, fewer steps',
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
      ScriptIssueKind.effectTargetNotAllowed =>
        'only a sparkle plays around a role; other stage effects are on the "stage"',
      ScriptIssueKind.duplicateRoleId => 'two roles with the same id',
      _ => kind.name,
    };
