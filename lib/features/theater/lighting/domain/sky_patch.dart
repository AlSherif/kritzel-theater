// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

/// The sky behind something painted on a drawing (owner, 2026-12-31: "the sun should not be
/// visible at night even a drawn one"): a small picture that continues the drawing's colours
/// from around a box across it, so the stage can cover a sun painted on a background plate
/// while the time hides it. Not a paint-out of the plate (ADR-0015 does that from the cut-out's
/// mask, in the library): the stage's stand-in where the plate still shows the sun.
///
/// [rgba] is the drawing ([width] × [height] pixels, straight RGBA), [left], [top], [right],
/// [bottom] the box in its pixels. The colours come from a ring just outside the box (as wide
/// as a twentieth of the box's shorter side, at least 2 pixels), in [grid] steps along each
/// side that has room in the drawing: each step takes the median colour of its pixels, so a
/// thin stroke that crosses the ring (a ray's tip) leaves no trace, and a step whose colour is
/// still far from the ring's median (a neighbouring drawing) takes that median, so only paper
/// and sky continue. Each cell of the patch blends the steps of its row and its column by how near
/// their sides are. Returns [grid] × [grid] pixels of straight RGBA, or null when no side has
/// room (the box fills the drawing) or the box is empty.
Uint8List? skyPatch(
  Uint8List rgba,
  int width,
  int height, {
  required int left,
  required int top,
  required int right,
  required int bottom,
  int grid = skyPatchGrid,
}) {
  left = left.clamp(0, width);
  right = right.clamp(0, width);
  top = top.clamp(0, height);
  bottom = bottom.clamp(0, height);
  final w = right - left, h = bottom - top;
  if (w < 2 || h < 2 || rgba.length < width * height * 4) return null;
  final ring = math.max(2, math.min(w, h) ~/ 20);

  // The median colour (each channel by itself) of the pixels in [x0, x1) × [y0, y1), or null
  // outside the drawing: a stroke thinner than half the cell (a ray's tip) leaves no trace.
  List<double>? colourOf(int x0, int y0, int x1, int y1) {
    x0 = math.max(0, x0);
    y0 = math.max(0, y0);
    x1 = math.min(width, x1);
    y1 = math.min(height, y1);
    if (x1 <= x0 || y1 <= y0) return null;
    final n = (x1 - x0) * (y1 - y0);
    final r = Uint8List(n), g = Uint8List(n), b = Uint8List(n);
    var at = 0;
    for (var y = y0; y < y1; y++) {
      var i = (y * width + x0) * 4;
      for (var x = x0; x < x1; x++, i += 4, at++) {
        r[at] = rgba[i];
        g[at] = rgba[i + 1];
        b[at] = rgba[i + 2];
      }
    }
    r.sort();
    g.sort();
    b.sort();
    return [r[n ~/ 2].toDouble(), g[n ~/ 2].toDouble(), b[n ~/ 2].toDouble()];
  }

  List<List<double>>? side(bool has, List<double>? Function(int step) sample) {
    if (!has) return null;
    final steps = [for (var i = 0; i < grid; i++) sample(i)];
    return steps.any((s) => s == null) ? null : steps.cast<List<double>>();
  }

  int along(int from, int length, int step) => from + length * step ~/ grid;
  final sides = (
    left: side(
        left - ring >= 0,
        (i) => colourOf(left - ring, along(top, h, i), left,
            math.max(along(top, h, i) + 1, along(top, h, i + 1)))),
    right: side(
        right + ring <= width,
        (i) => colourOf(right, along(top, h, i), right + ring,
            math.max(along(top, h, i) + 1, along(top, h, i + 1)))),
    top: side(
        top - ring >= 0,
        (i) => colourOf(along(left, w, i), top - ring,
            math.max(along(left, w, i) + 1, along(left, w, i + 1)), top)),
    bottom: side(
        bottom + ring <= height,
        (i) => colourOf(
            along(left, w, i),
            bottom,
            math.max(along(left, w, i) + 1, along(left, w, i + 1)),
            bottom + ring)),
  );
  final all = [
    ...?sides.left,
    ...?sides.right,
    ...?sides.top,
    ...?sides.bottom,
  ];
  if (all.isEmpty) return null;

  // The ring's median colour, and every step that is far from it replaced by it.
  double medianOf(int channel) {
    final values = [for (final c in all) c[channel]]..sort();
    return values[values.length ~/ 2];
  }

  final median = [medianOf(0), medianOf(1), medianOf(2)];
  for (final c in all) {
    final far = (c[0] - median[0]).abs() +
        (c[1] - median[1]).abs() +
        (c[2] - median[2]).abs();
    if (far > skyPatchFar) c.setAll(0, median);
  }

  final out = Uint8List(grid * grid * 4);
  for (var j = 0; j < grid; j++) {
    final v = (j + 0.5) / grid;
    for (var i = 0; i < grid; i++) {
      final u = (i + 0.5) / grid;
      var r = 0.0, g = 0.0, b = 0.0, total = 0.0;
      void add(List<List<double>>? steps, int at, double distance) {
        if (steps == null) return;
        final weight = 1 / (distance * distance + 1e-3);
        r += steps[at][0] * weight;
        g += steps[at][1] * weight;
        b += steps[at][2] * weight;
        total += weight;
      }

      add(sides.left, j, u);
      add(sides.right, j, 1 - u);
      add(sides.top, i, v);
      add(sides.bottom, i, 1 - v);
      final o = (j * grid + i) * 4;
      out[o] = (r / total).round().clamp(0, 255);
      out[o + 1] = (g / total).round().clamp(0, 255);
      out[o + 2] = (b / total).round().clamp(0, 255);
      out[o + 3] = 255;
    }
  }
  return out;
}

/// The patch's size in cells along each side.
const skyPatchGrid = 16;

/// How far (the sum over red, green and blue, of 765) a ring step may be from the ring's
/// median colour and still count as sky.
const skyPatchFar = 90.0;

/// How far beyond its box a painted sky body is covered, as a share of the box's sides: the
/// cover's soft edge lies there, and ray tips and the pencil's edge reach past the box the
/// scan drew.
const skyCoverMargin = 0.1;
