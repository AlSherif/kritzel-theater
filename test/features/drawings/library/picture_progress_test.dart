// SPDX-License-Identifier: AGPL-3.0-or-later

// What a picture already has (plan one-tap-from-anywhere, T1; ADR-0033, decision 4):
// `FigureCatalog.progress` over the drift library, with made-up drawings.

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';

Future<InspectedDrawing> _inspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));

FigureDraft _draft(DefaultRole role, String name, {int side = 220}) =>
    FigureDraft(
      spritePng: Uint8List.fromList([1]),
      maskPng: Uint8List.fromList([1]),
      box: PixelBox(x: 10, y: 10, width: side, height: side),
      defaultRole: role,
      name: name,
    );

void main() {
  late Directory temp;
  late DriftDrawingLibrary library;
  late Drawing drawing;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('progress_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: _inspect,
    );
    drawing =
        await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  Future<void> look() => library.applyAnalysis(
      drawing.id,
      DrawingAnalysis(
          formatVersion: 2,
          model: 'test/model',
          language: 'en',
          drawing: DrawingFindings(title: 'Garden'),
          figures: const []));

  FigureParts parts() => FigureParts(
      formatVersion: 1, model: 'test/model', language: 'en', parts: const []);

  test('nothing done', () async {
    final progress = await library.progress(drawing.id);
    expect(progress.drawing, drawing.id);
    expect(progress.aiLooked, isFalse);
    expect(progress.isCut, isFalse);
    expect(progress.figures, isEmpty);
    expect(progress.actorsWithoutParts, 0);
  });

  test('an unknown picture has nothing', () async {
    final progress = await library.progress(const DrawingId('gone'));
    expect(progress.aiLooked, isFalse);
    expect(progress.isCut, isFalse);
  });

  test('looked at but not cut', () async {
    await look();
    final progress = await library.progress(drawing.id);
    expect(progress.aiLooked, isTrue);
    expect(progress.isCut, isFalse);
  });

  test('cut without the AI: the actors lack their parts', () async {
    final saved = await library.saveFigures(drawing.id, [
      _draft(DefaultRole.actor, 'Mimi'),
      _draft(DefaultRole.movable, 'Ball'),
      _draft(DefaultRole.fixed, 'Tree'),
      // Too small for a parts request.
      _draft(DefaultRole.actor, 'Ant', side: 40),
    ]);
    final progress = await library.progress(drawing.id);
    expect(progress.aiLooked, isFalse);
    expect(progress.isCut, isTrue);
    expect(progress.figures, [for (final f in saved) f.id]);
    expect(progress.actorsWithoutParts, 2);
  });

  test('cut with parts for some actors', () async {
    await look();
    final [mimi, _] = await library.saveFigures(drawing.id, [
      _draft(DefaultRole.actor, 'Mimi'),
      _draft(DefaultRole.actor, 'Rex'),
    ]);
    await library.applyParts(mimi.id, parts());
    final progress = await library.progress(drawing.id);
    expect(progress.aiLooked, isTrue);
    expect(progress.figures, hasLength(2));
    expect(progress.actorsWithoutParts, 1);
  });

  test('only a plate is not cut', () async {
    await library.storePlate(drawing.id,
        Uint8List.fromList([0xFF, 0xD8, 0xFF, 2]), const AllCutOutsRemoved());
    final progress = await library.progress(drawing.id);
    expect(progress.isCut, isFalse);
    expect(progress.figures, isEmpty);
    expect(progress.actorsWithoutParts, 0);
  });
}
