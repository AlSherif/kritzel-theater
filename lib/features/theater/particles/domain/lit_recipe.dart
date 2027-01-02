// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart';

// How particles of light are born, move and blend (plan weather-renderers, T1; its own part since
// plan effect-forms): what a field of them shows, as plain values. The counts follow the detail
// level (ADR-0037) within ADR-0022's caps; `LitParticles` draws them, one atlas draw per depth
// layer. The recipes themselves are the part `weather`'s. Pure Dart.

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

/// One depth layer of a field: its [share] of the particles, factors on their [speed], [size],
/// [alpha] and [life], and whether it stands [behind] the figures (the far layer).
final class LitLayer {
  const LitLayer({
    required this.share,
    this.speed = 1,
    this.size = 1,
    this.alpha = 1,
    this.life = 1,
    this.behind = false,
  });

  final double share;
  final double speed;
  final double size;
  final double alpha;
  final double life;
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
    this.stands = false,
    this.settles = 0,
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

  /// Whether a spark has a darker rim by day, so it shows on light paper.
  final bool casing;

  /// Whether a flame stands on its foot where it was left and flickers there, instead of flying.
  final bool stands;

  /// How long a flake lies on the ground before it is gone (seconds; 0: it never lands).
  final double settles;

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

  /// The longest a particle lives (seconds).
  double get longest =>
      life.$2 * layers.fold(1.0, (a, l) => math.max(a, l.life));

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
              life: l.life,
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
        stands: stands,
        settles: settles,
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
