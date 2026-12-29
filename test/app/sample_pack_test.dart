// SPDX-License-Identifier: AGPL-3.0-or-later

// The sample pack the app ships (assets/samples, plan sample-stories): every file is listed in
// the manifest with its size and SHA-256 and nothing else is there; each owner's files read;
// every story is a valid sample; and the whole pack installs into fresh libraries with every
// figure and screen its stories show, and every drawing with its automatic plate.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart'
    show actorMask;
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/sample_drawing_codec.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/pack_sample_stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/sample_stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart'
    show FlatPainter, FlatRecipe;
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show PictureArea, StageSetFlats, screenRefOf;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_making.dart'
    show StoryMaking;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../support/test_photos.dart' show committedPhotosDir;

/// Checks what [OpenCvActorRemover] reads (the drawing decodes; every mask decodes, has its
/// box's size and lies inside the drawing: [actorMask] throws otherwise) and returns the drawing
/// unchanged, counting the plates asked for. The pack brings every drawing's automatic plate,
/// so the install asks for none: painting them out (the exemplar fill) took 6-19 s per drawing,
/// ~78 of the install's ~79 s on a Mac, and minutes at a device's first start; the painted
/// pixels are covered by `actor_free_test.dart` and `sample_install_test.dart`.
final class _CheckingRemover implements ActorRemover {
  final drawings = <int>[];

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    final image = cv.imdecode(drawingJpeg, cv.IMREAD_COLOR);
    try {
      expect(image.isEmpty, isFalse, reason: 'the drawing decodes');
      actorMask(image.cols, image.rows, actors).dispose();
    } finally {
      image.dispose();
    }
    drawings.add(actors.length);
    return drawingJpeg;
  }
}

/// Paints every flat image as one small JPEG and counts the recipes it painted.
final class _CountingPainter implements FlatPainter {
  final painted = <FlatRecipe>[];
  late final _jpeg = () {
    final mat =
        cv.Mat.fromScalar(9, 16, cv.MatType.CV_8UC3, cv.Scalar.all(200));
    try {
      return cv.imencode('.jpg', mat).$2;
    } finally {
      mat.dispose();
    }
  }();

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async {
    painted.add(recipe);
    return _jpeg;
  }

  @override
  Future<String> stamp(FlatRecipe recipe) async => '';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;
}

final class _Memory implements SampleMemory {
  final ids = <String>{};

  @override
  Future<Set<String>> installed() async => {...ids};

  @override
  Future<int?> pack() async => null;

  @override
  Future<void> remember(int pack, Set<String> ids) async =>
      this.ids.addAll(ids);
}

void main() {
  final root = Directory(samplePackRoot);
  final manifestJson =
      jsonDecode(File('${root.path}/manifest.json').readAsStringSync())
          as Map<String, Object?>;
  final manifest = SampleManifest.fromJson(manifestJson);
  Future<Uint8List> read(String path) =>
      File('${root.path}/$path').readAsBytes();

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('every file is listed with its size and SHA-256, nothing else is there',
      () {
    final listed = <String>{};
    var bytes = 0;
    for (final entry in (manifestJson['files']! as List).cast<Map>()) {
      final path = entry['path']! as String;
      final file = File('${root.path}/$path').readAsBytesSync();
      expect(file.length, entry['bytes'], reason: path);
      expect(sha256.convert(file).toString(), entry['sha256'], reason: path);
      listed.add(path);
      bytes += file.length;
    }
    final present = {
      for (final f in root.listSync(recursive: true).whereType<File>())
        f.path.substring(root.path.length + 1),
    }..remove('manifest.json');
    expect(present, listed);
    // The plan's budget for the pack (Decision 6).
    expect(bytes, lessThan(25 * 1024 * 1024));
  });

  test('the manifest names a home story per language and only samples', () {
    expect(manifest.pack, greaterThanOrEqualTo(1));
    for (final language in ['de', 'en']) {
      expect(manifest.stories, contains(manifest.homeStory(language)!.value));
    }
    for (final id in manifest.ids) {
      expect(id, startsWith('sample-'));
    }
  });

  test('each owner reads its files; every story is a valid sample', () async {
    for (final id in manifest.drawings) {
      final drawing = await readSampleDrawing((p) => read('drawings/$p'), id);
      expect(drawing.cutOuts, isNotEmpty, reason: id);
    }
    for (final id in manifest.stageSets) {
      final set = decodeSampleStageSet(
          jsonDecode(utf8.decode(await read('stories/$id.stage_set.json'))),
          id);
      expect(set.screens, isNotEmpty, reason: id);
    }
    for (final id in manifest.stories) {
      final story = decodeStory(
          jsonDecode(utf8.decode(await read('stories/$id.story.json'))));
      expect(story.id.value, id);
      // A sample, made from the maker's picks (plan sample-pack-artefacts, T5).
      expect(
          story.marks, containsAll([SystemMark.sample, StoryMaking.picks.mark]),
          reason: id);
      expect(story.marks, hasLength(2), reason: id);
      expect(story.origin, ResourceOrigin.demo, reason: id);
      expect(story.language, anyOf('de', 'en'), reason: id);
      final script = (story.content as ScriptedStory).script;
      expect(validateScript(script), isA<ValidScript>(), reason: id);
    }
  });

  test('installs into fresh libraries with every figure and screen it shows',
      () async {
    final temp = await Directory.systemTemp.createTemp('sample_pack_test');
    final drawings = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')));
    final db = StoriesDatabase(NativeDatabase.memory());
    final stageSets = DriftStageSetLibrary(
        db, () async => Directory('${temp.path}/stories'),
        closeDatabase: false);
    final stories = DriftStoryLibrary(db);
    final remover = _CheckingRemover();
    final painter = _CountingPainter();
    final flats = StageSetFlats(stageSets, painter);
    try {
      final done = await installSamples(manifest,
          files: read,
          drawings:
              PackSampleDrawings(drawings, BackgroundPlates(drawings, remover)),
          stories: PackSampleStories(
              PackSampleStageSets(stageSets, flats: () => flats), stories,
              stageSetLibrary: stageSets, figures: drawings),
          memory: _Memory(),
          waitForFlats: true);
      expect(done, manifest.ids);
      // Every screen's flat image (and its way's tile) painted right after the install, as a
      // save paints them (plan sample-pack-artefacts, T4): the first play paints none.
      final painted = painter.painted.length;
      expect(painted, greaterThanOrEqualTo(manifest.stageSets.length));
      for (final set in await stageSets.stageSets()) {
        for (final screen in set.screens) {
          expect(await flats.flatOf(set.id, screen), isNotNull,
              reason: screen.id.value);
          await flats.tileFlatOf(set.id, screen);
        }
      }
      expect(painter.painted, hasLength(painted));

      final all = await drawings.figures(withPlates: true);
      final figures = {for (final f in all) f.id.value};
      // Every drawing has its automatic plate, brought by the pack: none is painted at install.
      for (final id in manifest.drawings) {
        expect(
            all.where((f) =>
                f.drawing.value == id && f.plate == const AllCutOutsRemoved()),
            hasLength(1),
            reason: id);
      }
      expect(remover.drawings, isEmpty);
      // The pack brings every measured look (the drawings', cut-outs', plates'): the first
      // start measures nothing in the background.
      expect(await drawings.pendingMeasuring(), isEmpty);
      // Every actor with a recorded parts answer (plan sample-pack-artefacts, T3) has its parts
      // record and its parts and mouth in its description, as `applyParts` leaves them.
      var withParts = 0;
      for (final id in manifest.drawings) {
        final sample = await readSampleDrawing((p) => read('drawings/$p'), id);
        for (final c in sample.cutOuts) {
          final record = await drawings.partsRecord(c.id);
          expect(record?.result.mouth, c.parts?.result.mouth,
              reason: c.id.value);
          if (c.parts == null) continue;
          withParts++;
          final description =
              (await drawings.figureMetadata(c.id))?.description;
          expect(description?.mouth, c.parts!.result.mouth, reason: c.id.value);
          expect(description?.parts, hasLength(c.parts!.result.parts.length),
              reason: c.id.value);
        }
      }
      var recorded = 0;
      for (final file in Directory('$committedPhotosDir/parts-answers')
          .listSync()
          .whereType<File>()) {
        recorded +=
            ((jsonDecode(file.readAsStringSync()) as Map)['figures'] as Map)
                .length;
      }
      expect(withParts, recorded);
      final screens = {
        for (final set in await stageSets.stageSets())
          for (final screen in set.screens) screenRefOf(set.id, screen.id).id,
      };
      for (final set in await stageSets.stageSets()) {
        for (final screen in set.screens) {
          if (screen.base case PlateScreenBase(:final plate)) {
            expect(figures, contains(plate.id), reason: set.id.value);
          }
          for (final placed in screen.figures) {
            expect(figures, contains(placed.figure.id), reason: set.id.value);
          }
        }
      }
      for (final id in manifest.stories) {
        final json =
            jsonDecode(utf8.decode(await read('stories/$id.story.json')));
        final (figureRefs, screenRefs) = _refs(json);
        expect(figures, containsAll(figureRefs), reason: id);
        expect(screens, containsAll(screenRefs), reason: id);
        expect(await stories.story(StoryId(id)), isNotNull, reason: id);
      }
    } finally {
      await drawings.close();
      await stageSets.close();
      await stories.close();
      await temp.delete(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}

/// The figure and screen refs a stored story's JSON names (cast, placements, transformations;
/// backdrops and travel tiles).
(Set<String>, Set<String>) _refs(Object? json) {
  final figures = <String>{}, screens = <String>{};
  void walk(Object? node, String? key) {
    if (node is Map) {
      if (node['type'] == 'screen' && node['screen'] is String) {
        screens.add(node['screen'] as String);
      }
      if (node['type'] == 'transform' && node['to'] is String) {
        figures.add(node['to'] as String);
      }
      for (final MapEntry(:key, :value) in node.entries) {
        if (key == 'figure' && value is String) figures.add(value);
        walk(value, key as String);
      }
    } else if (node is List) {
      for (final item in node) {
        walk(item, key);
      }
    }
  }

  walk(json, null);
  return (figures, screens);
}
