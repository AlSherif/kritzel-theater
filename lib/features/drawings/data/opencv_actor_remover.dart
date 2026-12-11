// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../domain/actor_free.dart';
import 'exemplar_fill.dart';
import 'pale_fill.dart';

/// JPEG quality of an actor-free drawing or plate (like a captured drawing).
const _jpegQuality = 92;

/// Width of the rim of a large hole that is smoothed by Telea after the exemplar fill, in
/// pixels.
const _seamWidth = 2.0;

/// How a hole was filled ([removeActorsMat]'s report, for the fill evaluation).
enum HoleFill {
  /// Inpainted (Telea): a thin hole.
  thin,

  /// Patch-based exemplar fill.
  exemplar,

  /// Too large for the exemplar fill's work budget (or no source around it): inpainted.
  fallback,
}

/// [ActorRemover] with OpenCV (`photo` and `imgproc`). Runs in a short-lived background
/// isolate; images are never logged.
final class OpenCvActorRemover implements ActorRemover {
  const OpenCvActorRemover();

  @override
  Future<Uint8List> removeActors(
          Uint8List drawingJpeg, List<ActorCutout> actors) =>
      Isolate.run(() => removeActorsSync(drawingJpeg, actors));
}

/// [OpenCvActorRemover.removeActors] on the calling isolate.
Uint8List removeActorsSync(Uint8List drawingJpeg, List<ActorCutout> actors) {
  cv.Mat? image, mask, result;
  try {
    image = cv.imdecode(drawingJpeg, cv.IMREAD_COLOR);
    if (image.isEmpty) throw ArgumentError('Not a readable image');
    mask = actorMask(image.cols, image.rows, actors);
    result = removeActorsMat(image, mask);
    final (ok, jpeg) = cv.imencode('.jpg', result,
        params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, _jpegQuality]));
    if (!ok) throw StateError('JPEG encoding failed');
    return jpeg;
  } finally {
    image?.dispose();
    mask?.dispose();
    result?.dispose();
  }
}

/// The union of the [actors]' masks placed at their boxes in a [width] × [height] drawing
/// (8-bit, 255 = actor), before dilation. The caller disposes it.
cv.Mat actorMask(int width, int height, List<ActorCutout> actors) {
  final union = Uint8List(width * height);
  for (final (:box, :maskPng) in actors) {
    final Uint8List pixels;
    final mask = cv.imdecode(maskPng, cv.IMREAD_GRAYSCALE);
    try {
      if (mask.isEmpty) throw ArgumentError('Not a readable mask');
      if (mask.cols != box.width || mask.rows != box.height) {
        throw ArgumentError('The mask (${mask.cols} × ${mask.rows}) must have '
            'the box\'s size ($box)');
      }
      if (!box.fitsIn(width, height)) {
        throw ArgumentError('$box lies outside the $width × $height drawing');
      }
      pixels = Uint8List.fromList(mask.data);
    } finally {
      mask.dispose();
    }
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

/// [image] (BGR) with the pixels of [mask] (8-bit, before dilation) painted out, filled from
/// their surroundings: the mask is dilated by [actorMaskDilation]; a thin hole (connected part
/// whose distance-transform maximum is at most [thinHoleDepth]) is inpainted (Telea,
/// [inpaintRadius]); a larger one gets the exemplar fill (`exemplar_fill.dart`) with its rim
/// smoothed by a short Telea pass, or Telea if it exceeds the fill's work [budget]; last, every
/// hole's texture is faded toward the smooth colour of its surroundings ([fadeFillTexture],
/// `pale_fill.dart`). Pixels outside the dilated mask stay as they are. Deterministic. The
/// caller disposes the result; [report], if given, receives how each hole was filled.
cv.Mat removeActorsMat(cv.Mat image, cv.Mat mask,
    {void Function(List<HoleFill> holes)? report,
    int budget = exemplarWorkBudget}) {
  final width = image.cols, height = image.rows;
  cv.Mat? kernel, dilated, labelMat, stats, centroids, distance, distLabels;
  final Uint8List holes, source;
  final Int32List labels, stat;
  final Float32List distances;
  final int count;
  try {
    kernel = cv.getStructuringElement(cv.MORPH_ELLIPSE,
        (2 * actorMaskDilation + 1, 2 * actorMaskDilation + 1));
    dilated = cv.dilate(mask, kernel);
    holes = Uint8List.fromList(dilated.data);
    if (!holes.any((v) => v != 0)) {
      report?.call(const []);
      return image.clone();
    }
    source = Uint8List.fromList(image.data);
    labelMat = cv.Mat.empty();
    stats = cv.Mat.empty();
    centroids = cv.Mat.empty();
    count = cv.connectedComponentsWithStats(dilated, labelMat, stats, centroids,
        8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
    labels = Int32List.fromList(
        labelMat.dataPtr.cast<ffi.Int32>().asTypedList(labelMat.total));
    stat = Int32List.fromList(
        stats.dataPtr.cast<ffi.Int32>().asTypedList(stats.total));
    // Distance of each hole pixel to the nearest pixel outside the holes.
    final (d, l) = cv.distanceTransform(
        dilated, cv.DIST_L2, cv.DIST_MASK_5, cv.DIST_LABEL_CCOMP);
    distance = d;
    distLabels = l;
    distances =
        Float32List.fromList(d.dataPtr.cast<ffi.Float>().asTypedList(d.total));
  } finally {
    kernel?.dispose();
    dilated?.dispose();
    labelMat?.dispose();
    stats?.dispose();
    centroids?.dispose();
    distance?.dispose();
    distLabels?.dispose();
  }

  final depth = Float64List(count);
  for (var i = 0; i < labels.length; i++) {
    final label = labels[i];
    if (label > 0) depth[label] = math.max(depth[label], distances[i]);
  }
  final out = Uint8List.fromList(source);
  final telea = Uint8List(width * height);
  final seam = Uint8List(width * height);
  final fills = <HoleFill>[];
  for (var label = 1; label < count; label++) {
    // A stats row: left, top, width, height, area.
    final s = 5 * label;
    final box = (stat[s], stat[s + 1], stat[s + 2], stat[s + 3]);
    final (bx, by, bw, bh) = box;
    void mark(Uint8List target, bool Function(int i) where) {
      for (var y = by; y < by + bh; y++) {
        for (var x = bx; x < bx + bw; x++) {
          final i = y * width + x;
          if (labels[i] == label && where(i)) target[i] = 255;
        }
      }
    }

    if (depth[label] <= thinHoleDepth) {
      mark(telea, (_) => true);
      fills.add(HoleFill.thin);
      continue;
    }
    final result = exemplarFill(
      image: source,
      holes: holes,
      labels: labels,
      label: label,
      width: width,
      height: height,
      box: box,
      area: stat[s + 4],
      out: out,
      budget: budget,
    );
    if (!result.filled) {
      mark(telea, (_) => true);
      fills.add(HoleFill.fallback);
      continue;
    }
    for (final i in result.leftover) {
      telea[i] = 255;
    }
    mark(seam, (i) => distances[i] <= _seamWidth);
    fills.add(HoleFill.exemplar);
  }
  report?.call(fills);

  cv.Mat? filled, next, maskMat;
  try {
    filled = cv.Mat.zeros(height, width, cv.MatType.CV_8UC3);
    filled.data.setAll(0, out);
    // Thin holes and leftovers first, so the seam pass reads no actor pixels.
    for (final (pass, radius) in [
      (telea, inpaintRadius),
      (seam, _seamWidth),
    ]) {
      if (!pass.contains(255)) continue;
      maskMat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC1);
      maskMat.data.setAll(0, pass);
      next = cv.inpaint(filled!, maskMat, radius, cv.INPAINT_TELEA);
      filled.dispose();
      filled = next;
      next = null;
      maskMat.dispose();
      maskMat = null;
    }
    // Last, the copied texture fades into the surroundings' smooth colour.
    next = fadeFillTexture(filled!, holes);
    filled.dispose();
    filled = null;
    final result = next;
    next = null;
    return result;
  } finally {
    filled?.dispose();
    next?.dispose();
    maskMat?.dispose();
  }
}

/// [image] (BGR) with the pixels of [mask] (8-bit, before dilation) inpainted by Telea alone
/// (the baseline the fill evaluation compares with). The caller disposes the result.
cv.Mat teleaOnlyMat(cv.Mat image, cv.Mat mask) {
  cv.Mat? kernel, dilated;
  try {
    kernel = cv.getStructuringElement(cv.MORPH_ELLIPSE,
        (2 * actorMaskDilation + 1, 2 * actorMaskDilation + 1));
    dilated = cv.dilate(mask, kernel);
    return cv.inpaint(image, dilated, inpaintRadius, cv.INPAINT_TELEA);
  } finally {
    kernel?.dispose();
    dilated?.dispose();
  }
}
