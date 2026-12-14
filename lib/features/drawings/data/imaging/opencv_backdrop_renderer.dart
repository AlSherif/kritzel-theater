// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/flat_images.dart';
import '../../domain/scenery_layout.dart';
import '../../domain/stage_layout.dart';
import 'opencv_memory.dart';

/// JPEG quality of a flattened backdrop image.
const _jpegQuality = 90;

/// [BackdropRenderer] with OpenCV. Runs in a short-lived background isolate; images are never
/// logged.
final class OpenCvBackdropRenderer implements BackdropRenderer {
  const OpenCvBackdropRenderer();

  @override
  Future<Uint8List> render(FlatBase base, List<FlatItem> items) =>
      Isolate.run(() => renderBackdropSync(base, items));
}

/// [OpenCvBackdropRenderer.render] on the calling isolate.
Uint8List renderBackdropSync(FlatBase base, List<FlatItem> items) {
  const width = flatWidthPx, height = flatHeightPx;
  final canvas = Uint8List(width * height * 3); // BGR
  switch (base) {
    case FillFlatBase(:final fill):
      _paintFill(canvas, width, height, fill);
    case ImageFlatBase(:final jpeg, :final paperArgb):
      _paintFill(canvas, width, height, SolidLayoutFill(paperArgb));
      _paintContained(canvas, width, height, jpeg);
  }
  for (final item in items) {
    _paintItem(canvas, width, height, item);
  }
  return withMats((mats) {
    final mat =
        mats.track(matFromBytes(canvas, width, height, cv.MatType.CV_8UC3));
    final (ok, out) = cv.imencode('.jpg', mat,
        params: mats.track(
            cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, _jpegQuality])));
    if (!ok) throw StateError('JPEG encoding failed');
    return out;
  });
}

/// Fills the canvas: one colour, or a vertical gradient from top to bottom.
void _paintFill(Uint8List canvas, int width, int height, LayoutFill fill) {
  final (top, bottom) = switch (fill) {
    SolidLayoutFill(:final argb) => (argb, argb),
    GradientLayoutFill(:final topArgb, :final bottomArgb) => (
        topArgb,
        bottomArgb
      ),
  };
  int channel(int argb, int shift) => (argb >> shift) & 0xFF;
  for (var y = 0; y < height; y++) {
    final t = height == 1 ? 0.0 : y / (height - 1);
    int mix(int shift) {
      final a = channel(top, shift), b = channel(bottom, shift);
      return (a + (b - a) * t).round();
    }

    final b = mix(0), g = mix(8), r = mix(16);
    final row = y * width * 3;
    for (var x = 0; x < width; x++) {
      final i = row + x * 3;
      canvas[i] = b;
      canvas[i + 1] = g;
      canvas[i + 2] = r;
    }
  }
}

/// Paints [image] (a JPEG, or a PNG with transparency, blended onto what is there) contained
/// and centred on the canvas (like the theater's image backdrop).
void _paintContained(Uint8List canvas, int width, int height, Uint8List image) {
  final mats = MatScope();
  try {
    var decoded = mats.track(cv.imdecode(image, cv.IMREAD_UNCHANGED));
    if (decoded.isEmpty) throw ArgumentError('Not a readable image');
    if (decoded.channels == 1) {
      decoded = mats.track(cv.cvtColor(decoded, cv.COLOR_GRAY2BGR));
    }
    final channels = decoded.channels;
    if (channels != 3 && channels != 4) {
      throw ArgumentError('An image has 1, 3 or 4 channels');
    }
    final fit = math.min(width / decoded.cols, height / decoded.rows);
    final w = math.max(1, (decoded.cols * fit).round()).clamp(1, width);
    final h = math.max(1, (decoded.rows * fit).round()).clamp(1, height);
    final scaled = mats.track(cv.resize(decoded, (w, h),
        interpolation: fit < 1 ? cv.INTER_AREA : cv.INTER_LINEAR));
    final pixels = bytesOf(scaled);
    final left = (width - w) ~/ 2, top = (height - h) ~/ 2;
    if (channels == 3) {
      for (var y = 0; y < h; y++) {
        canvas.setRange(((top + y) * width + left) * 3,
            ((top + y) * width + left + w) * 3, pixels, y * w * 3);
      }
      return;
    }
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final s = (y * w + x) * 4;
        final alpha = pixels[s + 3];
        if (alpha == 0) continue;
        final d = ((top + y) * width + left + x) * 3;
        for (var c = 0; c < 3; c++) {
          canvas[d + c] =
              (pixels[s + c] * alpha + canvas[d + c] * (255 - alpha)) ~/ 255;
        }
      }
    }
  } finally {
    mats.dispose();
  }
}

/// Paints one sprite: scaled to its height on the canvas, mirrored, then rotated
/// counter-clockwise about its centre, its unturned box standing on the foot point; then
/// alpha-blended.
void _paintItem(Uint8List canvas, int width, int height, FlatItem item) {
  final mats = MatScope();
  try {
    var sprite = mats.track(cv.imdecode(item.spritePng, cv.IMREAD_UNCHANGED));
    if (sprite.isEmpty) throw ArgumentError('Not a readable sprite');
    if (sprite.channels == 3) {
      sprite = mats.track(cv.cvtColor(sprite, cv.COLOR_BGR2BGRA));
    } else if (sprite.channels != 4) {
      throw ArgumentError('A sprite has 3 or 4 channels');
    }
    final targetH = height * StageFrame.figureHeightShare * item.scale;
    final targetW = targetH * sprite.cols / sprite.rows;
    final w = math.max(1, targetW.round()), h = math.max(1, targetH.round());
    var art = mats.track(cv.resize(sprite, (w, h),
        interpolation: w < sprite.cols ? cv.INTER_AREA : cv.INTER_LINEAR));
    if (item.pose.mirrored) art = mats.track(cv.flip(art, 1));
    var outW = w, outH = h;
    if (item.pose.rotationDeg != 0) {
      // y points down on the canvas, so a counter-clockwise turn by a is [cos sin; -sin cos].
      final a = item.pose.rotationDeg * math.pi / 180;
      final cos = math.cos(a), sin = math.sin(a);
      outW = (w * cos.abs() + h * sin.abs()).ceil();
      outH = (w * sin.abs() + h * cos.abs()).ceil();
      final cx = w / 2, cy = h / 2, ox = outW / 2, oy = outH / 2;
      final matrix = mats.track(cv.Mat.fromList(2, 3, cv.MatType.CV_64FC1, [
        cos, sin, ox - cos * cx - sin * cy, //
        -sin, cos, oy + sin * cx - cos * cy,
      ]));
      art = mats.track(cv.warpAffine(art, matrix, (outW, outH),
          borderMode: cv.BORDER_CONSTANT, borderValue: cv.Scalar(0, 0, 0, 0)));
    }
    final pixels = bytesOf(art);
    final centreX = item.x * width, centreY = item.y * height - h / 2;
    final left = (centreX - outW / 2).round(),
        top = (centreY - outH / 2).round();
    for (var y = math.max(0, -top); y < outH && top + y < height; y++) {
      for (var x = math.max(0, -left); x < outW && left + x < width; x++) {
        final s = (y * outW + x) * 4;
        final alpha = pixels[s + 3];
        if (alpha == 0) continue;
        final d = ((top + y) * width + left + x) * 3;
        if (alpha == 255) {
          canvas[d] = pixels[s];
          canvas[d + 1] = pixels[s + 1];
          canvas[d + 2] = pixels[s + 2];
        } else {
          for (var c = 0; c < 3; c++) {
            canvas[d + c] =
                (canvas[d + c] + (pixels[s + c] - canvas[d + c]) * alpha / 255)
                    .round();
          }
        }
      }
    }
  } finally {
    mats.dispose();
  }
}
