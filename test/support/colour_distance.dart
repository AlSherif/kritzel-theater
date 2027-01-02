// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// How far apart two drawn colours look (ARGB), for the tests of the effect looks.

/// The CIE76 distance (ΔE*ab) between [a] and [b].
double colourDistance(int a, int b) {
  final (l1, a1, b1) = _lab(a);
  final (l2, a2, b2) = _lab(b);
  final l = l1 - l2, x = a1 - a2, y = b1 - b2;
  return math.sqrt(l * l + x * x + y * y);
}

/// [top] drawn over [ground] at [alpha].
int over(int top, int ground, double alpha) {
  int ch(int shift) {
    final t = (top >> shift) & 0xFF, g = (ground >> shift) & 0xFF;
    return (g + (t - g) * alpha.clamp(0.0, 1.0)).round();
  }

  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

/// The hue (degrees) and the saturation (0..1, of HSV) of [argb].
(double, double) hueAndSaturation(int argb) {
  final r = ((argb >> 16) & 0xFF) / 255,
      g = ((argb >> 8) & 0xFF) / 255,
      b = (argb & 0xFF) / 255;
  final high = math.max(r, math.max(g, b)), low = math.min(r, math.min(g, b));
  final d = high - low;
  if (d == 0) return (0, 0);
  final hue = high == r
      ? (g - b) / d % 6
      : high == g
          ? (b - r) / d + 2
          : (r - g) / d + 4;
  return (hue * 60, d / high);
}

(double, double, double) _lab(int argb) {
  double lin(int shift) {
    final v = ((argb >> shift) & 0xFF) / 255;
    return v <= 0.04045
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = lin(16), g = lin(8), b = lin(0);
  double f(double t) => t > 216 / 24389
      ? math.pow(t, 1 / 3).toDouble()
      : (24389 / 27 * t + 16) / 116;
  final x = f((0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / 0.95047);
  final y = f(0.2126729 * r + 0.7151522 * g + 0.0721750 * b);
  final z = f((0.0193339 * r + 0.1191920 * g + 0.9503041 * b) / 1.08883);
  return (116 * y - 16, 500 * (x - y), 200 * (y - z));
}
