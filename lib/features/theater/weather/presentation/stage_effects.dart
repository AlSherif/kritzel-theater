// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../effects/effects.dart';
import '../domain/effect_looks_lab.dart';
import '../domain/lit_paper.dart';
import '../domain/weather_recipes.dart';
import 'lit_field.dart';
import 'lit_paper.dart';
import 'lit_particles.dart';
import 'magic_stream.dart';
import 'weather_atlas.dart';

/// Plays stage effects (plan effects-spike, Decisions 1, 5 and 6) on two layers its host mounts:
/// [back] between the scenery and the figures (the far rain and snow), [front] over the figures
/// (light tints, rain, snow, hail, wind, sparkles).
///
/// Since plan weather-renderers rain, snow, hail and sparkles are light, not paper
/// ([LitParticles] from the one [atlas], coloured by [light]); clouds draw nothing (the sky's
/// top darkens: the grade's band, which the scene looks set); the crayon style changes none of
/// them. Wind keeps its paper leaves.
///
/// How effects combine ([replacedBy], [ParticleBudget]):
/// - one light at a time: a new night, day or lamp fades the old one out while it fades in;
/// - one stream per weather kind: a new rain replaces the rain (the old one fades out); rain,
///   snow, wind and clouds stack with each other and with a light;
/// - sparkles are bursts: they stack;
/// - all particles share one [budget] (each effect is also capped by itself).
class StageEffects {
  StageEffects({ParticleBudget? budget, bool? newLooks})
      : budget = budget ?? ParticleBudget(),
        newLooks = newLooks ?? EffectLooksLab.newLooks;

  /// Whether the paper and crayon kinds play in their new looks (the lab switch of plan
  /// effect-looks, off in the app until the comparison is done: T5).
  final bool newLooks;

  final ParticleBudget budget;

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

  /// The stage's detail level's budget (plan lit-figures-and-shadows, ADR-0037): the weather
  /// renderers' counts, glints and splashes follow it (plan weather-renderers).
  DetailBudget detail = DetailBudget.full;

  /// What lights the weather now (the rig's sky and key): set by the scene looks whenever the
  /// rig shown changes (plan weather-renderers).
  ParticleLight light = ParticleLight.asDrawn;

  /// Lightning's flash on the stage now (0..1; the host wires the grade's), which brightens
  /// the rain and snow for its moment.
  double Function() flash = () => 0;

  /// The light the particles take this frame: [light] with the [flash].
  ParticleLight get lightNow {
    final f = flash();
    return f > 0.001 ? light.withFlash(f) : light;
  }

  /// The weather renderers' sprites and the rainbow's ramps: built once, before the curtain
  /// opens ([load]), disposed with the stage ([dispose]).
  WeatherAtlas get atlas => _atlas ??= WeatherAtlas.build();
  WeatherAtlas? _atlas;

  /// The turning paper pieces (plan effect-looks): built with the [atlas] when the new looks
  /// play, else at the first effect that needs them.
  LitPaperAtlas get paper => _paper ??= LitPaperAtlas.build();
  LitPaperAtlas? _paper;

  /// The picture's rectangle (stage units): where the weather falls and lands (the host wires
  /// the grade's, the stage opening).
  ui.Rect Function() pictureOf = () =>
      const ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

  /// Builds the atlases (before the show: no renderer's first use stalls).
  void load() {
    atlas;
    if (newLooks) paper;
  }

  /// Frees the atlases.
  void dispose() {
    _paper?.dispose();
    _paper = null;
    _atlas?.dispose();
    _atlas = null;
  }

  /// Whether a burst (sparkles) plays now: a one-shot the detail meter waits for.
  bool get bursting {
    final lasting = {for (final parts in _lasting.values) ...parts};
    return front.children.any((c) =>
        (c is PaperParticles || c is LitField) &&
        !lasting.contains(c) &&
        !c.isRemoving);
  }

  /// The lasting kinds playing (lights and weather; not fading out).
  Set<EffectKind> get playing => _lasting.keys.toSet();

  /// The look a lasting [kind] plays with now (its strength and direction: the wind moves the
  /// drawn clouds, plan drawn-clouds); null when it doesn't play.
  EffectLook? lookOf(EffectKind kind) => _lookOf[kind];
  final Map<EffectKind, EffectLook> _lookOf = {};

  /// A lit particle field of [recipe] over [area] from the stage's atlas, light and budget.
  LitParticles lit(LitRecipe recipe,
          {required ui.Rect area,
          double intensity = 1,
          List<int> tint = const [],
          ui.Offset? from,
          double? directionDeg,
          bool fromArea = false,
          double? duration,
          ({ui.Offset at, ui.Offset carried})? Function()? emitter,
          ui.Rect? bounds,
          int? seed}) =>
      LitParticles(
        recipe: recipe,
        area: area,
        bounds: bounds,
        atlas: atlas,
        light: () => lightNow,
        budget: budget,
        detail: detail,
        intensity: intensity,
        reduceMotion: reduceMotion,
        tint: tint,
        from: from,
        directionDeg: directionDeg,
        fromArea: fromArea,
        duration: duration,
        emitter: emitter,
        seed: seed ?? _seed++,
      );

  /// A field of lit paper of [recipe] from [area] along [directionDeg], from the stage's paper
  /// atlas (or a [sprite]'s own), light and budget.
  LitPaper litPaper(PaperRecipe recipe,
          {required ui.Rect area,
          double directionDeg = 90,
          double intensity = 1,
          List<int> colours = const [],
          ({ui.Image image, ui.Rect source})? sprite,
          double? duration,
          ui.Rect? bounds,
          int? seed}) =>
      LitPaper(
        recipe: recipe,
        area: area,
        bounds: bounds,
        atlas: sprite == null
            ? () => paper
            : () => LitPaperAtlas.sprite(
                image: sprite.image, source: sprite.source),
        ownsAtlas: sprite != null,
        light: () => lightNow,
        colours: colours,
        directionDeg: directionDeg,
        budget: budget,
        detail: detail,
        intensity: intensity,
        reduceMotion: reduceMotion,
        duration: duration,
        seed: seed ?? _seed++,
      );

  /// The magic between two places as light: glints that run along a curve and burst where they
  /// arrive.
  MagicStream magic(ui.Offset from, ui.Offset to,
          {List<int> tint = const [], double strength = 0.6}) =>
      MagicStream(this,
          from: from, to: to, tint: tint, strength: strength, seed: _seed++);

  /// Plays [look] (a stage kind, or a sparkle) over [area] (stage units; default the whole
  /// stage, the weather the picture; a sparkle on a figure gets the figure's bounds). Returns the
  /// components it added.
  ///
  /// A rain, snow or hail plays its variant's [recipe] (`LitRecipes`; default ordinary rain or
  /// heavy snow) and the stage tint it brings ([tint]; 0 for none). Clouds draw nothing: they
  /// count as playing while the scene looks darken the sky's top.
  ///
  /// [light] false plays a night or day without its stage tint (and, since plan lights-quick-wins,
  /// without sky cut-outs: nothing is drawn, the effect only counts as playing): the scene
  /// look's grade darkens the stage instead (plan scene-looks).
  List<Component> play(EffectLook look,
      {ui.Rect? area, LitRecipe? recipe, double? tint, bool light = true}) {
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
        add(front, StageLight(look: look));
      }
      _keep(look, added);
      return added;
    }
    if (look.kind == EffectKind.sparkle) {
      final duration = look.duration;
      add(
          front,
          lit(LitRecipes.sparkle(),
              area: area ?? stage.deflate(80),
              intensity: look.intensity,
              tint: look.palette,
              duration: duration == null ? null : duration.inMicroseconds / 1e6,
              seed: seed));
      return added;
    }
    switch (look.kind) {
      case EffectKind.clouds:
        // Nothing drawn: the sky's top darkens (the grade's band); a marker keeps it playing.
        add(back, Component());
      case EffectKind.rain || EffectKind.snow:
        final chosen = recipe ??
            (look.kind == EffectKind.rain
                ? LitRecipes.rain(const StreamLook(count: 150, slant: 0.07))
                : LitRecipes.snow(const StreamLook(count: 140)));
        final where = area ?? pictureOf();
        // Depth: the far layer behind the figures, the others in front.
        for (final behind in [true, false]) {
          final part = chosen.part(behind: behind);
          if (part.layers.isEmpty || part.count <= 0) continue;
          add(
              behind ? back : front,
              lit(part,
                  area: where,
                  intensity: look.intensity,
                  bounds: where.inflate(40),
                  seed: seed * 2 + (behind ? 1 : 0)));
        }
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
        if (newLooks) {
          // The wind blows its paper in from the edge it comes from.
          final deg = look.directionDeg ?? 0;
          final right = math.cos(deg * math.pi / 180) >= 0;
          final where = area ?? stage;
          add(
              front,
              litPaper(PaperRecipes.wind,
                  area: ui.Rect.fromLTWH(right ? where.left - 50 : where.right,
                      where.top, 50, where.height),
                  bounds: where,
                  directionDeg: deg,
                  intensity: look.intensity,
                  colours: look.palette.isEmpty
                      ? effectPalette(look.kind, const [], mood: look.mood)
                      : look.palette,
                  seed: seed));
          break;
        }
        add(
            front,
            PaperParticles(
              look: look,
              recipe: recipeFor(look.kind, look.style),
              area: area ?? stage,
              budget: budget,
              reduceMotion: reduceMotion,
              seed: seed,
            ));
    }
    _keep(look, added);
    return added;
  }

  /// Keeps a lasting effect until [stop], or until its [EffectLook.duration] has run (then it
  /// stops as a whole: particles, tint and light).
  void _keep(EffectLook look, List<Component> added) {
    _lasting[look.kind] = added;
    _lookOf[look.kind] = look;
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
    _lookOf.remove(kind);
    for (final c in _lasting.remove(kind) ?? const <Component>[]) {
      switch (c) {
        case PaperParticles():
          c.stop();
        case final LitField field:
          field.stop();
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
      if (c case final LitField field) field.stop();
      if (c is Fading) c.stop();
    }
  }

  /// The lit particle fields of [kind] playing now (for tests and the probe).
  List<LitParticles> litOf(LitKind kind) => [
        for (final c in [...back.children, ...front.children])
          if (c is LitParticles && c.recipe.kind == kind && !c.stopping) c,
      ];
}
