// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../domain/effect_look.dart';
import '../domain/effect_rules.dart';
import '../domain/effect_variants.dart';
import '../domain/toolkit.dart';
import 'paper_particles.dart';
import 'paper_shapes.dart';
import 'stage_geometry.dart';

// The looks spike's particle variants and the toolkit's custom particles (plan looks-spike,
// items 6 and 8): parameter sets of the one particle renderer (`PaperParticles`), not new
// renderers. Prototypes for the lab; the stage plays none of them yet.

/// The recipe of a cloud variant: the clouds drift sideways at [CloudLook.speed], live long
/// enough to cross the stage, and bob a little with [CloudLook.wobble].
ParticleRecipe cloudRecipe(CloudLook look) {
  final c = look.clamped();
  final cross = (StageGeometry.width + c.size.$2 * 2) / c.speed;
  return ParticleRecipe(
    shapes: const [PaperShape.cloud],
    count: c.count,
    life: (cross * 0.95, cross * 1.15),
    size: c.size,
    velocity: (c.speed, 0),
    velocitySpread: (c.speed * 0.25, c.wobble * 6),
    sway: c.wobble * 14,
    swayHz: 0.2,
    from: SpawnEdge.left,
    cellSize: 192,
    alpha: c.alpha,
  );
}

/// The clouds' band (stage units) for [look].
ui.Rect cloudArea(CloudLook look) => ui.Rect.fromLTWH(
    0, 10, StageGeometry.width, StageGeometry.height * look.clamped().band);

/// The recipe of a rain or snow variant: the kind's own recipe ([recipeFor]) with the
/// variant's count, speed, size, slant, sway and opacity.
ParticleRecipe streamRecipe(
    EffectKind kind, StreamLook look, EffectStyle style) {
  final base = recipeFor(kind, style);
  final s = look.clamped();
  final (vx, vy) = base.velocity;
  final speed = math.sqrt(vx * vx + vy * vy) * s.speed;
  final a = s.slantDeg * math.pi / 180;
  return ParticleRecipe(
    shapes: base.shapes,
    count: s.count,
    life: (base.life.$1 / s.speed, base.life.$2 / s.speed),
    size: (base.size.$1 * s.size, base.size.$2 * s.size),
    velocity: (speed * math.sin(a), speed * math.cos(a)),
    velocitySpread: (
      base.velocitySpread.$1 * s.speed,
      base.velocitySpread.$2 * s.speed
    ),
    gravity: base.gravity,
    sway: base.sway * s.sway,
    swayHz: base.swayHz,
    spin: base.spin,
    twinkleHz: base.twinkleHz,
    burst: base.burst,
    from: base.from,
    alignToMotion: base.alignToMotion,
    cellSize: base.cellSize,
    alpha: s.alpha,
  );
}

/// Hail (plan effects-round-2): a rain variant's stream as small round pellets that fall
/// under gravity and bounce once on the ground line.
ParticleRecipe hailRecipe(ParticleRecipe rain) => ParticleRecipe(
      shapes: const [PaperShape.dot],
      count: rain.count,
      life: (rain.life.$1 * 1.6, rain.life.$2 * 1.6),
      size: (rain.size.$1 * 0.45, rain.size.$2 * 0.55),
      velocity: rain.velocity,
      velocitySpread: rain.velocitySpread,
      gravity: 900,
      from: rain.from,
      cellSize: rain.cellSize,
      alpha: rain.alpha,
      bounceAt: StageGeometry.height * 0.9,
    );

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
