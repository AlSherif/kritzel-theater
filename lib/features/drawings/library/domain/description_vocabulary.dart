// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'drawing_analysis.dart' show AnalysisLimits;
import 'figure.dart' show PixelBox;

/// A box in 0..1 of the analysed image: left [x0], top [y0], right [x1], bottom [y1] (the
/// convention of `test/fixtures/drawings/photos/expected.json`).
final class NormRect {
  NormRect(this.x0, this.y0, this.x1, this.y1) {
    for (final v in [x0, y0, x1, y1]) {
      if (!(v >= 0 && v <= 1)) {
        throw ArgumentError('A box lies in 0..1: [$x0, $y0, $x1, $y1]');
      }
    }
    if (x1 <= x0 || y1 <= y0) {
      throw ArgumentError('A box has a positive size: [$x0, $y0, $x1, $y1]');
    }
  }

  /// The box an answer meant: each value clamped to 0..1, inverted corners swapped; null when it
  /// is thinner than [minSide] on either side (or a value is not a number).
  static NormRect? sanitized(double a, double b, double c, double d,
      {double minSide = AnalysisLimits.minBoxSide}) {
    if (![a, b, c, d].every((v) => v.isFinite)) return null;
    double clamp(double v) => v.clamp(0.0, 1.0);
    final x0 = clamp(math.min(a, c)), x1 = clamp(math.max(a, c));
    final y0 = clamp(math.min(b, d)), y1 = clamp(math.max(b, d));
    if (x1 - x0 < minSide || y1 - y0 < minSide) return null;
    return NormRect(x0, y0, x1, y1);
  }

  final double x0;
  final double y0;
  final double x1;
  final double y1;

  double get width => x1 - x0;
  double get height => y1 - y0;
  double get area => width * height;

  /// Intersection over union with [other] (0 when they don't overlap).
  double iou(NormRect other) {
    final w = math.min(x1, other.x1) - math.max(x0, other.x0);
    final h = math.min(y1, other.y1) - math.max(y0, other.y0);
    if (w <= 0 || h <= 0) return 0;
    final inter = w * h;
    return inter / (area + other.area - inter);
  }

  /// The box in the pixels of a [width] × [height] image: rounded outwards, at least one pixel,
  /// inside the image.
  PixelBox toPixels(int width, int height) {
    final left = (x0 * width).floor().clamp(0, width - 1);
    final top = (y0 * height).floor().clamp(0, height - 1);
    final right = (x1 * width).ceil().clamp(left + 1, width);
    final bottom = (y1 * height).ceil().clamp(top + 1, height);
    return PixelBox(x: left, y: top, width: right - left, height: bottom - top);
  }

  /// `[x0, y0, x1, y1]`.
  List<double> toList() => [x0, y0, x1, y1];

  @override
  bool operator ==(Object other) =>
      other is NormRect &&
      other.x0 == x0 &&
      other.y0 == y0 &&
      other.x1 == x1 &&
      other.y1 == y1;

  @override
  int get hashCode => Object.hash(x0, y0, x1, y1);

  @override
  String toString() => 'NormRect($x0, $y0, $x1, $y1)';
}

/// A point in 0..1 of the analysed image: [x] from the left, [y] from the top.
final class NormPoint {
  NormPoint(this.x, this.y) {
    if (!(x >= 0 && x <= 1 && y >= 0 && y <= 1)) {
      throw ArgumentError('A point lies in 0..1: [$x, $y]');
    }
  }

  /// The point an answer meant, clamped to 0..1; null when a value is not a number.
  static NormPoint? sanitized(double x, double y) => x.isFinite && y.isFinite
      ? NormPoint(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0))
      : null;

  final double x;
  final double y;

  /// `[x, y]`.
  List<double> toList() => [x, y];

  @override
  bool operator ==(Object other) =>
      other is NormPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'NormPoint($x, $y)';
}

/// How big a thing is in its own world, as a starting scale on stage: a mouse is smaller than a
/// house even when both are drawn the same size.
enum SizeClass { tiny, small, medium, large, huge }
