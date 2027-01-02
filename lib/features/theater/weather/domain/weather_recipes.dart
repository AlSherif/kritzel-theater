// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart';

// The weather renderers' recipes (plan weather-renderers, T1; docs/evaluations/
// weather-renderers.md, "Recipes"): rain, hail, snow, sparks, sparkles and fog as particles of
// light, not paper. Each kind's counts follow the detail level (ADR-0037) within ADR-0022's
// caps; `LitParticles` draws them, one atlas draw per depth layer. Pure Dart.

/// What a lit particle field shows.
enum LitKind {
  /// Streaks of light with a bright head (rain, drizzle, downpour, storm rain).
  rain,

  /// Bright pellets that bounce once.
  hail,

  /// Soft discs in three focus levels that sway.
  snow,

  /// Hot streaks that cool from white to red (an impact, embers, the shape `spark`).
  sparks,

  /// Four-point glints and points of light, slow (a magic sparkle).
  sparkle,

  /// Three very large soft discs drifting over the rig's fog veil.
  fog,

  /// Pulsing points of light with a bloom that wander (plan effect-looks).
  fireflies,

  /// Four-point glints with a bloom, rising.
  risingStars,

  /// Lit puffs that are thrown up and settle.
  dust,

  /// Lit puffs that rise, drift and grow.
  smoke,

  /// Glowing dots that rise from a fire and cool.
  ember,

  /// Tongues of flame along their way, the second layer their pale core.
  flame,

  /// Drops of water that fall to the ground and leave a ring there (plan effect-forms).
  drop,

  /// Bubbles: a thin bright rim; they sway and pop.
  bubble,

  /// Clumps and flakes of snow, white with a cool shade.
  clump;

  /// Whether its particles always start in the field's area and live their life (none falls
  /// through the picture).
  bool get emitted =>
      this == fireflies ||
      this == risingStars ||
      this == dust ||
      this == smoke ||
      this == ember ||
      this == flame ||
      index >= drop.index;
}

/// How a lit field blends onto the stage.
enum LitBlend {
  /// Light that brightens what is behind it (rain, snow, fog).
  screen,

  /// Added light (sparks, glints).
  plus,

  /// Drawn over (hail's pellets, dust and smoke).
  over,

  /// Light that shows on pale paper too: drawn over by day, added in the dark (from a darkness
  /// of [glowDark] on). Added light is invisible on a white picture.
  glow;

  static const double glowDark = 0.35;
}

/// One depth layer of a field: its [share] of the particles, factors on their [speed], [size]
/// and [alpha], and whether it stands [behind] the figures (the far layer).
final class LitLayer {
  const LitLayer({
    required this.share,
    this.speed = 1,
    this.size = 1,
    this.alpha = 1,
    this.behind = false,
  });

  final double share;
  final double speed;
  final double size;
  final double alpha;
  final bool behind;
}

/// How one kind's lit particles are born and move (stage units, seconds).
///
/// [count] is the field's particles at intensity 1 at the full level (splashes included);
/// [speed] the fall's speed range, [slant] its sideways share (vx ÷ vy), [size] the drawn size
/// range (a streak's width, a disc's radius, a glint's span), [streak] the seconds of exposure a
/// drop's streak is long (length = speed × streak), [life] how long one lives (a fall ends when
/// it leaves the picture or lands), [sway] and [swayHz] the sideways sway, [gravity] and [drag]
/// (per second, sparks), [glint] the share that glints (snow: the sparkles a flake a second),
/// [splash] whether the near and middle drops splash where they land, [burst] one burst instead
/// of a stream (a stream emitted from a point spawns as fast as its particles live), [bounce]
/// the share of a pellet's speed kept on its one bounce (0: none), [blend] how it draws,
/// [layers] its depth layers.
final class LitRecipe {
  const LitRecipe({
    required this.kind,
    required this.count,
    this.layers = const [LitLayer(share: 1)],
    this.speed = (0, 0),
    this.slant = 0,
    this.size = (4, 8),
    this.streak = 0,
    this.life = (4, 6),
    this.sway = (0, 0),
    this.swayHz = (0, 0),
    this.gravity = 0,
    this.drag = (0, 0),
    this.glint = 0,
    this.splash = false,
    this.burst = false,
    this.bounce = 0,
    this.alpha = 1,
    this.blend = LitBlend.screen,
    this.spread = 0,
    this.grow = 0,
    this.growsFor = 1,
    this.lift = 1,
    this.apart = 0,
    this.window = 0,
    this.casing = false,
    this.puff = PuffLook.smoke,
  });

  final LitKind kind;
  final int count;
  final List<LitLayer> layers;
  final (double, double) speed;
  final double slant;
  final (double, double) size;
  final double streak;
  final (double, double) life;
  final (double, double) sway;
  final (double, double) swayHz;
  final double gravity;
  final (double, double) drag;
  final double glint;
  final bool splash;
  final bool burst;
  final double bounce;
  final double alpha;
  final LitBlend blend;

  /// How far a field emitted from a point fans out (degrees; 0: the kind's own: sparks over
  /// the upper half, ± 50° along a direction).
  final double spread;

  /// How much larger a particle is at the end of its life (a share of its size; puffs;
  /// negative: it shrinks, a flame).
  final double grow;

  /// The share of its life in which a puff grows to that.
  final double growsFor;

  /// The share of its speed that goes up (below 1 nothing starts downward: dust stays low).
  final double lift;

  /// How many of its widths a puff starts away from the others (0: anywhere); one that finds no
  /// room doesn't start.
  final double apart;

  /// The seconds over which a burst's particles start (0: all at once); each then lives out its
  /// life (a material that comes once, plan effect-forms).
  final double window;

  /// Whether a spark has a dark casing by day, so it shows on light paper.
  final bool casing;

  /// How a puff is coloured.
  final PuffLook puff;

  /// Whether its particles start in the field's area or where an emitter says and fly along a
  /// direction: every material's do, the magic sparkle's (a burst without drag) hang in the air.
  bool get emitted =>
      kind.emitted || (kind == LitKind.sparkle && (!burst || drag.$1 > 0));

  /// Whether its drops start as rings on the ground (a puddle that was hit).
  bool get onlyRings => kind == LitKind.drop && speed.$2 == 0;

  /// The particles alive at [detail] and [intensity] (0..1): the count × the level's particle
  /// factor, a quarter at intensity 0, within [ParticleBudget.perEffect]; glints and splashes
  /// only where [DetailBudget.glints] holds.
  int countAt(DetailBudget detail, {double intensity = 1}) => kind ==
          LitKind.fog
      // Fog's few drifts: all of them, or none at minimal (the grade's veil stays).
      ? (detail.level == StageDetail.minimal ? 0 : count)
      : math.min(
          ParticleBudget.perEffect,
          math.max(
              1,
              (count * detail.particleFactor * (0.25 + 0.75 * intensity))
                  .round()));

  /// Whether glints play at [detail].
  bool glintsAt(DetailBudget detail) => glint > 0 && detail.glints;

  /// Whether splashes play at [detail].
  bool splashesAt(DetailBudget detail) => splash && detail.glints;

  /// This recipe with only the layers [behind] (true: the far layer behind the figures) and
  /// their share of the count.
  LitRecipe part({required bool behind}) {
    final kept = [
      for (final l in layers)
        if (l.behind == behind) l
    ];
    final share = kept.fold<double>(0, (a, l) => a + l.share);
    // The two parts' counts add up to the whole one.
    final back = (count *
            layers
                .where((l) => l.behind)
                .fold<double>(0, (a, l) => a + l.share))
        .round();
    return _copy(
      count: behind ? back : count - back,
      layers: [
        for (final l in kept)
          LitLayer(
              share: share <= 0 ? 0 : l.share / share,
              speed: l.speed,
              size: l.size,
              alpha: l.alpha,
              behind: l.behind),
      ],
    );
  }

  /// This stream as one soft lot that comes and goes (plan effect-forms): about half its
  /// particles, started over [window] seconds, each moving as it does here and living out its
  /// life (at most 3 s).
  LitRecipe once(double window) => _copy(
      count: (count / 2).ceil(),
      burst: true,
      window: window,
      life: (math.min(life.$1, 2.4), math.min(life.$2, 3)));

  LitRecipe _copy(
          {int? count,
          List<LitLayer>? layers,
          bool? burst,
          double? window,
          (double, double)? life}) =>
      LitRecipe(
        kind: kind,
        count: count ?? this.count,
        layers: layers ?? this.layers,
        speed: speed,
        slant: slant,
        size: size,
        streak: streak,
        life: life ?? this.life,
        sway: sway,
        swayHz: swayHz,
        gravity: gravity,
        drag: drag,
        glint: glint,
        splash: splash,
        burst: burst ?? this.burst,
        bounce: bounce,
        alpha: alpha,
        blend: blend,
        spread: spread,
        grow: grow,
        growsFor: growsFor,
        lift: lift,
        apart: apart,
        window: window ?? this.window,
        casing: casing,
        puff: puff,
      );
}

/// How a puff (smoke, dust, powder) is coloured: its own [colours], mixed per puff; the light on
/// its bright side ([edge]; null: the scene's) and that light's share ([edgeShare]); and how
/// much of its own colour it keeps against the night's blue ([keeps]).
final class PuffLook {
  const PuffLook(this.colours,
      {this.edge,
      this.edgeShare = 0.75,
      this.keeps = 0,
      this.dense = false,
      this.rim});

  final List<int> colours;
  final int? edge;
  final double edgeShare, keeps;

  /// Whether it is drawn twice: a small puff would look too thin to keep its colour.
  final bool dense;

  /// The darker colour about a dense puff (dust), so each little cloud stands out from paper and
  /// grass alike; such a puff keeps its full strength longer.
  final int? rim;

  /// Smoke: one grey, white toward the light.
  static const PuffLook smoke = PuffLook([0xFF9C9B9B]);
}

/// The recipes (the evaluation's table: counts 150/90/53 rain, 110/66/39 hail, 140/84/49 snow,
/// 70/42/25 sparks and sparkles, 3/3/0 fog at full, lean and minimal).
abstract final class LitRecipes {
  /// Rain's base speed (stage units a second) at a variant speed of 1.
  static const double rainSpeed = 1150;

  /// A drop's exposure (seconds): its streak is its speed times this.
  static const double exposure = 0.028;

  /// Rain, drizzle, downpour or storm rain of [look]: three layers (far behind the figures at
  /// half speed and size, middle, near at 1.6 times), the streak's length from its speed.
  static LitRecipe rain(StreamLook look) {
    final s = look.clamped();
    final a = s.alpha / 0.85;
    return LitRecipe(
      kind: LitKind.rain,
      count: s.count,
      layers: [
        LitLayer(
            share: 0.45, speed: 0.5, size: 0.66, alpha: 0.16 * a, behind: true),
        LitLayer(share: 0.36, speed: 1, size: 1, alpha: 0.30 * a),
        LitLayer(share: 0.19, speed: 1.6, size: 1.5, alpha: 0.42 * a),
      ],
      speed: (rainSpeed * s.speed * 0.85, rainSpeed * s.speed * 1.15),
      slant: s.slope,
      size: (1.5 * s.size, 1.5 * s.size),
      streak: exposure * s.streak,
      life: (3, 3),
      glint: s.glint,
      splash: s.splash,
    );
  }

  /// Hail of [look] (a rain variant): bright pellets in the middle and near layers that fall
  /// under gravity and bounce once at a third of their speed.
  static LitRecipe hail(StreamLook look) {
    final s = look.clamped();
    return LitRecipe(
      kind: LitKind.hail,
      count: math.min(ParticleBudget.perEffect, (s.count * 110 / 90).round()),
      layers: const [
        LitLayer(share: 0.6, speed: 1, size: 1, alpha: 0.9),
        LitLayer(share: 0.4, speed: 1.3, size: 1.4, alpha: 1),
      ],
      speed: (700 * s.speed, 900 * s.speed),
      slant: s.slope,
      size: (5 * s.size, 9 * s.size),
      life: (2.4, 3.2),
      gravity: 900,
      bounce: 0.3,
      alpha: s.alpha,
      blend: LitBlend.over,
    );
  }

  /// Snow of [look]: soft discs in three layers (far behind the figures, middle, near large and
  /// faint), swaying; a few flakes sparkle in the key's colour at the full level.
  static LitRecipe snow(StreamLook look) {
    final s = look.clamped();
    final a = s.alpha / 0.95;
    return LitRecipe(
      kind: LitKind.snow,
      count: s.count,
      layers: [
        LitLayer(
            share: 0.5, speed: 0.5, size: 0.7, alpha: 0.5 * a, behind: true),
        LitLayer(share: 0.36, speed: 1, size: 1.4, alpha: 0.75 * a),
        LitLayer(share: 0.14, speed: 2.1, size: 5.5, alpha: 0.3 * a),
      ],
      speed: (40 * s.speed, 72 * s.speed),
      slant: s.slope,
      size: (1.7 * s.size, 3.3 * s.size),
      life: (30, 30),
      sway: (10 * s.sway, 26 * s.sway),
      swayHz: (0.2, 0.5),
      glint: 0.05 * s.glint / 0.025,
    );
  }

  /// A magic sparkle: four-point glints and points of light rising slowly and twinkling, in
  /// the effect's tint.
  static LitRecipe sparkle({double scale = 1}) => LitRecipe(
        kind: LitKind.sparkle,
        count: (70 * scale).round(),
        speed: (0, 40),
        size: (14, 40),
        life: (1.4, 2.4),
        glint: 0.6,
        burst: true,
        blend: LitBlend.glow,
      );

  /// Fireflies: [count] pulsing points that wander about where they start.
  static LitRecipe fireflies(
          {int count = 30, double size = 14, double life = 5}) =>
      LitRecipe(
        kind: LitKind.fireflies,
        count: count,
        speed: (6, 30),
        spread: 360,
        gravity: -2,
        size: (size * 0.7, size * 1.2),
        life: (life * 0.8, life * 1.2),
        sway: (18, 46),
        swayHz: (0.12, 0.3),
        blend: LitBlend.glow,
      );

  /// Rising stars: four-point glints that climb slowly and twinkle; [burst] all at once.
  static LitRecipe risingStars(
          {int count = 40,
          double size = 26,
          double speed = 80,
          double life = 4,
          double spread = 40,
          double gravity = -10,
          bool burst = false}) =>
      LitRecipe(
        kind: LitKind.risingStars,
        count: count,
        speed: (speed * 0.75, speed * 1.2),
        spread: spread <= 0 ? 1 : spread,
        gravity: gravity,
        size: (size * 0.75, size * 1.6),
        life: (life * 0.8, life * 1.1),
        sway: (4, 14),
        swayHz: (0.2, 0.45),
        burst: burst,
        blend: LitBlend.glow,
      );

  /// Embers rising from a fire: [count] glowing dots.
  static LitRecipe embers({int count = 10, double speed = 150}) => LitRecipe(
        kind: LitKind.ember,
        count: count,
        speed: (speed * 0.6, speed * 1.3),
        spread: 36,
        gravity: -30,
        size: (5, 10),
        life: (0.8, 1.7),
        sway: (6, 20),
        swayHz: (0.5, 1.1),
        blend: LitBlend.glow,
      );

  /// Fog of [amount] (0..1): three very large soft discs drifting sideways (none at the
  /// minimal level).
  static LitRecipe fog(double amount) => LitRecipe(
        kind: LitKind.fog,
        count: 3,
        speed: (8, 16),
        size: (420, 620),
        life: (1e9, 1e9),
        alpha: 0.2 + 0.25 * amount.clamp(0.0, 1.0),
      );
}

/// What lights the weather now (plan weather-renderers, "Repository and architecture"): the
/// rig's sky ambient ([sky]), its key's colour and shining strength ([key], [keyStrength]),
/// how dark the stage is ([darkness]) and lightning's flash ([flash], 0..1). The lighting part
/// sets it each frame the rig changes; the renderers only read it.
final class ParticleLight {
  const ParticleLight({
    this.sky = 0xFFFFFFFF,
    this.key = 0xFFFFFFFF,
    this.keyStrength = 0,
    this.darkness = 0,
    this.flash = 0,
    this.arc = 90,
  });

  /// The picture as drawn: white light.
  static const ParticleLight asDrawn = ParticleLight();

  /// The light of [rig] with lightning's [flash].
  factory ParticleLight.of(LightRig rig, {double flash = 0}) => ParticleLight(
        sky: rig.sky,
        key: rig.key.colour,
        keyStrength: rig.key.shining,
        darkness: rig.darkness,
        flash: flash,
        arc: rig.key.arc,
      );

  final int sky;
  final int key;
  final double keyStrength;
  final double darkness;
  final double flash;

  /// Where the key stands (degrees along its arc: 0 left, 90 above, 180 right).
  final double arc;

  /// This light with lightning's flash [flash].
  ParticleLight withFlash(double flash) => ParticleLight(
      sky: sky,
      key: key,
      keyStrength: keyStrength,
      darkness: darkness,
      flash: flash,
      arc: arc);

  /// How much of the light is left in the darkest dark (pitch black keeps 0.07).
  double get _dim => 1 - 0.93 * ((darkness - 0.85) / 0.15).clamp(0.0, 1.0);

  /// What a lifted, unlit thing (paper, a puff) keeps of its light in the darkest dark.
  double get inTheDark => 0.45 + 0.55 * _dim;

  /// Rain's colour: the sky lifted toward white (a drop refracts the sky), dimmed in the dark,
  /// brightened by a flash.
  int get rain => _lit(_mix(sky, 0xFFEBF0FF, 0.55), 0.5 + 0.5 * _dim, 0.4);

  /// Snow's colour: the sky lifted further toward white.
  int get snow => _lit(_mix(sky, 0xFFFFFFFF, 0.75), 0.45 + 0.55 * _dim, 0.3);

  /// A sparkle's colour on a flake: the key's mixed with white, a cool white without a key.
  int get sparkle =>
      keyStrength > 0.05 ? _mix(key, 0xFFFFFFFF, 0.5) : 0xFFE1EBFF;

  /// Fog's colour: the sky lifted toward a pale grey.
  int get fog => _lit(_mix(sky, 0xFFE4E7EB, 0.6), 0.4 + 0.6 * _dim, 0.2);

  /// The colour of a puff of [colour] in this light: the sky's light on it, lifted (a cloud
  /// scatters light), dimmed in the dark; [look] says how much of its own colour it keeps.
  int puff(int colour, [PuffLook look = PuffLook.smoke]) {
    final a = _mix(sky, 0xFFFFFFFF, 0.75 - 0.5 * darkness.clamp(0.0, 1.0));
    int ch(int shift) =>
        (((colour >> shift) & 0xFF) * ((a >> shift) & 0xFF) / 255).round();
    final lit =
        _lit(0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0), inTheDark, 0.25);
    return look.keeps == 0
        ? lit
        : _mix(lit, _lit(colour, inTheDark, 0.25), look.keeps);
  }

  /// The colour of a puff's side toward the light: the key's (the moon's cool one in the dark),
  /// or the [look]'s own.
  int puffEdge(int colour, [PuffLook look = PuffLook.smoke]) => _mix(
      puff(colour, look),
      look.edge != null
          ? _lit(look.edge!, inTheDark, 0.25)
          : keyStrength > 0.05
              ? _mix(key, 0xFFFFFFFF, 0.4)
              : darkness > 0.5
                  ? 0xFFB9CCF5
                  : 0xFFFFFFFF,
      look.edgeShare);

  /// Which way the light comes from, as an angle in the picture (radians, y down).
  double get towardLight =>
      (keyStrength > 0.05 ? arc : 80.0) * math.pi / 180 + math.pi;

  int _lit(int argb, double keep, double flashShare) {
    int ch(int shift) {
      final v = ((argb >> shift) & 0xFF) * keep + 255 * flash * flashShare;
      return v.round().clamp(0, 255);
    }

    return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
  }

  /// Between [a] and [b] ([t] 0..1), opaque.
  static int mixed(int a, int b, double t) => _mix(a, b, t);

  static int _mix(int a, int b, double t) {
    int ch(int shift) {
      final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
      return (x + (y - x) * t).round().clamp(0, 255);
    }

    return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
  }

  @override
  bool operator ==(Object other) =>
      other is ParticleLight &&
      other.sky == sky &&
      other.key == key &&
      other.keyStrength == keyStrength &&
      other.darkness == darkness &&
      other.flash == flash &&
      other.arc == arc;

  @override
  int get hashCode => Object.hash(sky, key, keyStrength, darkness, flash, arc);
}

/// [colour] as a light's halo by day: deeper and warmer, so a pale light shows on pale paper.
int dayHalo(int colour) {
  int ch(int shift) {
    final v = (colour >> shift) & 0xFF;
    return v * v ~/ 255;
  }

  return ParticleLight._mix(
      0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0), 0xFFF08A1E, 0.45);
}

/// [colour] deep enough to show on light paper, in its own tone: a warm one as [dayHalo], a cool
/// one toward blue.
int dayTone(int colour) => (colour & 0xFF) <= ((colour >> 16) & 0xFF)
    ? dayHalo(colour)
    : ParticleLight._mix(colour, 0xFF2F7FD6, 0.6);

/// The colour of a spark [age] (0..1 of its life): white hot, then yellow, orange, red.
int sparkColourAt(double age) {
  final k = age.clamp(0.0, 1.0);
  int mix(int a, int b, double t) =>
      ParticleLight._mix(a, b, t.clamp(0.0, 1.0));
  if (k < 0.15) return 0xFFFFFAEB;
  if (k < 0.45) return mix(0xFFFFEC96, 0xFFFFAA3C, (k - 0.15) / 0.3);
  return mix(0xFFFFAA3C, 0xFFD73C1E, (k - 0.45) / 0.55);
}

/// The colour of a spark's dark casing by day, and its core's at [age]: yellow from the start,
/// so it shows on light paper.
const int sparkCasing = 0xFFB8360E;
int daySparkColourAt(double age) {
  final k = age.clamp(0.0, 1.0);
  return k < 0.45
      ? ParticleLight._mix(0xFFFFE04A, 0xFFFFA32E, k / 0.45)
      : ParticleLight._mix(0xFFFFA32E, 0xFFD73C1E, (k - 0.45) / 0.55);
}

/// How much of a spark's casing is left at [age]: it holds longer than the core.
double sparkCasingAt(double age) => 1 - math.pow(age.clamp(0.0, 1.0), 4) * 1.0;
