// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_catalog.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'stage_set_flats_test.dart' show FakePainter, fig;

/// Where [FakePainter] says a plate lies.
const _plate = (left: 0.25, top: 0.0, right: 0.75, bottom: 1.0);

void main() {
  // A flat image's picture (plan lighting-part, P2): the plate's rectangle, served to the
  // theater by the catalog for stored flat images and by the show's images for previews.
  late Directory temp;
  late DriftStageSetLibrary library;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flat_pictures_test');
    library = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${temp.path}/stories'));
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  // A paper screen, then a plate screen with a plate tile on its way.
  final plateScreen = StageScreen(
      id: const ScreenId('kitchen'),
      base: const PlateScreenBase(FigureRef('kitchen-plate')),
      figures: [fig('cat', StageRole.actor)],
      way: ScreenWay(
          toward: ScreenDirection.right,
          loop: const [PlateScreenBase(FigureRef('woods'))],
          loopScreens: 2));
  final paperScreen = StageScreen(
      id: const ScreenId('paper'),
      base: const PaperScreenBase(),
      figures: [fig('tree', StageRole.fixed)]);
  StageSet stageSet() => StageSet(
      id: const StageSetId('set'),
      screens: [paperScreen, plateScreen],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026));

  test('a screen\'s and a tile\'s picture is their plate\'s; paper has none',
      () async {
    final flats = StageSetFlats(library, FakePainter());
    expect(await flats.pictureOf(plateScreen), _plate);
    expect(await flats.tilePictureOf(plateScreen), _plate);
    expect(await flats.pictureOf(paperScreen), isNull);
    expect(await flats.tilePictureOf(paperScreen), isNull);
  });

  test('the catalog finds a stored flat image\'s picture by its id', () async {
    final flats = StageSetFlats(library, FakePainter());
    final catalog = LibraryStageSetCatalog(library, flats);
    final set = await library.save(stageSet());
    final screenFlat = await flats.flatOf(set.id, plateScreen);
    final tileFlat = await flats.tileFlatOf(set.id, plateScreen);
    final paperFlat = await flats.flatOf(set.id, paperScreen);
    expect(await catalog.flatPicture(DrawingRef(screenFlat!.value)), _plate);
    expect(await catalog.flatPicture(DrawingRef(tileFlat!.value)), _plate);
    expect(await catalog.flatPicture(DrawingRef(paperFlat!.value)), isNull);
    expect(await catalog.flatPicture(const DrawingRef('unknown')), isNull);
  });

  test('a play-through carries the pictures of stored and preview flats',
      () async {
    final flats = StageSetFlats(library, FakePainter());
    final set = await library.save(stageSet());
    for (final stored in [true, false]) {
      final images = await stageSetShowImages(flats, set, stageSetCasting(set),
          stored: stored);
      final flat = images.flats[plateScreen.id]!;
      final tile = images.tiles[plateScreen.id]!;
      expect(images.pictures[flat], _plate, reason: 'stored: $stored');
      expect(images.pictures[tile], _plate, reason: 'stored: $stored');
      expect(images.pictures.containsKey(images.flats[paperScreen.id]), isFalse,
          reason: 'stored: $stored');
    }
  });
}
