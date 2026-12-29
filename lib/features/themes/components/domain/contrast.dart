// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// Colour arithmetic for the look (design system section 8): WCAG 2 contrast and mixing, on
// 32-bit ARGB integers. Pure Dart.

double _channel(int c) {
  final v = c / 255;
  return v <= 0.03928
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
}

/// The relative luminance of an opaque colour (WCAG 2).
double relativeLuminance(int argb) =>
    0.2126 * _channel((argb >> 16) & 0xFF) +
    0.7152 * _channel((argb >> 8) & 0xFF) +
    0.0722 * _channel(argb & 0xFF);

/// The contrast ratio of two opaque colours, 1 to 21 (WCAG 2).
double contrastRatio(int a, int b) {
  final la = relativeLuminance(a), lb = relativeLuminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [a] mixed [t] of the way toward [b], opaque.
int mixArgb(int a, int b, double t) {
  int ch(int shift) {
    final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
    return (x + (y - x) * t).round().clamp(0, 255);
  }

  return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// [over] at [opacity] laid on [under], opaque.
int layArgb(int over, double opacity, int under) =>
    mixArgb(under, over, opacity.clamp(0, 1));

/// [colour] moved toward [toward] in small steps until it has at least [ratio] against
/// [against] (or is [toward]).
int withContrast(int colour, int against, double ratio, {required int toward}) {
  var c = colour | 0xFF000000;
  for (var i = 1; i <= 20 && contrastRatio(c, against) < ratio; i++) {
    c = mixArgb(colour, toward, i / 20);
  }
  return c;
}

/// Of [candidates], the one with the highest contrast against [against].
int mostContrasting(Iterable<int> candidates, int against) => candidates.reduce(
    (a, b) => contrastRatio(a, against) >= contrastRatio(b, against) ? a : b);
