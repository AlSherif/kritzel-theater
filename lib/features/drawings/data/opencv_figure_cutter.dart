// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../domain/mask.dart';
import '../domain/mask_ops.dart';
import '../domain/review.dart';
import '../domain/review_ports.dart';
import 'opencv_segmenter.dart';

/// "Refine edge": width of the uncertain band on each side of the mask's edge, as a share of
/// the working image's long side (at least [_minBand] px). Inside the eroded mask is sure
/// foreground, outside the dilated mask sure background.
const _bandShare = 0.01;
const _minBand = 4;

/// GrabCut iterations.
const _grabCutIterations = 3;

/// [FigureCutter] with OpenCV. Every call runs in a short-lived background isolate; images are
/// never logged.
final class OpenCvFigureCutter implements FigureCutter {
  const OpenCvFigureCutter();

  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) =>
      Isolate.run(() => prepareSync(drawing, maxLongSide: maxLongSide));

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) =>
      Isolate.run(() => refineEdgeSync(image, mask));

  @override
  Future<List<FigureCut?>> cutOut(Uint8List drawing, List<Mask> workMasks) =>
      Isolate.run(() => cutOutSync(drawing, workMasks));

  @override
  Future<Mask> readMask(Uint8List maskPng) =>
      Isolate.run(() => readMaskSync(maskPng));
}

cv.Mat _decode(Uint8List bytes, [int flags = cv.IMREAD_COLOR]) {
  if (bytes.isEmpty) throw ArgumentError('Not a readable image');
  final mat = cv.imdecode(bytes, flags);
  if (mat.isEmpty) throw ArgumentError('Not a readable image');
  return mat;
}

cv.Mat _maskMat(Uint8List pixels, int width, int height) {
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC1);
  mat.data.setAll(0, pixels);
  return mat;
}

/// [OpenCvFigureCutter.prepare] on the calling isolate: the drawing scaled down (area
/// interpolation) to a long side of at most [maxLongSide], as PNG.
ReviewImage prepareSync(Uint8List drawing, {int maxLongSide = reviewLongSide}) {
  final image = _decode(drawing);
  final scale = math.min(1.0, maxLongSide / math.max(image.cols, image.rows));
  final width = math.max(1, (image.cols * scale).round());
  final height = math.max(1, (image.rows * scale).round());
  final small = scale < 1
      ? cv.resize(image, (width, height), interpolation: cv.INTER_AREA)
      : image;
  final (ok, png) = cv.imencode('.png', small);
  if (!ok) throw StateError('PNG encoding failed');
  return ReviewImage(width: width, height: height, bytes: png);
}

/// [OpenCvFigureCutter.refineEdge] on the calling isolate. GrabCut runs on the mask's box plus
/// a margin, initialised from the mask: eroded mask = sure foreground, outside the dilated mask
/// = sure background, the band between = probable foreground (inside the mask) or probable
/// background (outside).
Mask refineEdgeSync(ReviewImage image, Mask mask) {
  final picture = _decode(image.bytes);
  if (picture.cols != mask.width || picture.rows != mask.height) {
    throw ArgumentError('The mask (${mask.width} × ${mask.height}) must have '
        'the image\'s size (${picture.cols} × ${picture.rows})');
  }
  final bounds = mask.bounds;
  if (bounds == null) return mask;
  final band = math.max(
      _minBand, (math.max(mask.width, mask.height) * _bandShare).round());
  final margin = band * 3;
  final x0 = math.max(0, bounds.x - margin);
  final y0 = math.max(0, bounds.y - margin);
  final x1 = math.min(mask.width, bounds.x + bounds.width + margin);
  final y1 = math.min(mask.height, bounds.y + bounds.height + margin);
  final w = x1 - x0, h = y1 - y0;

  final region = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    region.setRange(
        y * w, (y + 1) * w, mask.pixels, (y0 + y) * mask.width + x0);
  }
  final regionMat = _maskMat(region, w, h);
  final kernel =
      cv.getStructuringElement(cv.MORPH_ELLIPSE, (2 * band + 1, 2 * band + 1));
  final eroded = cv.erode(regionMat, kernel).data;
  final dilated = cv.dilate(regionMat, kernel).data;
  final seeds = Uint8List(w * h);
  var background = 0;
  for (var i = 0; i < seeds.length; i++) {
    if (eroded[i] != 0) {
      seeds[i] = cv.GC_FGD;
    } else if (dilated[i] == 0) {
      seeds[i] = cv.GC_BGD;
      background++;
    } else {
      seeds[i] = region[i] != 0 ? cv.GC_PR_FGD : cv.GC_PR_BGD;
    }
  }
  // GrabCut needs background samples; a mask covering the whole image has none.
  if (background == 0) return mask;
  final crop = picture.region(cv.Rect(x0, y0, w, h)).clone();
  final gcMask = _maskMat(seeds, w, h);
  try {
    cv.grabCut(crop, gcMask, cv.Rect(0, 0, w, h), cv.Mat.empty(),
        cv.Mat.empty(), _grabCutIterations,
        mode: cv.GC_INIT_WITH_MASK);
  } on cv.CvException {
    return mask;
  }
  final labels = Uint8List.fromList(gcMask.data);
  final result = Mask.empty(mask.width, mask.height);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final label = labels[y * w + x];
      if (label == cv.GC_FGD || label == cv.GC_PR_FGD) {
        result.pixels[(y0 + y) * mask.width + x0 + x] = 255;
      }
    }
  }
  return result.isEmpty ? mask : result;
}

/// [OpenCvFigureCutter.cutOut] on the calling isolate.
List<FigureCut?> cutOutSync(Uint8List drawing, List<Mask> workMasks) {
  final image = _decode(drawing);
  return [
    for (final work in workMasks)
      if (maskToDrawing(work, image.cols, image.rows) case final cut?)
        FigureCut(
          box: cut.box,
          spritePng: spritePngOf(image, cut.box, cut.mask),
          maskPng: _maskPng(cut.mask),
        )
      else
        null,
  ];
}

Uint8List _maskPng(Mask mask) {
  final (ok, png) =
      cv.imencode('.png', _maskMat(mask.pixels, mask.width, mask.height));
  if (!ok) throw StateError('PNG encoding failed');
  return png;
}

/// [OpenCvFigureCutter.readMask] on the calling isolate: grey levels from 128 on are inside.
Mask readMaskSync(Uint8List maskPng) {
  final mat = _decode(maskPng, cv.IMREAD_GRAYSCALE);
  final pixels = Uint8List.fromList(mat.data);
  for (var i = 0; i < pixels.length; i++) {
    pixels[i] = pixels[i] >= 128 ? 255 : 0;
  }
  return Mask(mat.cols, mat.rows, pixels);
}
