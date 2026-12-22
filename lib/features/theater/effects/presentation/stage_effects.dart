// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';

import 'stage_geometry.dart';
import '../domain/effect_look.dart';
import '../domain/effect_palette.dart';
import '../domain/effect_rules.dart';
import 'paper_particles.dart';
import 'stage_light.dart';

/// Loads the light shader (`shaders/paper_light.frag`); null where it can't load (the lights
/// then use their flat tint).
Future<ui.FragmentProgram?> loadLightShader() async {
  try {
    return await ui.FragmentProgram.fromAsset('shaders/paper_light.frag');
  } on Object {
    return null;
  }
}

/// Plays stage effects (plan effects-spike, Decisions 1, 5 and 6) on two layers its host mounts:
/// [back] between the scenery and the figures (clouds, the moon, the sun, the stars), [front]
/// over the figures (light tints, rain, snow, wind, sparkles).
///
/// How effects combine ([replacedBy], [ParticleBudget]):
/// - one light at a time: a new night, day or lamp fades the old one out while it fades in;
/// - one stream per weather kind: a new rain replaces the rain (the old one fades out); rain,
///   snow, wind and clouds stack with each other and with a light;
/// - sparkles are bursts: they stack;
/// - all particles share one [budget] (each effect is also capped by itself).
class StageEffects {
  StageEffects(
      {ParticleBudget? budget, this.program, this.devicePixelRatio = 1})
      : budget = budget ?? ParticleBudget();

  final ParticleBudget budget;

  /// The light shader for [EffectStyle.crayon] lights; null = flat tint.
  ui.FragmentProgram? program;
  double devicePixelRatio;

  /// Whether falling and flying particles stand still (and lights don't move).
  bool reduceMotion = false;

  final PositionComponent back = PositionComponent(
      size: Vector2(StageGeometry.width, StageGeometry.height));
  final PositionComponent front = PositionComponent(
      size: Vector2(StageGeometry.width, StageGeometry.height));

  final Map<EffectKind, List<Component>> _lasting = {};
  int _seed = 0;

  /// The particles alive now, over all effects.
  int get particles => budget.used;

  /// The lasting kinds playing (lights and weather; not fading out).
  Set<EffectKind> get playing => _lasting.keys.toSet();

  /// Plays [look] (a stage kind, or a sparkle) over [area] (stage units; default the whole
  /// stage; a sparkle on a figure gets the figure's bounds). Returns the components it added.
  ///
  /// The effect variants (plan looks-spike, item 6; on the stage since plan scene-looks) pass their own
  /// [recipe] instead of the kind's ([recipeFor]), the strength of the stage tint a cloud, rain
  /// or snow brings ([tint]; 0 for none) and the clouds' band ([cloudArea], stage units).
  ///
  /// [light] false plays a night or day without its stage tint, only its sky cut-outs: the scene
  /// look's grade darkens the stage instead (plan scene-looks).
  List<Component> play(EffectLook look,
      {ui.Rect? area,
      ParticleRecipe? recipe,
      double? tint,
      ui.Rect? cloudArea,
      bool light = true}) {
    if (look.kind.isFigure) {
      throw ArgumentError.value(look.kind, 'look', 'is a figure effect');
    }
    final stage =
        ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);
    final seed = _seed++;
    final added = <Component>[];
    void add(PositionComponent layer, Component c) {
      layer.add(c);
      added.add(c);
    }

    // How effects combine (one light at a time, one stream per weather kind, sparkles stack).
    replacedBy(look.kind).forEach(stop);
    if (look.kind.isLight) {
      if (light || look.kind == EffectKind.light) {
        add(
            front,
            StageLight(
                look: look,
                program: program,
                devicePixelRatio: devicePixelRatio));
      }
      if (look.kind != EffectKind.light) {
        add(back,
            SkyCutouts(look: look, reduceMotion: reduceMotion, seed: seed));
      }
    } else if (look.kind == EffectKind.sparkle) {
      final around = area ?? stage.deflate(80);
      add(
          front,
          PaperParticles(
            look: look,
            recipe: recipeFor(look.kind, look.style),
            area: around,
            budget: budget,
            reduceMotion: reduceMotion,
            seed: seed,
          ));
    } else {
      final chosen = recipe ?? recipeFor(look.kind, look.style);
      switch (look.kind) {
        case EffectKind.clouds:
          add(
              back,
              PaperParticles(
                look: look,
                recipe: chosen,
                area: cloudArea ??
                    ui.Rect.fromLTWH(0, 10, StageGeometry.width, 260),
                budget: budget,
                reduceMotion: reduceMotion,
                seed: seed,
              ));
          if (tint != 0) {
            add(
                front,
                StageTint(
                    colour: FallbackColours.cloudGrey,
                    strength: tint ?? 0.12 + 0.12 * look.intensity,
                    fadeSeconds: 2 / look.pace));
          }
        case EffectKind.rain || EffectKind.snow:
          // Depth: a lighter, smaller, slower third behind the figures, the rest in front.
          final behind = look.copyWith(intensity: look.intensity * 0.5);
          add(
              back,
              PaperParticles(
                look: behind,
                recipe: _smaller(chosen),
                area: area ?? stage,
                budget: budget,
                reduceMotion: reduceMotion,
                seed: seed + 1000,
              ));
          add(
              front,
              PaperParticles(
                look: look,
                recipe: chosen,
                area: area ?? stage,
                budget: budget,
                reduceMotion: reduceMotion,
                seed: seed,
              ));
          if (tint != 0) {
            add(
                front,
                StageTint(
                    colour: look.kind == EffectKind.rain
                        ? FallbackColours.crayonGrey
                        : FallbackColours.iceBlue,
                    strength: tint ??
                        (look.kind == EffectKind.rain ? 0.18 : 0.1) +
                            0.1 * look.intensity,
                    fadeSeconds: 1.5 / look.pace));
          }
        default:
          add(
              front,
              PaperParticles(
                look: look,
                recipe: chosen,
                area: area ?? stage,
                budget: budget,
                reduceMotion: reduceMotion,
                seed: seed,
              ));
      }
      _keep(look, added);
      return added;
    }
    if (look.kind.isLight) _keep(look, added);
    return added;
  }

  /// Keeps a lasting effect until [stop], or until its [EffectLook.duration] has run (then it
  /// stops as a whole: particles, tint, light and sky cut-outs).
  void _keep(EffectLook look, List<Component> added) {
    _lasting[look.kind] = added;
    final duration = look.duration;
    if (duration == null) return;
    front.add(TimerComponent(
      period: duration.inMicroseconds / 1e6,
      removeOnFinish: true,
      onTick: () {
        // Not when it was replaced or stopped in the meantime.
        if (identical(_lasting[look.kind], added)) stop(look.kind);
      },
    ));
  }

  /// Stops [kind]: it fades out and removes itself.
  void stop(EffectKind kind) {
    for (final c in _lasting.remove(kind) ?? const <Component>[]) {
      switch (c) {
        case PaperParticles():
          c.stop();
        case Fading():
          c.stop();
        default:
          c.removeFromParent();
      }
    }
  }

  /// Stops every effect (a scene change).
  void stopAll() {
    for (final kind in [..._lasting.keys]) {
      stop(kind);
    }
    for (final c in [...front.children, ...back.children]) {
      if (c is PaperParticles) c.stop();
      if (c is Fading) c.stop();
    }
  }

  static ParticleRecipe _smaller(ParticleRecipe r) => ParticleRecipe(
        shapes: r.shapes,
        count: r.count,
        life: (r.life.$1 * 1.3, r.life.$2 * 1.3),
        size: (r.size.$1 * 0.65, r.size.$2 * 0.65),
        velocity: (r.velocity.$1 * 0.75, r.velocity.$2 * 0.75),
        velocitySpread: r.velocitySpread,
        gravity: r.gravity,
        sway: r.sway * 0.7,
        swayHz: r.swayHz,
        spin: r.spin,
        twinkleHz: r.twinkleHz,
        burst: r.burst,
        from: r.from,
        alignToMotion: r.alignToMotion,
        cellSize: r.cellSize,
        alpha: r.alpha * 0.7,
      );
}
