// SPDX-License-Identifier: AGPL-3.0-or-later

// "Made together" as a use case (plan made-together, T1): the chain of a picture and of a
// story read from the libraries, and what home's "Carry on" leads to. The libraries are the
// harness's real ones, with made-up items; nothing is written by the use case.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  MadeTogether chain() => MadeTogether(
      figures: h.library, stageSets: h.stageSets, stories: h.stories);

  ResourceRef pictureRef(Drawing d) =>
      ResourceRef(ResourceKind.drawing, d.id.value);
  ResourceRef storyRef(String id) => ResourceRef(ResourceKind.story, id);

  /// A cut picture: an actor big enough for parts, a prop and scenery.
  Future<(Drawing, List<Figure>)> cut(String actor,
      {bool withParts = false, int actors = 1}) async {
    final drawing = await h.library.addDrawing(libraryTestJpeg);
    final saved = await h.library.saveFigures(drawing.id, [
      for (var i = 0; i < actors; i++)
        FigureDraft(
            spritePng: libraryTestPng,
            maskPng: libraryTestPng,
            box: PixelBox(x: 10, y: 10 + 50 * i, width: 220, height: 40),
            defaultRole: DefaultRole.actor,
            name: i == 0 ? actor : '$actor $i'),
      h.draft(DefaultRole.fixed, 'Tree', height: 120, x: 240),
    ]);
    if (withParts) {
      await h.library.applyParts(
          saved.first.id,
          FigureParts(
              formatVersion: 1,
              model: 'test/model',
              language: 'de',
              parts: const []));
    }
    return (drawing, saved);
  }

  /// A stage set on the picture's plate.
  Future<StageSet> stageSetOn(Drawing drawing, String title) async {
    final plate =
        await BackgroundPlates(h.library, h.remover).refresh(drawing.id);
    return h.stageSets.save(StageSet(
      id: StageSetId('set-${drawing.id.value}'),
      title: title,
      screens: [
        StageScreen(base: PlateScreenBase(FigureRef(plate!.id.value))),
      ],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ));
  }

  /// A story with two lines ([recorded] of them with a recording), from [sources], played by
  /// [figure], on [stageSet]'s first screen when given.
  Future<Story> story(String id,
          {String title = 'A story',
          List<Drawing> sources = const [],
          String figure = 'f-none',
          StageSet? stageSet,
          int recorded = 0,
          bool draft = false}) =>
      h.stories.save(Story(
        id: StoryId(id),
        title: title,
        language: 'en',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
        marks: [if (draft) SystemMark.draft],
        sources: [for (final s in sources) DrawingRef(s.id.value)],
        content: ScriptedStory(StoryScript(
          cast: [
            CastMember(
                id: const RoleId('fox'),
                name: 'Fox',
                figure: FigureRef(figure)),
          ],
          scenes: [
            Scene(
              id: 'one',
              backdrop: stageSet == null
                  ? CanvasBackdrop()
                  : ScreenBackdrop(ScreenRef(
                      '${stageSet.id.value}/${stageSet.screens.first.id.value}')),
              onStage: const [
                Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.9))
              ],
              timeline: [
                SayStep(const RoleSpeaker(RoleId('fox')), 'Hello.',
                    recording: recorded > 0 ? const ClipRef('clip-1') : null),
                SayStep(const Narrator(), 'The end.',
                    recording: recorded > 1 ? const ClipRef('clip-2') : null),
              ],
            ),
          ],
        )),
      ));

  List<(ChainStep, String)> shape(List<ChainRow> rows) => [
        for (final row in rows)
          (
            row.step,
            switch (row) {
              ChainDone(:final partly) => partly ? 'partly' : 'done',
              ChainOpen(:final ready, :final action) =>
                ready ? 'open:${action.name}' : 'waits',
            }
          ),
      ];

  T rowOf<T extends ChainRow>(List<ChainRow> rows, ChainStep step) =>
      rows.firstWhere((r) => r.step == step) as T;

  group('the chain of a picture', () {
    test('a fresh picture: everything is open, each with its flow', () async {
      final drawing = await h.library.addDrawing(libraryTestJpeg);
      final rows = await chain().chainOf(pictureRef(drawing));
      expect(shape(rows), [
        (ChainStep.picture, 'done'),
        (ChainStep.figures, 'open:cut'),
        (ChainStep.parts, 'waits'),
        (ChainStep.stageSet, 'open:makeStageSet'),
        (ChainStep.story, 'open:oneTap'),
        (ChainStep.voices, 'waits'),
      ]);
      final picture = rowOf<ChainDone>(rows, ChainStep.picture);
      expect(picture.made.single.ref, pictureRef(drawing));
      expect(picture.made.single.title, isNull);
      expect(picture.made.single.createdAt, drawing.createdAt);
      expect(rowOf<ChainOpen>(rows, ChainStep.figures).on, pictureRef(drawing));
      expect(rowOf<ChainOpen>(rows, ChainStep.story).on, pictureRef(drawing));
    });

    test('a named picture carries its name', () async {
      final drawing = await h.library.addDrawing(libraryTestJpeg);
      await h.library.applyAnalysis(
          drawing.id,
          DrawingAnalysis(
              formatVersion: 2,
              model: 'test/model',
              language: 'en',
              drawing: DrawingFindings(title: 'Garden'),
              figures: const []));
      final rows = await chain().chainOf(pictureRef(drawing));
      expect(rowOf<ChainDone>(rows, ChainStep.picture).made.single.title,
          'Garden');
    });

    test('a cut picture without parts: the figures, parts open', () async {
      final (drawing, figures) = await cut('Mimi');
      final rows = await chain().chainOf(pictureRef(drawing));
      expect(shape(rows).take(3), [
        (ChainStep.picture, 'done'),
        (ChainStep.figures, 'done'),
        (ChainStep.parts, 'open:findParts'),
      ]);
      final made = rowOf<ChainDone>(rows, ChainStep.figures).made;
      expect([for (final t in made) t.ref.id],
          [for (final f in figures) f.id.value]);
      expect([for (final t in made) t.title], ['Mimi', 'Tree']);
    });

    test('parts for some, for all, and when no figure needs them', () async {
      final (some, _) = await cut('Mimi', withParts: true, actors: 2);
      var parts = rowOf<ChainDone>(
          await chain().chainOf(pictureRef(some)), ChainStep.parts);
      expect((parts.partly, parts.count, parts.total), (true, 1, 2));
      expect(parts.action, ChainAction.findParts);
      expect(parts.on, pictureRef(some));

      final (all, _) = await cut('Rex', withParts: true);
      parts = rowOf<ChainDone>(
          await chain().chainOf(pictureRef(all)), ChainStep.parts);
      expect((parts.partly, parts.count, parts.total), (false, 1, 1));
      expect(parts.action, isNull);

      final scenery = await h.library.addDrawing(libraryTestJpeg);
      await h.library
          .saveFigures(scenery.id, [h.draft(DefaultRole.fixed, 'Hill')]);
      parts = rowOf<ChainDone>(
          await chain().chainOf(pictureRef(scenery)), ChainStep.parts);
      expect((parts.partly, parts.count, parts.total), (false, 0, 0));
    });

    test('with a stage set: the story starts on it', () async {
      final (drawing, _) = await cut('Mimi');
      final set = await stageSetOn(drawing, 'Garden');
      final rows = await chain().chainOf(pictureRef(drawing));
      final made = rowOf<ChainDone>(rows, ChainStep.stageSet).made;
      expect(made.single.ref, ResourceRef(ResourceKind.stageSet, set.id.value));
      expect(made.single.title, 'Garden');
      final story = rowOf<ChainOpen>(rows, ChainStep.story);
      expect(story.action, ChainAction.oneTap);
      expect(story.on, ResourceRef(ResourceKind.stageSet, set.id.value));
      // Another picture's chain doesn't show it.
      final (other, _) = await cut('Rex');
      expect(shape(await chain().chainOf(pictureRef(other)))[3].$2,
          startsWith('open'));
    });

    test('with two stories: by its sources, a figure and its stage set',
        () async {
      final (drawing, figures) = await cut('Mimi');
      final set = await stageSetOn(drawing, 'Garden');
      await story('s-source', title: 'From it', sources: [drawing]);
      await story('s-figure',
          title: 'With Mimi', figure: figures.first.id.value, recorded: 1);
      await story('s-set', title: '', stageSet: set);
      await story('s-other', title: 'Elsewhere');
      final rows = await chain().chainOf(pictureRef(drawing));
      final made = rowOf<ChainDone>(rows, ChainStep.story).made;
      // Newest first, as the library lists them.
      expect(
          [for (final t in made) t.ref.id], ['s-set', 's-figure', 's-source']);
      expect([for (final t in made) t.title], [null, 'With Mimi', 'From it']);
      // One of six lines is recorded; the next to record in is the newest with a line left.
      final voices = rowOf<ChainDone>(rows, ChainStep.voices);
      expect((voices.partly, voices.count, voices.total), (true, 1, 6));
      expect(voices.action, ChainAction.record);
      expect(voices.on, storyRef('s-set'));
      expect(voices.made.single.ref,
          const ResourceRef(ResourceKind.recording, 'clip-1'));
    });

    test('voices: none recorded is open, all recorded is done', () async {
      final (drawing, _) = await cut('Mimi');
      await story('s-1', sources: [drawing]);
      var rows = await chain().chainOf(pictureRef(drawing));
      final open = rowOf<ChainOpen>(rows, ChainStep.voices);
      expect((open.action, open.ready, open.on),
          (ChainAction.record, true, storyRef('s-1')));
      await story('s-1', sources: [drawing], recorded: 2);
      rows = await chain().chainOf(pictureRef(drawing));
      final done = rowOf<ChainDone>(rows, ChainStep.voices);
      expect((done.partly, done.count, done.total), (false, 2, 2));
      expect(done.action, isNull);
    });

    test('a gone picture and other kinds have no chain', () async {
      expect(
          await chain()
              .chainOf(const ResourceRef(ResourceKind.drawing, 'gone')),
          isEmpty);
      expect(await chain().chainOf(const ResourceRef(ResourceKind.figure, 'f')),
          isEmpty);
    });
  });

  group('the chain of a story', () {
    test('from a picture: its pictures, figures and stage set above it',
        () async {
      final (drawing, figures) = await cut('Mimi');
      final set = await stageSetOn(drawing, 'Garden');
      await story('s-1',
          title: 'Mimi in the garden',
          sources: [drawing],
          figure: figures.first.id.value,
          stageSet: set);
      final rows = await chain().chainOf(storyRef('s-1'));
      expect(shape(rows), [
        (ChainStep.picture, 'done'),
        (ChainStep.figures, 'done'),
        (ChainStep.stageSet, 'done'),
        (ChainStep.story, 'done'),
        (ChainStep.voices, 'open:record'),
      ]);
      expect(rowOf<ChainDone>(rows, ChainStep.picture).made.single.ref,
          pictureRef(drawing));
      expect(
          rowOf<ChainDone>(rows, ChainStep.figures).made.single.title, 'Mimi');
      expect(rowOf<ChainDone>(rows, ChainStep.stageSet).made.single.title,
          'Garden');
      expect(rowOf<ChainDone>(rows, ChainStep.story).made.single.title,
          'Mimi in the garden');
      expect(rowOf<ChainOpen>(rows, ChainStep.voices).on, storyRef('s-1'));
    });

    test('from an idea: no source picture, the figures\' pictures show',
        () async {
      final (drawing, figures) = await cut('Mimi');
      await story('s-idea', figure: figures.first.id.value);
      final rows = await chain().chainOf(storyRef('s-idea'));
      expect(shape(rows), [
        (ChainStep.picture, 'done'),
        (ChainStep.figures, 'done'),
        (ChainStep.story, 'done'),
        (ChainStep.voices, 'open:record'),
      ]);
      expect(rowOf<ChainDone>(rows, ChainStep.picture).made.single.ref,
          pictureRef(drawing));
    });

    test('made from nothing in the library: the story and its voices',
        () async {
      await story('s-alone');
      expect(shape(await chain().chainOf(storyRef('s-alone'))), [
        (ChainStep.story, 'done'),
        (ChainStep.voices, 'open:record'),
      ]);
    });

    test('a figure that was put back is left out', () async {
      final (drawing, figures) = await cut('Mimi');
      await story('s-1', sources: [drawing], figure: figures.first.id.value);
      // Put back into its picture ("Not a figure"): the figure is gone from the library.
      await h.library.deleteFigure(figures.first.id);
      final rows = await chain().chainOf(storyRef('s-1'));
      expect(shape(rows), [
        (ChainStep.picture, 'done'),
        (ChainStep.story, 'done'),
        (ChainStep.voices, 'open:record'),
      ]);
    });

    test('a gone story has no chain', () async {
      expect(await chain().chainOf(storyRef('gone')), isEmpty);
    });
  });

  group('carry on', () {
    test('nothing in the library: nothing to carry on with', () async {
      expect(await chain().carryOn(), isNull);
    });

    test('a draft wins over an open picture', () async {
      final drawing = await h.library.addDrawing(libraryTestJpeg);
      expect(await chain().carryOn(), pictureRef(drawing));
      await story('s-kept');
      expect(await chain().carryOn(), pictureRef(drawing),
          reason: 'a finished story is nothing to carry on with');
      await story('s-draft', draft: true);
      expect(await chain().carryOn(), storyRef('s-draft'));
    });

    test('the newest picture with an open step', () async {
      final (older, _) = await cut('Mimi');
      final (newer, _) = await cut('Rex');
      expect(await chain().carryOn(), pictureRef(newer));
      // The newer one gets its stage set and a story: the older is next.
      final set = await stageSetOn(newer, 'Garden');
      await story('s-1', sources: [newer], stageSet: set);
      expect(await chain().carryOn(), pictureRef(older));
    });

    test('parts and voices alone don\'t make a picture unfinished', () async {
      final (drawing, _) = await cut('Mimi');
      final set = await stageSetOn(drawing, 'Garden');
      await story('s-1', sources: [drawing], stageSet: set);
      final rows = await chain().chainOf(pictureRef(drawing));
      expect(shape(rows)[2], (ChainStep.parts, 'open:findParts'));
      expect(shape(rows)[5], (ChainStep.voices, 'open:record'));
      expect(await chain().carryOn(), isNull);
    });

    test('only the last twenty pictures are looked at', () async {
      final old = await h.library.addDrawing(libraryTestJpeg);
      final newer = <Drawing>[];
      for (var i = 0; i < MadeTogether.carryOnPictures; i++) {
        newer.add((await cut('Figure $i')).$1);
      }
      expect(await chain().carryOn(), pictureRef(newer.last));
      for (final drawing in newer) {
        final set = await stageSetOn(drawing, 'Set');
        await story('s-${drawing.id.value}', sources: [drawing], stageSet: set);
      }
      expect(await chain().carryOn(), isNull,
          reason: 'the open picture is the twenty-first');
      expect(shape(await chain().chainOf(pictureRef(old)))[1],
          (ChainStep.figures, 'open:cut'));
    });
  });

  test('changes: a write to any of the three libraries', () async {
    final made = chain();
    var count = 0;
    final subscription = made.changes.listen((_) => count++);
    final (drawing, _) = await cut('Mimi');
    await pumpEventQueue();
    final afterDrawing = count;
    expect(afterDrawing, greaterThan(0));
    await stageSetOn(drawing, 'Garden');
    await pumpEventQueue();
    final afterSet = count;
    expect(afterSet, greaterThan(afterDrawing));
    await story('s-1');
    await pumpEventQueue();
    expect(count, greaterThan(afterSet));
    await subscription.cancel();
  });
}
