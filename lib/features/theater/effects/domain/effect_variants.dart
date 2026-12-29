// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'light_rules.dart';
import 'look_grade.dart';
import 'stage_detail.dart';

// The effect variants of the looks spike (plan looks-spike, items 5–7; Decision 4): every
// variant is a parameter set of one renderer (the lightning of `ThunderFlash`, the clouds' sky
// band, the rain and snow of `LitParticles`, the stars, sun and moon (once of the corner sky, gone
// since plan lights-quick-wins; their values are kept and unused), the magic glow, the rainbow
// of `LightBow`), picked by a mood look or named by the writer by id (`lightning.diagonal`,
// `clouds.storm` …). The values come from the draft definitions (`variants.json`); these types,
// their ranges and the rules stay code. Pure Dart. The renderers live in the part `weather`;
// `BowLook` moved here from its `light_bow.dart` (review "Lights & stage" H3), since the scene
// look (`StageLook`) and the part `looks` carry it.

/// The bolt a lightning draws: [none] (sheet lightning: only the sky flashes), [zigzag] (the
/// lighting spike's short paper bolt, now the boring look's "lame lightning"), [diagonal] (a
/// long jagged bolt slanting across the sky), [forked] (a diagonal bolt with side branches).
enum BoltShape { none, zigzag, diagonal, forked }

/// One lightning variant. [flashes] 1–2 (never more: no strobe), each [ThunderRules.flashSeconds]
/// long and at least [ThunderRules.flashGapSeconds] apart; [flash] 0..1 the flash's brightness
/// at normal strength; [sharp] true for a snap-on flash (a tenth of the flash rising instead of a
/// quarter); [darkSky] 0..0.5 how much the stage darkens before and between the flashes (the
/// scary storm's dark sky); [boltWidth] stage units; [branches] 0–3 side forks; [angleDeg] the
/// bolt's slant from straight down; [length] share of the stage's height; [shake] 0..1;
/// [boltColour] and [edgeColour] ARGB.
final class LightningLook {
  const LightningLook({
    this.shape = BoltShape.zigzag,
    this.flashes = 2,
    this.flash = 0.6,
    this.sharp = false,
    this.darkSky = 0,
    this.boltWidth = 16,
    this.branches = 0,
    this.angleDeg = 0,
    this.length = 0.3,
    this.shake = 1,
    this.boltColour = 0xFFFFE45C,
    this.edgeColour = 0xFFE0A21A,
  });

  /// The lighting spike's thunder, unchanged (the boring look's lame one).
  static const LightningLook lame = LightningLook();

  final BoltShape shape;
  final int flashes;
  final double flash;
  final bool sharp;
  final double darkSky;
  final double boltWidth;
  final int branches;
  final double angleDeg;
  final double length;
  final double shake;
  final int boltColour;
  final int edgeColour;

  /// Held in its ranges: at most two flashes and a flash of at most 0.95 (no strobe, no
  /// white-out), at most three branches.
  LightningLook clamped() => LightningLook(
        shape: shape,
        flashes: flashes.clamp(1, ThunderRules.flashes),
        flash: flash.clamp(0.0, 0.95),
        sharp: sharp,
        darkSky: darkSky.clamp(0.0, 0.5),
        boltWidth: boltWidth.clamp(4.0, 40.0),
        branches: branches.clamp(0, 3),
        angleDeg: angleDeg.clamp(-45.0, 45.0),
        length: length.clamp(0.15, 0.85),
        shake: shake.clamp(0.0, 1.5),
        boltColour: boltColour,
        edgeColour: edgeColour,
      );

  /// The flash's brightness (0..1) at [t] seconds into a lightning of [strength]: the
  /// lighting spike's rule ([ThunderRules.flashAt]) with this variant's count, brightness and
  /// rise; the gap between flashes never shorter than the spike's 0.38 s.
  double flashAt(double t, LightStrength strength) {
    final rise = sharp ? 0.1 : 0.25;
    for (var i = 0; i < flashes.clamp(1, ThunderRules.flashes); i++) {
      final start =
          i * (ThunderRules.flashSeconds + ThunderRules.flashGapSeconds);
      final x = (t - start) / ThunderRules.flashSeconds;
      if (x >= 0 && x <= 1) {
        final shape = x < rise ? x / rise : 1 - (x - rise) / (1 - rise);
        final peak = (flash * (0.6 + 0.65 * strength.value)).clamp(0.0, 0.95);
        return shape * peak * (i == 0 ? 1 : 0.7);
      }
    }
    return 0;
  }

  /// How long it plays (seconds): its flashes or its shake, whichever is longer, plus the
  /// dark sky's ease out.
  double get seconds => math.max(
      ThunderRules.shakeSeconds,
      flashes.clamp(1, ThunderRules.flashes) *
              (ThunderRules.flashSeconds + ThunderRules.flashGapSeconds) +
          (darkSky > 0 ? 0.6 : 0));
}

/// A cloud variant. Since plan weather-renderers the stage draws no clouds: [shade] 0..0.5 says
/// how dark the top of the sky turns ([skyBand]); [count], [size], [speed], [alpha],
/// [colours], [band] and [wobble] are kept from the cut-out clouds (looks version 2 reads
/// them, a later drawn-clouds renderer may use them) but draw nothing now.
final class CloudLook {
  const CloudLook({
    this.count = 7,
    this.size = (220, 380),
    this.speed = 26,
    this.alpha = 0.92,
    this.colours = const [],
    this.band = 0.3,
    this.shade = 0.12,
    this.wobble = 0,
  });

  final int count;
  final (double, double) size;
  final double speed;
  final double alpha;
  final List<int> colours;
  final double band;
  final double shade;
  final double wobble;

  /// How much the top of the sky darkens for these clouds (plan weather-renderers: the stage
  /// draws no clouds; 0.1 + 1.3 × [shade], at most 0.5): fluffy 0.18, rain 0.33, storm 0.49.
  double get skyBand => (0.1 + 1.3 * shade).clamp(0.0, 0.5);

  static (double, double) _clampedSize((double, double) size) {
    final min = size.$1.clamp(60.0, 600.0);
    return (min, size.$2.clamp(min, 700.0));
  }

  CloudLook clamped() => CloudLook(
        count: count.clamp(1, 16),
        size: _clampedSize(size),
        speed: speed.clamp(2.0, 220.0),
        alpha: alpha.clamp(0.2, 1.0),
        colours: colours.take(5).toList(),
        band: band.clamp(0.1, 0.6),
        shade: shade.clamp(0.0, 0.5),
        wobble: wobble.clamp(0.0, 1.0),
      );
}

/// A rain or snow variant (the streams of `LitParticles`, plan weather-renderers): [count]
/// particles at intensity 1 at the full detail level (held under the per-effect cap; the level's
/// particle factor scales it), [speed] a factor on the recipe's speed, [size] a factor on its
/// size, [slantDeg] the fall's slant from straight down (wind; [slant], the sideways share of
/// the speed, wins when given), [sway] a factor on the sideways sway (snow), [alpha] 0..1,
/// [tint] 0..0.4 the stage tint a stream effect brings (a rain sky), [streak] a factor on a
/// drop's streak length, [glint] 0..0.1 the share of drops that glint (snow: sparkles a flake a
/// second), [splash] whether the near drops splash where they land (both only at the full
/// detail level).
final class StreamLook {
  const StreamLook({
    this.count = 140,
    this.speed = 1,
    this.size = 1,
    this.slantDeg = 8,
    this.sway = 1,
    this.alpha = 0.85,
    this.tint = 0.2,
    this.streak = 1,
    this.slant,
    this.glint = 0.025,
    this.splash = true,
  });

  final int count;
  final double speed;
  final double size;
  final double slantDeg;
  final double sway;
  final double alpha;
  final double tint;
  final double streak;
  final double? slant;
  final double glint;
  final bool splash;

  /// The fall's sideways share of the speed (vx ÷ vy).
  double get slope => slant ?? math.tan(slantDeg * math.pi / 180);

  StreamLook clamped() => StreamLook(
        count: count.clamp(5, 150),
        speed: speed.clamp(0.2, 2.5),
        size: size.clamp(0.4, 2.0),
        slantDeg: slantDeg.clamp(-50.0, 50.0),
        sway: sway.clamp(0.0, 3.0),
        alpha: alpha.clamp(0.2, 1.0),
        tint: tint.clamp(0.0, 0.4),
        streak: streak.clamp(0.3, 3.0),
        slant: slant?.clamp(-1.2, 1.2),
        glint: glint.clamp(0.0, 0.1),
        splash: splash,
      );
}

/// The stars, sun and moon of the sky (the drawn ones' glows): [rays] the sun's ray count (0:
/// none); [glow] a factor on the bodies' glows; [droop] 0..1 the boring look's sagging rays and
/// slower twinkle (the "lame scale"). [sunScale], [moonScale] (the bodies' size), [moonFull] (a
/// full moon), [starCount], [starSize] and [twinkle] (the stars') were the corner sky's: since
/// plan lights-quick-wins the stage adds no sky bodies, so they are read, kept and unused
/// (Decision 5) where a drawn body doesn't use them.
final class SkyBodiesLook {
  const SkyBodiesLook({
    this.sunScale = 1,
    this.moonScale = 1,
    this.rays = 12,
    this.moonFull = false,
    this.starCount = 1,
    this.starSize = 1,
    this.twinkle = 1,
    this.glow = 1,
    this.sunGlow = 1,
    this.moonGlow = 1,
    this.droop = 0,
  });

  static const SkyBodiesLook plain = SkyBodiesLook();

  final double sunScale;
  final double moonScale;
  final int rays;
  final bool moonFull;
  final double starCount;
  final double starSize;
  final double twinkle;

  /// A factor on every sky body's glow (a mood's), times [sunGlow] or [moonGlow] (a sun or
  /// moon variant's own; kept apart so a moon variant never changes the sun's glow).
  final double glow;
  final double sunGlow;
  final double moonGlow;
  final double droop;

  /// The glow factor of the sun ([sun]) or the moon.
  double glowOf({required bool sun}) => glow * (sun ? sunGlow : moonGlow);

  SkyBodiesLook clamped() => SkyBodiesLook(
        sunScale: sunScale.clamp(0.4, 2.5),
        moonScale: moonScale.clamp(0.4, 2.5),
        rays: rays.clamp(0, 24),
        moonFull: moonFull,
        starCount: starCount.clamp(0.0, 4.0),
        starSize: starSize.clamp(0.4, 2.5),
        twinkle: twinkle.clamp(0.0, 3.0),
        glow: glow.clamp(0.0, 2.0),
        sunGlow: sunGlow.clamp(0.0, 2.0),
        moonGlow: moonGlow.clamp(0.0, 2.0),
        droop: droop.clamp(0.0, 1.0),
      );
}

/// The colour hints of a magic glow on a figure (item 7), as format v5 names them.
enum GlowHint {
  warm,
  golden,
  white,
  silver,
  blue,
  green,
  pink,
  purple,
  red,
  changing
}

/// A magic glow on a figure or an optional light (item 7): a halo behind it in [colours] (one
/// colour, or several it cycles through at [cycleHz]), [strength] 0..1, [reach] a share of the
/// figure's size beyond it, [pulseHz] a slow breathing (≤ 1 Hz), [sparkles] a few motes around
/// it (0..1).
final class MagicGlowLook {
  const MagicGlowLook({
    required this.colours,
    this.cycleHz = 0,
    this.strength = 0.7,
    this.reach = 0.5,
    this.pulseHz = 0.5,
    this.sparkles = 0,
  });

  final List<int> colours;
  final double cycleHz;
  final double strength;
  final double reach;
  final double pulseHz;
  final double sparkles;

  MagicGlowLook clamped() => MagicGlowLook(
        colours:
            colours.isEmpty ? const [0xFFFFD36B] : colours.take(6).toList(),
        cycleHz: cycleHz.clamp(0.0, 0.5),
        strength: strength.clamp(0.0, 1.0),
        reach: reach.clamp(0.1, 1.5),
        pulseHz: pulseHz.clamp(0.0, 1.0),
        sparkles: sparkles.clamp(0.0, 1.0),
      );

  /// The colour at [t] seconds: the one colour, or a walk around [colours] by hue (the shorter
  /// way round), one colour every 1 / [cycleHz] seconds, eased.
  int colourAt(double t) {
    final list = colours.isEmpty ? const [0xFFFFD36B] : colours;
    if (list.length == 1 || cycleHz <= 0) return list.first;
    final pos = (t * cycleHz) % list.length;
    final i = pos.floor();
    final f = pos - i;
    final e = f * f * (3 - 2 * f);
    final (h0, s0, v0) = argbHsv(list[i]);
    final (h1, s1, v1) = argbHsv(list[(i + 1) % list.length]);
    var dh = h1 - h0;
    if (dh > 180) dh -= 360;
    if (dh < -180) dh += 360;
    return hsvArgb(h0 + dh * e, s0 + (s1 - s0) * e, v0 + (v1 - v0) * e);
  }
}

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
