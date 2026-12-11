// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/data/row_codec.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

// Background plates in the library (ADR-0015, schema v7).

/// Every "JPEG" is a 400 × 300 image, except one whose body starts with 9 (200 × 100).
Future<InspectedDrawing> _inspect(Uint8List encoded) async {
  if (encoded.length > 3 && encoded[3] == 9) {
    return (width: 200, height: 100, thumbnailPng: Uint8List.fromList([7]));
  }
  return (width: 400, height: 300, thumbnailPng: Uint8List.fromList([7, 7]));
}

Uint8List _jpeg(List<int> body) =>
    Uint8List.fromList([0xFF, 0xD8, 0xFF, ...body]);

final _look = MeasuredLook(
  colours: [ColourShare(argb: 0xFF20A020, share: 1, word: ColourWord.green)],
  brightness: 60,
  areaShare: 1,
  heightShare: 1,
);

void main() {
  late Directory temp;
  late Directory root;
  late DriftDrawingLibrary library;
  var measuredPlates = 0;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('plates_test');
    root = Directory('${temp.path}/drawings');
    measuredPlates = 0;
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: _inspect,
      measurePlate: (request) async {
        measuredPlates++;
        expect(request.drawing, isFalse);
        expect(request.sprites.single.$1,
            PixelBox(x: 0, y: 0, width: 400, height: 300));
        return (drawing: null, figures: [_look]);
      },
    );
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft({int sprite = 1, FigureId? id}) => FigureDraft(
        id: id,
        spritePng: Uint8List.fromList([sprite, sprite]),
        maskPng: Uint8List.fromList([sprite, 0]),
        box: PixelBox(x: 10, y: 20, width: 30, height: 40),
        role: SuggestedRole.actor,
      );

  test('a plate is stored as an opaque JPEG figure of the whole drawing',
      () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final plate = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());

    expect(plate.plate, const AllCutOutsRemoved());
    expect(plate.isAutomaticPlate, isTrue);
    expect(plate.box, PixelBox(x: 0, y: 0, width: 400, height: 300));
    expect(plate.role, SuggestedRole.scenery);
    expect(plate.speaks, isFalse);
    expect(plate.orientation, FigureOrientation.none);
    expect(plate.name, isNull);
    expect(await library.spriteBytes(plate.id), _jpeg([2]));
    expect(await library.maskBytes(plate.id), isNull);
    expect(File('${root.path}/sprites/${plate.id.value}.jpg').existsSync(),
        isTrue);
    expect((await library.figure(plate.id))!.plate, const AllCutOutsRemoved());
    expect((await library.figureMetadata(plate.id))!.measured, _look);
    expect(measuredPlates, 1);
  });

  test('replacing a plate keeps its id, name, tags and description', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final first = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());
    await library.updateFigure(first.id, name: 'Meadow');
    await library.setFigureTags(first.id, ['outside']);

    final again = await library.storePlate(
        drawing.id, _jpeg([3]), const AllCutOutsRemoved(),
        replace: first.id);
    expect(again.id, first.id);
    expect(again.name, 'Meadow');
    expect(again.tags, ['outside']);
    expect(again.createdAt, first.createdAt);
    expect(await library.spriteBytes(first.id), _jpeg([3]));

    final chosen = await library.storePlate(
        drawing.id, _jpeg([4]), ChosenRemoved([const FigureId('a')]));
    final replaced = await library.storePlate(
        drawing.id, _jpeg([5]), ChosenRemoved([const FigureId('b')]),
        replace: chosen.id);
    expect(replaced.id, chosen.id);
    expect((await library.figure(chosen.id))!.plate,
        ChosenRemoved([const FigureId('b')]));
  });

  test('a drawing has at most one automatic plate', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final first = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());
    final second = await library.storePlate(
        drawing.id, _jpeg([3]), const AllCutOutsRemoved());
    expect(second.id, first.id, reason: 'replaces the automatic plate');
    final chosen = await library.storePlate(
        drawing.id, _jpeg([4]), ChosenRemoved(const []));
    await expectLater(
        library.storePlate(drawing.id, _jpeg([5]), const AllCutOutsRemoved(),
            replace: chosen.id),
        throwsArgumentError);
    await expectLater(
        library.storePlate(drawing.id, _jpeg([5]), ChosenRemoved(const []),
            replace: first.id),
        throwsArgumentError);
    final plates = [
      for (final f in await library.figures(withPlates: true))
        if (f.isAutomaticPlate) f.id,
    ];
    expect(plates, [first.id]);
  });

  test('a plate needs a scanned drawing and a JPEG of its size', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final derived =
        await library.addDrawing(_jpeg([1]), origin: WithoutActors(drawing.id));
    await expectLater(
        library.storePlate(
            const DrawingId('nope'), _jpeg([2]), const AllCutOutsRemoved()),
        throwsArgumentError);
    await expectLater(
        library.storePlate(derived.id, _jpeg([2]), const AllCutOutsRemoved()),
        throwsArgumentError);
    await expectLater(
        library.storePlate(drawing.id, _jpeg([9]), const AllCutOutsRemoved()),
        throwsArgumentError,
        reason: 'another size');
    await expectLater(
        library.storePlate(drawing.id, Uint8List.fromList([0x89, 0x50]),
            const AllCutOutsRemoved()),
        throwsArgumentError);
    final cutOut = (await library.saveFigures(drawing.id, [draft()])).single;
    await expectLater(
        library.storePlate(drawing.id, _jpeg([2]), ChosenRemoved(const []),
            replace: cutOut.id),
        throwsArgumentError,
        reason: 'not a plate');
    expect(await library.figures(withPlates: true), [
      isA<Figure>().having((f) => f.id, 'id', cutOut.id),
    ]);
  });

  test('figures() lists plates only when asked, first saved first', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final cutOut = (await library.saveFigures(drawing.id, [draft()])).single;
    final plate = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());

    expect([for (final f in await library.figures()) f.id], [cutOut.id]);
    expect([for (final f in await library.figures(drawing: drawing.id)) f.id],
        [cutOut.id]);
    expect([
      for (final f
          in await library.figures(drawing: drawing.id, withPlates: true))
        f.id
    ], [
      cutOut.id,
      plate.id
    ]);
  });

  test('saveFigures replaces cut-outs only and keeps plates', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    await library.saveFigures(drawing.id, [draft()]);
    final plate = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());
    await library.setFigureTags(plate.id, ['sky']);

    final saved = await library.saveFigures(drawing.id, [draft(sprite: 5)]);
    final all = await library.figures(drawing: drawing.id, withPlates: true);
    expect([for (final f in all) f.id],
        unorderedEquals([saved.single.id, plate.id]));
    expect((await library.figure(plate.id))!.tags, ['sky']);
    expect((await library.figureMetadata(plate.id))!.measured, _look);
    expect(await library.spriteBytes(plate.id), _jpeg([2]));
    await expectLater(library.saveFigures(drawing.id, [draft(id: plate.id)]),
        throwsArgumentError,
        reason: 'a plate is not a cut-out of the review');
  });

  test('addFigures appends and keeps the others', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final first = (await library.saveFigures(drawing.id, [draft()])).single;
    await library.setFigureTags(first.id, ['fox']);
    await library.storeMeasurements(drawing.id,
        figures: {first.id: (look: _look, box: first.box)});
    final actorFree =
        await library.addDrawing(_jpeg([3]), origin: WithoutActors(drawing.id));

    final added = await library.addFigures(drawing.id, [
      draft(sprite: 2),
      FigureDraft(
        spritePng: Uint8List.fromList([3]),
        maskPng: Uint8List.fromList([3]),
        box: PixelBox(x: 0, y: 0, width: 10, height: 10),
        role: SuggestedRole.prop,
        measured: _look,
      ),
    ]);
    expect(added, hasLength(2));
    expect([for (final f in await library.figures(drawing: drawing.id)) f.id],
        [first.id, ...added.map((f) => f.id)]);
    expect((await library.figure(first.id))!.tags, ['fox']);
    expect((await library.figureMetadata(first.id))!.measured, _look);
    expect((await library.figureMetadata(added[1].id))!.measured, _look);
    expect(await library.figureMetadata(added[0].id), isNull);
    expect(await library.spriteBytes(added[0].id), [2, 2]);
    expect(await library.drawing(actorFree.id), isNull,
        reason: 'the actor-free version is out of date');

    await expectLater(library.addFigures(drawing.id, [draft(id: first.id)]),
        throwsArgumentError);
    await expectLater(library.addFigures(const DrawingId('nope'), [draft()]),
        throwsArgumentError);
    expect(await library.addFigures(drawing.id, []), isEmpty);
  });

  test('a plate keeps its role and view; its name changes', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final plate = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());
    await expectLater(library.updateFigure(plate.id, role: SuggestedRole.actor),
        throwsArgumentError);
    await expectLater(
        library.updateFigure(plate.id,
            orientation: FigureOrientation.sideRight),
        throwsArgumentError);
    expect(
        (await library.updateFigure(plate.id, name: 'Meadow')).name, 'Meadow');
    expect((await library.figure(plate.id))!.role, SuggestedRole.scenery);
  });

  test('the automatic plate is not deleted alone; a chosen one is', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final automatic = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());
    final chosen = await library.storePlate(
        drawing.id, _jpeg([3]), ChosenRemoved(const []));
    await expectLater(library.deleteFigure(automatic.id), throwsArgumentError);
    await library.deleteFigure(chosen.id);
    expect(await library.figure(chosen.id), isNull);
    expect(File('${root.path}/sprites/${chosen.id.value}.jpg').existsSync(),
        isFalse);
    expect(await library.figure(automatic.id), isNotNull);
  });

  test('deleting the drawing removes its plates and their files', () async {
    final drawing = await library.addDrawing(_jpeg([1]));
    final automatic = await library.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());
    final chosen = await library.storePlate(
        drawing.id, _jpeg([3]), ChosenRemoved(const []));
    await library.deleteDrawing(drawing.id);
    expect(await library.figures(withPlates: true), isEmpty);
    for (final id in [automatic.id, chosen.id]) {
      expect(
          File('${root.path}/sprites/${id.value}.jpg').existsSync(), isFalse);
      expect(await library.figureMetadata(id), isNull);
    }
  });

  test('plates without a measurement are listed for the background measuring',
      () async {
    final unmeasured = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => Directory('${temp.path}/other')),
      inspect: _inspect,
    );
    addTearDown(unmeasured.close);
    final drawing = await unmeasured.addDrawing(_jpeg([1]));
    final plate = await unmeasured.storePlate(
        drawing.id, _jpeg([2]), const AllCutOutsRemoved());
    final pending = (await unmeasured.pendingMeasuring()).single;
    expect([for (final f in pending.figures) f.id], [plate.id]);
  });

  test('a stored plate recipe reads back; unknown text is rejected', () {
    expect(plateFromStored(null, null), isNull);
    expect(plateFromStored('all', null), const AllCutOutsRemoved());
    expect(plateFromStored('chosen', '["b","a"]'),
        ChosenRemoved([const FigureId('a'), const FigureId('b')]));
    expect(
        plateToStored(
            ChosenRemoved([const FigureId('b'), const FigureId('a')])),
        ('chosen', '["a","b"]'));
    expect(plateToStored(const AllCutOutsRemoved()), ('all', null));
    expect(() => plateFromStored('some', null), throwsFormatException);
    expect(
        () => plateFromStored('chosen', null),
        throwsA(isA<FormatException>().having((e) => e.message, 'message',
            contains('without its removed figures'))));
  });
}
