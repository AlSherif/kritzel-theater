// SPDX-License-Identifier: AGPL-3.0-or-later

// "Make a stage set from pictures" balances the parts it takes out (plan figure-balancing, T2):
// the made-up kitchen and knights drawings of the sample pack (assets/samples; no real
// drawing), installed into a fresh library, taken apart as their sample stage sets take them
// apart; their actors stand at the lights round's balanced heights.

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/pack_sample_drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

/// Returns the drawing unchanged (the plate's pixels don't matter here).
final class _KeepingRemover implements ActorRemover {
  @override
  Future<Uint8List> removeActors(
          Uint8List drawingJpeg, List<ActorCutout> actors) async =>
      drawingJpeg;
}

final class _Painter implements FlatPainter {
  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async =>
      Uint8List.fromList([0xFF, 0xD8, 0xFF]);
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory temp;
  late DriftDrawingLibrary drawings;
  late DriftStageSetLibrary stageSets;
  late StageSetFromPictures useCase;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('balanced_samples');
    drawings = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')));
    stageSets = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${temp.path}/stories'));
    final plates = BackgroundPlates(drawings, _KeepingRemover());
    await PackSampleDrawings(drawings, plates).install(
        (path) => File('assets/samples/drawings/$path').readAsBytes(),
        ['sample-kitchen', 'sample-knights']);
    useCase = StageSetFromPictures(
        figures: drawings,
        plates: plates,
        stageSets: stageSets,
        flats: StageSetFlats(stageSets, _Painter()));
  });

  tearDown(() async {
    await drawings.close();
    await stageSets.close();
    await temp.delete(recursive: true);
  });

  /// The actors' heights (share of the stage) of [drawing] with the cut-outs [taken] (finding
  /// numbers) taken out, by cut-out id.
  Future<Map<String, double>> actorHeights(
      String drawing, Set<int> taken) async {
    final picture = (await drawings.drawing(DrawingId(drawing)))!;
    final cutOuts = await drawings.figures(drawing: picture.id);
    final choice = await useCase.choose(
        picture, cutOuts, {for (final f in taken) FigureId('$drawing-$f')});
    return {
      for (final p in choice.parts)
        if (p.role == StageRole.actor)
          p.figure.id: p.scale * StageFrame.figureHeightShare,
    };
  }

  test('the kitchen: the boy and the cat', () async {
    final heights = await actorHeights('sample-kitchen', {0, 1, 2, 9, 12});
    expect(heights.keys,
        unorderedEquals(['sample-kitchen-0', 'sample-kitchen-1']));
    expect(heights['sample-kitchen-0'], closeTo(0.36, 0.01));
    expect(heights['sample-kitchen-1'], closeTo(0.18, 0.01));
  });

  test('the knights: four actors between 0.33 and 0.39', () async {
    final heights = await actorHeights('sample-knights', {0, 1, 2, 3, 5});
    expect(heights['sample-knights-3'], closeTo(0.37, 0.01));
    expect(heights['sample-knights-0'], closeTo(0.39, 0.01));
    expect(heights['sample-knights-1'], closeTo(0.39, 0.01));
    expect(heights['sample-knights-2'], closeTo(0.33, 0.01));
  });
}
