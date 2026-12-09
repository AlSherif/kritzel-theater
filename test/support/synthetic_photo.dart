// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:kritzel_theater/app/demo/crayon.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

/// A synthetic photo of a drawing: a demo drawing on a paper sheet, put in perspective on a
/// darker wooden table with a soft shadow. Shared by the unit and integration tests.
typedef SyntheticPhoto = ({Uint8List jpeg, PaperCorners corners});

/// The sheet's corners in the photo, clockwise from the drawing's top left.
const tiltedSheet = [
  PaperPoint(310, 180),
  PaperPoint(1290, 240),
  PaperPoint(1220, 1050),
  PaperPoint(250, 990),
];

/// Renders the photo ([width] × [height]) with the sheet at [corners]: the demo owl, or
/// [sheet] (an encoded image of a whole sheet) if given. Uses `dart:ui`, so call it inside
/// `tester.runAsync` in widget tests.
Future<SyntheticPhoto> syntheticPhoto({
  List<PaperPoint> corners = tiltedSheet,
  int width = 1600,
  int height = 1200,
  Uint8List? sheet,
}) async {
  final sheetPng = sheet ??
      await renderPng((canvas, size, {seed = 1}) {
        paintPaper(canvas, size, seed: seed);
        paintOwl(canvas, size, seed: seed);
      }, const ui.Size(1000, 800));
  final sheetMat = cv.imdecode(sheetPng, cv.IMREAD_COLOR);

  // A brown table with a few darker grain lines (BGR).
  final table = cv.Mat.fromScalar(
      height, width, cv.MatType.CV_8UC3, cv.Scalar(60, 90, 125));
  for (var y = 30; y < height; y += 70) {
    cv.line(
        table, cv.Point(0, y), cv.Point(width, y + 25), cv.Scalar(45, 70, 100),
        thickness: 6);
  }
  // The sheet's soft shadow, offset down and to the right.
  cv.fillPoly(
    table,
    cv.VecVecPoint.fromList([
      [for (final p in corners) cv.Point(p.x.round() + 18, p.y.round() + 24)]
    ]),
    cv.Scalar(25, 35, 50),
  );
  final shadowed = cv.gaussianBlur(table, (0, 0), 14);

  final src = cv.VecPoint2f.fromList([
    cv.Point2f(0, 0),
    cv.Point2f(sheetMat.cols.toDouble(), 0),
    cv.Point2f(sheetMat.cols.toDouble(), sheetMat.rows.toDouble()),
    cv.Point2f(0, sheetMat.rows.toDouble()),
  ]);
  final dst =
      cv.VecPoint2f.fromList([for (final p in corners) cv.Point2f(p.x, p.y)]);
  final transform = cv.getPerspectiveTransform2f(src, dst);
  final warped = cv.warpPerspective(sheetMat, transform, (width, height));
  final mask = cv.warpPerspective(
      cv.Mat.fromScalar(
          sheetMat.rows, sheetMat.cols, cv.MatType.CV_8UC1, cv.Scalar(255)),
      transform,
      (width, height));
  warped.copyTo(shadowed, mask: mask);

  final (_, jpeg) = cv.imencode('.jpg', shadowed,
      params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, 90]));
  return (jpeg: jpeg, corners: PaperCorners.fromList(corners));
}
