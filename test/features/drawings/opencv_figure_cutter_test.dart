// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/data/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/domain/review.dart';
import 'package:kritzel_theater/features/drawings/domain/review_ports.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../fixtures/drawings/synthetic.dart';
import '../../support/masks.dart';

double iou(Mask a, Mask b) {
  final both = a.overlap(b);
  return both / (a.area + b.area - both);
}

Mask dilated(Mask mask, int by) {
  final mat = cv.Mat.zeros(mask.height, mask.width, cv.MatType.CV_8UC1);
  mat.data.setAll(0, mask.pixels);
  final kernel =
      cv.getStructuringElement(cv.MORPH_ELLIPSE, (2 * by + 1, 2 * by + 1));
  return Mask(
      mask.width, mask.height, Uint8List.fromList(cv.dilate(mat, kernel).data));
}

void main() {
  late List<SyntheticSheet> sheets;

  setUpAll(() async {
    sheets = [
      ...await separateSheets(),
      ...await noisySheets(),
      ...await touchingSheets(count: 4)
    ];
  });

  group('refineEdge (GrabCut)', () {
    test(
        'a mask dilated by 6 px refines back to IoU ≥ 0.9 with the true mask '
        '(separate, noisy and touching sheets)', () {
      final results = <String>[];
      var refined = 0;
      for (final sheet in sheets) {
        final image = prepareSync(sheet.jpeg, maxLongSide: 4096);
        expect((image.width, image.height), (sheet.width, sheet.height));
        for (final figure in sheet.figures) {
          final rough = dilated(figure.mask, 6);
          final result = refineEdgeSync(image, rough);
          final before = iou(rough, figure.mask),
              after = iou(result, figure.mask);
          results.add('${sheet.name}/${figure.name}: '
              '${before.toStringAsFixed(2)} → ${after.toStringAsFixed(2)} (extra ${result.subtract(figure.mask).area}, missing ${figure.mask.subtract(result).area} px)');
          expect(after, greaterThanOrEqualTo(0.9),
              reason: '${sheet.name}/${figure.name}: $results');
          refined++;
        }
      }
      expect(refined, greaterThan(8));
      // ignore: avoid_print
      print(results.join('\n'));
    });

    test('runs on the port off the UI isolate', () async {
      final sheet = sheets.first;
      const cutter = OpenCvFigureCutter();
      final image = await cutter.prepare(sheet.jpeg, maxLongSide: 4096);
      final figure = sheet.figures.first;
      final result = await cutter.refineEdge(image, dilated(figure.mask, 6));
      expect(iou(result, figure.mask), greaterThanOrEqualTo(0.9));
    });

    test('an empty mask or one covering the whole image comes back unchanged',
        () {
      final image = prepareSync(sheets.first.jpeg, maxLongSide: 256);
      final empty = Mask.empty(image.width, image.height);
      expect(refineEdgeSync(image, empty), same(empty));
      final all =
          rect(image.width, image.height, 0, 0, image.width, image.height);
      expect(refineEdgeSync(image, all), same(all));
    });

    test('a mask of another size is refused', () {
      final image = prepareSync(sheets.first.jpeg, maxLongSide: 256);
      expect(
          () => refineEdgeSync(image, Mask.empty(10, 10)), throwsArgumentError);
    });
  });

  group('prepare', () {
    test('scales the long side down to the working size', () {
      final sheet = sheets.first; // 1400 × 1000
      final image = prepareSync(sheet.jpeg);
      expect((image.width, image.height), (reviewLongSide, 731));
      final decoded = cv.imdecode(image.bytes, cv.IMREAD_COLOR);
      expect((decoded.cols, decoded.rows), (image.width, image.height));
    });

    test('unreadable bytes are refused', () {
      expect(() => prepareSync(Uint8List(0)), throwsArgumentError);
      expect(() => prepareSync(Uint8List.fromList([1, 2, 3])),
          throwsArgumentError);
    });
  });

  group('cutOut and readMask', () {
    test('scale working masks up to the drawing: box, sprite and mask PNG', () {
      final sheet = sheets.first;
      final image = prepareSync(sheet.jpeg);
      final figure = sheet.figures.first;
      final work = placeBoxMask(
          figure.mask.trimmed()!.box, figure.mask.trimmed()!.mask,
          sourceWidth: sheet.width,
          sourceHeight: sheet.height,
          width: image.width,
          height: image.height);
      final cuts =
          cutOutSync(sheet.jpeg, [work, Mask.empty(image.width, image.height)]);
      expect(cuts, hasLength(2));
      expect(cuts[1], isNull);
      final FigureCut cut = cuts[0]!;
      final expected = maskToDrawing(work, sheet.width, sheet.height)!;
      expect(cut.box, expected.box);
      final sprite = cv.imdecode(cut.spritePng, cv.IMREAD_UNCHANGED);
      expect((sprite.cols, sprite.rows, sprite.channels),
          (cut.box.width, cut.box.height, 4));
      expect(cv.split(sprite)[3].data, expected.mask.pixels);
      final mask = readMaskSync(cut.maskPng);
      expect(mask.samePixels(expected.mask), isTrue);
      // Close to the true figure despite the round trip through the working size.
      final placed = placeBoxMask(cut.box, mask,
          sourceWidth: sheet.width,
          sourceHeight: sheet.height,
          width: sheet.width,
          height: sheet.height);
      expect(iou(placed, figure.mask), greaterThan(0.95));
    });

    test('runs on the port off the UI isolate', () async {
      final sheet = sheets.first;
      const cutter = OpenCvFigureCutter();
      final work = rect(100, 72, 10, 10, 30, 40);
      final cuts = await cutter.cutOut(sheet.jpeg, [work]);
      final mask = await cutter.readMask(cuts.single!.maskPng);
      expect(mask.area, greaterThan(0));
      expect((mask.width, mask.height),
          (cuts.single!.box.width, cuts.single!.box.height));
    });

    test('readMask takes a sprite\'s alpha channel', () {
      final sheet = sheets.first;
      final image = prepareSync(sheet.jpeg);
      final cut = cutOutSync(
              sheet.jpeg, [rect(image.width, image.height, 100, 100, 160, 200)])
          .single!;
      expect(readMaskSync(cut.spritePng).samePixels(readMaskSync(cut.maskPng)),
          isTrue);
    });

    test('readMask refuses unreadable bytes', () {
      expect(() => readMaskSync(Uint8List(0)), throwsArgumentError);
    });
  });
}
