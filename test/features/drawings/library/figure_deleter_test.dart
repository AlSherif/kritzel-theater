// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/plate_backfill.dart';
import 'package:kritzel_theater/features/drawings/library/data/plate_refresh_file.dart';
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure_deleter.dart';

import 'actor_free_test.dart' show fakeInspect;

// FigureDeleter in library/domain and the plate refresh it records (architecture review B9).

/// Paints like CountingRemover, or fails while [failing].
class _SwitchRemover implements ActorRemover {
  bool failing = false;
  int calls = 0;

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    if (failing) throw StateError('remover failed');
    calls++;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, calls]);
  }
}

void main() {
  late Directory temp;
  late DriftDrawingLibrary library;
  late _SwitchRemover remover;
  late BackgroundPlates plates;
  late FigureDeleter deleter;
  var tick = 0;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('figure_deleter_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: fakeInspect,
      clock: () => DateTime.utc(2026, 12, 19).add(Duration(seconds: tick++)),
    );
    remover = _SwitchRemover();
    plates = BackgroundPlates(library, remover);
    deleter = FigureDeleter(library, plates, library.plateRefreshMarks);
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft(int x) => FigureDraft(
        spritePng: Uint8List.fromList([1]),
        maskPng: Uint8List.fromList([x]),
        box: PixelBox(x: x, y: 10, width: 20, height: 30),
        defaultRole: DefaultRole.actor,
      );

  /// A scanned drawing with two cut-outs and its automatic plate.
  Future<(Drawing, List<Figure>, Figure)> drawingWithPlate() async {
    final drawing =
        await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]));
    final figures =
        await library.saveFigures(drawing.id, [draft(10), draft(40)]);
    final plate = (await plates.refresh(drawing.id))!;
    return (drawing, figures, plate);
  }

  /// Waits until [done] holds (the refresh runs in the background).
  Future<void> until(Future<bool> Function() done) async {
    for (var i = 0; i < 200 && !await done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(await done(), isTrue, reason: 'timed out');
  }

  Future<Set<DrawingId>> marked() => library.plateRefreshMarks.marked();

  test('deleting a cut-out repaints the plate and clears the mark', () async {
    final (_, figures, plate) = await drawingWithPlate();
    final before = await library.spriteBytes(plate.id);
    await deleter.delete(figures.first);
    expect(await library.figure(figures.first.id), isNull);
    await until(() async => (await marked()).isEmpty);
    expect(await library.spriteBytes(plate.id), isNot(before));
    expect(remover.calls, 2);
  });

  test('a failed refresh stays marked and the backfill repaints it', () async {
    final (drawing, figures, plate) = await drawingWithPlate();
    remover.failing = true;
    await deleter.delete(figures.first);
    // The refresh failed in the background: the drawing stays marked.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await marked(), {drawing.id});
    final stale = await library.spriteBytes(plate.id);

    // The next start: the backfill paints it although the plate exists.
    remover.failing = false;
    final backfill = PlateBackfill(library, BackgroundPlates(library, remover),
        marks: library.plateRefreshMarks);
    expect(await backfill.run(), 1);
    expect(await marked(), isEmpty);
    expect(await library.spriteBytes(plate.id), isNot(stale));
  });

  test('a plate is deleted without a mark or a refresh', () async {
    final (drawing, _, _) = await drawingWithPlate();
    final chosen = (await plates.makePlate(drawing.id, {
      (await library.figures(drawing: drawing.id)).first.id,
    }))!;
    final calls = remover.calls;
    await deleter.delete(chosen);
    expect(await library.figure(chosen.id), isNull);
    expect(await marked(), isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(remover.calls, calls);
  });

  test('the automatic plate is refused and nothing is marked', () async {
    final (_, _, plate) = await drawingWithPlate();
    await expectLater(deleter.delete(plate), throwsArgumentError);
    expect(await library.figure(plate.id), isNotNull);
    expect(await marked(), isEmpty);
  });

  test('the backfill clears the mark of a deleted drawing', () async {
    final (drawing, _, _) = await drawingWithPlate();
    await library.plateRefreshMarks.mark(drawing.id);
    await library.deleteDrawing(drawing.id);
    final backfill =
        PlateBackfill(library, plates, marks: library.plateRefreshMarks);
    expect(await backfill.run(), 0);
    expect(await marked(), isEmpty);
  });

  group('FilePlateRefreshMarks', () {
    test('keeps marks in a file across instances', () async {
      final files =
          DrawingFiles(() async => Directory('${temp.path}/marks_folder'));
      final first = FilePlateRefreshMarks(files);
      await Future.wait([
        first.mark(const DrawingId('a')),
        first.mark(const DrawingId('b')),
        first.mark(const DrawingId('a')),
      ]);
      final second = FilePlateRefreshMarks(files);
      expect(
          await second.marked(), {const DrawingId('a'), const DrawingId('b')});
      await second.clear(const DrawingId('a'));
      expect(await first.marked(), {const DrawingId('b')});
      await second.clear(const DrawingId('b'));
      expect(await (await files.plateRefreshMarks()).exists(), isFalse);
    });

    test('a failed write fails only its own call', () async {
      // While the folder is a file, writing the marks fails.
      final blocker = File('${temp.path}/not_a_folder')..writeAsStringSync('x');
      final marks = FilePlateRefreshMarks(
          DrawingFiles(() async => Directory(blocker.path)));
      await expectLater(marks.mark(const DrawingId('a')), throwsA(anything));
      blocker.deleteSync();
      await marks.mark(const DrawingId('b'));
      expect(await marks.marked(), {const DrawingId('b')});
    });
  });
}
