// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'opencv_memory.dart';

/// Ink map: block size of the adaptive threshold (share of the long side) and how much darker
/// than its neighbourhood a pixel must be.
const _adaptiveBlockShare = 1 / 30;
const _adaptiveOffset = 12.0;

/// Ink map: saturation (0–255) from which a pixel counts as coloured fill.
const _minSaturation = 55.0;

/// Ink map: grey levels below the paper's brightness from which a pixel counts as dark paint.
const _darkBelowPaper = 90;

/// Specks below this share of the area are removed from the ink map.
const _speckShare = 0.0002;

/// Strokes and paint: darker than the neighbourhood (adaptive threshold), coloured (saturation)
/// or clearly darker than the paper, without specks. Shared by the segmenter, the figure cutter
/// and the measured metadata (`opencv_metadata.dart`, ADR-0014). Every intermediate Mat is
/// disposed at the end; the caller owns the result.
cv.Mat inkMap(
    cv.Mat small, cv.Mat gray, int paperLevel, int area, int longSide) {
  final block = math.max(3, (longSide * _adaptiveBlockShare).round()) | 1;
  final mats = MatScope();
  final keep = mats.track<cv.Mat>;
  try {
    final strokes = keep(cv.adaptiveThreshold(
        gray,
        255,
        cv.ADAPTIVE_THRESH_MEAN_C,
        cv.THRESH_BINARY_INV,
        block,
        _adaptiveOffset));
    final hsv = keep(cv.cvtColor(small, cv.COLOR_BGR2HSV));
    final channels = mats.track(cv.split(hsv));
    final saturation = keep(channels[1]);
    final (_, coloured) =
        cv.threshold(saturation, _minSaturation, 255, cv.THRESH_BINARY);
    keep(coloured);
    final (_, dark) = cv.threshold(gray,
        (paperLevel - _darkBelowPaper).toDouble(), 255, cv.THRESH_BINARY_INV);
    keep(dark);
    final ink = keep(cv.bitwiseOR(keep(cv.bitwiseOR(strokes, coloured)), dark));

    final labelMat = keep(cv.Mat.empty()), stats = keep(cv.Mat.empty());
    final none = keep(cv.Mat.empty());
    final count = cv.connectedComponentsWithStats(
        ink, labelMat, stats, none, 8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
    final keepLabel = Uint8List(count);
    for (var i = 1; i < count; i++) {
      if (stats.at<int>(i, 4) >= _speckShare * area) keepLabel[i] = 255;
    }
    final labels = int32sOf(labelMat);
    final pixels = Uint8List(labels.length);
    for (var p = 0; p < pixels.length; p++) {
      pixels[p] = keepLabel[labels[p]];
    }
    return matFromBytes(pixels, ink.cols, ink.rows);
  } finally {
    mats.dispose();
  }
}
