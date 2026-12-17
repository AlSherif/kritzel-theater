// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';

/// A mask from rows of '#' (set) and '.' (unset).
Mask grid(List<String> rows) {
  final width = rows.first.length;
  return Mask(
      width,
      rows.length,
      Uint8List.fromList([
        for (final row in rows)
          for (final c in row.split('')) c == '#' ? 255 : 0
      ]));
}

List<String> rowsOf(Mask mask) => [
      for (var y = 0; y < mask.height; y++)
        [for (var x = 0; x < mask.width; x++) mask.isSet(x, y) ? '#' : '.']
            .join()
    ];

/// A filled rectangle in a [w] × [h] mask.
Mask rect(int w, int h, int x0, int y0, int x1, int y1) {
  final mask = Mask.empty(w, h);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      mask.pixels[y * w + x] = 255;
    }
  }
  return mask;
}

MaskPoint p(double x, double y) => (x: x, y: y);
