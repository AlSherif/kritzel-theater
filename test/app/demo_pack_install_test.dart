// SPDX-License-Identifier: AGPL-3.0-or-later

// "Load demo pack" (plan replace-real-drawings, Decision 18): a sample pack pushed into a folder
// (the owner's first pack with the real drawings stays on the owner's machine) is checked
// before anything changes and installed through `installSamples` from the folder's files: its
// drawings, stage sets and stories come in, what is already there stays, the shipped pack's
// memory is left alone. A tiny made-up pack (test/fixtures/samples/test_pack.dart) and real
// drift libraries.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/developer/test_pack_install.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/pack_sample_stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../fixtures/samples/test_pack.dart';

/// Writes [files] (a sample pack by path, its manifest without file entries) into [folder] with
/// the manifest's file list (size and SHA-256 per file); [tamper] changes a file after its hash
/// was taken; [ids] replaces the manifest's story ids.
Future<void> _writeFolder(Directory folder, Map<String, Uint8List> files,
    {void Function(Map<String, Uint8List> files)? tamper,
    List<String>? ids}) async {
  final manifest =
      jsonDecode(utf8.decode(files['manifest.json']!)) as Map<String, Object?>;
  final content = {...files}..remove('manifest.json');
  manifest['files'] = [
    for (final MapEntry(:key, :value) in content.entries)
      {
        'path': key,
        'bytes': value.length,
        'sha256': sha256.convert(value).toString(),
      },
  ];
  if (ids != null) manifest['stories'] = ids;
  tamper?.call(content);
  for (final MapEntry(:key, :value) in content.entries) {
    final file = File('${folder.path}/$key');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(value);
  }
  await File('${folder.path}/manifest.json')
      .writeAsString(jsonEncode(manifest));
}

void main() {
  late Directory temp;
  late DriftDrawingLibrary drawings;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late DriftStoryLibrary stories;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('demo_pack_install_test');
    drawings = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')));
    db = StoriesDatabase(NativeDatabase.memory());
    stageSets = DriftStageSetLibrary(
        db, () async => Directory('${temp.path}/stories'),
        closeDatabase: false);
    stories = DriftStoryLibrary(db);
  });

  tearDown(() async {
    await drawings.close();
    await stageSets.close();
    await stories.close();
    await temp.delete(recursive: true);
  });

  Future<TestPackResult> load(List<Directory> folders) => installDemoPack(
        folders: folders,
        drawings: PackSampleDrawings(
            drawings, BackgroundPlates(drawings, const OpenCvActorRemover())),
        stories: PackSampleStories(PackSampleStageSets(stageSets), stories,
            stageSetLibrary: stageSets, figures: drawings),
        library: stories,
      );

  Directory folder(String name) => Directory('${temp.path}/$name/demo_pack');

  test('no folder with a manifest: missing, naming the folders', () async {
    final result = await load([folder('a'), folder('b')]);
    expect(result, isA<TestPackMissing>());
    expect((result as TestPackMissing).folders,
        [folder('a').path, folder('b').path]);
  });

  test(
      'installs the drawings, the stage set and the stories from the folder; '
      'loading again keeps what is there', () async {
    await _writeFolder(folder('b'), testPack(secondStory: true));
    final result = await load([folder('a'), folder('b')]);
    expect(result, isA<DemoPackLoaded>());
    final loaded = result as DemoPackLoaded;
    expect((loaded.drawings, loaded.stories, loaded.cannotPlay), (1, 2, 0));
    expect(await drawings.drawing(const DrawingId(testDrawing)), isNotNull);
    expect(await stageSets.stageSet(const StageSetId(testStageSet)), isNotNull);
    expect({for (final s in await stories.stories()) s.id.value},
        {testStory, testSecondStory});

    // A deleted demo story comes back at the next load (the memory forgets).
    await stories.delete(const StoryId(testSecondStory));
    final again = await load([folder('b')]) as DemoPackLoaded;
    expect(again.stories, 2, reason: 'the deleted story comes back');
    expect(again.cannotPlay, 0);
  });

  group('refused before anything changes', () {
    Future<void> expectRefused(String reason) async {
      final result = await load([folder('a')]);
      expect(result, isA<TestPackFailed>());
      expect((result as TestPackFailed).reason, contains(reason));
      expect(await stories.stories(), isEmpty);
      expect(await drawings.drawings(), isEmpty);
    }

    test('a file that does not match its SHA-256', () async {
      await _writeFolder(folder('a'), testPack(),
          tamper: (files) => files.updateAll((_, v) =>
              Uint8List.fromList([...v.sublist(0, v.length - 1), 32])));
      await expectRefused('does not match');
    });

    test('a test pack belongs to "Load test stories"', () async {
      await _writeFolder(folder('a'), testPack(), ids: ['test-one']);
      await expectRefused('a test pack');
    });
  });
}
