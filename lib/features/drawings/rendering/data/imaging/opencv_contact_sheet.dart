// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../library/library_data.dart';
import '../../domain/contact_sheets.dart';

/// [ContactSheets] with OpenCV, in a short-lived background isolate.
final class OpenCvContactSheets implements ContactSheets {
  const OpenCvContactSheets();

  @override
  Future<Uint8List> compose(List<Uint8List> scenes) =>
      Isolate.run(() => contactSheetSync(scenes));
}

/// The sheet of [ContactSheets.compose], on the calling isolate.
Uint8List contactSheetSync(List<Uint8List> scenes) {
  if (scenes.isEmpty) throw ArgumentError('No scenes');
  const gap = ContactSheetLimits.gap;
  final columns = contactSheetColumns(scenes.length);
  final rows = (scenes.length / columns).ceil();
  final cellWidth =
      (ContactSheetLimits.longSide - gap * (columns - 1)) ~/ columns;
  final cellHeight = (cellWidth * 9 / 16).round();
  final width = cellWidth * columns + gap * (columns - 1);
  final height = cellHeight * rows + gap * (rows - 1);
  return withMats((mats) {
    final sheet = mats.track(cv.Mat.fromScalar(
        height, width, cv.MatType.CV_8UC3, cv.Scalar(255, 255, 255)));
    for (final (i, jpeg) in scenes.indexed) {
      final scene = mats.track(cv.imdecode(jpeg, cv.IMREAD_COLOR));
      if (scene.isEmpty) throw ArgumentError('Scene ${i + 1} is unreadable');
      // Contained in its cell, centred.
      final fit = math.min(cellWidth / scene.cols, cellHeight / scene.rows);
      final w = math.max(1, (scene.cols * fit).round());
      final h = math.max(1, (scene.rows * fit).round());
      final scaled =
          mats.track(cv.resize(scene, (w, h), interpolation: cv.INTER_AREA));
      final x = (i % columns) * (cellWidth + gap) + (cellWidth - w) ~/ 2;
      final y = (i ~/ columns) * (cellHeight + gap) + (cellHeight - h) ~/ 2;
      scaled.copyTo(mats.track(sheet.region(cv.Rect(x, y, w, h))));
      // The scene's number on a white badge, so the text can name scenes.
      final left = (i % columns) * (cellWidth + gap);
      final top = (i ~/ columns) * (cellHeight + gap);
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
    for (final quality in [ContactSheetLimits.quality, 70, 55, 40]) {
      final params =
          mats.track(cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]));
      final (ok, jpeg) = cv.imencode('.jpg', sheet, params: params);
      if (!ok) throw StateError('JPEG encoding failed');
      if (jpeg.length <= ContactSheetLimits.maxBytes) return jpeg;
    }
    throw StateError('Contact sheet too large even at low quality');
  });
}
