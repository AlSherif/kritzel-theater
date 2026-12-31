// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' show PositionComponent;

import '../../effects/effects.dart';
import '../domain/lit_paper.dart';
import '../domain/weather_recipes.dart';
import 'lit_particles.dart';
import 'stage_effects.dart';

// The toolkit's custom particles (plan looks-spike, item 8): parameter sets of the paper
// particle renderer (`PaperParticles`); since plan weather-renderers its shapes `spark`,
// `flake` and `drop` play as light (`LitParticles`, `customLitParticles`). The weather's
// variants are `LitRecipes` (weather_recipes.dart).

/// The paper cut-outs a toolkit shape draws (a sprite answers for any of them).
List<PaperShape> toolkitShapes(ToolkitShape shape) => switch (shape) {
      ToolkitShape.star => const [PaperShape.star],
      ToolkitShape.dot => const [PaperShape.dot],
      ToolkitShape.scrap => const [PaperShape.scrap],
      ToolkitShape.heart => const [PaperShape.heart],
      ToolkitShape.leaf => const [PaperShape.leaf],
      ToolkitShape.drop => const [PaperShape.drop],
      ToolkitShape.flake => const [PaperShape.flake],
      ToolkitShape.spark => const [PaperShape.spark],
      ToolkitShape.sprite => const [PaperShape.dot],
    };

/// The toolkit's custom particles (item 8) as a particle field: [spec] held in its ranges, from
/// its source (a point, a role's or a light's centre, as the host resolved them into
/// [ParticleSpec.at], or a stage edge), flying at its heading with its spread, from the shared
/// [budget]. [sprite] is the figure's cut-out or the backdrop with the box to cut (pixels).
PaperParticles customParticles(
  ParticleSpec spec, {
  required ParticleBudget budget,
  EffectStyle style = EffectStyle.paper,
  ({ui.Image image, ui.Rect source})? sprite,
  bool reduceMotion = false,
  int seed = 0,
}) {
  final s = spec.clamped();
  const w = StageGeometry.width, h = StageGeometry.height;
  final heading = s.heading(aspect: w / h) * math.pi / 180;
  final life = s.life;
  final (area, from) = switch (s.source) {
    ParticleSource.edgeTop => (ui.Rect.fromLTWH(0, 0, w, h), SpawnEdge.top),
    ParticleSource.edgeLeft => (ui.Rect.fromLTWH(0, 0, w, h), SpawnEdge.left),
    ParticleSource.edgeRight => (ui.Rect.fromLTWH(0, 0, w, h), SpawnEdge.right),
    ParticleSource.edgeBottom => (
        ui.Rect.fromLTWH(0, h - 20, w, 20),
        SpawnEdge.inside
      ),
    _ => (
        ui.Rect.fromCenter(
            center: ui.Offset(s.at.x * w, s.at.y * h), width: 40, height: 40),
        SpawnEdge.inside
      ),
  };
  final twinkle =
      s.shape == ToolkitShape.star || s.shape == ToolkitShape.spark ? 1.5 : 0.0;
  final recipe = ParticleRecipe(
    shapes: toolkitShapes(s.shape),
    count: s.alive,
    life: (life * 0.8, life * 1.1),
    size: (s.size * 0.75, s.size * 1.2),
    velocity: (s.speed * math.cos(heading), s.speed * math.sin(heading)),
    velocitySpread: (s.speed * 0.12, s.speed * 0.12),
    gravity: s.gravity,
    spin: s.spin,
    twinkleHz: twinkle,
    burst: s.burst,
    from: from,
    alignToMotion: s.shape == ToolkitShape.drop,
    cellSize: s.shape == ToolkitShape.sprite ? 96 : 64,
    spreadDeg: s.spread,
  );
  return PaperParticles(
    look: EffectLook(
      kind: EffectKind.sparkle,
      intensity: 1,
      palette: s.colours,
      style: style,
      duration: s.duration == null
          ? null
          : Duration(milliseconds: (s.duration! * 1000).round()),
      directionDeg: from == SpawnEdge.inside ? null : heading * 180 / math.pi,
    ),
    recipe: recipe,
    area: area,
    bounds: ui.Rect.fromLTWH(0, -h * 0.5, w, h * 1.5),
    budget: budget,
    sprite: s.shape == ToolkitShape.sprite ? sprite : null,
    reduceMotion: reduceMotion,
    seed: seed,
  );
}

/// Whether the toolkit's [shape] plays as light (plan weather-renderers, T3): sparks, flakes
/// and drops.
bool isLitShape(ToolkitShape shape) =>
    shape == ToolkitShape.spark ||
    shape == ToolkitShape.flake ||
    shape == ToolkitShape.drop;

/// The toolkit's custom particles of a lit shape ([isLitShape]) as light from [effects]' atlas,
/// light and budget: sparks are hot streaks that cool (added light), flakes soft discs that
/// sway, drops streaks of light; from the spec's point (or a stage edge) at its heading, with
/// its spread, speed, life, gravity, size and count.
LitParticles customLitParticles(ParticleSpec spec, StageEffects effects,
    {int? seed}) {
  final s = spec.clamped();
  const w = StageGeometry.width, h = StageGeometry.height;
  final heading = s.heading(aspect: w / h);
  final life = s.life;
  // An edge source starts along a strip just outside that edge and flies at the heading.
  final edge = switch (s.source) {
    ParticleSource.edgeTop => ui.Rect.fromLTWH(0, -12, w, 12),
    ParticleSource.edgeLeft => ui.Rect.fromLTWH(-12, 0, 12, h),
    ParticleSource.edgeRight => ui.Rect.fromLTWH(w, 0, 12, h),
    ParticleSource.edgeBottom => ui.Rect.fromLTWH(0, h, w, 12),
    _ => null,
  };
  final point = edge == null ? ui.Offset(s.at.x * w, s.at.y * h) : null;
  final kind = switch (s.shape) {
    ToolkitShape.spark => LitKind.sparks,
    ToolkitShape.flake => LitKind.snow,
    _ => LitKind.rain,
  };
  final recipe = LitRecipe(
    kind: kind,
    count: s.alive,
    layers: [
      LitLayer(
          share: 1,
          alpha: switch (kind) {
            LitKind.rain => 0.42,
            LitKind.snow => 0.75,
            _ => 1,
          }),
    ],
    speed: (s.speed * 0.85, s.speed * 1.15),
    size: switch (kind) {
      LitKind.sparks => (1.2 * s.size / 24, 2.6 * s.size / 24),
      LitKind.snow => (s.size / 8, s.size / 5),
      _ => (1.5, 2.2),
    },
    streak: kind == LitKind.sparks ? 0.036 : LitRecipes.exposure,
    life: (life * 0.8, life * 1.1),
    sway: kind == LitKind.snow ? (8, 20) : (0, 0),
    swayHz: kind == LitKind.snow ? (0.2, 0.5) : (0, 0),
    gravity: s.gravity,
    drag: kind == LitKind.sparks ? (0.9, 0.5) : (0, 0),
    burst: s.burst,
    spread: s.spread <= 0 ? 1 : s.spread,
    blend: kind == LitKind.sparks ? LitBlend.plus : LitBlend.screen,
  );
  return effects.lit(recipe,
      area: edge ?? ui.Rect.fromCenter(center: point!, width: 40, height: 40),
      bounds: ui.Rect.fromLTWH(-w * 0.1, -h * 0.5, w * 1.2, h * 1.6),
      from: point,
      fromArea: edge != null,
      directionDeg: heading,
      tint: s.colours,
      duration: s.duration,
      seed: seed);
}

/// The toolkit presets that are points of light, not paper (plan effect-looks): fireflies and
/// rising stars.
const _lightPresets = {
  'particles.fireflies': LitKind.fireflies,
  'particles.risingStars': LitKind.risingStars,
};

/// The toolkit's custom particles in the new looks (plan effect-looks, T2), from [effects]'
/// atlases, light and budget: the presets fireflies and rising stars ([preset]) as light, the
/// lit shapes as [customLitParticles], every other shape as lit paper; a [sprite]'s copies turn
/// and are lit like the pieces.
PositionComponent customLitLook(ParticleSpec spec, StageEffects effects,
    {String? preset, ({ui.Image image, ui.Rect source})? sprite, int? seed}) {
  final s = spec.clamped();
  const w = StageGeometry.width, h = StageGeometry.height;
  final heading = s.heading(aspect: w / h);
  final life = s.life;
  final at = ui.Offset(s.at.x * w, s.at.y * h);
  // Where they start: along a strip outside a stage edge, or about the point.
  final edge = switch (s.source) {
    ParticleSource.edgeTop => ui.Rect.fromLTWH(0, -s.size, w, s.size * 0.5),
    ParticleSource.edgeLeft => ui.Rect.fromLTWH(-s.size, 0, s.size * 0.5, h),
    ParticleSource.edgeRight =>
      ui.Rect.fromLTWH(w + s.size * 0.5, 0, s.size * 0.5, h),
    ParticleSource.edgeBottom => ui.Rect.fromLTWH(0, h, w, s.size * 0.5),
    _ => null,
  };
  final bounds = ui.Rect.fromLTWH(-w * 0.1, -h * 0.5, w * 1.2, h * 1.6);
  if (sprite == null) {
    switch (_lightPresets[preset]) {
      case LitKind.fireflies:
        return effects.lit(
            LitRecipes.fireflies(count: s.alive, size: s.size, life: life),
            area:
                edge ?? ui.Rect.fromCenter(center: at, width: 420, height: 260),
            bounds: bounds,
            directionDeg: heading,
            tint: s.colours,
            duration: s.duration,
            seed: seed);
      case LitKind.risingStars:
        return effects.lit(
            LitRecipes.risingStars(
                count: s.alive,
                size: s.size,
                speed: s.speed,
                life: life,
                spread: s.spread,
                gravity: s.gravity,
                burst: s.burst),
            area:
                edge ?? ui.Rect.fromCenter(center: at, width: 160, height: 90),
            bounds: bounds,
            directionDeg: heading,
            tint: s.colours,
            duration: s.duration,
            seed: seed);
      default:
        if (isLitShape(s.shape)) {
          return customLitParticles(spec, effects, seed: seed);
        }
    }
  }
  final hearts = s.shape == ToolkitShape.heart;
  final leaves = s.shape == ToolkitShape.leaf;
  final recipe = PaperRecipe(
    pieces: [
      switch (s.shape) {
        ToolkitShape.heart => PaperPiece.heart,
        ToolkitShape.leaf => PaperPiece.leaf,
        ToolkitShape.star => PaperPiece.star,
        ToolkitShape.dot => PaperPiece.dot,
        _ => PaperPiece.scrap,
      }
    ],
    count: s.alive,
    life: (life * 0.8, life * 1.1),
    size: (s.size * 0.75, s.size * 1.2),
    speed: (s.speed * 0.8, s.speed * 1.2),
    spreadDeg: s.spread,
    gravity: s.gravity,
    // Paper drifts: it sways, leaves the most.
    sway: leaves
        ? 34
        : hearts
            ? 10
            : 6,
    swayHz: leaves ? 0.35 : 0.5,
    spin: math.min(s.spin, leaves ? 1.2 : 4),
    turnHz: hearts || leaves ? (0.18, 0.42) : (0.6, 1.3),
    burst: s.burst,
    nightGlow: hearts,
  );
  return effects.litPaper(recipe,
      area: edge ??
          ui.Rect.fromCenter(
              center: at, width: hearts ? 170 : 80, height: hearts ? 90 : 50),
      bounds: bounds,
      directionDeg: heading,
      // A figure's copies: some in its own colours, the others only half way to a tint.
      colours: s.shape == ToolkitShape.sprite
          ? [
              0xFFFFFFFF,
              for (final c in s.colours.take(5))
                ParticleLight.mixed(c, 0xFFFFFFFF, 0.5),
            ]
          : s.colours,
      sprite: s.shape == ToolkitShape.sprite ? sprite : null,
      duration: s.duration,
      seed: seed);
}
