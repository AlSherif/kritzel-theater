// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../library/library_data.dart';

/// The image check model's side in pixels.
const checkInputSize = 384;

/// [bytes] (an encoded PNG or JPEG) as the image check model sees it, interleaved RGB bytes of
/// [size] × [size]: decoded (16 bits scaled to 8), put on white where it has alpha, grey made colour, squashed with area
/// resampling. The same steps as the spike's `modelInput` (test/eval/image_check), so the
/// spike's numbers hold. Null when [bytes] is not a readable picture. Runs off the UI isolate
/// (the caller's `Isolate.run`).
Uint8List? checkRgbSync(Uint8List bytes, {int size = checkInputSize}) {
  try {
    return withMats((mats) {
      var decoded = mats.track(cv.imdecode(bytes, cv.IMREAD_UNCHANGED));
      if (decoded.isEmpty) return null;
      // a 16-bit picture (a PNG may be one) scaled to 8 bits; any other depth is not read
      switch (decoded.type.depth) {
        case cv.MatType.CV_8U:
          break;
        case cv.MatType.CV_16U:
          decoded = mats.track(decoded
              .convertTo(cv.MatType.CV_8UC(decoded.channels), alpha: 1 / 257));
        default:
          return null;
      }
      var bgr = decoded;
      if (decoded.channels == 4) {
        bgr = mats.track(_onWhite(decoded));
      } else if (decoded.channels == 1) {
        bgr = mats.track(cv.cvtColor(decoded, cv.COLOR_GRAY2BGR));
      } else if (decoded.channels != 3) {
        return null;
      }
      final resized = mats
          .track(cv.resize(bgr, (size, size), interpolation: cv.INTER_AREA));
      final rgb = mats.track(cv.cvtColor(resized, cv.COLOR_BGR2RGB));
      return bytesOf(rgb);
    });
  } on Object {
    return null;
  }
}

/// [bytes] as the model's input tensor: NCHW float32, batch 1, (x / 255 − 0.5) / 0.5. Null
/// when [bytes] is not a readable picture.
Float32List? checkInputSync(Uint8List bytes, {int size = checkInputSize}) {
  final rgb = checkRgbSync(bytes, size: size);
  return rgb == null ? null : checkTensorOf(rgb, size);
}

/// Interleaved RGB bytes of [size] × [size] as planar floats in −1..1.
Float32List checkTensorOf(Uint8List rgb, int size) {
  final plane = size * size;
  final out = Float32List(3 * plane);
  for (var i = 0; i < plane; i++) {
    for (var c = 0; c < 3; c++) {
      out[c * plane + i] = (rgb[i * 3 + c] / 255 - 0.5) / 0.5;
    }
  }
  return out;
}

/// [bgra] composited on white (integer blend, as the spike), a new BGR Mat the caller owns.
cv.Mat _onWhite(cv.Mat bgra) {
  final src = bytesOf(bgra);
  final dst = Uint8List(bgra.rows * bgra.cols * 3);
  for (var i = 0, j = 0; i < src.length; i += 4, j += 3) {
    final a = src[i + 3];
    for (var c = 0; c < 3; c++) {
      dst[j + c] = (src[i + c] * a + 255 * (255 - a)) ~/ 255;
    }
  }
  return matFromBytes(dst, bgra.cols, bgra.rows, cv.MatType.CV_8UC3);
}
