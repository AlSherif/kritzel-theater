// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../domain/actor_free.dart';

/// JPEG quality of an actor-free drawing (like a captured drawing).
const _jpegQuality = 92;

/// Width of the ramp from the inpainted edge to the paper colour in a big hole, in pixels.
const _blendRamp = 12.0;

/// [ActorRemover] with OpenCV (`photo` module). Runs in a short-lived background isolate;
/// images are never logged.
final class OpenCvActorRemover implements ActorRemover {
  const OpenCvActorRemover();

  @override
  Future<Uint8List> removeActors(
          Uint8List drawingJpeg, List<ActorCutout> actors) =>
      Isolate.run(() => removeActorsSync(drawingJpeg, actors));
}

/// [OpenCvActorRemover.removeActors] on the calling isolate.
Uint8List removeActorsSync(Uint8List drawingJpeg, List<ActorCutout> actors) {
  final image = cv.imdecode(drawingJpeg, cv.IMREAD_COLOR);
  if (image.isEmpty) throw ArgumentError('Not a readable image');
  final result =
      removeActorsMat(image, actorMask(image.cols, image.rows, actors));
  final (ok, jpeg) = cv.imencode('.jpg', result,
      params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, _jpegQuality]));
  if (!ok) throw StateError('JPEG encoding failed');
  return jpeg;
}

/// The union of the [actors]' masks placed at their boxes in a [width] × [height] drawing
/// (8-bit, 255 = actor), before dilation.
cv.Mat actorMask(int width, int height, List<ActorCutout> actors) {
  final union = Uint8List(width * height);
  for (final (:box, :maskPng) in actors) {
    final mask = cv.imdecode(maskPng, cv.IMREAD_GRAYSCALE);
    if (mask.isEmpty) throw ArgumentError('Not a readable mask');
    if (mask.cols != box.width || mask.rows != box.height) {
      throw ArgumentError('The mask (${mask.cols} × ${mask.rows}) must have '
          'the box\'s size ($box)');
    }
    if (!box.fitsIn(width, height)) {
      throw ArgumentError('$box lies outside the $width × $height drawing');
    }
    final pixels = Uint8List.fromList(mask.data);
    for (var y = 0; y < box.height; y++) {
      final row = (box.y + y) * width + box.x;
      for (var x = 0; x < box.width; x++) {
        if (pixels[y * box.width + x] != 0) union[row + x] = 255;
      }
    }
  }
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC1);
  mat.data.setAll(0, union);
  return mat;
}

/// [image] (BGR) with the pixels of [mask] (8-bit, before dilation) painted out: the mask is
/// dilated by [actorMaskDilation], inpainted (Telea, [inpaintRadius]) and, in holes above
/// [bigHoleShare] of the sheet, blended toward the paper colour from the hole's edge inward.
cv.Mat removeActorsMat(cv.Mat image, cv.Mat mask) {
  final kernel = cv.getStructuringElement(
      cv.MORPH_ELLIPSE, (2 * actorMaskDilation + 1, 2 * actorMaskDilation + 1));
  final dilated = cv.dilate(mask, kernel);
  final holes = Uint8List.fromList(dilated.data);
  if (!holes.any((v) => v != 0)) return image.clone();
  final filled = cv.inpaint(image, dilated, inpaintRadius, cv.INPAINT_TELEA);

  final width = image.cols, height = image.rows;
  final labelMat = cv.Mat.empty(),
      stats = cv.Mat.empty(),
      centroids = cv.Mat.empty();
  final count = cv.connectedComponentsWithStats(dilated, labelMat, stats,
      centroids, 8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
  final labels = Int32List.fromList(
      labelMat.dataPtr.cast<ffi.Int32>().asTypedList(labelMat.total));
  final areas = List.filled(count, 0);
  for (final label in labels) {
    if (label > 0) areas[label]++;
  }
  final big = [
    for (var label = 0; label < count; label++)
      label > 0 && areas[label] > width * height * bigHoleShare,
  ];
  if (!big.contains(true)) return filled;

  final source = Uint8List.fromList(image.data);
  final paper = _paperColour(source, holes);
  // Distance of each hole pixel to the nearest pixel outside the holes.
  final (distance, _) = cv.distanceTransform(
      dilated, cv.DIST_L2, cv.DIST_MASK_5, cv.DIST_LABEL_CCOMP);
  final distances = Float32List.fromList(
      distance.dataPtr.cast<ffi.Float>().asTypedList(distance.total));
  final out = Uint8List.fromList(filled.data);
  for (var i = 0; i < labels.length; i++) {
    if (!big[labels[i]]) continue;
    final weight = math.min(1.0, distances[i] / _blendRamp);
    for (var c = 0; c < 3; c++) {
      final v = out[i * 3 + c];
      out[i * 3 + c] = (v + (paper[c] - v) * weight).round().clamp(0, 255);
    }
  }
  final result = cv.Mat.zeros(height, width, cv.MatType.CV_8UC3);
  result.data.setAll(0, out);
  return result;
}

/// The median colour (BGR, per channel) of the pixels outside [holes].
List<int> _paperColour(Uint8List bgr, Uint8List holes) {
  final histograms = List.generate(3, (_) => List.filled(256, 0));
  var count = 0;
  for (var i = 0; i < holes.length; i++) {
    if (holes[i] != 0) continue;
    for (var c = 0; c < 3; c++) {
      histograms[c][bgr[i * 3 + c]]++;
    }
    count++;
  }
  if (count == 0) return const [255, 255, 255];
  return [
    for (final histogram in histograms)
      () {
        var seen = 0;
        for (var v = 0; v < 256; v++) {
          seen += histogram[v];
          if (seen * 2 >= count) return v;
        }
        return 255;
      }(),
  ];
}
