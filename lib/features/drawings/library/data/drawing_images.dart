// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'imaging/opencv_thumbnail.dart';

/// Size and thumbnail (JPEG) of a stored drawing.
typedef InspectedDrawing = ({int width, int height, Uint8List thumbnail});

/// Reads an encoded drawing and makes its thumbnail; throws an [ArgumentError] if the bytes are
/// not a readable image.
typedef DrawingInspector = Future<InspectedDrawing> Function(Uint8List encoded);

/// Longest side of a thumbnail, in pixels.
const thumbnailLongSide = 512;

/// Decodes with the engine's codecs at the thumbnail's size (they refuse a cut-off file, where
/// OpenCV's decoder fills the rest in) and encodes the thumbnail as JPEG with OpenCV, in a
/// background isolate.
Future<InspectedDrawing> inspectDrawing(Uint8List encoded) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
  final ui.ImageDescriptor descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
  } catch (error) {
    buffer.dispose();
    throw ArgumentError('Not a readable image: $error');
  }
  try {
    final width = descriptor.width;
    final height = descriptor.height;
    final scale = min(1.0, thumbnailLongSide / max(width, height));
    final ui.Codec codec;
    final ui.FrameInfo frame;
    try {
      codec = await descriptor.instantiateCodec(
        targetWidth: max(1, (width * scale).round()),
        targetHeight: max(1, (height * scale).round()),
      );
    } catch (error) {
      throw ArgumentError('Not a readable image: $error');
    }
    try {
      try {
        frame = await codec.getNextFrame();
      } catch (error) {
        // A header that parses but a body that doesn't (a cut-off file).
        throw ArgumentError('Not a readable image: $error');
      }
      try {
        final image = frame.image;
        final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (rgba == null) throw ArgumentError('The image could not be read');
        return (
          width: width,
          height: height,
          thumbnail: await encodeThumbnailJpeg(
              rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes),
              image.width,
              image.height),
        );
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor.dispose();
    buffer.dispose();
  }
}
