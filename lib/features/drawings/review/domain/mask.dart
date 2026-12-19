// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import '../../library/library_model.dart';

/// A binary mask: [width] × [height] pixels, row by row, each 0 (outside) or 255 (inside).
///
/// Pure Dart, so the mask rules (here and in the review's mask tools) are testable without
/// native code. A [Candidate]'s mask is relative to its box: pixel (0, 0) is the box's top left.
final class Mask {
  /// Wraps [pixels] (not copied); every value must be 0 or 255.
  Mask(this.width, this.height, this.pixels) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('A mask has a positive size: $width × $height');
    }
    if (pixels.length != width * height) {
      throw ArgumentError(
          'A $width × $height mask has ${width * height} pixels, not ${pixels.length}');
    }
    for (final value in pixels) {
      if (value != 0 && value != 255) {
        throw ArgumentError('Mask pixels are 0 or 255, not $value');
      }
    }
  }

  /// A mask with no pixel set.
  factory Mask.empty(int width, int height) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('A mask has a positive size: $width × $height');
    }
    return Mask(width, height, Uint8List(width * height));
  }

  final int width;
  final int height;

  /// 0 or 255 per pixel, row by row.
  final Uint8List pixels;

  /// Whether pixel ([x], [y]) is inside the mask; false outside the mask's bounds.
  bool isSet(int x, int y) =>
      x >= 0 && y >= 0 && x < width && y < height && pixels[y * width + x] != 0;

  /// The number of pixels set.
  int get area {
    var count = 0;
    for (final value in pixels) {
      if (value != 0) count++;
    }
    return count;
  }

  /// Whether no pixel is set.
  bool get isEmpty => area == 0;

  /// The smallest box holding every set pixel, in the mask's own pixels; null if it is empty.
  PixelBox? get bounds {
    var minX = width, minY = height, maxX = -1, maxY = -1;
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        if (pixels[row + x] == 0) continue;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    if (maxX < 0) return null;
    return PixelBox(
        x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);
  }

  /// The pixels set in this mask or in [other] (same size).
  Mask union(Mask other) {
    if (other.width != width || other.height != height) {
      throw ArgumentError('Masks of different sizes: '
          '$width × $height and ${other.width} × ${other.height}');
    }
    final result = Uint8List(pixels.length);
    for (var i = 0; i < result.length; i++) {
      result[i] = pixels[i] | other.pixels[i];
    }
    return Mask(width, height, result);
  }

  /// The part inside [box] (in this mask's pixels, inside its bounds), as a mask of the box's
  /// size.
  Mask cropped(PixelBox box) {
    if (!box.fitsIn(width, height)) {
      throw ArgumentError('$box is not inside a $width × $height mask');
    }
    final result = Uint8List(box.width * box.height);
    for (var y = 0; y < box.height; y++) {
      final from = (box.y + y) * width + box.x;
      result.setRange(y * box.width, (y + 1) * box.width, pixels, from);
    }
    return Mask(box.width, box.height, result);
  }

  /// This mask scaled to [newWidth] × [newHeight] (nearest neighbour: each target pixel takes
  /// the source pixel under its centre).
  Mask scaled(int newWidth, int newHeight) {
    if (newWidth <= 0 || newHeight <= 0) {
      throw ArgumentError('A mask has a positive size: $newWidth × $newHeight');
    }
    final result = Uint8List(newWidth * newHeight);
    final columns = [
      for (var x = 0; x < newWidth; x++)
        ((x + 0.5) * width / newWidth).floor().clamp(0, width - 1)
    ];
    for (var y = 0; y < newHeight; y++) {
      final sourceRow =
          ((y + 0.5) * height / newHeight).floor().clamp(0, height - 1) * width;
      final row = y * newWidth;
      for (var x = 0; x < newWidth; x++) {
        result[row + x] = pixels[sourceRow + columns[x]];
      }
    }
    return Mask(newWidth, newHeight, result);
  }
}

/// A figure the segmenter found in a drawing: where it is and which pixels belong to it.
final class Candidate {
  /// [mask] has [box]'s size.
  Candidate({required this.box, required this.mask, this.fromSplit = false}) {
    if (mask.width != box.width || mask.height != box.height) {
      throw ArgumentError('The mask (${mask.width} × ${mask.height}) '
          'must have the box\'s size ($box)');
    }
  }

  /// Where it sits in the drawing, in the drawing's pixels.
  final PixelBox box;

  /// Its pixels, relative to [box].
  final Mask mask;

  /// Whether it came from splitting touching figures apart (the review points these out).
  final bool fromSplit;
}
