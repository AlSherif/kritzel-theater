// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

/// The one image the stage set analysis sends (plan stage-set-drafts, Decision 4): the scenes
/// side by side, numbered, row by row.

/// The sheet's long side at most, in pixels.
const contactSheetLongSide = 1536;

/// JPEG quality of the sheet.
const contactSheetQuality = 85;

/// The most bytes the sheet may have (the gateway's limit per image).
const contactSheetMaxBytes = 2 * 1024 * 1024;

/// The gap between scenes, in pixels.
const _gap = 8;

/// How many columns a sheet of [scenes] scenes has: 1 for one scene, 2 up to four, else 3.
int contactSheetColumns(int scenes) => scenes <= 1
    ? 1
    : scenes <= 4
        ? 2
        : 3;

/// [contactSheetSync] in a short-lived background isolate.
Future<Uint8List> contactSheet(List<Uint8List> scenes) =>
    Isolate.run(() => contactSheetSync(scenes));

/// The [scenes] (16:9 JPEGs, any size) scaled into a grid of [contactSheetColumns] columns on
/// white, the long side at most [contactSheetLongSide], each numbered in its top left corner (1
/// first, row by row), as a JPEG of quality [contactSheetQuality] (lower if it would be over
/// [contactSheetMaxBytes]). Throws an [ArgumentError]
/// for no scenes or one that isn't a readable image.
Uint8List contactSheetSync(List<Uint8List> scenes) {
  if (scenes.isEmpty) throw ArgumentError('No scenes');
  final columns = contactSheetColumns(scenes.length);
  final rows = (scenes.length / columns).ceil();
  final cellWidth = (contactSheetLongSide - _gap * (columns - 1)) ~/ columns;
  final cellHeight = (cellWidth * 9 / 16).round();
  final width = cellWidth * columns + _gap * (columns - 1);
  final height = cellHeight * rows + _gap * (rows - 1);
  final mats = <cv.Mat>[];
  cv.Mat track(cv.Mat mat) {
    mats.add(mat);
    return mat;
  }

  try {
    final sheet = track(cv.Mat.fromScalar(
        height, width, cv.MatType.CV_8UC3, cv.Scalar(255, 255, 255)));
    for (final (i, jpeg) in scenes.indexed) {
      final scene = track(cv.imdecode(jpeg, cv.IMREAD_COLOR));
      if (scene.isEmpty) throw ArgumentError('Scene ${i + 1} is unreadable');
      // Contained in its cell, centred.
      final fit = math.min(cellWidth / scene.cols, cellHeight / scene.rows);
      final w = math.max(1, (scene.cols * fit).round());
      final h = math.max(1, (scene.rows * fit).round());
      final scaled =
          track(cv.resize(scene, (w, h), interpolation: cv.INTER_AREA));
      final x = (i % columns) * (cellWidth + _gap) + (cellWidth - w) ~/ 2;
      final y = (i ~/ columns) * (cellHeight + _gap) + (cellHeight - h) ~/ 2;
      scaled.copyTo(track(sheet.region(cv.Rect(x, y, w, h))));
      // The scene's number on a white badge, so the text can name scenes.
      final left = (i % columns) * (cellWidth + _gap);
      final top = (i ~/ columns) * (cellHeight + _gap);
      final badge = math.max(28, cellHeight ~/ 8);
      cv.rectangle(
          sheet, cv.Rect(left, top, badge, badge), cv.Scalar(255, 255, 255),
          thickness: -1);
      cv.putText(
          sheet,
          '${i + 1}',
          cv.Point(left + badge ~/ 5, top + badge * 4 ~/ 5),
          cv.FONT_HERSHEY_SIMPLEX,
          badge / 40,
          cv.Scalar(0, 0, 0),
          thickness: math.max(2, badge ~/ 16));
    }
    // Lower quality in steps if the sheet is over the gateway's 2 MB per image.
    for (final quality in [contactSheetQuality, 70, 55, 40]) {
      final params = cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]);
      try {
        final (ok, jpeg) = cv.imencode('.jpg', sheet, params: params);
        if (!ok) throw StateError('JPEG encoding failed');
        if (jpeg.length <= contactSheetMaxBytes) return jpeg;
      } finally {
        params.dispose();
      }
    }
    throw StateError('Contact sheet too large even at low quality');
  } finally {
    for (final mat in mats) {
      mat.dispose();
    }
  }
}
