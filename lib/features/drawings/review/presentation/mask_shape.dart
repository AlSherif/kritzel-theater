// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../domain/mask.dart';

/// A figure's outline (its edge pixels' centres) and fill (its pixel runs), cached per mask,
/// and what the review's marks need from the shape: the point deepest inside it, where a
/// number badge lies on its own figure and on no neighbour ([innermost]; usability U33), and
/// the edge as dashes in the order a pair of scissors would go round ([dashes]; the scissors
/// moment).
final class MaskShape {
  MaskShape._(this._mask)
      : edge = _edgePoints(_mask),
        fill = _fillPath(_mask);

  final Mask _mask;
  final Float32List edge;
  final ui.Path fill;

  static final _cache = Expando<MaskShape>();

  static MaskShape of(Mask mask) => _cache[mask] ??= MaskShape._(mask);

  /// The point deepest inside the figure, in the mask's pixels, and its distance to the
  /// figure's edge ([room]: a disc of that radius around the point lies inside the figure).
  /// Of several equally deep points, the one nearest the middle of the figure's box. An empty
  /// mask gives its middle and no room.
  late final ({ui.Offset at, double room}) innermost = _innermost(_mask);

  /// The edge points going round the figure (by their angle around [innermost], from the top,
  /// clockwise), every other run of them left out: a dashed outline whose first n points are
  /// the line as far as the scissors have come.
  late final Float32List dashes = _dashes(edge, innermost.at);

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

  /// A 3-4 chamfer distance transform over the figure's box: close to the true distance to
  /// the nearest pixel outside the figure, in two passes.
  static ({ui.Offset at, double room}) _innermost(Mask mask) {
    final box = mask.bounds;
    if (box == null) {
      return (at: ui.Offset(mask.width / 2, mask.height / 2), room: 0);
    }
    final w = box.width, h = box.height;
    const far = 1 << 28;
    final d = Int32List(w * h);
    for (var y = 0; y < h; y++) {
      final row = (box.y + y) * mask.width + box.x;
      for (var x = 0; x < w; x++) {
        d[y * w + x] = mask.pixels[row + x] == 0 ? 0 : far;
      }
    }
    // Outside the box nothing is set: a neighbour there is at distance 0.
    int at(int x, int y) =>
        x < 0 || y < 0 || x >= w || y >= h ? 0 : d[y * w + x];
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        if (d[i] == 0) continue;
        d[i] = math.min(math.min(at(x - 1, y) + 3, at(x, y - 1) + 3),
            math.min(at(x - 1, y - 1) + 4, at(x + 1, y - 1) + 4));
      }
    }
    var best = -1, bestIndex = 0;
    var bestOff = double.infinity;
    for (var y = h - 1; y >= 0; y--) {
      for (var x = w - 1; x >= 0; x--) {
        final i = y * w + x;
        if (d[i] == 0) continue;
        final v = math.min(
            d[i],
            math.min(math.min(at(x + 1, y) + 3, at(x, y + 1) + 3),
                math.min(at(x + 1, y + 1) + 4, at(x - 1, y + 1) + 4)));
        d[i] = v;
        if (v < best) continue;
        final dx = x + 0.5 - w / 2, dy = y + 0.5 - h / 2;
        final off = dx * dx + dy * dy;
        if (v > best || off < bestOff) {
          best = v;
          bestIndex = i;
          bestOff = off;
        }
      }
    }
    return (
      at: ui.Offset(box.x + bestIndex % w + 0.5, box.y + bestIndex ~/ w + 0.5),
      // a pixel next to the outside is 3 away: half a pixel of room
      room: math.max(0, best / 3 - 0.5),
    );
  }

  static Float32List _dashes(Float32List edge, ui.Offset centre) {
    final n = edge.length ~/ 2;
    if (n == 0) return Float32List(0);
    final angles = Float64List(n);
    for (var i = 0; i < n; i++) {
      // from the top, clockwise (y points down)
      var a = math.atan2(edge[i * 2] - centre.dx, centre.dy - edge[i * 2 + 1]);
      if (a < 0) a += 2 * math.pi;
      angles[i] = a;
    }
    final order = List<int>.generate(n, (i) => i)
      ..sort((a, b) => angles[a].compareTo(angles[b]));
    // about 28 dashes round a figure, each as long as its gap
    final run = math.max(3, n ~/ 56);
    final out = Float32List(((n + run) ~/ (2 * run) + 1) * run * 2);
    var count = 0;
    for (var i = 0; i < n; i++) {
      if ((i ~/ run).isOdd) continue;
      out[count * 2] = edge[order[i] * 2];
      out[count * 2 + 1] = edge[order[i] * 2 + 1];
      count++;
    }
    return Float32List.sublistView(out, 0, count * 2);
  }
}
