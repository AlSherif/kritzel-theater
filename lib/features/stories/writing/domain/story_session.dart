// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

import '../../library/library_model.dart'
    show
        OwnLine,
        ScriptedStory,
        Story,
        StoryBrief,
        StoryBriefLimits,
        StoryAudience,
        StoryId,
        StoryMarks;
import '../../script/script.dart';
import '../../stage_sets/stage_sets_model.dart'
    show PlacedFigureId, ScreenId, StageRole, StageSet, StageSetId;
import 'script_author.dart';
import 'story_making.dart';
import 'story_request.dart';

/// The longest prompt the maker lets a family enter, in characters (the stored limit,
/// [StoryBriefLimits.maxPromptLength], keeps a safe margin above it).
const maxMakerPromptLength = 1000;

/// The longest of the family's own lines the maker takes, and how many (the stored limits keep
/// a margin above them).
const maxMakerLineLength = 300;
const maxMakerOwnLines = 40;

/// What the family picked and typed on the "Make a story" screen (plan prompt-screen, Decision
/// 3): the inputs (stage sets, figures and the [pictures] behind them, for the story's card),
/// the wish (a [prompt], or [ownLines] in [ownLinesMode]), the writer inputs and the story's
/// [language]. Immutable.
final class MakerInputs {
  MakerInputs({
    List<StageSetId> stageSets = const [],
    List<FigureRef> figures = const [],
    List<DrawingRef> pictures = const [],
    this.prompt = '',
    List<OwnLine> ownLines = const [],
    this.ownLinesMode = false,
    this.tone,
    this.genre,
    this.seed,
    required this.language,
    this.making = StoryMaking.picks,
    this.withLibrary = false,
    this.everyonePlays = false,
    List<FigureRef> leftOut = const [],
    List<SystemMark> keptMarks = const [],
  })  : ownLines = List.unmodifiable(ownLines),
        stageSets = List.unmodifiable(stageSets),
        figures = List.unmodifiable(figures),
        pictures = List.unmodifiable(pictures),
        leftOut = List.unmodifiable(leftOut),
        keptMarks = List.unmodifiable(StoryMarks.keptBy(keptMarks));

  final List<StageSetId> stageSets;
  final List<FigureRef> figures;

  /// The drawings the story is made from (a picked picture, the drawings behind picked stage
  /// sets' plates): the story's `sources`.
  final List<DrawingRef> pictures;
  final String prompt;

  /// The family's own lines as rows (ADR-0044): each with the speaker picked for it and its
  /// words as typed; a row's words may still be empty.
  final List<OwnLine> ownLines;

  /// Whether the family writes its own lines instead of an idea.
  final bool ownLinesMode;
  final String? tone;
  final String? genre;
  final String? seed;

  /// `de` or `en` (Decision 13).
  final String language;

  /// The way the story is made: its mark (`made-from-…`) goes on the draft.
  final StoryMaking making;

  /// "The AI may add more from the library" (plan story-types-b-c): the request gets the
  /// library's candidates after the picks, and the draft the mark `with-library-things`.
  final bool withLibrary;

  /// "Everyone plays" (ADR-0035): every figure of the material that can act or move must be
  /// on stage at least once; kept in the brief.
  final bool everyonePlays;

  /// The figures left out of "Everyone plays" by a tap; kept in the brief.
  final List<FigureRef> leftOut;

  /// The marks of the story these inputs were taken from ("Write again") that the new draft
  /// keeps ([StoryMarks.keptBy]: not `draft`, `sample` or the way's; unknown ones stay).
  final List<SystemMark> keptMarks;

  /// Whether a story seed can be picked: only while there is no prompt (the modifiers spike
  /// measured seeds without one).
  bool get seedAllowed => ownLinesMode || prompt.trim().isEmpty;

  MakerInputs copyWith({
    List<StageSetId>? stageSets,
    List<FigureRef>? figures,
    List<DrawingRef>? pictures,
    String? prompt,
    List<OwnLine>? ownLines,
    bool? ownLinesMode,
    String? Function()? tone,
    String? Function()? genre,
    String? Function()? seed,
    String? language,
    StoryMaking? making,
    bool? withLibrary,
    bool? everyonePlays,
    List<FigureRef>? leftOut,
  }) =>
      MakerInputs(
        stageSets: stageSets ?? this.stageSets,
        figures: figures ?? this.figures,
        pictures: pictures ?? this.pictures,
        prompt: prompt ?? this.prompt,
        ownLines: ownLines ?? this.ownLines,
        ownLinesMode: ownLinesMode ?? this.ownLinesMode,
        tone: tone == null ? this.tone : tone(),
        genre: genre == null ? this.genre : genre(),
        seed: seed == null ? this.seed : seed(),
        language: language ?? this.language,
        making: making ?? this.making,
        withLibrary: withLibrary ?? this.withLibrary,
        everyonePlays: everyonePlays ?? this.everyonePlays,
        leftOut: leftOut ?? this.leftOut,
        keptMarks: keptMarks,
      );

  /// The inputs of a story written before (its [brief], [language], [sources] and [marks]):
  /// "Write again" and a reopened draft start from them; the way it was made and the library
  /// switch come from its marks (none known: the builder, switch off; a story from an idea
  /// always took from the library).
  factory MakerInputs.ofBrief(StoryBrief brief,
          {required String language,
          List<DrawingRef> sources = const [],
          Iterable<SystemMark> marks = const []}) =>
      MakerInputs(
        stageSets: brief.stageSets,
        figures: brief.figures,
        pictures: sources,
        prompt: brief.prompt ?? '',
        ownLines: brief.ownLines,
        ownLinesMode: brief.ownLines.isNotEmpty,
        tone: brief.tone,
        genre: brief.genre,
        seed: brief.seed,
        language: language,
        making: StoryMaking.of(marks) ?? StoryMaking.picks,
        withLibrary: marks.contains(StoryMarks.withLibraryThings) ||
            StoryMaking.of(marks) == StoryMaking.idea,
        everyonePlays: brief.everyonePlays,
        leftOut: brief.leftOut,
        keptMarks: [...marks],
      );
}

/// The [rows] that hold a line, their words on one line ([onOneLine]) and trimmed; rows without
/// words left out.
List<OwnLine> ownLineRows(List<OwnLine> rows) => [
      for (final row in rows)
        if (onOneLine(row.text).trim() case final words when words.isNotEmpty)
          row.withText(words),
    ];

/// [text] with a blank for each line break: a play has one line per spoken text, so words with
/// a break in them could never be found in it again.
String onOneLine(String text) => text.replaceAll(RegExp(r'\s*[\r\n]\s*'), ' ');

/// Whether own line [text] has more characters than a line may have.
bool ownLineTooLong(String text) =>
    onOneLine(text).trim().runes.length > maxMakerLineLength;

/// The brief [inputs] make (what the writer is asked and the story keeps): the prompt in the
/// idea mode, the own lines in the own lines mode (each word for word), a seed only where it
/// can be picked ([MakerInputs.seedAllowed]).
StoryBrief briefOf(MakerInputs inputs) {
  final prompt = inputs.prompt.trim();
  return StoryBrief(
    prompt: inputs.ownLinesMode || prompt.isEmpty ? null : prompt,
    ownLines: inputs.ownLinesMode ? ownLineRows(inputs.ownLines) : const [],
    tone: inputs.tone,
    genre: inputs.genre,
    seed: inputs.seedAllowed ? inputs.seed : null,
    stageSets: inputs.stageSets,
    figures: inputs.figures,
    everyonePlays: inputs.everyonePlays,
    leftOut: inputs.leftOut,
  );
}

/// Whether [inputs] can be written: the own lines mode needs at least one line; everything
/// else may be empty (the writer makes up a story from the chosen figures and places).
bool canWrite(MakerInputs inputs) =>
    withinMakerLimits(inputs) &&
    (!inputs.ownLinesMode || ownLineRows(inputs.ownLines).isNotEmpty);

/// Whether [inputs] stay within what the maker takes (and so within `StoryBriefLimits`, which
/// the store checks only after the paid write): the prompt at most [maxMakerPromptLength], at
/// most [maxMakerOwnLines] own lines of at most [maxMakerLineLength] each (in code points).
bool withinMakerLimits(MakerInputs inputs) {
  if (inputs.ownLinesMode) {
    final rows = ownLineRows(inputs.ownLines);
    return rows.length <= maxMakerOwnLines &&
        !rows.any((r) => ownLineTooLong(r.text));
  }
  return inputs.prompt.trim().runes.length <= maxMakerPromptLength;
}

/// The story [authored] stored as a draft at once (Decision 5): made here, from [sources], with
/// [brief], in [authored]'s language, for [authored]'s audience (plan audience-setting), with the
/// system marks `draft`, the mark of the way that made it ([making], plan one-tap-story,
/// Decision 14), `extra-audience-rules` when the parent's extra rules were in force,
/// `with-library-things` when the AI could add more from the library ([withLibrary], plan
/// story-types-b-c) and the [kept] marks of the story it was written again from
/// ([StoryMarks.keptBy]), as many as fit.
Story draftOf(AuthoredStory authored,
        {required StoryId id,
        required StoryBrief brief,
        required List<DrawingRef> sources,
        required DateTime now,
        StoryMaking making = StoryMaking.picks,
        bool withLibrary = false,
        Iterable<SystemMark> kept = const []}) =>
    Story(
      id: id,
      title: authored.title,
      language: authored.language,
      createdAt: now,
      updatedAt: now,
      marks: _fitting([
        SystemMark.draft,
        making.mark,
        if (authored.extraRules) StoryMarks.extraAudienceRules,
        if (withLibrary) StoryMarks.withLibraryThings,
        ...StoryMarks.keptBy(kept),
      ]),
      sources: sources,
      origin: ResourceOrigin.madeHere,
      brief: brief,
      content: ScriptedStory(authored.script),
      audience: authored.audience,
    );

/// [story] marked as written under [audience]'s rules (plan audience-setting, Decision 5: a new
/// text records the rules that made it), with the `extra-audience-rules` mark when the parent's
/// [extraRules] were in force and without it otherwise. Its other marks all stay (ADR-0026:
/// nothing the story holds is dropped): on a story that already holds [SystemMark.maxCount]
/// other marks the new mark gives way.
Story withAudience(Story story, StoryAudience audience,
    {required bool extraRules}) {
  final others = [
    for (final m in story.marks.toSet())
      if (m != StoryMarks.extraAudienceRules && m != SystemMark.draft) m,
  ];
  final draft = story.marks.contains(SystemMark.draft);
  final room = SystemMark.maxCount - others.length - (draft ? 1 : 0);
  return story.copyWith(
    audience: audience,
    marks: [
      if (draft) SystemMark.draft,
      if (extraRules && room > 0) StoryMarks.extraAudienceRules,
      ...others,
    ],
  );
}

/// [marks] without repeats, at most [SystemMark.maxCount] (the first ones win).
List<SystemMark> _fitting(Iterable<SystemMark> marks) =>
    marks.toSet().take(SystemMark.maxCount).toList();

/// [story] with the fields given changed (the rest kept): after a change round its [script]
/// and [title], a rename, or its [marks].
Story storyWith(Story story,
        {String? title,
        StoryScript? script,
        Iterable<SystemMark>? marks,
        StoryBrief? brief}) =>
    story.copyWith(
      title: title,
      marks: marks,
      brief: brief == null ? null : () => brief,
      content: script == null ? null : story.content.withScript(script),
    );

/// [story] finished ("Done"): a normal story, without the `draft` mark.
Story finishedOf(Story story) => storyWith(story, marks: [
      for (final m in story.marks)
        if (m != SystemMark.draft) m
    ]);

/// "Make a new story from this" (Decision 12): a copy of [story] under [id], based on it, with
/// the `draft` mark (and no `sample` mark: the copy is the family's), the same brief, sources
/// and script, and what this version doesn't know (ADR-0026). It keeps the original's other
/// marks, the way it was made included (it is the same story; plan one-tap-story). The original
/// is never changed.
Story newVersionOf(Story story, {required StoryId id, required DateTime now}) =>
    story.copyWith(
      id: id,
      createdAt: now,
      updatedAt: now,
      marks: _fitting([
        SystemMark.draft,
        for (final m in story.marks)
          if (m != SystemMark.draft && m != SystemMark.sample) m,
      ]),
      origin: ResourceOrigin.madeHere,
      basedOn: () => story.id,
    );

/// The change round's requests from what the family typed (Decision 4): one per scene with
/// text, in [sceneOrder], then the whole story's ([whole]); empty texts left out.
List<ChangeRequest> changeRequestsOf(
    Map<String, String> perScene, String whole, List<String> sceneOrder) {
  return [
    for (final scene in sceneOrder)
      if (perScene[scene]?.trim() case final text? when text.isNotEmpty)
        ChangeRequest(scene, text),
    if (whole.trim().isNotEmpty) ChangeRequest(null, whole.trim()),
  ];
}

/// The change the writer is asked for when the family keeps a painted figure in the
/// background (Decision 4: "no"): it stays fixed and silent. English, like every instruction.
String keepInBackgroundRequest(String name) =>
    'Leave "$name" painted into the background: it does not come on stage, '
    'move, speak or act in any scene; cast another figure or the narrator '
    'instead.';

/// [set] with the painted figure [placed] on [screen] taken out of the background (Decision 4:
/// "yes"): it becomes an actor that may speak, so the theater plays it as a figure of its own
/// (and no longer paints it into the screen). Unchanged when the figure is gone.
StageSet takenOutOfBackground(
    StageSet set, ScreenId screen, PlacedFigureId placed) {
  return set.withChanges(screens: [
    for (final s in set.screens)
      if (s.id != screen)
        s
      else
        s.withChanges(figures: [
          for (final f in s.figures)
            f.id == placed ? f.withRole(StageRole.actor) : f,
        ]),
  ]);
}

/// The name a painted figure goes by in the review's question: its name on the screen, else
/// the library's, else null (the screen says "this figure").
String? backgroundFigureName(BackgroundFigure figure, StoryRequest request) {
  final place = request.places
      .where((p) =>
          p.stageSet.id == figure.stageSet && p.screen.id == figure.screen)
      .firstOrNull;
  final placed =
      place?.screen.figures.where((f) => f.id == figure.placed).firstOrNull;
  return placed?.name ??
      request.figure(request.aliasOf(figure.figure) ?? '')?.facts?.name;
}

/// The speaker of [step]'s line as the review shows it: the role's name, or null for the
/// narrator.
String? speakerName(SayStep step, StoryScript script) => switch (step.speaker) {
      RoleSpeaker(:final role) =>
        script.cast.where((c) => c.id == role).firstOrNull?.name ?? role.value,
      _ => null,
    };

/// Every line of [scene], in order, with nested steps unpacked.
List<SayStep> linesOf(Scene scene) {
  final lines = <SayStep>[];
  void visit(TimelineStep step) {
    switch (step) {
      case SayStep():
        lines.add(step);
      case TogetherStep(:final steps):
        steps.forEach(visit);
      default:
        break;
    }
  }

  [...?scene.travel?.during, ...scene.timeline].forEach(visit);
  return lines;
}
