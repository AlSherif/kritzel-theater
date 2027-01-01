// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' show PositionComponent;

import '../../effects/effects.dart';
import '../domain/lit_paper.dart';
import '../domain/weather_recipes.dart';
import 'stage_effects.dart';

// The materials an impact is made of (plan effect-looks, T3), as fields from the stage's one
// set of atlases, light and budget.

/// What an impact throws up or a trail leaves behind.
enum EffectMaterial { paper, dust, smoke, sparks, fire }

/// The colours of the paper an impact throws out, without a palette.
const List<int> _impactPaper = [
  0xFFFFF6D8, 0xFFFFC94D, 0xFFB9C2D0, //
];

/// Where a field about the stage may fly.
final ui.Rect _room = ui.Rect.fromLTWH(
    -StageGeometry.width * 0.1,
    -StageGeometry.height * 0.5,
    StageGeometry.width * 1.2,
    StageGeometry.height * 1.6);

/// What the built-in impact (the script's `impact` particles) throws out. The owner chooses
/// between paper scraps and sparks: this word and the bare id `impact` in
/// `assets/theater/looks/effects.json` are all that changes.
const EffectMaterial builtInImpact = EffectMaterial.paper;

/// A burst of [material] at [at] (stage units) along [directionDeg] (null: upward and to both
/// sides), [scale] times the normal size, [pace] times as fast (the story's mood).
PositionComponent materialBurst(
    StageEffects effects, EffectMaterial material, ui.Offset at,
    {double? directionDeg,
    double strength = 0.6,
    double scale = 1,
    double pace = 1,
    List<int> colours = const [],
    int? seed}) {
  ui.Rect about(double size) =>
      ui.Rect.fromCenter(center: at, width: size * 1.4, height: size * 0.5);
  switch (material) {
    case EffectMaterial.paper:
      return effects.litPaper(PaperRecipes.impact(strength),
          area: about(24),
          bounds: _room,
          directionDeg: directionDeg ?? -90,
          colours: colours.isEmpty ? _impactPaper : colours,
          pace: pace,
          seed: seed);
    case EffectMaterial.dust:
      return effects.lit(
          LitRecipes.dust(
              scale: scale, spread: directionDeg == null ? 176 : 100),
          area: about(50 * scale),
          bounds: _room,
          directionDeg: directionDeg,
          intensity: 0.5 + 0.5 * strength,
          tint: colours,
          pace: pace,
          seed: seed);
    case EffectMaterial.smoke:
      return effects.lit(LitRecipes.smoke(scale: scale, burst: true),
          area: about(40 * scale),
          bounds: _room,
          directionDeg: directionDeg,
          intensity: 0.5 + 0.5 * strength,
          tint: colours,
          pace: pace,
          seed: seed);
    case EffectMaterial.sparks || EffectMaterial.fire:
      return effects.lit(LitRecipes.hotSparks(scale: 0.6 + 0.4 * strength),
          area: about(20),
          bounds: _room,
          from: at,
          directionDeg: directionDeg,
          pace: pace,
          seed: seed);
  }
}

/// Smoke rising from [box] (stage units) until it is stopped or for [seconds], drifting toward
/// [driftDeg]; [scale] times the normal size, [pace] times as fast. With [follow] it rises from the box that gives now
/// (a figure's, as it walks), none while it gives null.
PositionComponent smokeColumn(StageEffects effects, ui.Rect box,
    {double scale = 1,
    double strength = 0.6,
    double? driftDeg,
    double? seconds,
    double pace = 1,
    List<int> colours = const [],
    ui.Rect? Function()? follow,
    int? seed}) {
  ui.Rect start(ui.Rect box) => ui.Rect.fromCenter(
      center: box.center, width: math.min(box.width * 0.5, 90), height: 16);
  final random = math.Random(seed);
  return effects.lit(LitRecipes.smoke(scale: scale),
      area: start(box),
      bounds: _room,
      directionDeg: driftDeg == null
          ? -90
          : -90 + 16 * math.cos(driftDeg * math.pi / 180),
      intensity: 0.4 + 0.6 * strength,
      tint: colours,
      duration: seconds,
      pace: pace,
      emitter: follow == null
          ? null
          : () {
              final now = follow();
              if (now == null) return null;
              final from = start(now);
              return (
                at: from.topLeft +
                    ui.Offset(random.nextDouble() * from.width,
                        random.nextDouble() * from.height),
                carried: ui.Offset.zero
              );
            },
      seed: seed);
}
