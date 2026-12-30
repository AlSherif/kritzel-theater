// SPDX-License-Identifier: AGPL-3.0-or-later

// The sample install (plan sample-stories, T1): a small pack of synthetic drawings installed
// through each owner's port into the real libraries: what arrives, idempotence, a deleted
// sample stays deleted, a newer pack adds only its new ids, a broken file is tried again.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart'
    show StoryRowProblem;
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/pack_sample_stage_sets.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart'
    show FlatPainter, FlatRecipe, PictureArea, StageSetFlats;
import 'package:kritzel_theater/features/stories/stories.dart';

import '../fixtures/samples/test_pack.dart';

/// A flat painter whose painting always fails, counting the paintings asked for.
final class _FailingPainter implements FlatPainter {
  int asked = 0;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async {
    asked++;
    throw StateError('no paint');
  }

  @override
  Future<String> stamp(FlatRecipe recipe) async => '';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;
}

final class _Memory implements SampleMemory {
  final ids = <String>{};
  int? version;

  @override
  Future<Set<String>> installed() async => {...ids};

  @override
  Future<int?> pack() async => version;

  @override
  Future<void> remember(int pack, Set<String> ids) async {
    this.ids.addAll(ids);
    if (version == null || version! < pack) version = pack;
  }
}

void main() {
  late Directory temp;
  late DriftDrawingLibrary drawings;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late DriftStoryLibrary stories;
  late _Memory memory;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('sample_install_test');
    drawings = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')));
    db = StoriesDatabase(NativeDatabase.memory());
    stageSets = DriftStageSetLibrary(
        db, () async => Directory('${temp.path}/stories'),
        closeDatabase: false);
    stories = DriftStoryLibrary(db);
    memory = _Memory();
  });

  tearDown(() async {
    await drawings.close();
    await stageSets.close();
    await stories.close();
    await temp.delete(recursive: true);
  });

  Future<Set<String>> install(Map<String, Uint8List> pack) => installSamples(
        SampleManifest.fromJson(
            jsonDecode(utf8.decode(pack['manifest.json']!))),
        files: (path) async =>
            pack[path] ?? (throw PathNotFoundException(path, const OSError())),
        drawings: PackSampleDrawings(
            drawings, BackgroundPlates(drawings, const OpenCvActorRemover())),
        stories: PackSampleStories(PackSampleStageSets(stageSets), stories,
            stageSetLibrary: stageSets, figures: drawings),
        memory: memory,
      );

  test(
      'installs the drawing, its figures and plates, the stage set and the story',
      () async {
    final done = await install(testPack());
    expect(done, {testDrawing, testStageSet, testStory});
    expect(memory.ids, done);
    expect(memory.version, 1);

    final drawing = await drawings.drawing(const DrawingId(testDrawing));
    expect(drawing, isNotNull);
    expect((drawing!.widthPx, drawing.heightPx), (240, 160));
    expect(drawing.analysedAt, DateTime.utc(2026, 12, 20, 9));
    expect(await drawings.thumbnailBytes(drawing.id), isNotNull);
    // The scan record applied as the review does: names, roles, views by the AI.
    final fox = (await drawings.figure(const FigureId(testFox)))!;
    expect(fox.name, 'der Fuchs');
    expect(fox.defaultRole, DefaultRole.actor);
    expect(fox.orientation, FigureOrientation.sideLeft);
    expect(fox.foundByAi, isTrue);
    final sun = (await drawings.figure(const FigureId(testSun)))!;
    expect((sun.name, sun.defaultRole), ('die Sonne', DefaultRole.fixed));
    expect(await drawings.spriteBytes(sun.id), isNotNull);
    expect(await drawings.maskBytes(sun.id), isNotNull);
    expect((await drawings.figureMetadata(fox.id))?.description?.what,
        'ein roter Fuchs');
    expect((await drawings.drawingMetadata(drawing.id))?.description?.title,
        'Die Wiese');
    final record = (await drawings.analysis(drawing.id))!;
    expect(record.applied.unmatched, [2]);
    // The plate made on request, and the automatic plate painted at once.
    final plates =
        await drawings.figures(drawing: drawing.id, withPlates: true);
    final plate = plates.singleWhere((f) => f.id.value == testPlate);
    expect(plate.plate, ChosenRemoved({const FigureId(testFox)}));
    expect(await drawings.spriteBytes(plate.id), isNotNull);
    expect(plates.where((f) => f.isAutomaticPlate), hasLength(1));

    final set = (await stageSets.stageSet(const StageSetId(testStageSet)))!;
    expect(set.title, 'Auf der Wiese');
    expect(
        set.screens.single.figures.map((f) => f.figure.id), [testFox, testSun]);

    final story = (await stories.story(const StoryId(testStory)))!;
    expect(story.marks, [SystemMark.sample]);
    expect(story.origin, ResourceOrigin.demo);
    expect(story.title, 'Der Fuchs und die Sonne');
  });

  test('a plate that paints out every cut-out is the automatic plate',
      () async {
    await install(testPack(automaticPlate: true));
    final plates = await drawings.figures(
        drawing: const DrawingId(testDrawing), withPlates: true);
    final automatic = plates.where((f) => f.isAutomaticPlate).toList();
    expect([for (final p in automatic) p.id.value], [testPlate]);
    expect(plates.where((f) => f.isPlate), hasLength(1));
  });

  test(
      'stores the measured looks and parts it brings; a missing look is measured later',
      () async {
    await install(testPack(automaticPlate: true));
    const drawing = DrawingId(testDrawing);
    expect(
        (await drawings.drawingMetadata(drawing))?.measured, testDrawingLook);
    expect((await drawings.figureMetadata(const FigureId(testFox)))?.measured,
        testFoxLook);
    expect((await drawings.figureMetadata(const FigureId(testPlate)))?.measured,
        testPlateLook);
    // The scan's descriptions stay beside the looks.
    expect((await drawings.drawingMetadata(drawing))?.description?.title,
        'Die Wiese');
    // The fox's parts answer stored and applied as `applyParts` does; the sun has none.
    final record = (await drawings.partsRecord(const FigureId(testFox)))!;
    expect(record.analysedAt, testFoxPartsAt);
    expect(record.result.parts.single.label, 'der Schwanz');
    final fox =
        (await drawings.figureMetadata(const FigureId(testFox)))!.description!;
    expect(fox.mouth, testFoxParts.mouth);
    expect([for (final p in fox.parts) p.label], ['der Schwanz']);
    expect(fox.what, 'ein roter Fuchs');
    expect(await drawings.partsRecord(const FigureId(testSun)), isNull);
    // Only the sun, which brought no look, is left for the background measuring.
    final pending = (await drawings.pendingMeasuring()).single;
    expect(pending.measureDrawing, isFalse);
    expect([for (final f in pending.figures) f.id.value], [testSun]);
  });

  test(
      'paints the stage sets\' flat images after the install; a failure '
      'leaves the stories installed', () async {
    final painter = _FailingPainter();
    final done = await installSamples(
        SampleManifest.fromJson(
            jsonDecode(utf8.decode(testPack()['manifest.json']!))),
        files: (path) async => testPack()[path]!,
        drawings: PackSampleDrawings(
            drawings, BackgroundPlates(drawings, const OpenCvActorRemover())),
        stories: PackSampleStories(
            PackSampleStageSets(stageSets,
                flats: () => StageSetFlats(stageSets, painter)),
            stories,
            stageSetLibrary: stageSets,
            figures: drawings),
        memory: memory,
        waitForFlats: true);
    expect(done, {testDrawing, testStageSet, testStory});
    expect(painter.asked, 1); // the one screen; its way has no tile
    expect(await stories.story(const StoryId(testStory)), isNotNull);
    expect(memory.ids, done);
  });

  test('installs each sample once, without overwriting the family\'s changes',
      () async {
    await install(testPack());
    await drawings.updateFigure(const FigureId(testFox), name: 'Fridolin');
    await stageSets.setTags(const StageSetId(testStageSet), ['unser']);
    // A new start: nothing new to install.
    expect(await install(testPack()), isEmpty);
    // Forgotten (e.g. app data restored without the preferences): there already, kept.
    memory.ids.clear();
    expect(await install(testPack()), {testDrawing, testStageSet, testStory});
    expect((await drawings.figure(const FigureId(testFox)))!.name, 'Fridolin');
    expect((await stageSets.stageSet(const StageSetId(testStageSet)))!.tags,
        ['unser']);
    expect(await drawings.drawings(), hasLength(1));
  });

  test('a sample the family deleted stays deleted', () async {
    await install(testPack());
    await stories.delete(const StoryId(testStory));
    await stageSets.delete(const StageSetId(testStageSet));
    await drawings.deleteDrawing(const DrawingId(testDrawing));
    expect(await install(testPack()), isEmpty);
    expect(await stories.story(const StoryId(testStory)), isNull);
    expect(await stageSets.stageSet(const StageSetId(testStageSet)), isNull);
    expect(await drawings.drawing(const DrawingId(testDrawing)), isNull);
  });

  test('a newer pack adds only its new ids', () async {
    await install(testPack());
    await stories.delete(const StoryId(testStory));
    final done = await install(testPack(pack: 2, secondStory: true));
    expect(done, {testSecondStory});
    expect(memory.version, 2);
    expect(await stories.story(const StoryId(testStory)), isNull);
    expect(
        (await stories.story(const StoryId(testSecondStory)))!.language, 'en');
  });

  test(
      'a newer pack replaces an installed sample story stored in an older format, '
      'and remembers the pack only once none is left (code review)', () async {
    await install(testPack());
    final row = await db.select(db.stories).getSingle();
    final older = {
      ...jsonDecode(row.documentJson) as Map<String, Object?>,
      'version': storyFormatVersion - 1,
    };
    await db.update(db.stories).write(StoriesCompanion(
        documentJson: Value(jsonEncode(older)),
        formatVersion: const Value(storyFormatVersion - 1)));
    expect((await stories.stories()).single.problem, StoryRowProblem.outdated);
    // The same pack again: nothing changes (no reader for the old format).
    expect(await install(testPack()), isEmpty);
    expect((await stories.stories()).single.problem, StoryRowProblem.outdated);
    // A newer pack whose story file is broken: the old row stays, the pack is not remembered.
    expect(await install(testPack(pack: 2, brokenStory: true)), isEmpty);
    expect(memory.version, 1);
    expect((await stories.stories()).single.problem, StoryRowProblem.outdated);
    // The newer pack: the pack's story takes the old one's place.
    expect(await install(testPack(pack: 2)), isEmpty);
    expect(memory.version, 2);
    expect((await stories.stories()).single.problem, isNull);
    expect((await stories.story(const StoryId(testStory)))!.language, 'de');
  });

  test('a broken file is left out and tried again at the next start', () async {
    expect(await install(testPack(brokenStory: true)),
        {testDrawing, testStageSet});
    expect(await stories.stories(), isEmpty);
    expect(await install(testPack()), {testStory});
    expect(await stories.story(const StoryId(testStory)), isNotNull);
  });

  test('stage sets and stories wait while a sample drawing fails', () async {
    final pack = testPack();
    pack['drawings/$testDrawing.jpg'] = Uint8List.fromList([1, 2, 3]);
    expect(await install(pack), isEmpty);
    expect(await stageSets.stageSets(), isEmpty);
    expect(await stories.stories(), isEmpty);
    expect(memory.ids, isEmpty);
    // The next start installs all of it.
    expect(await install(testPack()), {testDrawing, testStageSet, testStory});
  });

  test('a story that is not a sample is not installed', () async {
    final pack = testPack();
    pack['stories/${sampleStoryFile(testStory)}'] = Uint8List.fromList(
        utf8.encode(jsonEncode(encodeStory(testSampleStory(testStory, 'de',
            marks: const [SystemMark.draft],
            origin: ResourceOrigin.madeHere)))));
    expect(await install(pack), {testDrawing, testStageSet});
    expect(await stories.stories(), isEmpty);
  });

  test('the manifest names the home story per language', () {
    final manifest = SampleManifest.fromJson(
        jsonDecode(utf8.decode(testPack(secondStory: true)['manifest.json']!)));
    expect(manifest.homeStory('de'), const StoryId(testStory));
    expect(manifest.homeStory('en'), const StoryId(testSecondStory));
    expect(manifest.homeStory('fr'), const StoryId(testSecondStory));
    expect(() => SampleManifest.fromJson({'format': 2}), throwsFormatException);
  });
}
