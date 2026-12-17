// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

/// Colours (RGB) the outlines cycle through.
const _palette = [
  (230, 25, 75),
  (60, 180, 75),
  (0, 130, 200),
  (245, 130, 48),
  (145, 30, 180),
  (70, 240, 240),
  (240, 50, 230),
  (0, 0, 128),
];

/// [drawing] with each candidate's outline drawn over it in its own colour (a doubled line
/// width for candidates from a split), as PNG, at most [maxLongSide] px. For judging
/// segmentation results by eye (test artifacts and integration screenshots).
Uint8List candidateOutlines(Uint8List drawing, List<Candidate> candidates,
    {int maxLongSide = 1400}) {
  final image = cv.imdecode(drawing, cv.IMREAD_COLOR);
  final thickness =
      (image.cols > image.rows ? image.cols : image.rows) ~/ 300 + 2;
  for (var i = 0; i < candidates.length; i++) {
    final c = candidates[i];
    final mask = cv.Mat.zeros(c.box.height, c.box.width, cv.MatType.CV_8UC1);
    mask.data.setAll(0, c.mask.pixels);
    final (contours, _) =
        cv.findContours(mask, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_NONE);
    final (r, g, b) = _palette[i % _palette.length];
    cv.drawContours(image, contours, -1,
        cv.Scalar(b.toDouble(), g.toDouble(), r.toDouble()),
        thickness: c.fromSplit ? thickness * 2 : thickness,
        offset: cv.Point(c.box.x, c.box.y));
  }
  final long = image.cols > image.rows ? image.cols : image.rows;
  final out = long > maxLongSide
      ? cv.resize(image,
          (image.cols * maxLongSide ~/ long, image.rows * maxLongSide ~/ long),
          interpolation: cv.INTER_AREA)
      : image;
  final (_, png) = cv.imencode('.png', out);
  return png;
}
