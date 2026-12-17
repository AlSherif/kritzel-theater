// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../library/library_data.dart';

/// JPEG quality of images sent to the AI.
const aiJpegQuality = 85;

/// The most bytes an image sent to the AI may have (the gateway's limit per image).
const aiMaxImageBytes = 2 * 1024 * 1024;

/// [aiImageSync] in a short-lived background isolate.
Future<Uint8List> aiImage(Uint8List image,
        {required int maxLongSide, bool onWhite = false}) =>
    Isolate.run(
        () => aiImageSync(image, maxLongSide: maxLongSide, onWhite: onWhite));

/// [image] (any format OpenCV reads) prepared for the AI: scaled down to a long side of at most
/// [maxLongSide] pixels (never enlarged), encoded as a JPEG of quality [aiJpegQuality] without
/// metadata; if that is still over [aiMaxImageBytes], the quality is lowered in steps. With
/// [onWhite], transparency is laid on white (a figure's sprite: neighbouring figures don't show).
/// Throws an [ArgumentError] for bytes that aren't a readable image.
Uint8List aiImageSync(Uint8List image,
        {required int maxLongSide, bool onWhite = false}) =>
    withMats((mats) {
      var pixels = mats.track(
          cv.imdecode(image, onWhite ? cv.IMREAD_UNCHANGED : cv.IMREAD_COLOR));
      if (pixels.isEmpty) throw ArgumentError('Not a readable image');
      if (pixels.type.depth != cv.MatType.CV_8U) {
        throw ArgumentError('Not an 8-bit image');
      }
      pixels = switch (pixels.channels) {
        3 => pixels,
        1 => mats.track(cv.cvtColor(pixels, cv.COLOR_GRAY2BGR)),
        4 => mats.track(_onWhite(pixels)),
        final n => throw ArgumentError('$n channels'),
      };
      final longSide = math.max(pixels.cols, pixels.rows);
      if (longSide > maxLongSide) {
        final scale = maxLongSide / longSide;
        pixels = mats.track(cv.resize(
            pixels,
            (
              math.max(1, (pixels.cols * scale).round()),
              math.max(1, (pixels.rows * scale).round())
            ),
            interpolation: cv.INTER_AREA));
      }
      for (final quality in [aiJpegQuality, 70, 55, 40]) {
        final params =
            mats.track(cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]));
        final (ok, jpeg) = cv.imencode('.jpg', pixels, params: params);
        if (!ok) throw StateError('JPEG encoding failed');
        if (jpeg.length <= aiMaxImageBytes) return jpeg;
      }
      throw StateError('Image too large for the AI even at low quality');
    });

/// The BGRA [image] laid on white (alpha compositing); the caller owns the result.
cv.Mat _onWhite(cv.Mat image) => withMats((mats) {
      final bgr = mats.track(cv.cvtColor(image, cv.COLOR_BGRA2BGR));
      final alpha = mats.track(cv.cvtColor(
          mats.track(cv.extractChannel(image, 3)), cv.COLOR_GRAY2BGR));
      final front = mats.track(cv.multiply(bgr, alpha, scale: 1 / 255));
      final white = mats.track(cv.bitwiseNOT(alpha));
      return cv.add(front, white);
    });
