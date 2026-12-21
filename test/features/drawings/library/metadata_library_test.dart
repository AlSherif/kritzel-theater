// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/metadata_backfill.dart';
import 'package:kritzel_theater/features/drawings/library/data/metadata_codec.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

Uint8List _jpeg(int tag) => Uint8List.fromList([0xFF, 0xD8, 0xFF, tag]);

MeasuredLook _look(ColourWord word, {double brightness = 50}) => MeasuredLook(
      colours: [ColourShare(argb: 0xFF808080, share: 1, word: word)],
      brightness: brightness,
      areaShare: 0.1,
      heightShare: 0.2,
    );

MeasuredDrawing _drawing(double inkShare) => MeasuredDrawing(
      colours: [
        ColourShare(argb: 0xFF101010, share: 1, word: ColourWord.black)
      ],
      brightness: 90,
      paperArgb: 0xFFFFFFFF,
      inkShare: inkShare,
    );

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DrawingsDatabase db;
  late DriftDrawingLibrary library;
  DrawingMeasurer? measurer;
  var tick = 0;

  setUp(() {
    root = Directory.systemTemp.createTempSync('metadata_library_test');
    db = DrawingsDatabase(NativeDatabase.memory());
    measurer = null;
    library = DriftDrawingLibrary(
      db,
      DrawingFiles(() async => root),
      inspect: (_) async =>
          (width: 400, height: 300, thumbnail: Uint8List.fromList([7])),
      measure: (jpeg) => measurer == null
          ? Future.error(StateError('not measuring'))
          : measurer!(jpeg),
      clock: () => DateTime.utc(2026, 12, 10).add(Duration(seconds: tick++)),
    );
  });

  tearDown(() async {
    await library.close();
    root.deleteSync(recursive: true);
  });

  FigureDraft draft({FigureId? id, MeasuredLook? measured, int x = 10}) =>
      FigureDraft(
        id: id,
        spritePng: Uint8List.fromList([1, 2]),
        maskPng: Uint8List.fromList([1, 0]),
        box: PixelBox(x: x, y: 20, width: 30, height: 40),
        defaultRole: DefaultRole.actor,
        measured: measured,
      );

  Future<void> describe(FigureId id, String what) async {
    final (json, source) = encodeFigureDescription(
        FigureDescription(what: what, source: DescriptionSource.ai));
    await db.into(db.figureMetadataEntries).insertOnConflictUpdate(
        FigureMetadataEntriesCompanion.insert(
            figureId: id.value,
            descriptionJson: Value(json),
            descriptionSource: Value(source),
            updatedAt: DateTime.utc(2026, 12, 10)));
  }

  group('library', () {
    test('a drawing is measured when added; a failed measurement stores none',
        () async {
      measurer = (_) async => _drawing(0.1);
      final measured = await library.addDrawing(_jpeg(1));
      expect((await library.drawingMetadata(measured.id))!.measured,
          _drawing(0.1));
      measurer = null;
      final failed = await library.addDrawing(_jpeg(2));
      expect(await library.drawingMetadata(failed.id), isNull);
    });

    test(
        'saveFigures stores each cut\'s look; a kept figure keeps its description',
        () async {
      final drawing = await library.addDrawing(_jpeg(1));
      final [fox, owl] = await library.saveFigures(drawing.id, [
        draft(measured: _look(ColourWord.orange)),
        draft(x: 50),
      ]);
      expect((await library.figureMetadata(fox.id))!.measured,
          _look(ColourWord.orange));
      expect(await library.figureMetadata(owl.id), isNull);

      await describe(fox.id, 'a fox');
      // Saved again: a new cut with a new look, then one without.
      await library.saveFigures(drawing.id, [
        draft(id: fox.id, measured: _look(ColourWord.red)),
        draft(id: owl.id, x: 50),
      ]);
      var metadata = (await library.figureMetadata(fox.id))!;
      expect(metadata.measured, _look(ColourWord.red));
      expect(metadata.description!.what, 'a fox');
      await library.saveFigures(drawing.id, [draft(id: fox.id)]);
      metadata = (await library.figureMetadata(fox.id))!;
      expect(metadata.measured, isNull, reason: 'measured again later');
      expect(metadata.description!.what, 'a fox');
      expect(await db.select(db.figureMetadataEntries).get(), hasLength(1),
          reason: 'the owl was deleted');
    });

    test('metadata goes with its figure and drawing (cascade)', () async {
      measurer = (_) async => _drawing(0.2);
      final drawing = await library.addDrawing(_jpeg(1));
      final [fox, owl] = await library.saveFigures(drawing.id, [
        draft(measured: _look(ColourWord.orange)),
        draft(x: 50, measured: _look(ColourWord.brown)),
      ]);
      await library.deleteFigure(fox.id);
      expect(await library.figureMetadata(fox.id), isNull);
      expect(await library.figureMetadata(owl.id), isNotNull);
      await library.deleteDrawing(drawing.id);
      expect(await db.select(db.figureMetadataEntries).get(), isEmpty);
      expect(await db.select(db.drawingMetadataEntries).get(), isEmpty);
    });

    test('pending: only missing or older measurements, never flat images',
        () async {
      final a = await library.addDrawing(_jpeg(1));
      measurer = (_) async => _drawing(0.1);
      final b = await library.addDrawing(_jpeg(2));
      final [measured, unmeasured] = await library.saveFigures(a.id, [
        draft(measured: _look(ColourWord.red)),
        draft(x: 50),
      ]);
      final [outdated] = await library.saveFigures(b.id, [draft()]);
      await db.into(db.figureMetadataEntries).insertOnConflictUpdate(
          FigureMetadataEntriesCompanion.insert(
              figureId: outdated.id.value,
              measuredJson: Value(encodeMeasuredLook(_look(ColourWord.blue))),
              measuredVersion: const Value(measuredVersion - 1),
              updatedAt: DateTime.utc(2026, 12, 10)));
      // A legacy saved backdrop's flat image (M2.5) is never measured.
      await db.customInsert(
          "INSERT INTO drawings (id, width_px, height_px, origin, source_id, created_at) "
          "VALUES ('flat', 2048, 1152, 'backdrop_image', NULL, '2026-12-10T12:00:00.000Z')");

      final pending = await library.pendingMeasuring();
      expect([for (final p in pending) p.drawing], [a.id, b.id]);
      expect(pending[0].measureDrawing, isTrue);
      expect([for (final f in pending[0].figures) f.id], [unmeasured.id]);
      expect(pending[1].measureDrawing, isFalse);
      expect([for (final f in pending[1].figures) f.id], [outdated.id]);
      expect(measured, isNotNull);
    });

    test('storeMeasurements never overwrites a current measurement', () async {
      final drawing = await library.addDrawing(_jpeg(1));
      final [fox] = await library
          .saveFigures(drawing.id, [draft(measured: _look(ColourWord.orange))]);
      await library
          .storeMeasurements(drawing.id, measured: _drawing(0.3), figures: {
        fox.id: (look: _look(ColourWord.grey), box: fox.box),
        const FigureId('gone'): (look: _look(ColourWord.grey), box: fox.box),
      });
      expect((await library.figureMetadata(fox.id))!.measured,
          _look(ColourWord.orange));
      expect(
          (await library.drawingMetadata(drawing.id))!.measured, _drawing(0.3));
      await library.storeMeasurements(drawing.id, measured: _drawing(0.9));
      expect(
          (await library.drawingMetadata(drawing.id))!.measured, _drawing(0.3));
    });
  });

  test('figureEntries: every cut-out with its and its drawing\'s metadata',
      () async {
    final a = await library.addDrawing(_jpeg(1));
    final b = await library.addDrawing(_jpeg(2));
    final [fox, owl] = await library.saveFigures(a.id, [draft(), draft(x: 60)]);
    final [cat] = await library.saveFigures(b.id, [draft()]);
    await describe(fox.id, 'fox');
    await library.setDrawingDescription(
        a.id,
        DrawingDescription(
            title: 'Forest',
            tags: TagSet({
              TagCategory.technique: ['pencil']
            }),
            source: DescriptionSource.ai),
        byFamily: false);
    final entries = await library.figureEntries();
    expect([for (final e in entries) e.figure.id], [fox.id, owl.id, cat.id]);
    expect(entries[0].metadata!.description!.what, 'fox');
    expect(entries[0].drawing!.description!.title, 'Forest');
    expect(entries[1].metadata, isNull);
    expect(entries[1].drawing!.description!.tags.words[TagCategory.technique],
        ['pencil']);
    expect(entries[2].metadata, isNull);
    expect(entries[2].drawing, isNull);
  });

  test('a figure re-cut since it was measured keeps no old look', () async {
    final drawing = await library.addDrawing(_jpeg(1));
    final [fox] = await library.saveFigures(drawing.id, [draft()]);
    // Re-cut with another box (and no measurement) while the old cut was being measured.
    await library.saveFigures(drawing.id, [draft(id: fox.id, x: 60)]);
    await library.storeMeasurements(drawing.id,
        figures: {fox.id: (look: _look(ColourWord.grey), box: fox.box)});
    expect(await library.figureMetadata(fox.id), isNull);
    final moved = (await library.figure(fox.id))!;
    await library.storeMeasurements(drawing.id,
        figures: {fox.id: (look: _look(ColourWord.grey), box: moved.box)});
    expect((await library.figureMetadata(fox.id))!.measured,
        _look(ColourWord.grey));
  });

  group('backfill', () {
    Future<List<DrawingId>> fill() async {
      final ids = <DrawingId>[];
      for (var i = 0; i < 3; i++) {
        final drawing = await library.addDrawing(_jpeg(i));
        await library.saveFigures(drawing.id, [draft(), draft(x: 50)]);
        ids.add(drawing.id);
      }
      return ids;
    }

    StoredMeasurements result(StoredMeasuring request) => (
          drawing: request.drawing ? _drawing(request.jpeg[3] / 10) : null,
          figures: [
            for (final _ in request.sprites) _look(ColourWord.green),
          ],
        );

    test('measures only what is missing, one drawing at a time', () async {
      await fill();
      final requests = <StoredMeasuring>[];
      final backfill = MetadataBackfill(library, measure: (request) async {
        requests.add(request);
        return result(request);
      });
      expect(await backfill.run(), 3);
      expect(requests, hasLength(3));
      expect([for (final r in requests) r.sprites.length], [2, 2, 2]);
      expect(await library.pendingMeasuring(), isEmpty);
      for (final figure in await library.figures()) {
        expect((await library.figureMetadata(figure.id))!.measured,
            _look(ColourWord.green));
      }
      requests.clear();
      expect(await backfill.run(), 0);
      expect(requests, isEmpty, reason: 'idempotent');
    });

    test('an interrupted run leaves the rest for the next one', () async {
      final ids = await fill();
      late MetadataBackfill backfill;
      var calls = 0;
      backfill = MetadataBackfill(library, measure: (request) async {
        calls++;
        backfill.stop(); // stopped while the first drawing is measured
        return result(request);
      });
      expect(await backfill.run(), 1);
      expect(calls, 1);
      expect([for (final p in await library.pendingMeasuring()) p.drawing],
          ids.skip(1));

      final next = MetadataBackfill(library,
          measure: (request) async => result(request));
      expect(await next.run(), 2);
      expect(await library.pendingMeasuring(), isEmpty);
    });

    test('a drawing that fails is skipped and tried again next time', () async {
      final ids = await fill();
      var failing = true;
      final backfill = MetadataBackfill(library, measure: (request) async {
        if (failing && request.jpeg[3] == 0) throw ArgumentError('unreadable');
        return result(request);
      });
      expect(await backfill.run(), 2);
      expect([for (final p in await library.pendingMeasuring()) p.drawing],
          [ids.first]);
      failing = false;
      expect(await backfill.run(), 1);
      expect(await library.pendingMeasuring(), isEmpty);
    });

    test('a sprite replaced while it was measured is not stored', () async {
      final ids = await fill();
      final backfill = MetadataBackfill(library, measure: (request) async {
        if (request.jpeg[3] == 0) {
          // The family re-saves the first drawing's figures meanwhile (same boxes, new sprites).
          final figures = await library.figures(drawing: ids.first);
          await library.saveFigures(ids.first, [
            for (final f in figures)
              FigureDraft(
                  id: f.id,
                  spritePng: Uint8List.fromList([9, 9]),
                  maskPng: Uint8List.fromList([9, 0]),
                  box: f.box,
                  defaultRole: f.defaultRole),
          ]);
        }
        return result(request);
      });
      await backfill.run();
      for (final f in await library.figures(drawing: ids.first)) {
        expect(await library.figureMetadata(f.id), isNull);
      }
      expect((await library.drawingMetadata(ids.first))!.measured, isNotNull);
      expect([for (final p in await library.pendingMeasuring()) p.drawing],
          [ids.first]);
    });

    test('a closed library ends the run quietly', () async {
      await fill();
      await library.close();
      final backfill = MetadataBackfill(library,
          measure: (request) async => result(request));
      expect(await backfill.run(), 0);
      // tearDown closes again.
      library = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
    });
  });
}
