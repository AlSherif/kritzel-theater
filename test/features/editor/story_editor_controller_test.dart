// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/editor/presentation/story_editor_controller.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../audio/recordings/recording_fakes.dart';
import 'editor_fakes.dart';

/// Saves only when [gate] completes.
class _SlowLibrary extends FakeStoryLibrary {
  Completer<void> gate = Completer<void>();

  @override
  Future<Story> save(Story story) async {
    await gate.future;
    return super.save(story);
  }
}

/// Answers from the stories saved in [library]: a recording is used when a stored line plays it.
final class _StoredUsage implements ResourceUsage {
  _StoredUsage(this.library);

  final FakeStoryLibrary library;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) async => [
        for (final story in library.storiesById.values)
          if (switch (story.content) {
            ScriptedStory(:final script) => script.scenes.any((scene) =>
                linesWithPaths(scene)
                    .any((l) => l.line.recording?.id == resource.id)),
          })
            ResourceUse(
                ResourceRef(ResourceKind.story, story.id.value), story.title),
      ];

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(
          ResourceKind kind) async =>
      const {};
}

void main() {
  test('a second save waits for the one in flight; close tidies after it',
      () async {
    final stories = _SlowLibrary()
      ..storiesById[const StoryId('s1')] = editableStory();
    final recordings = FakeRecordingLibrary();
    final controller = StoryEditorController(
      storyId: const StoryId('s1'),
      library: stories,
      tidier: RecordingTidier(recordings, _StoredUsage(stories)),
    );
    await controller.open();
    final take = recordings.seed('take');
    final line = LinePath('one', [1]);
    controller.attach(line, take.id, isNew: true);

    final first = controller.save();
    var secondDone = false;
    final second = controller.save().then((_) => secondDone = true);
    final closed = controller.close();
    await Future<void>.delayed(Duration.zero);
    expect(secondDone, isFalse, reason: 'waits for the save in flight');
    expect(recordings.recordingsById, contains(take.id),
        reason: 'the tidier waits for the save');

    stories.gate.complete();
    await first;
    await second;
    await closed;
    expect(controller.unsaved, isFalse);
    expect(stories.saves, 1);
    expect(recordings.recordingsById, contains(take.id),
        reason: 'the saved story uses it');
  });

  test('edits made while a save runs are saved by the next save', () async {
    final stories = _SlowLibrary()
      ..storiesById[const StoryId('s1')] = editableStory();
    final controller = StoryEditorController(
      storyId: const StoryId('s1'),
      library: stories,
      tidier: RecordingTidier(FakeRecordingLibrary(), _StoredUsage(stories)),
    );
    await controller.open();
    final line = LinePath('one', [0]);
    controller.setText(line, 'First change.');
    final first = controller.save();
    controller.setText(line, 'Second change.');
    final second = controller.save();
    stories.gate.complete();
    await first;
    await second;
    expect(controller.unsaved, isFalse);
    final stored = switch (stories.storiesById[const StoryId('s1')]!.content) {
      ScriptedStory(:final script) => script,
    };
    expect(lineAt(stored, line)!.text, 'Second change.');
  });

  group('manual adjustment', () {
    late FakeStoryLibrary stories;
    late StoryEditorController controller;
    const fox = RoleId('fox');
    StoryScript script() => controller.session!.script;
    Placement foxIn(int scene) =>
        script().scenes[scene].onStage.singleWhere((p) => p.role == fox);

    setUp(() async {
      stories = FakeStoryLibrary()
        ..storiesById[const StoryId('s1')] = editableStory();
      controller = StoryEditorController(
        storyId: const StoryId('s1'),
        library: stories,
        tidier: RecordingTidier(FakeRecordingLibrary(), _StoredUsage(stories)),
      );
      await controller.open();
    });

    test(
        'moves, sizes and swaps in the scene shown; each change is one undo '
        'step', () {
      controller.selectScene(1);
      expect(
          controller.moveRole(fox, const StagePoint(0.2, 0.7)), isA<Edited>());
      expect(controller.scaleRole(fox, 1.5), isA<Edited>());
      expect(controller.swapFigureInScene(fox, const FigureRef('cub')),
          isA<Edited>());
      expect(
          controller
              .swapSceneBackdrop(const ScreenBackdrop(ScreenRef('set/screen'))),
          isA<Edited>());
      expect(
          controller.swapFigure(fox, const FigureRef('wolf')), isA<Edited>());
      expect(foxIn(1).at.x, 0.2);
      expect(foxIn(1).scale, 1.5);
      expect(foxIn(1).figure, const FigureRef('cub'));
      expect(foxIn(0).at.x, 0.5, reason: 'the other scene is unchanged');
      expect(script().scenes[1].backdrop, isA<ScreenBackdrop>());
      expect(script().cast.single.figure, const FigureRef('wolf'));
      expect(controller.unsaved, isTrue);
      for (var i = 0; i < 5; i++) {
        controller.undo();
      }
      expect(controller.unsaved, isFalse);
      expect(foxIn(1).at.x, 0.5);
      expect(foxIn(1).scale, 1.0);
      expect(foxIn(1).figure, isNull);
      expect(script().scenes[1].backdrop, isA<CanvasBackdrop>());
      expect(script().cast.single.figure, const FigureRef('f'));
      controller.redo();
      expect(foxIn(1).at.x, 0.2);
    });

    test('an invalid change is refused with its reason and changes nothing',
        () {
      final before = script();
      for (final (result, reason) in [
        (controller.scaleRole(fox, 5), EditRefusal.scaleOutOfRange),
        (controller.scaleRole(fox, 0.05), EditRefusal.scaleOutOfRange),
        (
          controller.moveRole(fox, const StagePoint(1.2, 0.5)),
          EditRefusal.offStage
        ),
        (
          controller.moveRole(const RoleId('owl'), const StagePoint(0.5, 0.5)),
          EditRefusal.noSuchRole
        ),
      ]) {
        expect((result as EditRefused).reason, reason);
      }
      expect(script(), same(before));
      expect(controller.session!.canUndo, isFalse);
      expect(controller.unsaved, isFalse);
    });

    test('a change to what is there already is no change', () {
      controller.swapFigure(fox, const FigureRef('f'));
      controller.moveRole(fox, const StagePoint(0.5, 0.9));
      controller.scaleRole(fox, 1.0);
      controller.swapFigureInScene(fox, null);
      controller.swapFigureInScene(fox, const FigureRef('f'));
      controller.swapSceneBackdrop(Backdrop.paper);
      expect(controller.session!.canUndo, isFalse);
      expect(controller.unsaved, isFalse);
      controller.swapFigureInScene(fox, const FigureRef('cub'));
      controller.swapFigureInScene(fox, const FigureRef('cub'));
      controller.swapSceneBackdrop(const ScreenBackdrop(ScreenRef('s/a')));
      controller.swapSceneBackdrop(const ScreenBackdrop(ScreenRef('s/a')));
      controller.undo();
      controller.undo();
      expect(controller.session!.canUndo, isFalse);
    });

    test(
        'a scene on a screen shows the screen as resolved; paper until then '
        'and when it can\'t be', () async {
      final resolved = Completer<StoryScript>();
      var calls = 0;
      final c = StoryEditorController(
        storyId: const StoryId('s1'),
        library: stories,
        tidier: RecordingTidier(FakeRecordingLibrary(), _StoredUsage(stories)),
        resolve: (story) {
          calls++;
          return resolved.future;
        },
      );
      await c.open();
      expect(calls, 0, reason: 'no screen to resolve');
      c.swapSceneBackdrop(const ScreenBackdrop(ScreenRef('set/a')));
      final scene = c.session!.script.scenes[0];
      expect(c.shownBackdrop(scene), isA<CanvasBackdrop>());
      expect(calls, 1);
      final story = c.edited!;
      resolved.complete(StoryScript(
        cast: (story.content as ScriptedStory).script.cast,
        scenes: [
          for (final s in (story.content as ScriptedStory).script.scenes)
            Scene(
                id: s.id,
                backdrop: s.backdrop is ScreenBackdrop
                    ? const ImageBackdrop(DrawingRef('flat-a'))
                    : s.backdrop,
                onStage: s.onStage,
                timeline: s.timeline),
        ],
      ));
      await Future<void>.delayed(Duration.zero);
      expect((c.shownBackdrop(scene) as ImageBackdrop).drawing,
          const DrawingRef('flat-a'));
      // Moving a figure doesn't resolve again.
      c.moveRole(fox, const StagePoint(0.3, 0.9));
      expect(calls, 1);
      c.dispose();
    });
  });
}
