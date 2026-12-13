// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import '../domain/mask.dart';

/// A figure's outline (its edge pixels' centres) and fill (its pixel runs), cached per mask.
final class MaskShape {
  MaskShape._(Mask mask)
      : edge = _edgePoints(mask),
        fill = _fillPath(mask);

  final Float32List edge;
  final ui.Path fill;

  static final _cache = Expando<MaskShape>();

  static MaskShape of(Mask mask) => _cache[mask] ??= MaskShape._(mask);

  static Float32List _edgePoints(Mask mask) {
    final points = <double>[];
    final w = mask.width, h = mask.height;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (!mask.isSet(x, y)) continue;
        if (!mask.isSet(x - 1, y) ||
            !mask.isSet(x + 1, y) ||
            !mask.isSet(x, y - 1) ||
            !mask.isSet(x, y + 1)) {
          points
            ..add(x + 0.5)
            ..add(y + 0.5);
        }
      }
    }
    return Float32List.fromList(points);
  }

  static ui.Path _fillPath(Mask mask) {
    final path = ui.Path();
    final w = mask.width;
    for (var y = 0; y < mask.height; y++) {
      var x = 0;
      while (x < w) {
        while (x < w && mask.pixels[y * w + x] == 0) {
          x++;
        }
        final start = x;
        while (x < w && mask.pixels[y * w + x] != 0) {
          x++;
        }
        if (x > start) {
          path.addRect(ui.Rect.fromLTRB(
              start.toDouble(), y.toDouble(), x.toDouble(), y + 1.0));
        }
      }
    }
    return path;
  }
}
