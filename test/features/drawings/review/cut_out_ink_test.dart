// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/data/model/efficient_sam_figure_model.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../support/masks.dart';

// The image work of the cut-out fix (plan cut-out-fix) with OpenCV on a drawn test picture, and
// the model adapter's input and output conversions.

/// White paper with a filled dark body (40–60 × 30–60), a thin leg below it (49–51 × 60–80) and a
/// separate scribble far away (85–95 × 85–90), as a PNG working image.
ReviewImage _picture() {
  final mat =
      cv.Mat.fromScalar(100, 100, cv.MatType.CV_8UC3, cv.Scalar.all(250));
  cv.rectangle(mat, cv.Rect(40, 30, 20, 30), cv.Scalar.all(30), thickness: -1);
  cv.rectangle(mat, cv.Rect(49, 60, 2, 20), cv.Scalar.all(30), thickness: -1);
  cv.rectangle(mat, cv.Rect(85, 85, 10, 5), cv.Scalar.all(30), thickness: -1);
  final (_, png) = cv.imencode('.png', mat);
  mat.dispose();
  return ReviewImage(width: 100, height: 100, bytes: png);
}

void main() {
  test('growWithInk adds the ink pieces a mask touches inside its box', () {
    final image = _picture();
    final body = rect(100, 100, 40, 30, 60, 60);
    final grown = growWithInkSync(image, [
      body,
      null
    ], [
      NormRect(0.38, 0.28, 0.62, 0.82),
      NormRect(0.0, 0.0, 0.1, 0.1),
    ]);
    expect(grown[1], isNull);
    expect(grown[0]!.isSet(50, 75), isTrue, reason: 'the leg came back');
    expect(grown[0]!.isSet(90, 87), isFalse, reason: 'the scribble is far');

    // A box that leaves the leg out: the leg's piece lies mostly outside, it stays out.
    final boxed =
        growWithInkSync(image, [body], [NormRect(0.38, 0.28, 0.62, 0.62)])
            .single!;
    expect(boxed.isSet(50, 75), isFalse);
  });

  test('trimToInk drops paper; fillHoles fills a ring', () {
    final image = _picture();
    final wide = rect(100, 100, 20, 20, 80, 85);
    final trimmed = trimToInkSync(image, [wide]).single;
    expect(trimmed.isSet(50, 45), isTrue);
    expect(trimmed.isSet(25, 25), isFalse, reason: 'paper far from ink');

    final ring = rect(100, 100, 10, 10, 30, 30);
    for (var y = 15; y < 25; y++) {
      for (var x = 15; x < 25; x++) {
        ring.pixels[y * 100 + x] = 0;
      }
    }
    expect(fillHolesSync(ring).isSet(20, 20), isTrue);
  });

  test('the encoder gets planar RGB in 0..1', () {
    final mat =
        cv.Mat.fromScalar(2, 3, cv.MatType.CV_8UC3, cv.Scalar(255, 0, 51));
    final (_, png) = cv.imencode('.png', mat);
    mat.dispose();
    final (rgb, w, h) = planarRgbSync(png);
    expect((w, h), (3, 2));
    // OpenCV's scalar is BGR: blue 255, green 0, red 51.
    expect(rgb.sublist(0, 6), everyElement(closeTo(0.2, 1e-6)));
    expect(rgb.sublist(6, 12), everyElement(0));
    expect(rgb.sublist(12, 18), everyElement(1));
  });

  test('the decoder\'s best mask by its predicted IoU, logits at least 0', () {
    // Three 2 × 2 masks; the second has the best IoU.
    final logits = Float32List.fromList([1, 1, 1, 1, -1, 0, 2, -3, 5, 5, 5, 5]);
    final mask = maskFromLogits(logits, [0.2, 0.9, 0.5], 2, 2)!;
    expect(mask.pixels, [0, 255, 255, 0]);
    expect(maskFromLogits([-1.0, -2.0, -1.0, -1.0], [0.5], 2, 2), isNull);
    expect(() => maskFromLogits([1.0], [0.5], 2, 2), throwsStateError);
    expect(maskFromLogits(<Object?>[0.0, -1.0, -1.0, -1.0], [1.0], 2, 2),
        isA<Mask>());
  });
}
