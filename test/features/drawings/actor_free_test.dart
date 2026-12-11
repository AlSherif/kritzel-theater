// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/data/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../fixtures/drawings/synthetic.dart';

const _paper = ui.Color(0xFFFBF6EA);

/// A plain-paper sheet with a big red disc (≈ 6 % of the sheet), a small blue square
/// (≈ 0.5 %) and a green triangle (scenery), in this order.
Future<SyntheticSheet> plainSheet() => renderSheet(
      'plain',
      1000,
      700,
      [
        SheetItem(
            'disc',
            (c) => c.drawCircle(const ui.Offset(260, 330), 150,
                ui.Paint()..color = const ui.Color(0xFFD83A3A))),
        SheetItem(
            'square',
            (c) => c.drawRect(const ui.Rect.fromLTWH(560, 420, 60, 60),
                ui.Paint()..color = const ui.Color(0xFF2E5CC8))),
        SheetItem(
            'triangle',
            (c) => c.drawPath(
                ui.Path()
                  ..addPolygon(const [
                    ui.Offset(800, 600),
                    ui.Offset(900, 600),
                    ui.Offset(850, 380),
                  ], true),
                ui.Paint()..color = const ui.Color(0xFF3C9A48))),
      ],
      texture: false,
    );

/// The figure's box in the sheet and its mask PNG of the box size.
ActorCutout cutout(Mask mask) {
  final b = mask.bounds!;
  final box = PixelBox(x: b.x, y: b.y, width: b.width, height: b.height);
  final pixels = Uint8List(b.width * b.height);
  for (var y = 0; y < b.height; y++) {
    for (var x = 0; x < b.width; x++) {
      pixels[y * b.width + x] = mask.pixels[(b.y + y) * mask.width + b.x + x];
    }
  }
  final mat = cv.Mat.zeros(b.height, b.width, cv.MatType.CV_8UC1);
  mat.data.setAll(0, pixels);
  return (box: box, maskPng: cv.imencode('.png', mat).$2);
}

/// Mean and largest per-pixel distance (max over BGR channels) to the paper colour, over the
/// pixels set in [mask].
(double, int) distanceToPaper(Uint8List bgr, Mask mask) {
  final paper = [_paper.b * 255, _paper.g * 255, _paper.r * 255];
  var sum = 0.0, largest = 0, count = 0;
  for (var i = 0; i < mask.pixels.length; i++) {
    if (mask.pixels[i] == 0) continue;
    var d = 0;
    for (var c = 0; c < 3; c++) {
      d = math.max(d, (bgr[i * 3 + c] - paper[c]).abs().round());
    }
    sum += d;
    largest = math.max(largest, d);
    count++;
  }
  return (sum / count, largest);
}

class CountingRemover implements ActorRemover {
  int calls = 0;
  List<ActorCutout> last = const [];

  /// Runs during the first call (to change the figures meanwhile).
  Future<void> Function()? during;

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    calls++;
    last = actors;
    final hook = during;
    during = null;
    await hook?.call();
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, calls]);
  }
}

Future<InspectedDrawing> fakeInspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnailPng: Uint8List.fromList([7]));

void main() {
  group('removeActorsMat (fill from the surroundings)', () {
    late SyntheticSheet sheet;
    late cv.Mat image;
    late List<ActorCutout> actors;
    late Uint8List result;
    late Uint8List band;
    late List<HoleFill> fills;

    setUpAll(() async {
      sheet = await plainSheet();
      image = cv.imdecode(sheet.png, cv.IMREAD_COLOR);
      actors = [cutout(sheet.figures[0].mask), cutout(sheet.figures[1].mask)];
      final mask = actorMask(sheet.width, sheet.height, actors);
      final watch = Stopwatch()..start();
      result = Uint8List.fromList(
          removeActorsMat(image, mask, report: (f) => fills = f).data);
      // ignore: avoid_print
      print('removeActorsMat: ${watch.elapsedMilliseconds} ms');
      final kernel = cv.getStructuringElement(cv.MORPH_ELLIPSE,
          (2 * actorMaskDilation + 1, 2 * actorMaskDilation + 1));
      band = Uint8List.fromList(cv.dilate(mask, kernel).data);
    });

    test('the big hole is filled from the paper around it', () {
      expect(fills, [HoleFill.exemplar, HoleFill.exemplar]);
      final (mean, largest) = distanceToPaper(result, sheet.figures[0].mask);
      expect(mean, lessThan(4), reason: 'largest $largest');
      expect(largest, lessThan(40));
    });

    test('the small hole is filled with the paper around it', () {
      final (mean, largest) = distanceToPaper(result, sheet.figures[1].mask);
      expect(mean, lessThan(6), reason: 'largest $largest');
    });

    test('pixels outside the dilated band are unchanged, scenery included', () {
      final source = Uint8List.fromList(image.data);
      var changed = 0;
      for (var i = 0; i < band.length; i++) {
        if (band[i] != 0) continue;
        for (var c = 0; c < 3; c++) {
          if (source[i * 3 + c] != result[i * 3 + c]) changed++;
        }
      }
      expect(changed, 0);
      final (treeMean, _) = distanceToPaper(result, sheet.figures[2].mask);
      expect(treeMean, greaterThan(60), reason: 'the scenery stays');
    });

    test('no actors leave the image as it is', () {
      final empty = cv.Mat.zeros(sheet.height, sheet.width, cv.MatType.CV_8UC1);
      expect(removeActorsMat(image, empty).data, image.data);
    });

    test('runs on JPEG bytes through the port and keeps the size', () async {
      final jpeg =
          await const OpenCvActorRemover().removeActors(sheet.jpeg, actors);
      final decoded = cv.imdecode(jpeg, cv.IMREAD_COLOR);
      expect((decoded.cols, decoded.rows), (sheet.width, sheet.height));
      final (mean, _) = distanceToPaper(
          Uint8List.fromList(decoded.data), sheet.figures[0].mask);
      expect(mean, lessThan(6));
    });

    test('a mask of the wrong size is rejected', () {
      final (:box, :maskPng) = actors.first;
      final wrong = PixelBox(
          x: box.x, y: box.y, width: box.width + 1, height: box.height);
      expect(
          () => actorMask(
              sheet.width, sheet.height, [(box: wrong, maskPng: maskPng)]),
          throwsArgumentError);
    });
  });

  group('ActorFreeBackdrops', () {
    late Directory temp;
    late DriftDrawingLibrary library;
    late CountingRemover remover;
    late ActorFreeBackdrops backdrops;
    var tick = 0;

    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('actor_free_test');
      library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')),
        inspect: fakeInspect,
        clock: () => DateTime.utc(2026, 12, 9).add(Duration(seconds: tick++)),
      );
      remover = CountingRemover();
      backdrops = ActorFreeBackdrops(library, remover);
    });

    tearDown(() async {
      await library.close();
      await temp.delete(recursive: true);
    });

    FigureDraft draft(SuggestedRole role, {FigureId? id, int x = 10}) =>
        FigureDraft(
          id: id,
          spritePng: Uint8List.fromList([1]),
          maskPng: Uint8List.fromList([x]),
          box: PixelBox(x: x, y: 10, width: 20, height: 30),
          role: role,
        );

    Future<Drawing> scanned() =>
        library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]));

    test('is null without characters or props, and for unknown drawings',
        () async {
      final drawing = await scanned();
      await library.saveFigures(drawing.id, [draft(SuggestedRole.scenery)]);
      expect(await backdrops.forDrawing(drawing.id), isNull);
      expect(await backdrops.forDrawing(const DrawingId('nope')), isNull);
      expect(remover.calls, 0);
    });

    test('paints out characters and props, made once and then reused',
        () async {
      final drawing = await scanned();
      await library.saveFigures(drawing.id, [
        draft(SuggestedRole.actor, x: 10),
        draft(SuggestedRole.prop, x: 40),
        draft(SuggestedRole.scenery, x: 70),
      ]);
      final results = await Future.wait(
          [backdrops.forDrawing(drawing.id), backdrops.forDrawing(drawing.id)]);
      expect(remover.calls, 1);
      expect(results[0]!.id, results[1]!.id);
      expect(results[0]!.origin, WithoutActors(drawing.id));
      expect([for (final a in remover.last) a.box.x], [10, 40]);
      expect((await backdrops.forDrawing(drawing.id))!.id, results[0]!.id);
      expect(remover.calls, 1);
      expect((await backdrops.existing(drawing.id))!.id, results[0]!.id);
      // An actor-free drawing has no actor-free version of its own.
      expect(await backdrops.forDrawing(results[0]!.id), isNull);
    });

    test('is made anew after the figures were saved again', () async {
      final drawing = await scanned();
      final [actor] =
          await library.saveFigures(drawing.id, [draft(SuggestedRole.actor)]);
      final first = await backdrops.forDrawing(drawing.id);
      await library.saveFigures(
          drawing.id, [draft(SuggestedRole.actor, id: actor.id, x: 12)]);
      expect(await library.drawing(first!.id), isNull);
      expect(await backdrops.existing(drawing.id), isNull);
      final second = await backdrops.forDrawing(drawing.id);
      expect(second!.id, isNot(first.id));
      expect(remover.calls, 2);
      expect(remover.last.single.box.x, 12);
    });

    test('is made anew when a figure becomes or stops being an actor',
        () async {
      final drawing = await scanned();
      final [actor, tree] = await library.saveFigures(drawing.id,
          [draft(SuggestedRole.actor), draft(SuggestedRole.scenery, x: 50)]);
      final first = await backdrops.forDrawing(drawing.id);
      await library.updateFigure(actor.id, name: 'Lotte');
      expect((await backdrops.existing(drawing.id))!.id, first!.id);
      await library.updateFigure(actor.id, role: SuggestedRole.prop);
      expect((await backdrops.existing(drawing.id))!.id, first.id,
          reason: 'a prop is still an actor');
      await library.updateFigure(tree.id, role: SuggestedRole.actor);
      expect(await backdrops.existing(drawing.id), isNull);
      await backdrops.forDrawing(drawing.id);
      expect(remover.last, hasLength(2));
    });

    test('is made again when the figures change while it is being made',
        () async {
      final drawing = await scanned();
      final [actor] =
          await library.saveFigures(drawing.id, [draft(SuggestedRole.actor)]);
      remover.during = () => library.saveFigures(
          drawing.id, [draft(SuggestedRole.actor, id: actor.id, x: 15)]);
      final made = await backdrops.forDrawing(drawing.id);
      expect(remover.calls, 2);
      expect(remover.last.single.box.x, 15);
      expect((await backdrops.existing(drawing.id))!.id, made!.id);
    });

    test('goes with its source', () async {
      final drawing = await scanned();
      await library.saveFigures(drawing.id, [draft(SuggestedRole.actor)]);
      final derived = await backdrops.forDrawing(drawing.id);
      await library.deleteDrawing(drawing.id);
      expect(await library.drawing(derived!.id), isNull);
    });
  });
}
