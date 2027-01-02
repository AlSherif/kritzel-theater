// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart';
import '../../particles/particles_model.dart';

// The weather renderers' recipes (plan weather-renderers, T1; docs/evaluations/
// weather-renderers.md, "Recipes"): rain, hail, snow, sparks, sparkles and fog as particles of
// light, not paper. Each kind's counts follow the detail level (ADR-0037) within ADR-0022's
// caps; `LitParticles` draws them, one atlas draw per depth layer. Pure Dart.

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

/// The recipes of the stage's own paper kinds (the toolkit's come from their specs).
abstract final class PaperRecipes {
  /// Wind's leaves and scraps, blown across the stage.
  static const PaperRecipe wind = PaperRecipe(
    pieces: [PaperPiece.leaf, PaperPiece.scrap, PaperPiece.leaf],
    count: 36,
    life: (3, 4.5),
    size: (24, 44),
    speed: (360, 680),
    spreadDeg: 14,
    sway: 30,
    swayHz: 1.1,
    spin: 1.6,
    turnHz: (0.5, 1.1),
  );
}
