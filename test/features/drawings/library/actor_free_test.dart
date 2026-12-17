// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_memory.dart';
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../fixtures/drawings/synthetic.dart';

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
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7]));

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
      result = bytesOf(removeActorsMat(image, mask, report: (f) => fills = f));
      // ignore: avoid_print
      print('removeActorsMat: ${watch.elapsedMilliseconds} ms');
      final kernel = cv.getStructuringElement(cv.MORPH_ELLIPSE,
          (2 * actorMaskDilation + 1, 2 * actorMaskDilation + 1));
      band = bytesOf(cv.dilate(mask, kernel));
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
      expect(bytesOf(removeActorsMat(image, empty)), bytesOf(image));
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
}
