// SPDX-License-Identifier: AGPL-3.0-or-later

// "Load test stories" (plan ai-wishes-and-test-stories, T5): a test pack pushed into a folder
// is checked before anything changes, replaces the earlier test stories, puts the app's own
// deleted samples back and says how many stories it loaded and how many can't play. Synthetic
// sample pack (test/fixtures/samples/test_pack.dart) and real drift libraries.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/developer/test_pack_install.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/pack_sample_stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/sample_stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../fixtures/samples/test_pack.dart';

/// A test story on the synthetic sample stage set; [figure] its one cast figure.
Story _testStory(String id, {String figure = testFox}) {
  final base = testSampleStory(id, 'de',
      marks: SystemMark.sorted(const [SystemMark.sample, testMark]));
  final script = (base.content as ScriptedStory).script;
  return base.copyWith(
      content: ScriptedStory(StoryScript(
    cast: [
      CastMember(
          id: const RoleId('fox'), name: 'Fuchs', figure: FigureRef(figure)),
    ],
    scenes: script.scenes,
  )));
}

/// Writes a test pack into [folder]: the [stories] and, with [stageSet], a test stage set;
/// [tamper] changes a file after its hash was taken; [extra] adds manifest file entries.
Future<void> _writePack(Directory folder, List<Story> stories,
    {void Function(Map<String, Uint8List> files)? tamper,
    List<Map<String, Object?>> extra = const [],
    List<String>? ids,
    StageSet? stageSet}) async {
  Uint8List json(Object? v) => Uint8List.fromList(utf8.encode(jsonEncode(v)));
  final files = <String, Uint8List>{
    for (final s in stories)
      'stories/${sampleStoryFile(s.id.value)}': json(encodeStory(s)),
    if (stageSet != null)
      'stories/${stageSet.id.value}.stage_set.json':
          json(encodeSampleStageSet(stageSet)),
  };
  final entries = [
    for (final MapEntry(:key, :value) in files.entries)
      {
        'path': key,
        'bytes': value.length,
        'sha256': sha256.convert(value).toString(),
      },
    ...extra,
  ];
  tamper?.call(files);
  await folder.create(recursive: true);
  for (final MapEntry(:key, :value) in files.entries) {
    final file = File('${folder.path}/$key');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(value);
  }
  await File('${folder.path}/manifest.json').writeAsString(jsonEncode({
    'format': 1,
    'pack': 20261222,
    'drawings': const <String>[],
    'stageSets': [if (stageSet != null) stageSet.id.value],
    'stories': ids ?? [for (final s in stories) s.id.value],
    'home': const <String, String>{},
    'files': entries,
  }));
}

void main() {
  late Directory temp;
  late DriftDrawingLibrary drawings;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late DriftStoryLibrary stories;
  late Map<String, Uint8List> ownPack;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('test_pack_install_test');
    drawings = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')));
    db = StoriesDatabase(NativeDatabase.memory());
    stageSets = DriftStageSetLibrary(
        db, () async => Directory('${temp.path}/stories'),
        closeDatabase: false);
    stories = DriftStoryLibrary(db);
    ownPack = testPack();
  });

  tearDown(() async {
    await drawings.close();
    await stageSets.close();
    await stories.close();
    await temp.delete(recursive: true);
  });

  Future<TestPackResult> load(List<Directory> folders) => installTestPack(
        folders: folders,
        ownManifest: SampleManifest.fromJson(
            jsonDecode(utf8.decode(ownPack['manifest.json']!))),
        ownFiles: (path) async =>
            ownPack[path] ??
            (throw PathNotFoundException(path, const OSError())),
        drawings: PackSampleDrawings(
            drawings, BackgroundPlates(drawings, const OpenCvActorRemover())),
        stories: PackSampleStories(PackSampleStageSets(stageSets), stories),
        library: stories,
        stageSets: stageSets,
        catalog: drawings,
      );

  Directory folder(String name) => Directory('${temp.path}/$name/test_pack');

  test('no folder with a manifest: missing, naming the folders', () async {
    final result = await load([folder('a'), folder('b')]);
    expect(result, isA<TestPackMissing>());
    expect((result as TestPackMissing).folders,
        [folder('a').path, folder('b').path]);
    expect(await stories.stories(), isEmpty);
  });

  test(
      'loads the stories, puts the samples back, counts what can\'t play; '
      'the first folder with a manifest wins', () async {
    await _writePack(folder('b'), [
      _testStory('test-one'),
      _testStory('test-two', figure: 'no-such-figure'),
    ]);
    await _writePack(folder('c'), [_testStory('test-three')]);
    final result = await load([folder('a'), folder('b'), folder('c')]);
    expect(result, isA<TestPackLoaded>());
    final loaded = result as TestPackLoaded;
    expect((loaded.stories, loaded.removed, loaded.cannotPlay), (2, 0, 1));
    final ids = {for (final s in await stories.stories()) s.id.value};
    expect(ids, {testStory, 'test-one', 'test-two'});
    expect((await stories.story(const StoryId('test-one')))!.marks,
        containsAll([SystemMark.sample, testMark]));
    expect(await drawings.drawing(const DrawingId(testDrawing)), isNotNull);
  });

  test('earlier test stories go; a deleted sample comes back', () async {
    await _writePack(folder('a'), [_testStory('test-one')]);
    expect(await load([folder('a')]), isA<TestPackLoaded>());
    await stories.save(_testStory('test-old'));
    await stories.delete(const StoryId(testStory));

    await _writePack(folder('a'), [_testStory('test-new')]);
    final again = await load([folder('a')]) as TestPackLoaded;
    expect(again.removed, 2);
    expect(again.stories, 1);
    final ids = {for (final s in await stories.stories()) s.id.value};
    expect(ids, {testStory, 'test-new'});
  });

  test('a new pack replaces its test stage set', () async {
    StageSet testSet(String title) {
      final base = testSampleStageSet();
      return StageSet(
          id: const StageSetId('test-set'),
          title: title,
          setting: base.setting,
          screens: base.screens,
          createdAt: base.createdAt,
          updatedAt: base.updatedAt);
    }

    await _writePack(folder('a'), [_testStory('test-one')],
        stageSet: testSet('Erste'));
    expect(await load([folder('a')]), isA<TestPackLoaded>());
    expect((await stageSets.stageSet(const StageSetId('test-set')))?.title,
        'Erste');

    await _writePack(folder('a'), [_testStory('test-one')],
        stageSet: testSet('Zweite'));
    expect(await load([folder('a')]), isA<TestPackLoaded>());
    expect((await stageSets.stageSet(const StageSetId('test-set')))?.title,
        'Zweite');
    // The samples' own stage set stays.
    expect(await stageSets.stageSet(const StageSetId(testStageSet)), isNotNull);
  });

  group('refused before anything changes', () {
    Future<void> expectRefused(String reason) async {
      await stories.save(_testStory('test-old'));
      final result = await load([folder('a')]);
      expect(result, isA<TestPackFailed>());
      expect((result as TestPackFailed).reason, contains(reason));
      expect(
          [for (final s in await stories.stories()) s.id.value], ['test-old']);
    }

    test('a file that does not match its SHA-256', () async {
      await _writePack(folder('a'), [_testStory('test-one')],
          tamper: (files) => files.updateAll((_, v) =>
              Uint8List.fromList([...v.sublist(0, v.length - 2), 32, 125])));
      await expectRefused('does not match');
    });

    test('a path outside the pack', () async {
      await _writePack(folder('a'), [
        _testStory('test-one')
      ], extra: [
        {'path': '../secret.json', 'bytes': 1, 'sha256': 'x'}
      ]);
      await expectRefused('outside the pack');
    });

    test('an id that is not a test id', () async {
      await _writePack(folder('a'), [_testStory('test-one')],
          ids: ['test-one', 'sample-story-knights-de']);
      await expectRefused('not a test id');
    });
  });
}
