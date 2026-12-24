// SPDX-License-Identifier: AGPL-3.0-or-later

// The sample stories' narrow operations for the developer tools (review "Lighting & looks",
// F4): test material goes by its mark and stage set id prefix, never a reserved mark or every
// stage set; a story's cast is checked on the drawings library. Real drift libraries in
// memory, the synthetic sample pack's story and stage set (test/fixtures/samples/test_pack.dart).

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/pack_sample_stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart'
    show StageSetLibrary;
import 'package:kritzel_theater/features/stories/stories.dart';

import '../../../fixtures/samples/test_pack.dart';

const _test = SystemMark('test');

/// A figure catalog that knows the figures [ids] (only `figure` is used).
final class _Figures implements FigureCatalog {
  _Figures(this.ids);

  final Set<String> ids;

  @override
  Future<Figure?> figure(FigureId id) async => ids.contains(id.value)
      ? Figure(
          id: id,
          drawing: const DrawingId(testDrawing),
          defaultRole: DefaultRole.actor,
          box: PixelBox(x: 0, y: 0, width: 10, height: 10),
          createdAt: DateTime.utc(2026, 12, 23))
      : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
      'every shipped sample story is for young children (plan audience-setting)',
      () {
    final files = Directory('assets/samples/stories')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.story.json'))
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      final story = decodeStory(jsonDecode(file.readAsStringSync()));
      expect(story.audience, StoryAudience.child, reason: file.path);
    }
  });

  late Directory temp;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late DriftStoryLibrary library;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('sample_stories_test');
    db = StoriesDatabase(NativeDatabase.memory());
    stageSets = DriftStageSetLibrary(
        db, () async => Directory('${temp.path}/stories'),
        closeDatabase: false);
    library = DriftStoryLibrary(db);
  });

  tearDown(() async {
    await stageSets.close();
    await library.close();
    await temp.delete(recursive: true);
  });

  PackSampleStories samples({Set<String> figures = const {testFox}}) =>
      PackSampleStories(PackSampleStageSets(stageSets), library,
          stageSetLibrary: stageSets, figures: _Figures(figures));

  StageSet stageSet(String id) {
    final base = testSampleStageSet();
    return StageSet(
        id: StageSetId(id),
        title: base.title,
        screens: base.screens,
        createdAt: base.createdAt,
        updatedAt: base.updatedAt);
  }

  group('removeMarked', () {
    test('deletes the marked stories and the prefixed stage sets, nothing else',
        () async {
      await stageSets.save(stageSet('test-a'));
      await stageSets.save(stageSet('test-b'));
      await stageSets.save(stageSet('sample-test-set'));
      await library.save(testSampleStory('test-one', 'de',
          marks: const [SystemMark.sample, _test]));
      await library
          .save(testSampleStory('test-two', 'en', marks: const [_test]));
      await library.save(testSampleStory(testStory, 'de'));

      final removed =
          await samples().removeMarked(_test, stageSetIdPrefix: 'test-');

      expect(removed, (stories: 2, stageSets: 2));
      expect(
          [for (final s in await library.stories()) s.id.value], [testStory]);
      expect([for (final s in await stageSets.stageSets()) s.id.value],
          ['sample-test-set']);
      expect(await samples().removeMarked(_test, stageSetIdPrefix: 'test-'),
          (stories: 0, stageSets: 0));
    });

    test('a failed delete throws instead of leaving test material behind',
        () async {
      await stageSets.save(stageSet('test-a'));
      final failing = PackSampleStories(PackSampleStageSets(stageSets), library,
          stageSetLibrary: _UndeletableStageSets(stageSets),
          figures: _Figures(const {}));
      await expectLater(failing.removeMarked(_test, stageSetIdPrefix: 'test-'),
          throwsStateError);
      expect(await stageSets.stageSets(), hasLength(1));
    });

    test('refuses the reserved marks and an empty prefix', () async {
      await library.save(testSampleStory(testStory, 'de'));
      for (final mark in SystemMark.known) {
        await expectLater(
            samples().removeMarked(mark, stageSetIdPrefix: 'test-'),
            throwsArgumentError,
            reason: mark.name);
      }
      await expectLater(samples().removeMarked(_test, stageSetIdPrefix: ''),
          throwsArgumentError);
      expect(await library.stories(), hasLength(1));
    });
  });

  group('castOnDevice', () {
    test('true when every cast figure is in the drawings library', () async {
      await library.save(testSampleStory(testStory, 'de'));
      expect(await samples().castOnDevice(const StoryId(testStory)), isTrue);
    });

    test('false for a missing figure, an unknown story or a failing catalog',
        () async {
      await library.save(testSampleStory(testStory, 'de'));
      expect(
          await samples(figures: const {})
              .castOnDevice(const StoryId(testStory)),
          isFalse);
      expect(await samples().castOnDevice(const StoryId('gone')), isFalse);
      final failing = PackSampleStories(PackSampleStageSets(stageSets), library,
          stageSetLibrary: stageSets, figures: _FailingFigures());
      expect(await failing.castOnDevice(const StoryId(testStory)), isFalse);
    });
  });
}

/// A figure catalog whose lookup fails.
final class _FailingFigures implements FigureCatalog {
  @override
  Future<Figure?> figure(FigureId id) async => throw StateError('broken');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A stage set library whose delete fails (it lists what [_inner] holds).
final class _UndeletableStageSets implements StageSetLibrary {
  _UndeletableStageSets(this._inner);

  final StageSetLibrary _inner;

  @override
  Future<List<StageSet>> stageSets() => _inner.stageSets();

  @override
  Future<void> delete(StageSetId id) async => throw StateError('locked');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
