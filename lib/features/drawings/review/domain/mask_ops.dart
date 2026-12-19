// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import '../../library/library_model.dart';
import 'mask.dart';

/// A point in a mask's pixel coordinates: (0, 0) is the top left corner of the top left pixel,
/// so pixel (x, y) has its centre at (x + 0.5, y + 0.5).
typedef MaskPoint = ({double x, double y});

/// Half the width of the gap a cut line removes: the stroke dilated by 2 px.
const cutHalfWidth = 2.5;

/// Parts of a cut smaller than this share of the figure are merged back into a neighbour.
const minCutPartShare = 0.01;

/// The mask editing rules of the review (pure Dart, on masks of one size).
extension MaskOps on Mask {
  void _checkSize(Mask other) {
    if (other.width != width || other.height != height) {
      throw ArgumentError('Masks of different sizes: '
          '$width × $height and ${other.width} × ${other.height}');
    }
  }

  /// The pixels set in this mask but not in [other] (same size).
  Mask subtract(Mask other) {
    _checkSize(other);
    final result = Uint8List(pixels.length);
    for (var i = 0; i < result.length; i++) {
      result[i] = pixels[i] & ~other.pixels[i];
    }
    return Mask(width, height, result);
  }

  /// The number of pixels set in both this mask and [other] (same size).
  int overlap(Mask other) {
    _checkSize(other);
    var count = 0;
    for (var i = 0; i < pixels.length; i++) {
      if (pixels[i] != 0 && other.pixels[i] != 0) count++;
    }
    return count;
  }

  /// Whether this mask and [other] (same size) have the same pixels.
  bool samePixels(Mask other) {
    _checkSize(other);
    for (var i = 0; i < pixels.length; i++) {
      if (pixels[i] != other.pixels[i]) return false;
    }
    return true;
  }

  /// The 8-connected components of at least [minArea] pixels, largest first (ties: the one
  /// found first, row by row). Smaller ones are never built as masks.
  List<Mask> components({int minArea = 0}) {
    final (labels, areas) = _label(this);
    final order = [
      for (var i = 0; i < areas.length; i++)
        if (areas[i] >= minArea) i
    ]..sort((a, b) => areas[b].compareTo(areas[a]));
    return [for (final i in order) _maskOfLabel(labels, i + 1)];
  }

  Mask _maskOfLabel(Int32List labels, int label) {
    final result = Uint8List(pixels.length);
    for (var i = 0; i < result.length; i++) {
      if (labels[i] == label) result[i] = 255;
    }
    return Mask(width, height, result);
  }

  /// Splits this mask along [line]: the line, widened by [cutHalfWidth] to each side, is taken
  /// out, the rest falls apart into connected parts, and the removed pixels go back to the part
  /// they touch. Parts below [minCutPartShare] of the mask merge back into a neighbour (the
  /// nearest by centre if they touch none). Only the connected pieces of the mask the line
  /// crosses are cut; pieces it misses join the part whose centre is nearest.
  ///
  /// Returns the parts, largest first, or null if the line doesn't divide anything.
  List<Mask>? cutAlong(List<MaskPoint> line) {
    if (line.isEmpty) return null;
    final total = area;
    if (total == 0) return null;
    final stroke = strokeMask(width, height, line, cutHalfWidth);
    final (pieceLabels, pieceAreas) = _label(this);
    final crossed = <int>{};
    for (var i = 0; i < pixels.length; i++) {
      if (pieceLabels[i] > 0 && stroke.pixels[i] != 0) {
        crossed.add(pieceLabels[i]);
      }
    }
    if (crossed.isEmpty) return null;
    final crossedRest = Uint8List(pixels.length);
    for (var i = 0; i < pixels.length; i++) {
      if (crossed.contains(pieceLabels[i]) && stroke.pixels[i] == 0) {
        crossedRest[i] = 255;
      }
    }
    final (partLabels, partAreas) = _label(Mask(width, height, crossedRest));
    final minArea = total * minCutPartShare;
    final crossedBig =
        crossed.where((label) => pieceAreas[label - 1] >= minArea).length;
    final big = [
      for (var i = 0; i < partAreas.length; i++)
        if (partAreas[i] >= minArea) i + 1
    ];
    if (big.length < 2 || big.length <= crossedBig) return null;

    // Grow the big parts over the rest of the mask (removed pixels, small parts) by
    // breadth-first search, so each pixel joins the part it touches first.
    final owner =
        Int32List(pixels.length); // 0: unassigned, k: big part k (1-based)
    final queue = Int32List(pixels.length);
    var head = 0, tail = 0;
    for (var p = 0; p < big.length; p++) {
      final label = big[p];
      for (var i = 0; i < pixels.length; i++) {
        if (partLabels[i] == label) {
          owner[i] = p + 1;
          queue[tail++] = i;
        }
      }
    }
    while (head < tail) {
      final i = queue[head++];
      final x = i % width, y = i ~/ width;
      for (var dy = -1; dy <= 1; dy++) {
        final ny = y + dy;
        if (ny < 0 || ny >= height) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          if (nx < 0 || nx >= width) continue;
          final n = ny * width + nx;
          if (owner[n] != 0 || pixels[n] == 0) continue;
          owner[n] = owner[i];
          queue[tail++] = n;
        }
      }
    }

    // Unreached pixels (pieces the line missed, detached specks): each piece joins the part
    // whose centre is nearest to its own.
    final centres = List.generate(big.length, (_) => [0.0, 0.0, 0.0]);
    for (var i = 0; i < pixels.length; i++) {
      final o = owner[i];
      if (o == 0) continue;
      final c = centres[o - 1];
      c[0] += i % width;
      c[1] += i ~/ width;
      c[2]++;
    }
    final unreached = Uint8List(pixels.length);
    for (var i = 0; i < pixels.length; i++) {
      if (pixels[i] != 0 && owner[i] == 0) unreached[i] = 255;
    }
    final (restLabels, restAreas) = _label(Mask(width, height, unreached));
    if (restAreas.isNotEmpty) {
      final sums = List.generate(restAreas.length, (_) => [0.0, 0.0]);
      for (var i = 0; i < pixels.length; i++) {
        final l = restLabels[i];
        if (l == 0) continue;
        sums[l - 1][0] += i % width;
        sums[l - 1][1] += i ~/ width;
      }
      final target = List.generate(restAreas.length, (r) {
        final rx = sums[r][0] / restAreas[r], ry = sums[r][1] / restAreas[r];
        var best = 0;
        var bestDistance = double.infinity;
        for (var p = 0; p < big.length; p++) {
          final c = centres[p];
          final dx = c[0] / c[2] - rx, dy = c[1] / c[2] - ry;
          final distance = dx * dx + dy * dy;
          if (distance < bestDistance) {
            bestDistance = distance;
            best = p;
          }
        }
        return best + 1;
      });
      for (var i = 0; i < pixels.length; i++) {
        final l = restLabels[i];
        if (l != 0) owner[i] = target[l - 1];
      }
    }

    final parts = [
      for (var p = 1; p <= big.length; p++) Uint8List(pixels.length),
    ];
    for (var i = 0; i < pixels.length; i++) {
      final o = owner[i];
      if (o != 0) parts[o - 1][i] = 255;
    }
    final masks = [for (final part in parts) Mask(width, height, part)];
    final areas = [for (final mask in masks) mask.area];
    final order = [for (var i = 0; i < masks.length; i++) i]
      ..sort((a, b) => areas[b].compareTo(areas[a]));
    return [for (final i in order) masks[i]];
  }

  /// The smallest box holding every set pixel and the mask cropped to it; null if empty.
  ({PixelBox box, Mask mask})? trimmed() {
    final box = bounds;
    if (box == null) return null;
    return (box: box, mask: cropped(box));
  }
}

/// Labels the 8-connected components of [mask]: a label per pixel (0 outside, 1… inside, in
/// the order found row by row) and each label's area.
(Int32List, List<int>) _label(Mask mask) {
  final width = mask.width, height = mask.height, pixels = mask.pixels;
  final labels = Int32List(pixels.length);
  final areas = <int>[];
  final stack = Int32List(pixels.length);
  for (var start = 0; start < pixels.length; start++) {
    if (pixels[start] == 0 || labels[start] != 0) continue;
    final label = areas.length + 1;
    var count = 0, top = 0;
    stack[top++] = start;
    labels[start] = label;
    while (top > 0) {
      final i = stack[--top];
      count++;
      final x = i % width, y = i ~/ width;
      for (var dy = -1; dy <= 1; dy++) {
        final ny = y + dy;
        if (ny < 0 || ny >= height) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          if (nx < 0 || nx >= width) continue;
          final n = ny * width + nx;
          if (pixels[n] == 0 || labels[n] != 0) continue;
          labels[n] = label;
          stack[top++] = n;
        }
      }
    }
    areas.add(count);
  }
  return (labels, areas);
}

/// A [width] × [height] mask of the pixels whose centre lies inside [polygon] (closed
/// automatically; even-odd rule). Fewer than three points give an empty mask.
Mask polygonMask(int width, int height, List<MaskPoint> polygon) {
  final mask = Mask.empty(width, height);
  if (polygon.length < 3) return mask;
  final crossings = <double>[];
  for (var y = 0; y < height; y++) {
    final cy = y + 0.5;
    crossings.clear();
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i], b = polygon[(i + 1) % polygon.length];
      if ((a.y <= cy && b.y > cy) || (b.y <= cy && a.y > cy)) {
        crossings.add(a.x + (cy - a.y) / (b.y - a.y) * (b.x - a.x));
      }
    }
    crossings.sort();
    for (var k = 0; k + 1 < crossings.length; k += 2) {
      // Pixels with centre x + 0.5 in [from, to).
      final from = math.max(0, (crossings[k] - 0.5).ceil());
      final to = math.min(width, (crossings[k + 1] - 0.5).ceil());
      for (var x = from; x < to; x++) {
        mask.pixels[y * width + x] = 255;
      }
    }
  }
  return mask;
}

/// A [width] × [height] mask of the pixels whose centre lies within [radius] of [line] (a
/// polyline; a single point stamps a disc): a brush stroke.
Mask strokeMask(int width, int height, List<MaskPoint> line, double radius) {
  final mask = Mask.empty(width, height);
  if (line.isEmpty || radius <= 0) return mask;
  final segments = line.length == 1
      ? [(line[0], line[0])]
      : [for (var i = 0; i + 1 < line.length; i++) (line[i], line[i + 1])];
  final r2 = radius * radius;
  for (final (a, b) in segments) {
    final x0 = math.max(0, (math.min(a.x, b.x) - radius).floor());
    final x1 = math.min(width - 1, (math.max(a.x, b.x) + radius).ceil());
    final y0 = math.max(0, (math.min(a.y, b.y) - radius).floor());
    final y1 = math.min(height - 1, (math.max(a.y, b.y) + radius).ceil());
    final dx = b.x - a.x, dy = b.y - a.y;
    final length2 = dx * dx + dy * dy;
    for (var y = y0; y <= y1; y++) {
      final py = y + 0.5;
      for (var x = x0; x <= x1; x++) {
        final px = x + 0.5;
        var t =
            length2 == 0 ? 0.0 : ((px - a.x) * dx + (py - a.y) * dy) / length2;
        t = t.clamp(0.0, 1.0);
        final ex = a.x + t * dx - px, ey = a.y + t * dy - py;
        if (ex * ex + ey * ey <= r2) mask.pixels[y * width + x] = 255;
      }
    }
  }
  return mask;
}

/// [boxMask] (a mask of [box]'s size in an image of [sourceWidth] × [sourceHeight]) placed into
/// a [width] × [height] mask of the same image at another scale (nearest neighbour: each target
/// pixel takes the source pixel under its centre).
Mask placeBoxMask(
  PixelBox box,
  Mask boxMask, {
  required int sourceWidth,
  required int sourceHeight,
  required int width,
  required int height,
}) {
  if (boxMask.width != box.width || boxMask.height != box.height) {
    throw ArgumentError('The mask (${boxMask.width} × ${boxMask.height}) '
        'must have the box\'s size ($box)');
  }
  final mask = Mask.empty(width, height);
  final sx = width / sourceWidth, sy = height / sourceHeight;
  final x0 = math.max(0, (box.x * sx).floor());
  final x1 = math.min(width, ((box.x + box.width) * sx).ceil());
  final y0 = math.max(0, (box.y * sy).floor());
  final y1 = math.min(height, ((box.y + box.height) * sy).ceil());
  for (var y = y0; y < y1; y++) {
    final sourceY = ((y + 0.5) / sy).floor() - box.y;
    if (sourceY < 0 || sourceY >= box.height) continue;
    for (var x = x0; x < x1; x++) {
      final sourceX = ((x + 0.5) / sx).floor() - box.x;
      if (sourceX < 0 || sourceX >= box.width) continue;
      if (boxMask.pixels[sourceY * box.width + sourceX] != 0) {
        mask.pixels[y * width + x] = 255;
      }
    }
  }
  return mask;
}

/// [work] (a mask of the whole drawing at working resolution) scaled to the drawing's
/// [drawingWidth] × [drawingHeight] pixels and trimmed: the figure's box in the drawing and its
/// mask of the box's size. Null if [work] is empty.
({PixelBox box, Mask mask})? maskToDrawing(
    Mask work, int drawingWidth, int drawingHeight) {
  final bounds = work.bounds;
  if (bounds == null) return null;
  final sx = drawingWidth / work.width, sy = drawingHeight / work.height;
  final x0 = math.max(0, (bounds.x * sx).floor());
  final x1 = math.min(drawingWidth, ((bounds.x + bounds.width) * sx).ceil());
  final y0 = math.max(0, (bounds.y * sy).floor());
  final y1 = math.min(drawingHeight, ((bounds.y + bounds.height) * sy).ceil());
  final region = Mask.empty(x1 - x0, y1 - y0);
  for (var y = y0; y < y1; y++) {
    final workY = math.min(work.height - 1, ((y + 0.5) / sy).floor());
    for (var x = x0; x < x1; x++) {
      final workX = math.min(work.width - 1, ((x + 0.5) / sx).floor());
      if (work.pixels[workY * work.width + workX] != 0) {
        region.pixels[(y - y0) * region.width + (x - x0)] = 255;
      }
    }
  }
  final trimmed = region.trimmed();
  if (trimmed == null) return null;
  final b = trimmed.box;
  return (
    box: PixelBox(x: x0 + b.x, y: y0 + b.y, width: b.width, height: b.height),
    mask: trimmed.mask,
  );
}
