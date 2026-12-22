// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// The looks spike's grades (plan looks-spike, items 1–5; docs/evaluations/looks.md): one colour
// grade of the whole stage per look axis (the time of day, the season, the scene weather, the
// mood look), combined in a fixed order into the one grade the shader `stage_grade.frag` draws
// in a single pass, plus a grade of the sky region and the glows' scaling. Pure Dart like
// light_rules.dart: prototypes for the lab, not played by the runner. The values come from the
// draft look definitions (tool/story_player/looks/); format v5 names them by id.

/// A colour grade of the whole stage: [saturation], [contrast] and [level] are 1 for unchanged;
/// [tint] (ARGB) pulls every colour toward it by [tintAmount], keeping its brightness; [warm],
/// [green] and [cool] scale the saturation of the reds, oranges and yellows, of the greens and
/// of the blues and purples (a season's "stronger warm colours"); [shadows] and [highlights]
/// split-tone the dark and the light colours by [split]; [vignette] darkens the stage's edges
/// toward [vignetteColour].
final class LookGrade {
  const LookGrade({
    this.saturation = 1,
    this.contrast = 1,
    this.level = 1,
    this.tint = 0xFFFFFFFF,
    this.tintAmount = 0,
    this.warm = 1,
    this.green = 1,
    this.cool = 1,
    this.shadows = 0xFF808080,
    this.highlights = 0xFF808080,
    this.split = 0,
    this.vignette = 0,
    this.vignetteColour = 0xFF000000,
  });

  /// No change at all (the `none` entry of every axis).
  static const LookGrade neutral = LookGrade();

  final double saturation;
  final double contrast;
  final double level;
  final int tint;
  final double tintAmount;
  final double warm;
  final double green;
  final double cool;
  final int shadows;
  final int highlights;
  final double split;
  final double vignette;
  final int vignetteColour;

  /// Whether it changes the stage's colours at all.
  bool get grades =>
      (saturation - 1).abs() > 0.001 ||
      (contrast - 1).abs() > 0.001 ||
      (level - 1).abs() > 0.001 ||
      tintAmount > 0.001 ||
      (warm - 1).abs() > 0.001 ||
      (green - 1).abs() > 0.001 ||
      (cool - 1).abs() > 0.001 ||
      split > 0.001 ||
      vignette > 0.001;

  /// This grade [amount] of the way from [neutral] (0: no change; 1: as defined; more for a
  /// stronger look). Tints, split and vignette scale their amount; the factors their distance
  /// from 1.
  LookGrade scaled(double amount) {
    double f(double v) => 1 + (v - 1) * amount;
    return LookGrade(
      saturation: f(saturation),
      contrast: f(contrast),
      level: f(level),
      tint: tint,
      tintAmount: tintAmount * amount,
      warm: f(warm),
      green: f(green),
      cool: f(cool),
      shadows: shadows,
      highlights: highlights,
      split: split * amount,
      vignette: vignette * amount,
      vignetteColour: vignetteColour,
    );
  }

  /// This grade under a night of [darkness] (0..1): the level's darkening and the vignette
  /// fade as the night deepens (the night already darkens; measured in the lab: the spooky
  /// look's level 0.9 and vignette 0.5 over a strong night left the figures unreadable).
  LookGrade atNight(double darkness) {
    final d = darkness.clamp(0.0, 1.0);
    return LookGrade(
      saturation: saturation,
      contrast: contrast,
      level: level < 1 ? 1 + (level - 1) * (1 - d) : level,
      tint: tint,
      tintAmount: tintAmount,
      warm: warm,
      green: green,
      cool: cool,
      shadows: shadows,
      highlights: highlights,
      split: split,
      vignette: vignette * (1 - 0.7 * d),
      vignetteColour: vignetteColour,
    );
  }

  /// The ranges a grade is held in after [combine] (so no stack of looks breaks the stage).
  static const ({double min, double max}) saturationRange =
      (min: 0.45, max: 1.6);
  static const ({double min, double max}) contrastRange = (min: 0.7, max: 1.35);
  static const ({double min, double max}) levelRange = (min: 0.45, max: 1.2);
  static const double maxTint = 0.45;
  static const double maxSplit = 0.4;
  static const double maxVignette = 0.65;

  /// The grades of one scene combined, in the order [order] gives them (the time of day, then
  /// the season, the weather and the mood look last, so the mood colours the whole scene):
  /// factors multiply; the tints mix by their amounts (the later one wins ties), their amount is
  /// the combined cover `1 − Π(1 − a)`; the split tones the same; the strongest vignette wins.
  /// The result is held in the ranges above: the saturation never goes below 0.45, so no
  /// combination turns the stage plain grey (the boring look's "less colour but not grey").
  static LookGrade combine(List<LookGrade> grades) {
    var sat = 1.0, con = 1.0, lev = 1.0, warm = 1.0, green = 1.0, cool = 1.0;
    var tintKeep = 1.0, splitKeep = 1.0;
    var tr = 0.0, tg = 0.0, tb = 0.0, tw = 0.0;
    var sr = 0.0, sg = 0.0, sb = 0.0, hr = 0.0, hg = 0.0, hb = 0.0, sw = 0.0;
    var vignette = 0.0;
    var vignetteColour = 0xFF000000;
    for (final g in grades) {
      sat *= g.saturation;
      con *= g.contrast;
      lev *= g.level;
      warm *= g.warm;
      green *= g.green;
      cool *= g.cool;
      if (g.tintAmount > 0) {
        tintKeep *= 1 - g.tintAmount.clamp(0.0, 1.0);
        tr += _ch(g.tint, 16) * g.tintAmount;
        tg += _ch(g.tint, 8) * g.tintAmount;
        tb += _ch(g.tint, 0) * g.tintAmount;
        tw += g.tintAmount;
      }
      if (g.split > 0) {
        splitKeep *= 1 - g.split.clamp(0.0, 1.0);
        sr += _ch(g.shadows, 16) * g.split;
        sg += _ch(g.shadows, 8) * g.split;
        sb += _ch(g.shadows, 0) * g.split;
        hr += _ch(g.highlights, 16) * g.split;
        hg += _ch(g.highlights, 8) * g.split;
        hb += _ch(g.highlights, 0) * g.split;
        sw += g.split;
      }
      if (g.vignette > vignette) {
        vignette = g.vignette;
        vignetteColour = g.vignetteColour;
      }
    }
    int argb(double r, double g, double b, double w) => w <= 0
        ? 0xFF808080
        : 0xFF000000 |
            (r / w).round().clamp(0, 255) << 16 |
            (g / w).round().clamp(0, 255) << 8 |
            (b / w).round().clamp(0, 255);
    return LookGrade(
      saturation: sat.clamp(saturationRange.min, saturationRange.max),
      contrast: con.clamp(contrastRange.min, contrastRange.max),
      level: lev.clamp(levelRange.min, levelRange.max),
      tint: tw <= 0 ? 0xFFFFFFFF : argb(tr, tg, tb, tw),
      tintAmount: (1 - tintKeep).clamp(0.0, maxTint),
      warm: warm.clamp(0.3, 1.8),
      green: green.clamp(0.3, 1.8),
      cool: cool.clamp(0.3, 1.8),
      shadows: argb(sr, sg, sb, sw),
      highlights: argb(hr, hg, hb, sw),
      split: (1 - splitKeep).clamp(0.0, maxSplit),
      vignette: vignette.clamp(0.0, maxVignette),
      vignetteColour: vignetteColour,
    );
  }

  static double _ch(int argb, int shift) => ((argb >> shift) & 0xFF).toDouble();

  /// The grade [t] of the way from [a] to [b] (a look change within a scene, plan scene-looks):
  /// every factor, amount and colour in between.
  static LookGrade lerp(LookGrade a, LookGrade b, double t) {
    double l(double x, double y) => x + (y - x) * t;
    return LookGrade(
      saturation: l(a.saturation, b.saturation),
      contrast: l(a.contrast, b.contrast),
      level: l(a.level, b.level),
      tint: lerpArgb(a.tint, b.tint, t),
      tintAmount: l(a.tintAmount, b.tintAmount),
      warm: l(a.warm, b.warm),
      green: l(a.green, b.green),
      cool: l(a.cool, b.cool),
      shadows: lerpArgb(a.shadows, b.shadows, t),
      highlights: lerpArgb(a.highlights, b.highlights, t),
      split: l(a.split, b.split),
      vignette: l(a.vignette, b.vignette),
      vignetteColour: lerpArgb(a.vignetteColour, b.vignetteColour, t),
    );
  }
}

/// The colour [t] of the way from [a] to [b] (ARGB, channel by channel).
int lerpArgb(int a, int b, double t) {
  int ch(int shift) {
    final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
    return (x + (y - x) * t).round().clamp(0, 255);
  }

  return ch(24) << 24 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

/// A grade of the sky region only (times of day: "color shaders especially for the sky
/// region"): the top of the stage pulled toward [colour] by [amount] (keeping some of its
/// brightness, [keep]), fading out from the top edge to [height] (share of the stage's height,
/// softened over the lower [softness] of it). The stage's drawings have no sky mask: the top
/// band stands for the sky, which on children's drawings it nearly always is.
final class SkyGrade {
  const SkyGrade({
    this.colour = 0xFFFFFFFF,
    this.amount = 0,
    this.height = 0.45,
    this.softness = 0.6,
    this.keep = 0.6,
  });

  static const SkyGrade none = SkyGrade();

  final int colour;
  final double amount;
  final double height;
  final double softness;
  final double keep;

  bool get grades => amount > 0.001;

  /// The sky grade [t] of the way from [a] to [b].
  static SkyGrade lerp(SkyGrade a, SkyGrade b, double t) {
    double l(double x, double y) => x + (y - x) * t;
    double shape(double x, double y) => a.amount <= 0
        ? y
        : b.amount <= 0
            ? x
            : l(x, y);
    return SkyGrade(
      // From or to no sky grade only the amount changes (the colour would flash white).
      colour: a.amount <= 0
          ? b.colour
          : b.amount <= 0
              ? a.colour
              : lerpArgb(a.colour, b.colour, t),
      amount: l(a.amount, b.amount),
      height: shape(a.height, b.height),
      softness: shape(a.softness, b.softness),
      keep: shape(a.keep, b.keep),
    );
  }

  /// The share of [colour] at [y] (0 = top, 1 = bottom of the stage).
  double weightAt(double y) {
    if (amount <= 0 || height <= 0) return 0;
    final start = height * (1 - softness.clamp(0.0, 1.0));
    if (y <= start) return amount;
    if (y >= height) return 0;
    final t = (y - start) / (height - start);
    return amount * (1 - t * t * (3 - 2 * t));
  }
}

/// How the looks scale every glow (mood looks and the boring look): [strength] and [reach] are
/// factors; [core] 0..1 moves the light into the source's centre (1: bright only in the middle,
/// the boring look's "tiny light sources"); [colour] scales the glow colour's saturation;
/// [rays] scales the sun's rays (0: none); [twinkle] scales the stars' and flames' motion.
final class GlowScale {
  const GlowScale({
    this.strength = 1,
    this.reach = 1,
    this.core = 0,
    this.colour = 1,
    this.rays = 1,
    this.twinkle = 1,
  });

  static const GlowScale none = GlowScale();

  final double strength;
  final double reach;
  final double core;
  final double colour;
  final double rays;
  final double twinkle;

  /// Two scales after each other (the mood's and the boring look's).
  GlowScale then(GlowScale other) => GlowScale(
        strength: strength * other.strength,
        reach: reach * other.reach,
        core: math.max(core, other.core),
        colour: colour * other.colour,
        rays: rays * other.rays,
        twinkle: twinkle * other.twinkle,
      );
}

/// [argb] with its saturation scaled by [factor] (about its luminance), for the glows' colour.
int saturateArgb(int argb, double factor) {
  final r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
  final l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  int ch(int v) => (l + (v - l) * factor).round().clamp(0, 255);
  return (argb & 0xFF000000) | ch(r) << 16 | ch(g) << 8 | ch(b);
}

/// The colour at hue [hue] (degrees), saturation [s] and value [v] (0..1), as opaque ARGB.
int hsvArgb(double hue, double s, double v) {
  final h = (hue % 360 + 360) % 360 / 60;
  final c = v * s;
  final x = c * (1 - ((h % 2) - 1).abs());
  final (r, g, b) = switch (h.floor()) {
    0 => (c, x, 0.0),
    1 => (x, c, 0.0),
    2 => (0.0, c, x),
    3 => (0.0, x, c),
    4 => (x, 0.0, c),
    _ => (c, 0.0, x),
  };
  final m = v - c;
  int ch(double u) => ((u + m) * 255).round().clamp(0, 255);
  return 0xFF000000 | ch(r) << 16 | ch(g) << 8 | ch(b);
}

/// The hue (degrees), saturation and value of [argb].
(double, double, double) argbHsv(int argb) {
  final r = ((argb >> 16) & 0xFF) / 255,
      g = ((argb >> 8) & 0xFF) / 255,
      b = (argb & 0xFF) / 255;
  final hi = math.max(r, math.max(g, b)), lo = math.min(r, math.min(g, b));
  final d = hi - lo;
  double h;
  if (d == 0) {
    h = 0;
  } else if (hi == r) {
    h = 60 * (((g - b) / d) % 6);
  } else if (hi == g) {
    h = 60 * ((b - r) / d + 2);
  } else {
    h = 60 * ((r - g) / d + 4);
  }
  return ((h + 360) % 360, hi == 0 ? 0 : d / hi, hi);
}
