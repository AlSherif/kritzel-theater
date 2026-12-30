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
import 'package:kritzel_theater/features/drawings/library/domain/figure_deleter.dart';
import 'package:kritzel_theater/features/drawings/rendering/domain/flat_images.dart';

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

/// A renderer nothing here asks to paint (the flat image's stamp reads the library only).
class _NoRenderer implements BackdropRenderer {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Marks that can't be read or written.
class _BrokenMarks implements PlateRefreshMarks {
  @override
  Future<void> mark(DrawingId drawing) async =>
      throw const FileSystemException('full');

  @override
  Future<void> clear(DrawingId drawing) async =>
      throw const FileSystemException('full');

  @override
  Future<Set<DrawingId>> marked() async => throw const FormatException('bad');
}

/// A library that runs [after] once, right after the [at]th read of a cut-out's mask.
class _HookLibrary extends DriftDrawingLibrary {
  _HookLibrary(super.db, super.files, {super.inspect, super.clock});

  int reads = 0;
  int at = -1;
  Future<void> Function()? after;

  @override
  Future<Uint8List?> maskBytes(FigureId id) async {
    final mask = await super.maskBytes(id);
    if (++reads == at) await after!();
    return mask;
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

  test('a delete goes on when the marks can\'t be written', () async {
    final (_, figures, _) = await drawingWithPlate();
    final broken = FigureDeleter(library, plates, _BrokenMarks());
    await broken.delete(figures.first);
    expect(await library.figure(figures.first.id), isNull);
    await until(() async => remover.calls == 2);
  });

  test('the backfill makes missing plates when the marks can\'t be read',
      () async {
    final drawing =
        await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]));
    final backfill = PlateBackfill(library, plates, marks: _BrokenMarks());
    expect(await backfill.run(), 1);
    expect(
        (await library.figures(drawing: drawing.id, withPlates: true))
            .where((f) => f.isAutomaticPlate),
        hasLength(1));
  });

  test(
      'a refresh joined after its run read the cut-outs for the last check '
      'is checked once more and painted again', () async {
    final hooked = _HookLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => Directory('${temp.path}/hooked')),
      inspect: fakeInspect,
      clock: () => DateTime.utc(2026, 12, 20).add(Duration(seconds: tick++)),
    );
    addTearDown(hooked.close);
    final hookedPlates = BackgroundPlates(hooked, remover);
    final drawing =
        await hooked.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]));
    final cut = await hooked.saveFigures(drawing.id, [draft(10), draft(40)]);
    Future<Figure?>? joined;
    // Two cut-outs: mask reads 1–4 are the paint's, 5 and 6 the check after storing. The
    // delete lands just after the check read them, and the caller joins the run.
    hooked
      ..reads = 0
      ..at = 6
      ..after = () async {
        await hooked.deleteFigure(cut.first.id);
        joined = hookedPlates.refresh(drawing.id);
      };
    await hookedPlates.refresh(drawing.id);
    await joined;
    expect(remover.calls, 2, reason: 'painted again without the deleted one');
    final plate = (await hooked.figures(drawing: drawing.id, withPlates: true))
        .singleWhere((f) => f.isAutomaticPlate);
    expect(await hooked.spriteBytes(plate.id), [0xFF, 0xD8, 0xFF, 2]);
  });

  // ADR-0034: a figure put back or deleted shows again on every plate that had painted it out.
  group('plates made on request', () {
    test(
        'one that named the figure is painted again under its id and names '
        'it no longer; one that did not is untouched', () async {
      final (drawing, figures, _) = await drawingWithPlate();
      final [first, second] = figures;
      final withFirst = (await plates.makePlate(drawing.id, {first.id}))!;
      final withSecond = (await plates.makePlate(drawing.id, {second.id}))!;
      final firstBefore = await library.spriteBytes(withFirst.id);
      final secondBefore = await library.spriteBytes(withSecond.id);

      await deleter.putBackIntoBackground(first);
      await until(() async => (await marked()).isEmpty);

      final again = (await library.figure(withFirst.id))!;
      expect(again.id, withFirst.id, reason: 'the same plate, in place');
      expect(again.plate, ChosenRemoved(const {}));
      // Nothing is painted out of it any more: it shows the whole drawing.
      expect(await library.spriteBytes(withFirst.id),
          await library.drawingBytes(drawing.id));
      expect(await library.spriteBytes(withFirst.id), isNot(firstBefore));
      final other = (await library.figure(withSecond.id))!;
      expect(other.plate, ChosenRemoved({second.id}));
      expect(await library.spriteBytes(withSecond.id), secondBefore);
    });

    test('one that named two figures keeps the other painted out', () async {
      final drawing =
          await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]));
      final [a, b, _] = await library
          .saveFigures(drawing.id, [draft(10), draft(40), draft(70)]);
      await plates.refresh(drawing.id);
      final plate = (await plates.makePlate(drawing.id, {a.id, b.id}))!;
      final before = await library.spriteBytes(plate.id);

      await deleter.delete(a);
      await until(() async => (await marked()).isEmpty);

      expect((await library.figure(plate.id))!.plate, ChosenRemoved({b.id}));
      expect(await library.spriteBytes(plate.id), isNot(before));
      expect(await library.spriteBytes(plate.id),
          isNot(await library.drawingBytes(drawing.id)),
          reason: 'the other figure is still painted out');
    });

    test('a failed repaint stays marked and the backfill redoes it', () async {
      final (drawing, figures, _) = await drawingWithPlate();
      final chosen = (await plates.makePlate(drawing.id, {figures.first.id}))!;
      remover.failing = true;
      await deleter.delete(figures.first);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await marked(), {drawing.id});
      expect((await library.figure(chosen.id))!.plate,
          ChosenRemoved({figures.first.id}),
          reason: 'not painted again yet');

      // The next start.
      remover.failing = false;
      final backfill = PlateBackfill(
          library, BackgroundPlates(library, remover),
          marks: library.plateRefreshMarks);
      expect(await backfill.run(), 2, reason: 'the automatic plate and this');
      expect(await marked(), isEmpty);
      expect((await library.figure(chosen.id))!.plate, ChosenRemoved(const {}));
    });

    test(
        'a stage set\'s flat image of the picture is painted again: its '
        'stamp changes with the plate', () async {
      // What `stories` keys a screen's flat image by (`FlatPainter.stamp`): equal stamps keep
      // the stored flat, a new one paints it again.
      final (drawing, figures, _) = await drawingWithPlate();
      final chosen = (await plates.makePlate(drawing.id, {figures.first.id}))!;
      final flats = FlatImages(library, _NoRenderer());
      final before = await flats.stamp(plate: chosen.id, figures: const []);
      expect(await flats.stamp(plate: chosen.id, figures: const []), before);

      await deleter.putBackIntoBackground(figures.first);
      await until(() async => (await marked()).isEmpty);

      expect(await flats.stamp(plate: chosen.id, figures: const []),
          isNot(before));
    });

    test(
        'a figure removed without a mark (the review\'s save, the app closed '
        'before the repaint): the backfill repaints the plate (code review)',
        () async {
      final (drawing, figures, _) = await drawingWithPlate();
      final chosen = (await plates.makePlate(drawing.id, {figures.first.id}))!;
      // Gone behind the deleter's back: no mark, no repaint.
      await library.deleteFigure(figures.first.id);
      expect(await marked(), isEmpty);
      final backfill = PlateBackfill(
          library, BackgroundPlates(library, remover),
          marks: library.plateRefreshMarks);
      expect(await backfill.run(), greaterThanOrEqualTo(1));
      expect((await library.figure(chosen.id))!.plate, ChosenRemoved(const {}));
      // Nothing left to do at the next start.
      final calls = remover.calls;
      expect(await backfill.run(), 0);
      expect(remover.calls, calls);
    });

    test('forgetGone leaves plates alone while their figures are there',
        () async {
      final (drawing, figures, _) = await drawingWithPlate();
      final chosen = (await plates.makePlate(drawing.id, {figures.first.id}))!;
      final before = await library.spriteBytes(chosen.id);
      expect(await plates.forgetGone(drawing.id), isEmpty);
      expect(await library.spriteBytes(chosen.id), before);
      expect(await plates.forgetGone(const DrawingId('unknown')), isEmpty);
    });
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

    test('a damaged file still gives its ids', () async {
      final files = DrawingFiles(() async => Directory('${temp.path}/damaged'));
      final file = await files.plateRefreshMarks();
      await file.parent.create(recursive: true);
      await file.writeAsBytes([...'a\n'.codeUnits, 0xFF, 0xFE, 10]);
      final marks = FilePlateRefreshMarks(files);
      expect(await marks.marked(), contains(const DrawingId('a')));
      await marks.clear(const DrawingId('a'));
      expect(await marks.marked(), isNot(contains(const DrawingId('a'))));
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
