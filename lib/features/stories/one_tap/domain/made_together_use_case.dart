// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show
        Drawing,
        DrawingId,
        Figure,
        FigureCatalog,
        FigureId,
        Scanned,
        isPartsActor;
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef;

import '../../library/library_model.dart'
    show
        ScriptedStory,
        Story,
        StoryId,
        StoryLibrary,
        StoryListing,
        StorySummary;
import '../../script/script.dart'
    show SayStep, StoryScript, TimelineStep, TogetherStep;
import '../../stage_sets/stage_sets_model.dart'
    show StageSet, StageSetLibrary, stageSetsShowing;

/// The steps of the chain from a picture to a story with the family's voices, in the order
/// "Made together" shows them.
enum ChainStep { picture, figures, parts, stageSet, story, voices }

/// The flow that does an open step.
enum ChainAction {
  /// "Cut figures": the review.
  cut,

  /// "Find mouths and parts".
  findParts,

  /// "Make a stage set" from the picture.
  makeStageSet,

  /// "Story in one tap", from the picture or on its stage set.
  oneTap,

  /// "Record voices": the story's editor.
  record,
}

/// One thing a step made, as a row names it: [title] is its own name (null when it has none:
/// the screen says "Figure", "Stage set", "Picture of" its day), [createdAt] a picture's day.
final class ChainThing {
  const ChainThing(this.ref, {this.title, this.createdAt});

  final ResourceRef ref;
  final String? title;
  final DateTime? createdAt;
}

/// One row of the chain.
sealed class ChainRow {
  const ChainRow(this.step);

  final ChainStep step;
}

/// A step that is done: [made] is what it made (each opens its page). [partly]: for some only
/// (mouths and parts for some figures, some lines recorded); then [action] does the rest on
/// [on]. [count] of [total] says how far it is (figures with parts, lines recorded); both
/// null for a step that isn't counted.
final class ChainDone extends ChainRow {
  ChainDone(super.step,
      {List<ChainThing> made = const [],
      this.partly = false,
      this.count,
      this.total,
      this.action,
      this.on})
      : made = List.unmodifiable(made);

  final List<ChainThing> made;
  final bool partly;
  final int? count;
  final int? total;
  final ChainAction? action;
  final ResourceRef? on;
}

/// A step that is open: [action] is the flow that does it, started on [on]. Not [ready]: an
/// earlier step comes first (no parts before figures are cut, no voices before a story), so
/// the row offers nothing yet.
final class ChainOpen extends ChainRow {
  const ChainOpen(super.step, this.action, {this.on, this.ready = true});

  final ChainAction action;
  final ResourceRef? on;
  final bool ready;
}

/// "Made together" (ADR-0033, decisions 5 and 6; plan made-together): for a picture or a story
/// the chain picture → figures → mouths and parts → stage set → story → own voices, read from
/// what the libraries hold. It stores nothing and runs nothing: an open step names the flow
/// that does it, and the screen offers it.
///
/// What it reads: a picture's figures and what it has ([FigureCatalog.progress]), the stage
/// sets that show it ([stageSetsShowing]), the stories that use it, something cut from it or
/// one of those stage sets ([StoryLibrary.allUses]), and a story's recorded lines (a line's
/// `recording` in its script; no recording is read).
final class MadeTogether {
  MadeTogether(
      {required FigureCatalog figures,
      required StageSetLibrary stageSets,
      required StoryLibrary stories})
      : _figures = figures,
        _stageSets = stageSets,
        _stories = stories;

  final FigureCatalog _figures;
  final StageSetLibrary _stageSets;
  final StoryLibrary _stories;

  /// How many of the newest pictures [carryOn] looks at.
  static const carryOnPictures = 20;

  /// The steps whose being open makes a picture unfinished for [carryOn]: mouths and parts
  /// and own voices are extras a family may never want, so they don't count.
  static const _carryOnSteps = {
    ChainStep.figures,
    ChainStep.stageSet,
    ChainStep.story,
  };

  /// Emits when anything the chain reads may have changed (the owners' change streams,
  /// merged).
  Stream<void> get changes {
    late final StreamController<void> controller;
    final subscriptions = <StreamSubscription<void>>[];
    controller = StreamController<void>.broadcast(
      onListen: () {
        for (final source in [
          _figures.changes,
          _stageSets.changes,
          _stories.changes,
        ]) {
          // A library that can't be read says so where it is read; here it only has no
          // changes to report.
          subscriptions.add(source.listen((_) => controller.add(null),
              onError: (Object _) {}));
        }
      },
      onCancel: () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  /// The chain of [pictureOrStory], top to bottom. For a picture: the picture, its figures,
  /// mouths and parts, its stage sets, its stories, own voices; every row is there, done or
  /// open. For a story, the same chain upwards from it: its pictures, figures and stage sets
  /// (each only when it has some that are still in the library), the story, its voices.
  /// Empty when the thing is gone, or is neither a picture nor a story.
  Future<List<ChainRow>> chainOf(ResourceRef pictureOrStory) async =>
      switch (pictureOrStory.kind) {
        ResourceKind.drawing => _ofPicture(
            DrawingId(pictureOrStory.id), await _read(),
            withVoices: true),
        ResourceKind.story => _ofStory(StoryId(pictureOrStory.id)),
        _ => const [],
      };

  /// What home's "Carry on" leads to: the newest draft story, else the newest of the last
  /// [carryOnPictures] pictures whose chain has an open step (figures, stage set or story),
  /// else null.
  Future<ResourceRef?> carryOn() async {
    final summaries = await _stories.stories();
    for (final story in summaries) {
      if (story.isDraft && story.problem == null) {
        return ResourceRef(ResourceKind.story, story.id.value);
      }
    }
    final pictures = [
      for (final drawing in await _figures.drawings())
        if (drawing.origin is Scanned) drawing,
    ].take(carryOnPictures).toList();
    if (pictures.isEmpty) return null;
    final library = await _read(summaries);
    for (final picture in pictures) {
      final rows = await _ofPicture(picture.id, library, withVoices: false);
      if (rows.any((row) =>
          row is ChainOpen && row.ready && _carryOnSteps.contains(row.step))) {
        return ResourceRef(ResourceKind.drawing, picture.id.value);
      }
    }
    return null;
  }

  Future<_Library> _read([List<StorySummary>? summaries]) async {
    final figures = {
      for (final figure in await _figures.figures(withPlates: true))
        figure.id: figure,
    };
    final users = <ResourceRef, Set<StoryId>>{};
    for (final kind in const [
      ResourceKind.drawing,
      ResourceKind.figure,
      ResourceKind.stageSet,
    ]) {
      for (final MapEntry(:key, :value)
          in (await _stories.allUses(kind)).entries) {
        users[key] = {for (final user in value) user.id};
      }
    }
    return _Library(
        figures: figures,
        stageSets: await _stageSets.stageSets(),
        stories: summaries ?? await _stories.stories(),
        users: users);
  }

  Future<List<ChainRow>> _ofPicture(DrawingId id, _Library library,
      {required bool withVoices}) async {
    final drawing = await _figures.drawing(id);
    if (drawing == null) return const [];
    final picture = ResourceRef(ResourceKind.drawing, id.value);
    final mine = [
      for (final figure in library.figures.values)
        if (figure.drawing == id) figure,
    ];
    final cutOuts = [
      for (final figure in mine)
        if (!figure.isPlate) figure,
    ];
    final sets = stageSetsShowing(id, library.stageSets, library.figures);
    final storyIds = <StoryId>{
      ...?library.users[picture],
      for (final figure in mine)
        ...?library.users[ResourceRef(ResourceKind.figure, figure.id.value)],
      for (final set in sets)
        ...?library.users[ResourceRef(ResourceKind.stageSet, set.id.value)],
    };
    final stories = [
      for (final story in library.stories)
        if (storyIds.contains(story.id)) story,
    ];
    return [
      ChainDone(ChainStep.picture, made: [await _pictureThing(drawing)]),
      if (cutOuts.isEmpty)
        ChainOpen(ChainStep.figures, ChainAction.cut, on: picture)
      else
        ChainDone(ChainStep.figures,
            made: [for (final f in cutOuts) _figureThing(f)]),
      await _partsRow(id, picture, cutOuts),
      if (sets.isEmpty)
        ChainOpen(ChainStep.stageSet, ChainAction.makeStageSet, on: picture)
      else
        ChainDone(ChainStep.stageSet,
            made: [for (final set in sets) _stageSetThing(set)]),
      if (stories.isEmpty)
        // On its stage set when it has one: the run then makes no second one.
        ChainOpen(ChainStep.story, ChainAction.oneTap,
            on: sets.isEmpty
                ? picture
                : ResourceRef(ResourceKind.stageSet, sets.first.id.value))
      else
        ChainDone(ChainStep.story,
            made: [for (final story in stories) _storyThing(story)]),
      if (withVoices) await _voicesRow(stories),
    ];
  }

  Future<ChainRow> _partsRow(
      DrawingId id, ResourceRef picture, List<Figure> cutOuts) async {
    if (cutOuts.isEmpty) {
      return ChainOpen(ChainStep.parts, ChainAction.findParts,
          on: picture, ready: false);
    }
    final actors = cutOuts.where(isPartsActor).length;
    final without =
        (await _figures.progress(id)).actorsWithoutParts.clamp(0, actors);
    if (actors > 0 && without == actors) {
      return ChainOpen(ChainStep.parts, ChainAction.findParts, on: picture);
    }
    return ChainDone(ChainStep.parts,
        partly: without > 0,
        count: actors - without,
        total: actors,
        action: without > 0 ? ChainAction.findParts : null,
        on: without > 0 ? picture : null);
  }

  /// Own voices over [stories] (newest first): how many of their lines play a recording. The
  /// row's flow records in the newest story that still has a line without one.
  Future<ChainRow> _voicesRow(List<StorySummary> stories) async {
    var lines = 0, recorded = 0;
    final clips = <String>{};
    ResourceRef? next;
    for (final summary in stories) {
      if (summary.problem != null) continue;
      final Story? story;
      try {
        story = await _stories.story(summary.id);
      } on Object {
        continue; // Can't be read here: its row on the Stories tab says so.
      }
      final script = switch (story?.content) {
        ScriptedStory(:final script) => script,
        null => null,
      };
      if (script == null) continue;
      final (all, own) = _lines(script, clips);
      lines += all;
      recorded += own;
      if (own < all) {
        next ??= ResourceRef(ResourceKind.story, summary.id.value);
      }
    }
    if (lines == 0) {
      return const ChainOpen(ChainStep.voices, ChainAction.record,
          ready: false);
    }
    if (recorded == 0) {
      return ChainOpen(ChainStep.voices, ChainAction.record, on: next);
    }
    return ChainDone(ChainStep.voices,
        made: [
          for (final clip in clips)
            ChainThing(ResourceRef(ResourceKind.recording, clip)),
        ],
        partly: recorded < lines,
        count: recorded,
        total: lines,
        action: recorded < lines ? ChainAction.record : null,
        on: recorded < lines ? next : null);
  }

  /// The spoken lines of [script] and how many of them play a recording; the recordings'
  /// ids are added to [clips].
  static (int lines, int recorded) _lines(
      StoryScript script, Set<String> clips) {
    var lines = 0, recorded = 0;
    void walk(List<TimelineStep> steps) {
      for (final step in steps) {
        switch (step) {
          case SayStep(:final recording):
            lines++;
            if (recording != null) {
              recorded++;
              clips.add(recording.id);
            }
          case TogetherStep(:final steps):
            walk(steps);
          default:
            break;
        }
      }
    }

    for (final scene in script.scenes) {
      walk([...?scene.travel?.during, ...scene.timeline]);
    }
    return (lines, recorded);
  }

  Future<List<ChainRow>> _ofStory(StoryId id) async {
    final summaries = await _stories.stories();
    final summary = summaries.where((s) => s.id == id).firstOrNull;
    if (summary == null) return const [];
    final self = ChainDone(ChainStep.story, made: [_storyThing(summary)]);
    Story? story;
    if (summary.problem == null) {
      try {
        story = await _stories.story(id);
      } on Object {
        // Shown as the story alone.
      }
    }
    if (story == null) return [self];
    final facts = StoryListing(summary, story: story);
    final figures = <Figure>[];
    for (final figureId in facts.figures) {
      final figure = await _figures.figure(FigureId(figureId));
      if (figure != null && !figure.isPlate) figures.add(figure);
    }
    // Its source pictures first, then the pictures its figures were cut from.
    final pictureIds = <String>{
      for (final source in story.sources) source.id,
      for (final figure in figures) figure.drawing.value,
    };
    final pictures = <ChainThing>[];
    for (final pictureId in pictureIds) {
      final drawing = await _figures.drawing(DrawingId(pictureId));
      if (drawing != null && drawing.origin is Scanned) {
        pictures.add(await _pictureThing(drawing));
      }
    }
    final sets = facts.stageSets.isEmpty
        ? const <StageSet>[]
        : [
            for (final set in await _stageSets.stageSets())
              if (facts.stageSets.contains(set.id.value)) set,
          ];
    final voices = await _voicesRow([summary]);
    return [
      if (pictures.isNotEmpty) ChainDone(ChainStep.picture, made: pictures),
      if (figures.isNotEmpty)
        ChainDone(ChainStep.figures,
            made: [for (final f in figures) _figureThing(f)]),
      if (sets.isNotEmpty)
        ChainDone(ChainStep.stageSet,
            made: [for (final set in sets) _stageSetThing(set)]),
      self,
      // A story without a spoken line has nothing to record.
      if (voices is! ChainOpen || voices.ready) voices,
    ];
  }

  Future<ChainThing> _pictureThing(Drawing drawing) async {
    String? title;
    try {
      title = (await _figures.drawingMetadata(drawing.id))
          ?.description
          ?.title
          ?.trim();
    } on Object {
      // Named by its day.
    }
    return ChainThing(ResourceRef(ResourceKind.drawing, drawing.id.value),
        title: title == null || title.isEmpty ? null : title,
        createdAt: drawing.createdAt);
  }

  static ChainThing _figureThing(Figure figure) =>
      ChainThing(ResourceRef(ResourceKind.figure, figure.id.value),
          title: figure.name);

  static ChainThing _stageSetThing(StageSet set) =>
      ChainThing(ResourceRef(ResourceKind.stageSet, set.id.value),
          title: set.title);

  static ChainThing _storyThing(StorySummary story) =>
      ChainThing(ResourceRef(ResourceKind.story, story.id.value),
          title: story.title.isEmpty ? null : story.title);
}

/// What the libraries hold, read once for a chain (or for the pictures [MadeTogether.carryOn]
/// looks at).
final class _Library {
  const _Library(
      {required this.figures,
      required this.stageSets,
      required this.stories,
      required this.users});

  /// Every figure, the background plates included, in the order they were saved.
  final Map<FigureId, Figure> figures;

  /// Newest first.
  final List<StageSet> stageSets;

  /// Newest first.
  final List<StorySummary> stories;

  /// The stories that use a picture, a figure or a stage set.
  final Map<ResourceRef, Set<StoryId>> users;
}
