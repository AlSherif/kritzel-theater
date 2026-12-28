// SPDX-License-Identifier: AGPL-3.0-or-later

// The drawn clouds a plate still shows (plan drawn-clouds): the findings whose kind words name a
// cloud (`SkyTags`) that no figure painted out of the plate took away.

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
import 'package:kritzel_theater/features/drawings/library/domain/drawing_clouds.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

/// Every "JPEG" is a 400 × 300 image.
Future<InspectedDrawing> _inspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));

Uint8List _jpeg() => Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);

FigureFinding _found(NormRect? box, List<String> kind) => FigureFinding(
    box: box, role: DefaultRole.fixed, tags: TagSet({TagCategory.kind: kind}));

DrawingAnalysis _analysis(List<FigureFinding> figures) => DrawingAnalysis(
      formatVersion: 3,
      model: 'm',
      language: 'de',
      drawing: DrawingFindings(),
      figures: figures,
    );

void main() {
  test('the cloud findings no cut figure took, in the findings\' order', () {
    final analysis = _analysis([
      _found(NormRect(0.1, 0.05, 0.3, 0.2), ['nature', 'cloud']),
      _found(NormRect(0.4, 0.5, 0.6, 0.9), ['person', 'girl']),
      _found(NormRect(0.6, 0.05, 0.9, 0.2), ['storm cloud']),
      _found(null, ['cloud']),
      _found(NormRect(0.0, 0.6, 0.2, 0.8), ['cloudberry']),
    ]);
    expect(plateClouds(analysis, const []), [
      DrawingCloud(box: NormRect(0.1, 0.05, 0.3, 0.2), finding: 0),
      DrawingCloud(box: NormRect(0.6, 0.05, 0.9, 0.2), finding: 2),
    ]);
    // The storm cloud was cut out (and painted out): only the first stays.
    expect(
        plateClouds(analysis, [NormRect(0.61, 0.05, 0.9, 0.21)])
            .map((c) => c.finding),
        [0]);
  });

  group('the library', () {
    late Directory temp;
    late DriftDrawingLibrary library;
    var tick = 0;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('drawing_clouds_test');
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

    // The cloud's box in the 400 × 300 drawing: 0.1..0.3 × 0.05..0.2.
    final cloudBox = PixelBox(x: 40, y: 15, width: 80, height: 45);
    final girlBox = PixelBox(x: 160, y: 150, width: 80, height: 120);
    final cloud = _found(NormRect(0.1, 0.05, 0.3, 0.2), ['nature', 'cloud']);
    final girl = _found(NormRect(0.4, 0.5, 0.6, 0.9), ['person', 'girl']);

    test('none without a record or for an unknown drawing', () async {
      final drawing = await library.addDrawing(_jpeg());
      expect(await library.clouds(drawing.id), isEmpty);
      expect(await library.clouds(const DrawingId('unknown')), isEmpty);
    });

    test('a cloud left in the background is on the automatic plate', () async {
      final drawing = await library.addDrawing(_jpeg());
      await library.saveFigures(drawing.id, [draft(girlBox)]);
      await library.applyAnalysis(drawing.id, _analysis([cloud, girl]));
      final clouds = await library.clouds(drawing.id);
      expect(clouds.map((c) => c.finding), [0]);
      expect(clouds.single.box, NormRect(0.1, 0.05, 0.3, 0.2));
    });

    test(
        'a cut-out cloud leaves the plate that painted it out, not a plate '
        'that kept it', () async {
      final drawing = await library.addDrawing(_jpeg());
      final [cloudFigure, girlFigure] = await library
          .saveFigures(drawing.id, [draft(cloudBox), draft(girlBox)]);
      await library.applyAnalysis(drawing.id, _analysis([cloud, girl]));
      expect(await library.clouds(drawing.id), isEmpty,
          reason: 'the automatic plate paints every cut-out out');
      final automatic = await library.storePlate(
          drawing.id, _jpeg(), const AllCutOutsRemoved());
      expect(await library.clouds(drawing.id, plate: automatic.id), isEmpty);
      // A stage set's plate with only the girl painted out still shows the cloud.
      final kept = await library.storePlate(
          drawing.id, _jpeg(), ChosenRemoved([girlFigure.id]));
      expect(
          (await library.clouds(drawing.id, plate: kept.id))
              .map((c) => c.finding),
          [0]);
      final out = await library.storePlate(
          drawing.id, _jpeg(), ChosenRemoved([cloudFigure.id]));
      expect(await library.clouds(drawing.id, plate: out.id), isEmpty);
      // A figure that is no plate, or a plate of another drawing, reads none.
      expect(await library.clouds(drawing.id, plate: girlFigure.id), isEmpty);
      final other = await library.addDrawing(_jpeg());
      expect(await library.clouds(other.id, plate: kept.id), isEmpty);
    });
  });
}
