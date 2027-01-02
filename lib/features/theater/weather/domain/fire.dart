// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'weather_recipes.dart';

// Fire in its three forms (plan effect-looks, T3; FIRST_DRAFT.md, "Fire, impacts, dust and
// trails"): flames that burn on a figure or a spot, a breath from a figure toward a direction or
// a figure, and a burst that blows outward and dies down. This file holds their sizes, their
// tongues' recipes and the light each gives over time; `Fire` draws them. Pure Dart.

/// How big a fire, a dust cloud or a smoke is.
enum FireSize {
  small(0.6),
  normal(1),
  big(1.6);

  const FireSize(this.scale);

  final double scale;

  /// The size the word [word] names (an unknown one: normal).
  static FireSize of(String? word) => switch (word) {
        'small' => small,
        'big' => big,
        _ => normal,
      };
}

/// How high normal flames burn on a spot, and how wide (stage units).
const double flameHeight = 190, flameWidth = 130;

/// The tongues of flames [height] high.
LitRecipe flameTongues(double height, {bool still = false}) => LitRecipe(
      kind: LitKind.flame,
      count: 38,
      layers: const [
        LitLayer(share: 0.6),
        LitLayer(share: 0.4, speed: 0.6, size: 0.62),
      ],
      speed: (height * 0.7, height * 1.35),
      spread: 12,
      size: (height * 0.3, height * 0.46),
      life: still ? (3, 5) : (0.42, 0.78),
      sway: (height * 0.02, height * 0.05),
      swayHz: (1.1, 2.2),
      blend: LitBlend.over,
      grow: -0.6,
    );

/// How a breath of fire runs (seconds): it reaches its target at [lands], stops leaving the
/// figure at [ends] and is over at [length] (the step's length in the script).
abstract final class FireBreath {
  static const double lands = 0.35, ends = 0.95, length = 1.4;

  /// The tongues of a breath that flies [distance] units, [scale] times the normal size.
  /// A longer way takes bigger tongues, so the breath stays one jet.
  static LitRecipe tongues(double distance, double scale) =>
      _tongues(distance, scale * (distance / 420).clamp(1.0, 1.7).toDouble());

  static LitRecipe _tongues(double distance, double scale) => LitRecipe(
        kind: LitKind.flame,
        count: 70,
        layers: const [
          LitLayer(share: 0.6),
          LitLayer(share: 0.4, size: 0.6),
        ],
        speed: (distance / lands * 0.8, distance / lands),
        spread: 15,
        size: (30 * scale, 46 * scale),
        life: (lands * 0.85, lands * 1.1),
        blend: LitBlend.over,
        grow: 1.1,
      );

  /// How strongly the breath lights the stage at [t] seconds (0..1).
  static double light(double t) => t < lands
      ? (t / 0.12).clamp(0.0, 1.0)
      : (1 - (t - ends) / (length - ends)).clamp(0.0, 1.0);
}

/// How a burst of fire runs (seconds): the ball grows for [grows] and has died down at
/// [length] (the step's length in the script).
abstract final class FireBurst {
  static const double grows = 0.3, length = 1.2;

  /// A normal ball's radius at its biggest (stage units).
  static const double radius = 170;

  static LitRecipe tongues(double scale) => LitRecipe(
        kind: LitKind.flame,
        count: 56,
        layers: const [
          LitLayer(share: 0.62),
          LitLayer(share: 0.38, speed: 0.55, size: 0.75),
        ],
        speed: (90 * scale, 640 * scale),
        spread: 360,
        gravity: -90,
        drag: const (4, 4),
        size: (50 * scale, 86 * scale),
        life: (0.35, 0.95),
        burst: true,
        blend: LitBlend.over,
        grow: 0.5,
      );

  /// How strongly the burst lights the stage at [t] seconds (0..1).
  static double light(double t) {
    if (t <= 0) return 0;
    if (t < 0.08) return t / 0.08;
    final k = ((t - 0.08) / (length - 0.08)).clamp(0.0, 1.0);
    return (1 - k) * (1 - k);
  }
}

/// The light a fire gives now: its centre (stage units), its [radius] (stage units) and its
/// strength (0..1).
typedef FireGlow = ({double x, double y, double radius, double strength});

/// The colour of a flame tongue [age] (0..1 of its life): yellow, orange, red; the inner ones
/// ([core]) from nearly white to orange.
int flameColourAt(double age, {bool core = false}) {
  final k = age.clamp(0.0, 1.0);
  int mix(int a, int b, double from, double to) =>
      ParticleLight.mixed(a, b, ((k - from) / (to - from)).clamp(0.0, 1.0));
  if (core) {
    return k < 0.45
        ? mix(0xFFFFF7C9, 0xFFFFD84A, 0, 0.45)
        : mix(0xFFFFD84A, 0xFFFF9A2E, 0.45, 1);
  }
  return k < 0.4
      ? mix(0xFFFFB733, 0xFFFF7E1E, 0, 0.4)
      : mix(0xFFFF7E1E, 0xFFD42A12, 0.4, 0.9);
}

/// What a trail leaves behind a figure [scale] times the normal height.
LitRecipe trailRecipe(LitKind kind, double scale) {
  final s = math.max(0.45, math.min(1.7, scale));
  return switch (kind) {
    LitKind.dust => LitRecipe(
        kind: LitKind.dust,
        count: 34,
        layers: const [LitLayer(share: 1)],
        speed: (10 * s, 80 * s),
        spread: 130,
        gravity: 14,
        drag: const (2.4, 2.4),
        size: (16 * s, 38 * s),
        life: (0.6, 1.2),
        alpha: 0.8,
        grow: 1.4,
        blend: LitBlend.over,
      ),
    LitKind.smoke => LitRecipe(
        kind: LitKind.smoke,
        count: 32,
        layers: const [LitLayer(share: 1)],
        speed: (30 * s, 80 * s),
        spread: 60,
        gravity: -20,
        drag: const (1.4, 0.6),
        size: (20 * s, 40 * s),
        life: (1, 2),
        sway: (4, 12),
        swayHz: (0.15, 0.35),
        alpha: 0.8,
        grow: 1.7,
        blend: LitBlend.over,
      ),
    LitKind.flame => LitRecipe(
        kind: LitKind.flame,
        count: 40,
        layers: const [
          LitLayer(share: 0.6),
          LitLayer(share: 0.4, size: 0.6),
        ],
        speed: (20 * s, 90 * s),
        spread: 70,
        gravity: -60,
        size: (26 * s, 48 * s),
        life: (0.35, 0.8),
        blend: LitBlend.over,
        grow: -0.6,
      ),
    _ => LitRecipe(
        kind: LitKind.sparks,
        count: 44,
        layers: const [LitLayer(share: 1)],
        speed: (60 * s, 320 * s),
        spread: 120,
        gravity: 700,
        drag: const (0.8, 0.4),
        size: (1.8, 3.4),
        streak: 0.045,
        life: (0.3, 0.8),
        blend: LitBlend.glow,
      ),
  };
}
