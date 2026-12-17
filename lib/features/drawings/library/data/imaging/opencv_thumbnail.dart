// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'opencv_memory.dart';

/// JPEG quality of drawing thumbnails.
const thumbnailJpegQuality = 85;

/// [encodeThumbnailJpegSync] in a short-lived background isolate.
Future<Uint8List> encodeThumbnailJpeg(Uint8List rgba, int width, int height) =>
    Isolate.run(() => encodeThumbnailJpegSync(rgba, width, height));

/// Encodes [width] × [height] RGBA pixels ([rgba], row by row, alpha ignored: drawings are
/// opaque) as a JPEG of quality [thumbnailJpegQuality] without metadata. Throws an
/// [ArgumentError] if [rgba] doesn't fill the size.
Uint8List encodeThumbnailJpegSync(Uint8List rgba, int width, int height) =>
    withMats((mats) {
      final image =
          mats.track(matFromBytes(rgba, width, height, cv.MatType.CV_8UC4));
      final bgr = mats.track(cv.cvtColor(image, cv.COLOR_RGBA2BGR));
      final params = mats.track(
          cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, thumbnailJpegQuality]));
      final (ok, jpeg) = cv.imencode('.jpg', bgr, params: params);
      if (!ok) throw StateError('JPEG encoding failed');
      return jpeg;
    });
