// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/scanning/data/imaging/opencv_paper.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../support/test_photos.dart';
import '../../../support/synthetic_photo.dart';

/// Paper finding and straightening with the real OpenCV (built from source by the dartcv4 hook
/// for the test host).
void main() {
  /// Largest distance between found and true corners, as a share of the photo's long side.
  double cornerError(PaperCorners found, PaperCorners truth, int longSide) {
    var worst = 0.0;
    for (var i = 0; i < 4; i++) {
      worst = math.max(worst, found.asList[i].distanceTo(truth.asList[i]));
    }
    return worst / longSide;
  }

  group('findPaper on synthetic photos', () {
    testWidgets('finds a tilted sheet on a table within 2 %', (tester) async {
      final photo = (await tester.runAsync(syntheticPhoto))!;
      final detection = findPaperSync(photo.jpeg);
      expect(detection.found, isTrue);
      expect((detection.width, detection.height), (1600, 1200));
      expect(
          cornerError(detection.corners, photo.corners, 1600), lessThan(0.02));
      expect(cv.imdecode(detection.preview, cv.IMREAD_COLOR).cols, 1600);
    });

    testWidgets('finds a sheet in strong perspective within 2 %',
        (tester) async {
      const corners = [
        PaperPoint(500, 150),
        PaperPoint(1150, 170),
        PaperPoint(1450, 1100),
        PaperPoint(150, 1060),
      ];
      final photo =
          (await tester.runAsync(() => syntheticPhoto(corners: corners)))!;
      final detection = findPaperSync(photo.jpeg);
      expect(detection.found, isTrue);
      expect(
          cornerError(detection.corners, photo.corners, 1600), lessThan(0.02));
    });

    test('a photo without paper falls back to the inset', () {
      final table = cv.Mat.fromScalar(
          900, 1200, cv.MatType.CV_8UC3, cv.Scalar(60, 90, 125));
      final (_, jpeg) = cv.imencode('.jpg', table);
      final detection = findPaperSync(jpeg);
      expect(detection.found, isFalse);
      expect(detection.corners, PaperCorners.inset(1200, 900));
    });

    test('bytes that are not an image are refused', () {
      expect(() => findPaperSync(Uint8List.fromList([1, 2, 3])),
          throwsArgumentError);
    });
  });

  group('straighten', () {
    testWidgets('makes a rectangle with the sheet\'s aspect, paper near-white',
        (tester) async {
      final photo = (await tester.runAsync(syntheticPhoto))!;
      final jpeg = straightenSync(photo.jpeg, photo.corners);
      expect(jpeg.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
      final image = cv.imdecode(jpeg, cv.IMREAD_COLOR);
      final expected = photo.corners.straightenedSize();
      expect((image.cols, image.rows), (expected.width, expected.height));
      expect(image.cols / image.rows, closeTo(1000 / 800, 0.06));
      // The paper's corner region is bright after flattening.
      final corner = cv.mean(image.region(cv.Rect(8, 8, 40, 40)));
      expect(corner.val1, greaterThan(200));
    });

    testWidgets('caps the long side at 2048 px', (tester) async {
      const corners = [
        PaperPoint(100, 100),
        PaperPoint(3900, 120),
        PaperPoint(3880, 2900),
        PaperPoint(110, 2880),
      ];
      final photo = (await tester.runAsync(
          () => syntheticPhoto(corners: corners, width: 4000, height: 3000)))!;
      final image = cv.imdecode(
          straightenSync(photo.jpeg, photo.corners), cv.IMREAD_COLOR);
      expect(math.max(image.cols, image.rows), 2048);
    });

    testWidgets('turning swaps width and height', (tester) async {
      final photo = (await tester.runAsync(syntheticPhoto))!;
      final upright = cv.imdecode(
          straightenSync(photo.jpeg, photo.corners), cv.IMREAD_COLOR);
      final turned = cv.imdecode(
          straightenSync(photo.jpeg, photo.corners.rotatedClockwise()),
          cv.IMREAD_COLOR);
      expect((turned.cols, turned.rows), (upright.rows, upright.cols));
    });

    test('a large painted area keeps its colour; uneven light is evened out',
        () {
      // A white sheet lit from the left (darker to the right) with a large red patch.
      final sheet = cv.Mat.fromScalar(
          600, 800, cv.MatType.CV_8UC3, cv.Scalar(235, 235, 235));
      for (var x = 0; x < 800; x += 8) {
        final shade = (235 - x * 0.12).round().toDouble();
        cv.rectangle(
            sheet, cv.Rect(x, 0, 8, 600), cv.Scalar(shade, shade, shade),
            thickness: -1);
      }
      cv.rectangle(sheet, cv.Rect(250, 150, 300, 300), cv.Scalar(40, 40, 170),
          thickness: -1);
      final (_, jpeg) = cv.imencode('.png', sheet);
      final out = cv.imdecode(
          straightenSync(jpeg, PaperCorners.inset(800, 600, inset: 0)),
          cv.IMREAD_COLOR);
      final patch = cv.mean(out.region(cv.Rect(350, 250, 100, 100)));
      expect(patch.val1, lessThan(120),
          reason: 'blue channel of the red patch');
      expect(patch.val3, greaterThan(140), reason: 'red channel stays red');
      final left = cv.mean(out.region(cv.Rect(20, 20, 60, 60))).val1;
      final right = cv.mean(out.region(cv.Rect(720, 20, 60, 60))).val1;
      expect((left - right).abs(), lessThan(25),
          reason: 'paper brightness evened out ($left vs $right)');
    });

    test('a non-convex quad is refused', () {
      final (_, jpeg) = cv.imencode('.jpg',
          cv.Mat.fromScalar(100, 100, cv.MatType.CV_8UC3, cv.Scalar(255)));
      expect(
          () => straightenSync(
              jpeg,
              const PaperCorners(PaperPoint(0, 0), PaperPoint(90, 90),
                  PaperPoint(90, 0), PaperPoint(0, 90))),
          throwsArgumentError);
    });
  });

  group(
      'test photos (test/fixtures/drawings/photos, expectations in README.md)',
      () {
    Uint8List read(String name) =>
        File('$photosDir/$name.jpg').readAsBytesSync();

    test(
        'painted-elephant-with-balloons: the sheet is found where the table shows',
        () {
      final detection = findPaperSync(read('painted-elephant-with-balloons'));
      expect(detection.found, isTrue);
      final share =
          detection.corners.area / (detection.width * detection.height);
      expect(share, inInclusiveRange(0.4, 0.95));
      expect(detection.corners.isInside(detection.width, detection.height),
          isTrue);
    });

    // Measured criterion (README.md, expected.json): every corner within 3 % of the photo's long
    // side of the ground truth; full-frame sheets within 4 % with the inset fallback. Known gaps
    // (README.md, "Results", with their numbers) are held to their measured error plus one point
    // of the long side, so a gap can't quietly get worse.
    const cornerGaps = <String, (double, String)>{
      // The paper finder's quad misses the made-up sheet; causes not analysed (plan
      // replace-real-drawings: measured, recorded as gaps, no app change).
      'painted-elephant-with-balloons': (
        0.068,
        '6.8 %, curled corner, sheet leaves the frame'
      ),
      'snail-garden-watercolour': (0.175, '17.5 %, a quad off the sheet'),
      'pony-under-a-rainbow': (0.064, '6.4 %, sheet on a carpet'),
      'street-with-cars-sideways': (
        0.13,
        '13.0 %, a full-frame sheet where a quad is found'
      ),
      'kite-over-the-meadow': (
        0.034,
        '3.4 %, a full-frame sheet where a quad is found, not the inset'
      ),
      'beach-day': (0.385, '38.5 %, a quad off the sheet'),
    };
    for (final truth in loadTruth()) {
      final gap = onCommittedPhotos ? cornerGaps[truth.name] : null;
      test(
          '${truth.name}: corners within ${truth.fullFrame ? 4 : 3} % of the '
          'ground truth${gap == null ? '' : ' (known gap, held to its measure)'}',
          () {
        final detection = findPaperSync(truth.photo);
        final expected = PaperCorners.fromList([
          for (final c in truth.corners)
            PaperPoint(
                c.x * (detection.width - 1), c.y * (detection.height - 1))
        ]);
        final longSide = math.max(detection.width, detection.height);
        final error = cornerError(detection.corners, expected, longSide);
        // ignore: avoid_print
        print('${truth.name}: corner error '
            '${(error * 100).toStringAsFixed(1)} %'
            '${detection.found ? '' : ' (inset)'}'
            '${gap == null ? '' : '; known gap: ${gap.$2}'}');
        expect(detection.corners.isInside(detection.width, detection.height),
            isTrue);
        if (gap != null) {
          expect(error, lessThanOrEqualTo(gap.$1 + 0.01),
              reason: 'known gap ${gap.$2}: no worse than measured');
          return;
        }
        expect(error, lessThan(truth.fullFrame ? 0.04 : 0.03));
        if (truth.fullFrame) {
          expect(detection.found, isFalse);
          expect(detection.corners,
              PaperCorners.inset(detection.width, detection.height));
        } else {
          expect(detection.found, isTrue);
        }
      });
    }

    for (final truth in loadTruth().where((t) => t.quarterTurns.isOdd)) {
      test('${truth.name}: the turn step stands the sideways drawing upright',
          () {
        final photo = truth.photo;
        final detection = findPaperSync(photo);
        // "Up" is the photo's right side (one tap on "Turn", a quarter counter-clockwise) or its
        // left side (three taps). The upright drawing swaps the photo's orientation.
        var turned = detection.corners;
        for (var i = 0; i < truth.quarterTurns; i++) {
          turned = turned.rotatedCounterClockwise();
        }
        final image =
            cv.imdecode(straightenSync(photo, turned), cv.IMREAD_COLOR);
        final photoLandscape = detection.width > detection.height;
        expect(image.cols > image.rows, !photoLandscape);
        expect(math.max(image.cols, image.rows), lessThanOrEqualTo(2048));
      });
    }
  });
}
