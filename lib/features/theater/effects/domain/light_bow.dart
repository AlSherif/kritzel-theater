// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'light_rig.dart';
import 'stage_detail.dart';

// A rainbow made of light (plan weather-renderers, T5, revision 4; docs/evaluations/
// weather-renderers.md, "The rainbow" and "How soft a real bow is"): where the bow stands
// opposite the key, its soft colour ramp (bells of alpha over a continuous hue, blurred once),
// its shimmer, its appearing with a bloom and a few glints, and when it comes by itself after
// rain. Pure Dart; `LightBow` draws it.

/// A rainbow variant (`variants.json`, renderer `rainbow`; looks version 2): [strength]
/// multiplies the ramp's alphas (the main bow at most 0.30 × it); [secondary] the second bow's
/// strength (0: none; at the full level, also at lean with [secondaryLean]); [band] the darker
/// sky between the bows and [lift] the brighter inside (factors, full level only); [width] a
/// factor on the bows' widths; [soft] a factor on the ramp's one blur; [pale] 0..0.9 how far
/// the colours are mixed toward white; [shimmer] the depth of the brightness waves; [bloom]
/// how far the strength swells when it appears; [sparkle] the glints while it appears at the
/// full and the lean level; [glintEvery] seconds between the glints while it stands (full
/// level; 0: none); [glowStrip] the alpha of the glow strip (screen).
final class BowLook {
  const BowLook({
    this.strength = 1,
    this.secondary = 1,
    this.secondaryLean = false,
    this.band = 1,
    this.lift = 1,
    this.width = 1,
    this.soft = 1,
    this.pale = 0,
    this.shimmer = 1,
    this.bloom = 1.5,
    this.sparkle = (14, 8),
    this.glintEvery = 0,
    this.glowStrip = 0.8,
  });

  /// `rainbow.bright`, the default.
  static const BowLook bright = BowLook();

  final double strength;
  final double secondary;
  final bool secondaryLean;
  final double band;
  final double lift;
  final double width;
  final double soft;
  final double pale;
  final double shimmer;
  final double bloom;
  final (int, int) sparkle;
  final double glintEvery;
  final double glowStrip;

  BowLook clamped() => BowLook(
        strength: strength.clamp(0.1, 2.0),
        secondary: secondary.clamp(0.0, 2.0),
        secondaryLean: secondaryLean,
        band: band.clamp(0.0, 2.0),
        lift: lift.clamp(0.0, 2.0),
        width: width.clamp(0.5, 1.5),
        soft: soft.clamp(0.5, 2.0),
        pale: pale.clamp(0.0, 0.9),
        shimmer: shimmer.clamp(0.0, 2.0),
        bloom: bloom.clamp(1.0, 2.0),
        sparkle: (sparkle.$1.clamp(0, 24), sparkle.$2.clamp(0, 16)),
        glintEvery: glintEvery.clamp(0.0, 30.0),
        glowStrip: glowStrip.clamp(0.0, 1.0),
      );

  /// This look as a bow that came by itself after rain ([strength] × [factor], the main bow
  /// only, its glints at [factor]).
  BowLook byItself(double factor) => BowLook(
        strength: strength * factor,
        secondary: 0,
        band: 0,
        lift: lift,
        width: width,
        soft: soft,
        pale: pale,
        shimmer: shimmer,
        bloom: bloom,
        sparkle: sparkle,
        glintEvery: 0,
        glowStrip: glowStrip,
      );

  /// The glints while it appears at [level] (none at minimal).
  int glintsAt(StageDetail level) => switch (level) {
        StageDetail.full => sparkle.$1,
        StageDetail.lean => sparkle.$2,
        StageDetail.minimal => 0,
      };

  /// Whether the second bow (and, at full, the darker sky between) is drawn at [level].
  bool secondAt(StageDetail level) =>
      secondary > 0 &&
      (level == StageDetail.full ||
          (secondaryLean && level == StageDetail.lean));
}

/// Where a bow stands: its centre ([cx], [cy]), the main bow's radius [radius] (R: its red
/// edge's old place), its top, and the band where its legs fade out ([fadeFrom] to [fadeTo],
/// stage units from the top).
typedef BowPlace = ({
  double cx,
  double cy,
  double radius,
  double top,
  double fadeFrom,
  double fadeTo,
});

/// A rectangle (stage units).
typedef BowRect = ({double left, double top, double width, double height});

/// The bow opposite a key at [arc] (degrees on the sun's path: 0 the left horizon, 90
/// overhead) in [picture]: its centre at x0 + w × (0.5 + 0.3 × cos arc), so a morning sun on the
/// left puts it on the right; R = 0.56 h; its top at y0 + h × (0.04 + 0.16 × sin arc), higher for
/// a low sun (a key below the horizon counts as on it); the legs fade out between 40 % and 56 %
/// of the picture's height (the stage knows no horizon).
BowPlace bowOf(double arc, BowRect picture) {
  final a = arc * math.pi / 180;
  final h = picture.height;
  final r = 0.56 * h;
  final top = picture.top + h * (0.04 + 0.16 * math.max(0.0, math.sin(a)));
  return (
    cx: picture.left + picture.width * (0.5 + 0.3 * math.cos(a)),
    cy: top + r,
    radius: r,
    top: top,
    fadeFrom: picture.top + 0.40 * h,
    fadeTo: picture.top + 0.56 * h,
  );
}

/// The ramp's extent across the radius (shares of R) and its length in texels.
abstract final class BowRamp {
  static const double inner = 0.60, outer = 1.42;
  static const int texels = 256;

  /// The share of R at texel [i].
  static double radiusAt(int i) => inner + (outer - inner) * i / (texels - 1);

  /// The texel's coordinate (0..texels) of [share] of R.
  static double texelOf(double share) =>
      ((share - inner) / (outer - inner) * (texels - 1) + 0.5)
          .clamp(0.5, texels - 0.5);

  /// The main bow's peak alpha at strength 1 and the second's.
  /// (The second's 0.118 keeps it at most 0.4 of the main bow's peak after the blur, which
  /// lowers the narrower main bow more.)
  static const double peak = 0.30, secondPeak = 0.118;
}

/// The hue of the spectrum at [u] (0 violet … 1 red), ARGB.
int bowHue(double u) {
  const spectrum = [
    [150, 90, 255], [90, 110, 255], [60, 170, 230], [60, 210, 150], //
    [170, 225, 90], [255, 235, 80], [255, 170, 55], [255, 70, 55],
  ];
  final x = u.clamp(0.0, 1.0) * (spectrum.length - 1);
  final i = math.min(spectrum.length - 2, x.floor());
  final f = x - i;
  int ch(int c) =>
      (spectrum[i][c] + (spectrum[i + 1][c] - spectrum[i][c]) * f).round();
  return 0xFF000000 | ch(0) << 16 | ch(1) << 8 | ch(2);
}

/// A bell of alpha (cos²) around [centre] with the half-width [half]: 1 at the centre, 0 from
/// [half] away; no plateau and no edge.
double bowBell(double p, double centre, double half) {
  final d = (p - centre).abs() / half;
  if (d >= 1) return 0;
  final c = math.cos(d * math.pi / 2);
  return c * c;
}

/// The bow's colour ramp (revision 4: a shimmer, not stripes): [BowRamp.texels] premultiplied
/// RGBA values (0..1) from 0.60 R inside to 1.42 R outside; each part a bell of alpha over a
/// continuous hue: the brighter inside and the darker sky between (full only), the main bow
/// (violet at 0.885 R to red at 1.015 R, its peak 0.30 at 0.95 R), the second bow (the hue
/// reversed and mixed toward white, its peak 0.12 at 1.275 R, a third wider) when [second] and
/// [look] draws it at [level]; all × [look]'s strength, mixed toward white by its paleness (and
/// 0.35 toward `#EBF0FF` under a [moon]), then blurred once along its length with a Gaussian of
/// 0.014 R (4.4 texels), its first and last texels cleared.
Float32List bowRamp(BowLook look, StageDetail level,
    {bool moon = false, bool second = true}) {
  final l = look.clamped();
  const n = BowRamp.texels;
  final raw = Float32List(n * 4);
  final full = level == StageDetail.full;
  final withSecond = second && l.secondAt(level);
  final w = l.width;
  void add(int i, int argb, double alpha) {
    if (alpha <= 0) return;
    var c = argb;
    if (l.pale > 0) c = _mix(c, 0xFFFFFFFF, l.pale);
    if (moon) c = _mix(c, 0xFFEBF0FF, 0.35);
    final a = alpha * l.strength;
    raw[i * 4] += ((c >> 16) & 0xFF) / 255 * a;
    raw[i * 4 + 1] += ((c >> 8) & 0xFF) / 255 * a;
    raw[i * 4 + 2] += (c & 0xFF) / 255 * a;
    raw[i * 4 + 3] += a;
  }

  for (var i = 0; i < n; i++) {
    final p = BowRamp.radiusAt(i);
    add(i, bowHue((p - 0.885) / 0.13),
        BowRamp.peak * bowBell(p, 0.95, 0.095 * w));
    if (withSecond) {
      add(i, _mix(bowHue(1 - (p - 1.20) / 0.15), 0xFFFFFFFF, 0.25),
          BowRamp.secondPeak * l.secondary * bowBell(p, 1.275, 0.13 * w));
      if (full) add(i, 0xFF46506E, 0.05 * l.band * bowBell(p, 1.095, 0.045));
    }
    if (full && l.lift > 0) {
      final lift = p < 0.88
          ? ((p - 0.62) / 0.26).clamp(0.0, 1.0)
          : ((0.95 - p) / 0.07).clamp(0.0, 1.0);
      add(i, 0xFFFFFFFF, 0.04 * l.lift * lift);
    }
  }
  // The one blur: a Gaussian of 0.014 R along the ramp, so the softness costs nothing a frame.
  final sigma = 0.014 / (BowRamp.outer - BowRamp.inner) * (n - 1) * l.soft;
  final reach = (sigma * 3.2).ceil();
  final out = Float32List(n * 4);
  for (var i = 1; i < n - 1; i++) {
    var sum = 0.0;
    final acc = [0.0, 0.0, 0.0, 0.0];
    for (var j = math.max(0, i - reach); j <= math.min(n - 1, i + reach); j++) {
      final wgt = math.exp(-((j - i) * (j - i)) / (2 * sigma * sigma));
      sum += wgt;
      for (var q = 0; q < 4; q++) {
        acc[q] += raw[j * 4 + q] * wgt;
      }
    }
    for (var q = 0; q < 4; q++) {
      out[i * 4 + q] = (acc[q] / sum).clamp(0.0, 1.0);
    }
  }
  return out;
}

/// The bow's brightness along its arc ([s] 0..1 from one leg to the other) at [t] seconds:
/// at the full level two slow waves that pass through each other and a finer one that makes
/// it glisten, 0.82 on average and between 0.62 and 1 at [depth] 1 (the fastest wave 0.23 Hz);
/// at lean the whole bow breathes between 0.9 and 1 at 0.1 Hz; at minimal and under
/// [reduceMotion] it is still (1).
double bowShimmer(double s, double t,
    {StageDetail level = StageDetail.full,
    double depth = 1,
    bool reduceMotion = false}) {
  if (reduceMotion || level == StageDetail.minimal) return 1;
  const tau = 2 * math.pi;
  if (level == StageDetail.lean) {
    return 0.95 + 0.05 * math.sin(tau * 0.1 * t);
  }
  final wave = 0.10 * math.sin(tau * (1.5 * s - 0.10 * t)) +
      0.06 * math.sin(tau * (2.5 * s + 0.17 * t)) +
      0.04 * math.sin(tau * (7 * s - 0.23 * t));
  return (0.82 + depth * wave).clamp(0.45, 1.0);
}

/// How the bright part leans across the bow at [s] and [t] (full level): the ring at 0.90 R is
/// multiplied by 1 + this and the ring at 1.00 R by 1 − this.
double bowLean(double s, double t, {bool reduceMotion = false}) =>
    reduceMotion ? 0 : 0.12 * math.sin(2 * math.pi * (0.07 * t + s));

/// The fastest wave of the shimmer (Hz).
const double bowShimmerHz = 0.23;

/// The bow's strength [t] seconds after it began to appear: it fades in over 1.8 s while it
/// swells to [bloom] times at 1.2 s and settles to exactly 1 by 2.6 s (one slow swell, not a
/// flash); under [reduceMotion] the plain fade.
double bowAppear(double t, {double bloom = 1.5, bool reduceMotion = false}) {
  if (t <= 0) return 0;
  final x = (t / 1.8).clamp(0.0, 1.0);
  final fade = x * x * (3 - 2 * x);
  if (reduceMotion || bloom <= 1) return fade;
  double bump;
  if (t < 1.2) {
    final s = math.sin(t / 1.2 * math.pi / 2);
    bump = s * s;
  } else if (t < 2.6) {
    final c = math.cos((t - 1.2) / 1.4 * math.pi / 2);
    bump = c * c;
  } else {
    bump = 0;
  }
  return fade * (1 + (bloom - 1) * bump);
}

/// The seconds a bow takes to go.
const double bowFadeOutSeconds = 2.5;

/// The seconds the bow that comes by itself stands.
const double bowByItselfSeconds = 8;

/// One glint on the bow: where it is (stage units), its size (stage units), its colour (ARGB)
/// and its brightness now (0..1).
typedef BowGlint = ({
  double x,
  double y,
  double size,
  int colour,
  double alpha
});

/// The glints travelling along the bow [t] seconds after it began to appear: [count] of them,
/// one born every 1.6 s ÷ [count] from 0.2 s on, each living 0.45 s (0.12 s in, 0.33 s out), at
/// a radius between 0.90 and 1.00 R, from the key's side ([keyArc]) to the other end, drifting
/// 2° along the arc; 1.2 to 2.5 % of [stageHeight] large, in the bow's colour at its radius.
/// Only those inside [picture] and above the legs' fade are given. With [every] > 0 one more
/// glint every [every] seconds after the appearing (a glowing bow). None under [reduceMotion].
List<BowGlint> bowGlints(
    double t, int count, BowPlace bow, double keyArc, BowRect picture,
    {double stageHeight = 900, double every = 0, bool reduceMotion = false}) {
  if (reduceMotion) return const [];
  final glints = <BowGlint>[];
  final fromLeft = math.cos(keyArc * math.pi / 180) > 0;
  final dir = fromLeft ? -1.0 : 1.0;
  final f0 = fromLeft ? math.pi - 0.3 : 0.3;
  void glint(int i, double born, double along) {
    final q = (t - born) / 0.45;
    if (q <= 0 || q >= 1) return;
    final e = q < 0.27 ? q / 0.27 : 1 - (q - 0.27) / 0.73;
    final phi = f0 + dir * (along * (math.pi - 0.6) + 0.035 * q);
    final share = 0.90 + 0.10 * _hash(i);
    final rr = bow.radius * share;
    final x = bow.cx + rr * math.cos(phi), y = bow.cy - rr * math.sin(phi);
    if (y > bow.fadeFrom ||
        y < picture.top ||
        x < picture.left + 8 ||
        x > picture.left + picture.width - 8) {
      return;
    }
    glints.add((
      x: x,
      y: y,
      size: stageHeight * (0.012 + 0.013 * _hash(i + 7)) * (0.6 + 0.4 * e),
      colour: bowHue((share - 0.885) / 0.13),
      alpha: e,
    ));
  }

  for (var i = 0; i < count; i++) {
    glint(i, 0.2 + i * 1.6 / count, (i + _hash(i + 3) * 0.6) / count);
  }
  if (every > 0 && t > 2.3) {
    final k = ((t - 2.3) / every).floor();
    for (final j in [k - 1, k]) {
      if (j < 0) continue;
      glint(100 + j, 2.3 + j * every, _hash(200 + j) * 0.9);
    }
  }
  return glints;
}

/// When a bow comes by itself (plan weather-renderers, Decision 11; the owner, 2026-12-26:
/// "yes but maybe a bit fainter"): the strength it plays at, or null for none. Once per scene
/// ([hadOne]), when rain ended inside it ([rainEnded]) into a weather that defines
/// `afterRain` ([afterRain]: `clear` and `sunny`, 0.6), at a [time] with a sky that is no night,
/// under a sun ([key] not the moon) lower than 42° (arc up to 42 or from 138, above the
/// horizon), not [indoors] and not where a rainbow is drawn ([drawn]).
double? afterRainBow({
  required bool rainEnded,
  required double? afterRain,
  required TimeLook time,
  required KeyLight key,
  required bool indoors,
  required bool hadOne,
  required bool drawn,
}) {
  if (!rainEnded || afterRain == null || afterRain <= 0) return null;
  if (!time.hasSky || time.isNight || key.moon || indoors || hadOne || drawn) {
    return null;
  }
  final arc = key.arc;
  if (arc <= 0 || arc >= 180 || (arc > 42 && arc < 138)) return null;
  return afterRain;
}

int _mix(int a, int b, double t) {
  int ch(int shift) {
    final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
    return (x + (y - x) * t).round().clamp(0, 255);
  }

  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

double _hash(int i) {
  final x = math.sin(i * 12.9898) * 43758.5453;
  return x - x.floorToDouble();
}
