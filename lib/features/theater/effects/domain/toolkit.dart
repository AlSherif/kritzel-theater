// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'effect_rules.dart';

// The effect toolkit of the looks spike (plan looks-spike, item 8; the owner: "give the writer
// an adjustable effect tool … shader with color spectrum, particle effect with particle type,
// colors, speed, direction, frequence, reach. maybe even use a figure of the background or
// other figure as sprite for an effect?"): the parameters of a colour wash and of custom
// particles, their ranges and the rules that keep a wild choice from looking broken. Pure Dart;
// `ColourWash` and `CustomParticles` in presentation/ draw them.

/// Where a colour wash lies: the whole stage, the sky region (the top), the ground (the bottom)
/// or around a target (a figure or a stage point).
enum WashRegion { stage, sky, ground, target }

/// How a colour wash moves: [still]; [drift] (the colours slide slowly across); [pulse] (its
/// strength breathes); [cycle] (the colours rotate through the spectrum's places).
enum WashMotion { still, drift, pulse, cycle }

/// How a colour wash mixes with the stage: [tint] (colours toward the wash, keeping light and
/// dark: a blend of `color`), [glow] (light added: a blend of `screen`), [shade] (darkened
/// toward the wash: `multiply`).
enum WashBlend { tint, glow, shade }

/// A colour wash: a spectrum of 2–5 [colours] (ARGB) laid along [angleDeg] over [region],
/// [strength] 0..1, moving by [motion] at [speed] (cycles a minute, 0..12).
final class ColourWashSpec {
  const ColourWashSpec({
    required this.colours,
    this.region = WashRegion.stage,
    this.motion = WashMotion.still,
    this.blend = WashBlend.tint,
    this.strength = 0.35,
    this.speed = 3,
    this.angleDeg = 0,
    this.target,
    this.radius = 0.3,
  });

  final List<int> colours;
  final WashRegion region;
  final WashMotion motion;
  final WashBlend blend;
  final double strength;
  final double speed;
  final double angleDeg;

  /// The target's centre (0..1 of the stage) for [WashRegion.target].
  final ({double x, double y})? target;

  /// The target region's radius (share of the stage's height).
  final double radius;

  /// The strongest wash that still lets the drawing read (measured in the lab): 0.6 for a tint,
  /// 0.5 for light added, 0.45 for a shade.
  static double maxStrength(WashBlend blend) => switch (blend) {
        WashBlend.tint => 0.6,
        WashBlend.glow => 0.5,
        WashBlend.shade => 0.45,
      };

  /// Held in its ranges: 2–5 colours (one colour doubled, more cut), the strength under
  /// [maxStrength], speed 0..12 a minute (a cycle never faster than one colour in 5 s), the
  /// radius 0.08..0.8.
  ColourWashSpec clamped() {
    final list = colours.isEmpty
        ? const [0xFFFFD36B, 0xFFFF9FC8]
        : colours.length == 1
            ? [colours.first, colours.first]
            : colours.take(5).toList();
    return ColourWashSpec(
      colours: list,
      region: region,
      motion: motion,
      blend: blend,
      strength: strength.clamp(0.0, maxStrength(blend)),
      speed: speed.clamp(0.0, 12.0),
      angleDeg: angleDeg % 360,
      target: target == null
          ? null
          : (x: target!.x.clamp(0.0, 1.0), y: target!.y.clamp(0.0, 1.0)),
      radius: radius.clamp(0.08, 0.8),
    );
  }

  /// The wash's strength at [t] seconds (a pulse breathes between 55 % and 100 %).
  double strengthAt(double t) => motion == WashMotion.pulse
      ? strength *
          (0.775 +
              0.225 * math.sin(t * 2 * math.pi * speed.clamp(0.0, 12.0) / 60))
      : strength;

  /// How far the spectrum has moved at [t] seconds (0..1 of its length; drift and cycle).
  double shiftAt(double t) =>
      motion == WashMotion.drift || motion == WashMotion.cycle
          ? (t * speed.clamp(0.0, 12.0) / 60) % 1
          : 0;
}

/// The particle shapes of the toolkit: lit paper drawn in code, points of light ([spark], [flake],
/// [drop]), or a [sprite] (a figure's cut-out or a box of the backdrop).
enum ToolkitShape { star, dot, scrap, heart, leaf, drop, flake, spark, sprite }

/// Where custom particles come from: a figure ([role]), a point on the stage, a light source of
/// the drawing, or a stage edge.
enum ParticleSource {
  role,
  point,
  light,
  edgeTop,
  edgeLeft,
  edgeRight,
  edgeBottom
}

/// Custom particles: [shape] in 1–5 [colours]; [speed] stage units a second; [directionDeg]
/// (clockwise from "to the right"; null with a [toward] target: aimed at it); [rate] particles a
/// second; [reach] how far they fly (stage units; with [speed] it sets the lifetime unless
/// [lifetime] is given); [spread] degrees around the direction; [gravity] stage units a second²
/// (negative: they rise); [size] stage units; [burst] one burst instead of a stream;
/// [duration] seconds a stream runs (null: until stopped).
final class ParticleSpec {
  const ParticleSpec({
    this.shape = ToolkitShape.star,
    this.colours = const [],
    this.source = ParticleSource.point,
    this.at = (x: 0.5, y: 0.5),
    this.toward,
    this.speed = 160,
    this.directionDeg,
    this.rate = 20,
    this.reach = 400,
    this.lifetime,
    this.spread = 30,
    this.gravity = 0,
    this.size = 36,
    this.spin = 1,
    this.burst = false,
    this.duration,
  });

  final ToolkitShape shape;
  final List<int> colours;
  final ParticleSource source;

  /// The source's point (0..1 of the stage): the point itself, or the role's or light's centre
  /// as the host resolved it; unused for an edge.
  final ({double x, double y}) at;

  /// The target's centre (0..1 of the stage) when they fly toward something.
  final ({double x, double y})? toward;
  final double speed;
  final double? directionDeg;
  final double rate;
  final double reach;
  final double? lifetime;
  final double spread;
  final double gravity;
  final double size;
  final double spin;
  final bool burst;
  final double? duration;

  /// The ranges (measured in the lab: outside them a field reads as broken: invisible specks,
  /// a solid wall of sprites, particles gone before they are seen, or flickering).
  static const ({double min, double max}) speedRange = (min: 10, max: 900);
  static const ({double min, double max}) rateRange = (min: 1, max: 60);
  static const ({double min, double max}) reachRange = (min: 40, max: 2400);
  static const ({double min, double max}) lifetimeRange = (min: 0.4, max: 10);
  static const ({double min, double max}) sizeRange = (min: 10, max: 140);
  static const ({double min, double max}) gravityRange = (min: -600, max: 1200);

  /// The largest a sprite particle may be drawn (stage units): a figure as confetti must stay
  /// small enough that the stage still reads.
  static const double maxSpriteSize = 90;

  /// Held in its ranges: 1–5 colours, spread 0..360, sprites at most [maxSpriteSize].
  ParticleSpec clamped() => ParticleSpec(
        shape: shape,
        colours: colours.take(5).toList(),
        source: source,
        at: (x: at.x.clamp(0.0, 1.0), y: at.y.clamp(0.0, 1.0)),
        toward: toward == null
            ? null
            : (x: toward!.x.clamp(0.0, 1.0), y: toward!.y.clamp(0.0, 1.0)),
        speed: speed.clamp(speedRange.min, speedRange.max),
        directionDeg: directionDeg == null ? null : directionDeg! % 360,
        rate: rate.clamp(rateRange.min, rateRange.max),
        reach: reach.clamp(reachRange.min, reachRange.max),
        lifetime: lifetime?.clamp(lifetimeRange.min, lifetimeRange.max),
        spread: spread.clamp(0.0, 360.0),
        gravity: gravity.clamp(gravityRange.min, gravityRange.max),
        size: size.clamp(sizeRange.min,
            shape == ToolkitShape.sprite ? maxSpriteSize : sizeRange.max),
        spin: spin.clamp(0.0, 8.0),
        burst: burst,
        duration: duration?.clamp(0.5, 60.0),
      );

  /// Seconds a particle lives: [lifetime], else long enough to fly [reach] at [speed].
  double get life => (lifetime ?? reach / math.max(1.0, speed))
      .clamp(lifetimeRange.min, lifetimeRange.max);

  /// The particles alive at once: [rate] × [life] for a stream, a burst's [rate] × 1 s, held
  /// under the per-effect cap ([ParticleBudget.perEffect]).
  int get alive => math.max(1,
      math.min(ParticleBudget.perEffect, (burst ? rate : rate * life).round()));

  /// The direction they fly (degrees): [directionDeg], else toward [toward] from [at], else
  /// away from the source's edge (an edge), else up.
  double heading({double aspect = 16 / 9}) {
    if (directionDeg case final d?) return d;
    if (toward case final t?) {
      return math.atan2(t.y - at.y, (t.x - at.x) * aspect) * 180 / math.pi;
    }
    return switch (source) {
      ParticleSource.edgeTop => 90,
      ParticleSource.edgeLeft => 0,
      ParticleSource.edgeRight => 180,
      _ => 270,
    };
  }
}
