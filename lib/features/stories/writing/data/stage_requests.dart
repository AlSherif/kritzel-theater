// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../library/library_model.dart' show SentText, SentTextKind;
import '../../playwright/playwright_model.dart'
    show
        Play,
        PlayLength,
        PlayLine,
        StageBusiness,
        lineRef,
        narratorName,
        sceneBreak;
import '../../script/script.dart';
import '../domain/play_commission_source.dart' show speakerNames;
import '../domain/script_author.dart';
import '../domain/story_request.dart';
import 'llm/story_llm_instructions.dart';
import 'llm/story_llm_mapping.dart' show scriptAsAnswer;
import 'openrouter_script_author.dart';

// The stager's requests (LLM format 4; plan writer-pipeline) and their sizes. Since the
// pipeline the request is split: the playwright's call carries the family's wish and the craft
// cards, the stager's the stage's grammar, the look and effect vocabularies, the family's
// material and the finished play. Each section of the stager's request has a budget (review
// "Lights & stage", H2); `stage_budget_test.dart` holds the longest instructions and the
// evals' largest inputs to them, so a section that grows fails there and not at a family's.

/// The most text one request may hold, instructions and input together: the gateway's limit
/// (`maxTextCharacters` in `ai_access`; a test compares the two).
const requestLimit = 22000;

/// The budgets of the stager's request, in characters. They sum to [requestLimit] for each
/// length; the measured sizes beside them are of 2026-12-28.
abstract final class StageBudget {
  /// The stager's instructions with their longest task (a restaging: 10,718), with room for
  /// the next step kinds.
  static const instructions = 11000;

  /// The look and effect vocabularies (3,979), with room for the next words (plan B's props).
  static const vocabulary = 4400;

  /// The staging wish: the tone's mood and start looks (at most 534).
  static const wish = 600;

  /// The play with its numbered lines: a short play (also the little ones') is about 1,500 to
  /// 2,200 characters, a full one up to about 4,400.
  static int play(PlayLength length) => length == PlayLength.full ? 4400 : 2400;

  /// What is left for the family's material (the places, the figures, the drawings' look):
  /// 3,600 beside a short play, 1,600 beside a full one (the evals' largest brief sheet: 2,941). The request itself is fitted to what
  /// its sections really take ([stageFits]); a material within this always fits.
  static int material(PlayLength length) =>
      requestLimit - instructions - vocabulary - wish - play(length);
}

/// How a figure of [request] is listed for the stager, from rich to brief.
enum _Sheet {
  /// Every figure with its description.
  full,

  /// A figure the play doesn't name without its description; a library candidate it doesn't
  /// name by id and name only.
  named,

  /// No figure with its description; the library's candidates the play doesn't name by id and
  /// name only.
  brief,
}

/// The aliases of [request]'s figures that [play] names: by the name the playwright was given
/// for it, its own name or what it is, anywhere in the play's text.
Set<String> figuresNamedIn(StoryRequest request, Play play) {
  final text = play.text.toLowerCase();
  final names = speakerNames(request);
  return {
    for (final figure in request.figures)
      if ([names[figure.alias], figure.facts?.name, figure.facts?.what]
          .nonNulls
          .map((n) => n.trim().toLowerCase())
          .any((n) => n.isNotEmpty && text.contains(n)))
        figure.alias,
  };
}

RequestSections _sheet(StoryRequest request, _Sheet level, Set<String> named) {
  final all = {for (final f in request.figures) f.alias};
  if (level == _Sheet.full) return request.stageSections();
  final optional = {
    for (final f in request.figures)
      if (f.optional && !named.contains(f.alias)) f.alias,
  };
  return request.stageSections(
    only: optional.isEmpty
        ? null
        : (
            places: {for (final p in request.places) p.alias},
            figures: all.difference(optional),
          ),
    brief: level == _Sheet.brief ? all : all.difference(named),
  );
}

/// The smallest sheet the stager can be sent for [request]: what must fit beside the largest
/// play before a play is paid for ([stageFits]).
RequestSections briefStageSheet(StoryRequest request) =>
    _sheet(request, _Sheet.brief, const {});

/// Whether [request]'s family material leaves room for a play of [length] in the stager's
/// request, at its briefest: asked before the playwright is paid, so a play is never written
/// that can't be staged.
bool stageFits(StoryRequest request, PlayLength length) =>
    stageInstructions(task: stageTask).length +
        briefStageSheet(request).text.length +
        StageBudget.play(length) <=
    requestLimit;

/// How much of [play] a request carries.
enum PlayDetail {
  /// The numbered lines with the stage business.
  whole,

  /// The numbered lines only.
  lines,

  /// Who says each line, by number (a repair that needs the room: the answer names the lines,
  /// their words are filled in by the app).
  cues,
}

/// [play] as the stager reads it, at [detail].
String playBlock(Play play, {PlayDetail detail = PlayDetail.whole}) {
  if (detail == PlayDetail.whole) {
    return 'The play (its spoken lines numbered):\n${play.numberedText}\n';
  }
  final out = <String>[
    detail == PlayDetail.cues
        ? 'The play\'s lines (who says each; "---" starts a scene):'
        : 'The play (its spoken lines numbered):',
    'TITLE: ${play.title}',
  ];
  var n = 0;
  for (final (i, scene) in play.scenes.indexed) {
    if (i > 0) out.add(sceneBreak);
    final lines = [
      for (final line in scene.whereType<PlayLine>())
        detail == PlayDetail.cues
            ? '${lineRef(++n)} ${line.speaker ?? narratorName}'
            : '${lineRef(++n)} $line',
    ];
    out.add(detail == PlayDetail.cues ? lines.join(', ') : lines.join('\n'));
  }
  return '${out.join('\n')}\n';
}

/// The richest text of [versions] that fits [room]; the last when none does (the gateway then
/// refuses the request and nothing is sent).
String _fitting(Iterable<String Function()> versions, int room) {
  var text = '';
  for (final version in versions) {
    text = version();
    if (text.length <= room) return text;
  }
  return text;
}

/// The texts of the family's a stager's request carries: the request's without the prompt
/// (the play holds the wish; it is not sent again) and the play's title, lines and stage
/// business ([SentTextKind.playLine]); with [restaging], the story's own texts by their ids
/// in the play's place (the same lines, where the family can change them) and the changes.
Iterable<SentText> stageSentTexts(StoryRequest request, Play play,
    {Restaging? restaging, String? title}) sync* {
  for (final text in request.sentTexts) {
    if (text.kind != SentTextKind.prompt) yield text;
  }
  if (restaging != null) {
    yield* storySentTexts(restaging.current, title);
    yield* changeSentTexts(restaging.changes);
    return;
  }
  yield (kind: SentTextKind.playLine, ref: null, text: play.title);
  var n = 0;
  for (final scene in play.scenes) {
    for (final item in scene) {
      switch (item) {
        case PlayLine(:final speaker, :final text):
          yield (
            kind: SentTextKind.playLine,
            ref: lineRef(++n),
            text: [speaker, text].nonNulls.join(': '),
          );
        case StageBusiness(:final text):
          yield (kind: SentTextKind.playLine, ref: null, text: text);
      }
    }
  }
}

/// A restaging (plan writer-pipeline, Decision 6): the story as it [current]ly plays and the
/// staging [changes] the family asks for.
typedef Restaging = ({StoryScript current, List<ChangeRequest> changes});

/// What a restaging keeps to: the story's staging without its steps (the cast, each scene's
/// place, look, opening and who stands where), in the answer's shape.
String _stagingSoFar(StoryRequest request, StoryScript current) {
  final story = scriptAsAnswer(current, request);
  return 'The staging so far:\n${jsonEncode({
        ...story,
        if (story['scenes'] case final List<Object?> scenes)
          'scenes': [
            for (final scene in scenes)
              if (scene is Map) {...scene}..remove('steps'),
          ],
      })}\n';
}

String _changesText(Restaging restaging) {
  final number = {
    for (final (i, s) in restaging.current.scenes.indexed) s.id: i + 1,
  };
  return 'Change requests:\n${[
    for (final c in restaging.changes)
      switch (c.scene) {
        null => '- The whole story: ${c.text}',
        final id => '- Scene ${number[id] ?? '?'}: ${c.text}',
      },
  ].join('\n')}\n';
}

String _task(Restaging? restaging) =>
    restaging == null ? stageTask : '$stageTask\n$stageChangeTask';

/// The stage step's request: the play becomes the script (LLM format 4). With [restaging], the
/// same for a story that is staged already: its staging so far (left out when the request has
/// no room for it) and the family's changes.
AiRequest stageRequestOf(StoryRequest request, Play play,
    {Restaging? restaging,
    String? title,
    AnswerCheck? check,
    RepairRequest? repair}) {
  final instructions = stageInstructions(task: _task(restaging));
  final named = figuresNamedIn(request, play);
  final block = playBlock(play);
  final changes = restaging == null ? '' : '\n${_changesText(restaging)}';
  final soFar =
      restaging == null ? '' : '\n${_stagingSoFar(request, restaging.current)}';
  return storyAiRequest(
      instructions,
      _fitting([
        for (final level in _Sheet.values)
          () => '${_sheet(request, level, named).text}\n$block$soFar$changes',
        if (restaging != null)
          () => '${_sheet(request, _Sheet.brief, named).text}\n$block$changes',
      ], requestLimit - instructions.length),
      check: check,
      repair: repair,
      sent: stageSentTexts(request, play, restaging: restaging, title: title));
}

/// The repair's sheets, from rich to brief, each narrowed to what the answer [used]: the last
/// without the look and effect vocabularies and with the play's cues only (the answer it
/// repairs was written with them and names its lines by number).
List<String Function()> _repairSheets(StoryRequest request, Play play,
    ({Set<String> places, Set<String> figures}) used) {
  final all = {for (final f in request.figures) f.alias};
  final named = figuresNamedIn(request, play);
  String sheet(Set<String> brief) =>
      request.describeForStage(only: used, brief: brief);
  String block(PlayDetail detail) => playBlock(play, detail: detail);
  return [
    () => '${sheet(all.difference(named))}\n${block(PlayDetail.whole)}',
    () => '${sheet(all)}\n${block(PlayDetail.whole)}',
    () => '${sheet(all)}\n${block(PlayDetail.lines)}',
    () => '${sheet(all)}\n${block(PlayDetail.cues)}',
    () {
      final brief = request.stageSections(only: used, brief: all);
      return '${brief.material}\n${brief.wish}\n${block(PlayDetail.cues)}';
    },
  ];
}

/// The repair round after the stage step's [answer] (as the stager wrote it, its lines still
/// numbers) with [problems]. The answer is the part that can't shrink (review "Lights &
/// stage", H2): the sheet and the play give way to it ([_repairSheets]).
AiRequest repairStageRequestOf(StoryRequest request, Play play,
    Map<String, Object?> answer, List<String> problems,
    {Restaging? restaging, String? title}) {
  final instructions = stageInstructions(task: repairStageTask);
  final tail = '${restaging == null ? '' : '\n${_changesText(restaging)}'}\n'
      'The staging:\n${jsonEncode(compactAnswer(answer))}\n\n'
      'Problems:\n${problems.map((p) => '- $p').join('\n')}\n';
  return storyAiRequest(
      instructions,
      _fitting([
        for (final sheet in _repairSheets(request, play, idsUsedIn(answer)))
          () => '${sheet()}$tail',
      ], requestLimit - instructions.length),
      sent: stageSentTexts(request, play, restaging: restaging, title: title));
}

/// What a repair of the stage step leaves for the answer it repairs (and its problems), at its
/// briefest: the request's limit without the instructions, the brief sheet narrowed to [used]
/// and the play's cues (review "Lights & stage", H2: the repair is counted without the
/// answer).
int repairAnswerRoom(StoryRequest request, Play play,
        {({Set<String> places, Set<String> figures})? used}) =>
    requestLimit -
    stageInstructions(task: repairStageTask).length -
    _repairSheets(
            request,
            play,
            used ??
                (
                  places: {for (final p in request.places) p.alias},
                  figures: {for (final f in request.figures) f.alias},
                ))
        .last()
        .length;
