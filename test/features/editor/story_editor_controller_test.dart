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
}
