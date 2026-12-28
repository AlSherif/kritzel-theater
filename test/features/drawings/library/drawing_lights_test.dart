// SPDX-License-Identifier: AGPL-3.0-or-later

// The drawn lights a plate still shows, per plate (review "Lights & stage" H4): the light
// findings that no figure painted out of that plate took away; the mirror of the drawn clouds'
// library group.

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/background_plates.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

/// Every "JPEG" is a 400 × 300 image.
Future<InspectedDrawing> _inspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));

Uint8List _jpeg() => Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);

DrawingAnalysis _analysis(List<FigureFinding> figures) => DrawingAnalysis(
      formatVersion: 3,
      model: 'm',
      language: 'de',
      drawing: DrawingFindings(),
      figures: figures,
    );

void main() {
  late Directory temp;
  late DriftDrawingLibrary library;
  var tick = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('drawing_lights_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: _inspect,
      clock: () => DateTime.utc(2026, 12, 28).add(Duration(seconds: tick++)),
    );
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft(PixelBox box) => FigureDraft(
        spritePng: Uint8List.fromList([1]),
        maskPng: Uint8List.fromList([1]),
        box: box,
        defaultRole: DefaultRole.fixed,
      );

  // The lamp's box in the 400 × 300 drawing: 0.1..0.3 × 0.05..0.2.
  final lampBox = PixelBox(x: 40, y: 15, width: 80, height: 45);
  final girlBox = PixelBox(x: 160, y: 150, width: 80, height: 120);
  final lamp = FigureFinding(
      box: NormRect(0.1, 0.05, 0.3, 0.2),
      role: DefaultRole.fixed,
      tags: TagSet({
        TagCategory.kind: ['lamp'],
        TagCategory.lightsource: ['lamp'],
      }));
  final girl = FigureFinding(
      box: NormRect(0.4, 0.5, 0.6, 0.9),
      role: DefaultRole.fixed,
      tags: TagSet({
        TagCategory.kind: ['person', 'girl']
      }));

  test('without plate: the automatic plate, as before', () async {
    final drawing = await library.addDrawing(_jpeg());
    await library.saveFigures(drawing.id, [draft(girlBox)]);
    await library.applyAnalysis(drawing.id, _analysis([lamp, girl]));
    final lights = await library.lights(drawing.id);
    expect(lights.map((l) => l.finding), [0]);
    expect(lights.single.kind, 'lamp');
    expect(lights.single.box, NormRect(0.1, 0.05, 0.3, 0.2));
  });

  test(
      'a cut-out lamp leaves the automatic plate and a plate that painted it '
      'out, and stays on a chosen plate that kept it', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [lampFigure, girlFigure] =
        await library.saveFigures(drawing.id, [draft(lampBox), draft(girlBox)]);
    await library.applyAnalysis(drawing.id, _analysis([lamp, girl]));
    expect(await library.lights(drawing.id), isEmpty,
        reason: 'the automatic plate paints every cut-out out');
    final automatic = await library.storePlate(
        drawing.id, _jpeg(), const AllCutOutsRemoved());
    expect(await library.lights(drawing.id, plate: automatic.id), isEmpty);
    // A stage set's plate with only the girl painted out still shows the lamp.
    final kept = await library.storePlate(
        drawing.id, _jpeg(), ChosenRemoved([girlFigure.id]));
    expect(
        (await library.lights(drawing.id, plate: kept.id))
            .map((l) => l.finding),
        [0]);
    final out = await library.storePlate(
        drawing.id, _jpeg(), ChosenRemoved([lampFigure.id]));
    expect(await library.lights(drawing.id, plate: out.id), isEmpty);
    // A figure that is no plate, or a plate of another drawing, reads none.
    expect(await library.lights(drawing.id, plate: girlFigure.id), isEmpty);
    final other = await library.addDrawing(_jpeg());
    expect(await library.lights(other.id, plate: kept.id), isEmpty);
  });

  test('none without a record or for an unknown drawing', () async {
    final drawing = await library.addDrawing(_jpeg());
    final plate = await library.storePlate(
        drawing.id, _jpeg(), const AllCutOutsRemoved());
    expect(await library.lights(drawing.id, plate: plate.id), isEmpty);
    expect(await library.lights(const DrawingId('unknown')), isEmpty);
  });
}
