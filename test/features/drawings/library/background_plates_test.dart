// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/plate_backfill.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';

import 'actor_free_test.dart' show CountingRemover, fakeInspect;
import 'legacy_rows.dart';

// BackgroundPlates and PlateBackfill with a fake remover (ADR-0015).

void main() {
  late Directory temp;
  late DrawingsDatabase db;
  late DriftDrawingLibrary library;
  late CountingRemover remover;
  late BackgroundPlates plates;
  var tick = 0;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('plates_service_test');
    db = DrawingsDatabase(NativeDatabase.memory());
    library = DriftDrawingLibrary(
      db,
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: fakeInspect,
      clock: () => DateTime.utc(2026, 12, 11).add(Duration(seconds: tick++)),
    );
    remover = CountingRemover();
    plates = BackgroundPlates(library, remover);
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft({FigureId? id, int x = 10}) => FigureDraft(
        id: id,
        spritePng: Uint8List.fromList([1]),
        maskPng: Uint8List.fromList([x]),
        box: PixelBox(x: x, y: 10, width: 20, height: 30),
        defaultRole: DefaultRole.fixed,
      );

  Uint8List image = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]);
  Future<Drawing> scanned() => library.addDrawing(image);

  group('refresh', () {
    test('paints every cut-out out, whatever its role', () async {
      final drawing = await scanned();
      await library.saveFigures(drawing.id, [draft(x: 10), draft(x: 40)]);
      final plate = (await plates.refresh(drawing.id))!;
      expect(remover.calls, 1);
      expect([for (final a in remover.last) a.box.x], [10, 40]);
      expect(plate.plate, const AllCutOutsRemoved());
      expect(await library.spriteBytes(plate.id), [0xFF, 0xD8, 0xFF, 1]);
    });

    test('a drawing without cut-outs gets its image as plate', () async {
      final drawing = await scanned();
      final plate = (await plates.refresh(drawing.id))!;
      expect(remover.calls, 0);
      expect(await library.spriteBytes(plate.id), image);
    });

    test('re-renders under the same id', () async {
      final drawing = await scanned();
      final first = (await plates.refresh(drawing.id))!;
      await library.saveFigures(drawing.id, [draft()]);
      final second = (await plates.refresh(drawing.id))!;
      expect(second.id, first.id);
      expect(await library.spriteBytes(first.id), [0xFF, 0xD8, 0xFF, 1]);
    });

    test('is null for unknown and not scanned drawings', () async {
      final drawing = await scanned();
      final derived = await insertActorFree(db, drawing.id);
      expect(await plates.refresh(const DrawingId('nope')), isNull);
      expect(await plates.refresh(derived), isNull);
    });

    test('concurrent calls share one run', () async {
      final drawing = await scanned();
      await library.saveFigures(drawing.id, [draft()]);
      final results = await Future.wait(
          [plates.refresh(drawing.id), plates.refresh(drawing.id)]);
      expect(remover.calls, 1);
      expect(results[0]!.id, results[1]!.id);
    });

    test('figures that change while the plate is stored are painted again',
        () async {
      final drawing = await scanned();
      final [figure] = await library.saveFigures(drawing.id, [draft()]);
      // A second save lands after the paint's check, while the first plate is stored: the run
      // sees it after storing and paints again (also when a joined call waits for it).
      final storing = _SavingLibrary(library, () async {
        await library.saveFigures(drawing.id, [draft(id: figure.id, x: 17)]);
      });
      final plates = BackgroundPlates(storing, remover);
      final results = await Future.wait(
          [plates.refresh(drawing.id), plates.refresh(drawing.id)]);
      expect(results[0]!.id, results[1]!.id);
      expect(remover.calls, 2);
      expect(remover.last.single.box.x, 17);
      expect(await library.spriteBytes(results[0]!.id), [0xFF, 0xD8, 0xFF, 2]);
    });

    test('an older run storing late is corrected by its own check', () async {
      final drawing = await scanned();
      final [figure] = await library.saveFigures(drawing.id, [draft()]);
      // Another instance (the backfill) stores the new plate while this run's older plate is
      // on its way: this run stores last, sees the change and paints again.
      final other = BackgroundPlates(library, CountingRemover());
      final storing = _SavingLibrary(library, () async {
        await library.saveFigures(drawing.id, [draft(id: figure.id, x: 19)]);
        await other.refresh(drawing.id);
      });
      final plate =
          await BackgroundPlates(storing, remover).refresh(drawing.id);
      expect(remover.last.single.box.x, 19);
      expect(await library.spriteBytes(plate!.id), [0xFF, 0xD8, 0xFF, 2]);
      expect((await library.figures(withPlates: true)).where((f) => f.isPlate),
          hasLength(1));
    });

    test('figures that change while painting are read again', () async {
      final drawing = await scanned();
      final [figure] = await library.saveFigures(drawing.id, [draft()]);
      remover.during =
          () => library.saveFigures(drawing.id, [draft(id: figure.id, x: 15)]);
      final plate = await plates.refresh(drawing.id);
      expect(plate, isNotNull);
      expect(remover.calls, 2);
      expect(remover.last.single.box.x, 15);
    });
  });

  group('chosen figures', () {
    test('preview paints only the chosen cut-outs and stores nothing',
        () async {
      final drawing = await scanned();
      final [a, _] =
          await library.saveFigures(drawing.id, [draft(x: 10), draft(x: 40)]);
      final jpeg = await plates.preview(drawing.id, {a.id});
      expect(jpeg, [0xFF, 0xD8, 0xFF, 1]);
      expect([for (final c in remover.last) c.box.x], [10]);
      expect(await library.figures(withPlates: true), hasLength(2));
      expect(await plates.preview(drawing.id, const {}), image);
    });

    test('makePlate stores a chosen plate, or refreshes the automatic one',
        () async {
      final drawing = await scanned();
      final [a, b] =
          await library.saveFigures(drawing.id, [draft(x: 10), draft(x: 40)]);
      expect(
          await plates.makePlate(drawing.id, {const FigureId('other')}), isNull,
          reason: 'nothing would be painted out');
      final chosen = (await plates
          .makePlate(drawing.id, {a.id, const FigureId('other')}))!;
      expect(chosen.plate, ChosenRemoved([a.id]));
      final all = (await plates.makePlate(drawing.id, {a.id, b.id}))!;
      expect(all.plate, const AllCutOutsRemoved());
      final again = (await plates.makePlate(drawing.id, {a.id, b.id}))!;
      expect(again.id, all.id);
      expect(
          (await library.figures(drawing: drawing.id, withPlates: true))
              .where((f) => f.isPlate),
          hasLength(2));
      // Nothing taken out: the whole image as a plate.
      final whole = (await plates.makePlate(drawing.id, const {}))!;
      expect(whole.plate, ChosenRemoved(const []));
      expect(whole.isPlate, isTrue);
    });

    test('deletePlate deletes only a plate made on request', () async {
      final drawing = await scanned();
      final [a, _] =
          await library.saveFigures(drawing.id, [draft(x: 10), draft(x: 40)]);
      final chosen = (await plates.makePlate(drawing.id, {a.id}))!;
      final automatic = (await plates.refresh(drawing.id))!;
      await expectLater(plates.deletePlate(automatic.id), throwsArgumentError);
      await expectLater(plates.deletePlate(a.id), throwsArgumentError);
      await plates.deletePlate(const FigureId('nope'));
      await plates.deletePlate(chosen.id);
      expect(await library.figure(chosen.id), isNull);
      expect(await library.figure(automatic.id), isNotNull);
      expect(await library.figure(a.id), isNotNull);
    });
  });

  group('PlateBackfill', () {
    test('makes missing automatic plates once and stops cleanly', () async {
      final first = await scanned();
      final second = await scanned();
      await insertActorFree(db, first.id);
      await library.saveFigures(first.id, [draft()]);
      await plates.refresh(second.id);

      final backfill = PlateBackfill(library, plates);
      expect(await backfill.run(), 1);
      expect([
        for (final f in await library.figures(withPlates: true))
          if (f.isAutomaticPlate) f.drawing
      ], unorderedEquals([first.id, second.id]));
      expect(await backfill.run(), 0, reason: 'idempotent');

      final third = await scanned();
      final stopped = PlateBackfill(library, plates)..stop();
      expect(await stopped.run(), 0);
      expect((await library.figures(drawing: third.id, withPlates: true)),
          isEmpty);
    });

    test('never throws, also when the library is closed', () async {
      await scanned();
      final backfill = PlateBackfill(library, plates);
      await library.close();
      expect(await backfill.run(), 0);
      // tearDown closes it again.
      library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/x')),
      );
    });
  });
}

/// The library, running [during] once just before the first plate is stored.
class _SavingLibrary implements DrawingLibrary {
  _SavingLibrary(this._library, this._during);

  final DrawingLibrary _library;
  Future<void> Function()? _during;

  @override
  Future<Figure> storePlate(
      DrawingId drawing, Uint8List jpeg, PlateRecipe recipe,
      {FigureId? replace}) async {
    final during = _during;
    _during = null;
    await during?.call();
    return _library.storePlate(drawing, jpeg, recipe, replace: replace);
  }

  @override
  Future<Drawing?> drawing(DrawingId id) => _library.drawing(id);

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) => _library.drawingBytes(id);

  @override
  Future<List<Figure>> figures({DrawingId? drawing, bool withPlates = false}) =>
      _library.figures(drawing: drawing, withPlates: withPlates);

  @override
  Future<Uint8List?> maskBytes(FigureId id) => _library.maskBytes(id);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
