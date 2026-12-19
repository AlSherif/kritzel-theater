// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'effect_look.dart';

// Colours of an effect from the scene drawing's main colours (plan effects-spike, Decision 4).
// Pure Dart (no Flutter): when the format change makes these rules part of the script's meaning,
// they move to the theater's domain.

/// One of a drawing's main colours (as `drawings` measures them: ARGB and its share of the ink).
typedef DrawingColour = ({int argb, double share});

/// Crayon colours for a scene without a drawing (paper) or without a fitting colour.
abstract final class FallbackColours {
  static const int gold = 0xFFFFC94D;
  static const int cream = 0xFFFFF6D8;
  static const int sunYellow = 0xFFFFD54A;
  static const int lampOrange = 0xFFFFB45C;
  static const int nightBlue = 0xFF27345E;
  static const int moon = 0xFFF6EBC0;
  static const int rainBlue = 0xFF5B8FD0;
  static const int crayonGrey = 0xFF8A94A6;
  static const int cloudWhite = 0xFFF7F4EE;
  static const int cloudGrey = 0xFFA7AEB9;
  static const int snowWhite = 0xFFFFFFFF;
  static const int iceBlue = 0xFFD8E9FA;
  static const List<int> leaves = [0xFFE0733D, 0xFFE9B23A, 0xFF7DAA45];
  static const List<int> sparkle = [gold, 0xFFFF8FB1, 0xFF8FD3FF];
}

/// The palette of [kind] (ARGB, most important first) from a drawing's main [colours] (none: a
/// paper scene), darkened for a spooky [mood]:
/// - sparkle: the lightest strong colour of the drawing, then gold and cream;
/// - night: the drawing's darkest blue (else crayon night blue) deepened, then moon cream;
/// - day: the drawing's warmest yellow or orange (else sun yellow), then cream;
/// - light (lamp): the night's colour for the dark around the light, then the warmest colour
///   (else lamp orange) for its glow;
/// - rain: the drawing's blue (else crayon blue), then crayon grey;
/// - wind: the drawing's strong colours as leaves (else autumn leaves);
/// - clouds: cloud white and grey, toward the drawing's darkest blue;
/// - snow: white and ice blue;
/// - figure kinds: the sparkle palette (they draw nothing of their own; a figure sparkle uses it).
List<int> effectPalette(EffectKind kind, List<DrawingColour> colours,
    {EffectMood mood = EffectMood.cheerful}) {
  final hsl = [for (final c in colours) _Hsl.of(c.argb)];
  final strong = [
    for (final c in hsl)
      if (c.s >= 0.35 && c.l >= 0.25 && c.l <= 0.85) c
  ];
  _Hsl? blue({double minS = 0.2}) {
    final blues = [
      for (final c in hsl)
        if (c.h >= 185 && c.h <= 260 && c.s >= minS) c
    ];
    return blues.isEmpty ? null : blues.reduce((a, b) => a.l <= b.l ? a : b);
  }

  _Hsl? warm() {
    final warms = [
      for (final c in strong)
        if (c.h >= 25 && c.h <= 65) c
    ];
    return warms.isEmpty ? null : warms.reduce((a, b) => a.s >= b.s ? a : b);
  }

  final List<int> palette = switch (kind) {
    _ when kind == EffectKind.sparkle || kind.isFigure => [
        if (strong.isNotEmpty)
          strong.reduce((a, b) => a.l >= b.l ? a : b).withLightness(0.7).argb,
        FallbackColours.gold,
        FallbackColours.cream,
        if (strong.isEmpty) ...FallbackColours.sparkle.skip(1),
      ],
    EffectKind.night => [
        blue()?.withLightness(0.2).withSaturation(0.6).argb ??
            FallbackColours.nightBlue,
        FallbackColours.moon,
      ],
    EffectKind.day => [
        warm()?.withLightness(0.65).argb ?? FallbackColours.sunYellow,
        FallbackColours.cream,
      ],
    EffectKind.light => [
        blue()?.withLightness(0.2).withSaturation(0.6).argb ??
            FallbackColours.nightBlue,
        warm()?.withLightness(0.7).argb ?? FallbackColours.lampOrange,
      ],
    EffectKind.rain => [
        blue(minS: 0.25)?.withLightness(0.55).argb ?? FallbackColours.rainBlue,
        FallbackColours.crayonGrey,
      ],
    EffectKind.wind => strong.length >= 2
        ? [
            for (final c in strong.take(3)) c.withLightness(0.55).argb,
          ]
        : FallbackColours.leaves,
    EffectKind.clouds => [
        FallbackColours.cloudWhite,
        switch (blue(minS: 0.1)) {
          final b? => _Hsl.of(FallbackColours.cloudGrey).towardHue(b.h).argb,
          null => FallbackColours.cloudGrey,
        },
      ],
    EffectKind.snow => const [
        FallbackColours.snowWhite,
        FallbackColours.iceBlue
      ],
    _ => FallbackColours.sparkle,
  };
  if (mood.darken <= 0) return palette;
  return [
    for (final argb in palette)
      _Hsl.of(argb).withLightness(_Hsl.of(argb).l * (1 - mood.darken)).argb,
  ];
}

/// [argb] blended toward [toward] by [t] (0..1), opaque.
int mixArgb(int argb, int toward, double t) {
  int channel(int shift) {
    final a = (argb >> shift) & 0xFF, b = (toward >> shift) & 0xFF;
    return (a + (b - a) * t).round().clamp(0, 255);
  }

  return 0xFF000000 | channel(16) << 16 | channel(8) << 8 | channel(0);
}

/// A colour as hue (degrees), saturation and lightness (0..1).
final class _Hsl {
  _Hsl(this.h, this.s, this.l);

  factory _Hsl.of(int argb) {
    final r = ((argb >> 16) & 0xFF) / 255,
        g = ((argb >> 8) & 0xFF) / 255,
        b = (argb & 0xFF) / 255;
    final max = math.max(r, math.max(g, b)), min = math.min(r, math.min(g, b));
    final l = (max + min) / 2;
    final d = max - min;
    if (d == 0) return _Hsl(0, 0, l);
    final s = d / (1 - (2 * l - 1).abs());
    final h = max == r
        ? 60 * (((g - b) / d) % 6)
        : max == g
            ? 60 * ((b - r) / d + 2)
            : 60 * ((r - g) / d + 4);
    return _Hsl(h < 0 ? h + 360 : h, s.clamp(0, 1), l);
  }

  final double h, s, l;

  _Hsl withLightness(double lightness) => _Hsl(h, s, lightness.clamp(0, 1));
  _Hsl withSaturation(double saturation) => _Hsl(h, saturation.clamp(0, 1), l);
  _Hsl towardHue(double hue) => _Hsl(hue, math.max(s, 0.12), l);

  int get argb {
    final c = (1 - (2 * l - 1).abs()) * s;
    final x = c * (1 - ((h / 60) % 2 - 1).abs());
    final m = l - c / 2;
    final (r, g, b) = switch (h) {
      < 60 => (c, x, 0.0),
      < 120 => (x, c, 0.0),
      < 180 => (0.0, c, x),
      < 240 => (0.0, x, c),
      < 300 => (x, 0.0, c),
      _ => (c, 0.0, x),
    };
    int byte(double v) => ((v + m) * 255).round().clamp(0, 255);
    return 0xFF000000 | byte(r) << 16 | byte(g) << 8 | byte(b);
  }
}
