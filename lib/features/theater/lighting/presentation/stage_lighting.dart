// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:kritzel_theater/features/stories/stories.dart'
    show
        Backdrop,
        DrawingRef,
        FigureRef,
        ImageBackdrop,
        RoleId,
        Scene,
        SceneLook;

import '../../effects/effects.dart'
    show
        CastLight,
        DetailBudget,
        EffectMood,
        EffectStyle,
        ParticleBudget,
        StageEffects,
        StageGrade,
        StageLook,
        lightKindOf;
import '../../looks/looks.dart' show LookCatalog;
import '../domain/stage_cloud.dart';
import '../domain/stage_light_source.dart';
import 'contour_glows.dart';
import 'figure_lighting.dart';
import 'lit_sprite.dart';
import 'lighting_steps.dart';
import 'stage_lights.dart';
import 'stage_shadows.dart';

/// The stage's lighting wiring (review "Lighting & looks", F6): the drawn lights
/// ([StageLights]: the scene drawings' light sources glow, sky bodies follow the time, the
/// time's light and the speaker's light) and the lighting steps of format v5
/// ([LightingSteps]), with what they read before the show: each scene drawing's light sources
/// and each figure's light words. `TheaterGame` builds one, mounts its [lights] and [steps] and
/// passes the look catalog, the style and reduced motion on through it. It also builds the
/// figures' cast shadows ([shadows], plan shadows, Decision 5): they read what the lights and
/// steps shine ([castLights]); the lights never read the shadows.
final class StageLighting {
  StageLighting({
    required StageGrade grade,
    required ParticleBudget budget,
    required ui.Image? Function(FigureRef figure) sprite,
    required List<int> Function() palette,
    required EffectMood mood,
    required Map<RoleId, LitSprite> Function() figures,
    required FigureRef Function(RoleId role) figureOf,
    required ({StageLook look, SceneLook scene}) Function() lookOf,
    StageEffects? effects,
  }) {
    lights = StageLights(
      grade: grade,
      lightsOf: (drawing) => _sceneLights[drawing] ?? const [],
      figureLight: figureLight,
      figures: figures,
      roleLight: (role) => _lightWords[figureOf(role)],
      lookOf: lookOf,
    )
      ..stepPools = (() => steps.pools)
      ..effectPracticals = (() => steps.effectPracticals)
      ..stepShade = (() => steps.shade);
    steps = LightingSteps(
      lights: lights,
      budget: budget,
      sprite: sprite,
      palette: palette,
      mood: mood,
      effects: effects,
    );
    bool castsNone(RoleId role) => castsNoShadow(_lightWords[figureOf(role)]);
    shadows = StageShadows(
      figures: figures,
      lights: castLights,
      castsNone: castsNone,
      placeOf: lights.boundsOf,
      spriteOf: (role) => sprite(figureOf(role)),
      rig: () => (rig: grade.shownRig, picture: grade.picture),
    );
    contourGlows = ContourGlows(figures: figures, rig: () => grade.shownRig);
    figureLighting = FigureLighting(
      figures: figures,
      rig: () => grade.shownRig,
      castsNone: castsNone,
    );
  }

  /// The rig's key on the figures (plan lit-figures-and-shadows): their lit edge and halves and
  /// the lift from blue hour on. The stage mounts it.
  late final FigureLighting figureLighting;

  /// The figures' contour glows in the dark (plan light-sources-and-shapes, pitch black),
  /// above the grade. The stage mounts it.
  late final ContourGlows contourGlows;

  /// The stage's detail level's budget (plan lit-figures-and-shadows, ADR-0037): the shadows'
  /// bakes and ovals and the figures' light follow it.
  DetailBudget get detail => _detail;
  DetailBudget _detail = DetailBudget.full;
  set detail(DetailBudget budget) {
    _detail = budget;
    shadows.detail = budget;
    figureLighting.detail = budget;
    lights.maxPracticals = budget.practicals;
    contourGlows.detail = budget;
  }

  /// The figures' cast shadows, the looming and the passing shadows (plan shadows).
  late final StageShadows shadows;

  /// The lights that cast shadows now: the steps' and the drawn ones.
  List<CastLight> castLights() => [...steps.castLights, ...lights.castLights()];

  /// Whether a figure with the light words [words] never casts a shadow: a sky body, or a light
  /// figure that glows by itself (it is the light).
  static bool castsNoShadow(LightWords? words) =>
      words != null &&
      (const {'sun', 'moon', 'star'}.contains(lightKindOf(words.kind).name) ||
          !words.optional);

  /// A new scene: the drawn lights' glow steps and the shadows' asks end.
  void begin() {
    lights.begin();
    shadows.endScene();
  }

  /// The drawn lights.
  late final StageLights lights;

  /// The lighting steps.
  late final LightingSteps steps;

  /// The light sources of each scene drawing and the light words of each figure, read once
  /// before the show.
  final Map<DrawingRef, List<StageLightSource>> _sceneLights = {};
  final Map<FigureRef, LightWords?> _lightWords = {};

  /// The drawn clouds of each scene drawing (plan drawn-clouds), read once before the show.
  final Map<DrawingRef, List<StageCloud>> _sceneClouds = {};

  /// Plays the lights and the steps with [catalog]'s definitions (glow colours, presets).
  void use(LookCatalog catalog) {
    lights.use(catalog);
    steps.catalog = catalog;
  }

  /// The style the steps' particles and focus marker draw in (the lights look the same in every
  /// style since plan lights-quick-wins).
  set style(EffectStyle style) {
    steps.style = style;
  }

  /// Whether the platform asks for reduced motion (the still versions).
  set reduceMotion(bool reduce) {
    lights.reduceMotion = reduce;
    steps.reduceMotion = reduce;
    shadows.reduceMotion = reduce;
  }

  /// Reads the light sources of every drawing [scenes] stand on (their travel tiles' included)
  /// from [images], each once, and their drawn clouds from [clouds] (plan drawn-clouds); a
  /// failing read gives none. Returns the figures their light and cloud layers show, whose
  /// sprites the stage loads.
  Future<Set<FigureRef>> load(Iterable<Scene> scenes, StageLightReader images,
      {StageCloudReader? clouds}) async {
    final drawings = {
      for (final scene in scenes)
        for (final backdrop in [
          scene.backdrop,
          if (scene.travel case final travel?) travel.tile,
        ])
          if (backdrop case ImageBackdrop(:final drawing)) drawing,
    };
    await Future.wait([
      for (final drawing in drawings)
        images.lights(drawing).then((lights) => _sceneLights[drawing] = lights,
            onError: (Object _) => _sceneLights[drawing] = const []),
      if (clouds != null)
        for (final drawing in drawings)
          clouds.clouds(drawing).then((found) => _sceneClouds[drawing] = found,
              onError: (Object _) => _sceneClouds[drawing] = const []),
    ]);
    return {
      for (final lights in _sceneLights.values)
        for (final light in lights)
          if (light case LayerLight(:final figure)) figure,
      for (final found in _sceneClouds.values)
        for (final cloud in found)
          if (cloud case LayerCloud(:final figure)) figure,
    };
  }

  /// The drawn clouds of [backdrop] (a drawing's clouds on its plate and cut as figures).
  List<StageCloud> cloudsOf(Backdrop backdrop) => switch (backdrop) {
        ImageBackdrop(:final drawing) => _sceneClouds[drawing] ?? const [],
        _ => const [],
      };

  /// Notes the light words [figure]'s image reported (null: it doesn't glow by itself).
  void noteFigure(FigureRef figure, LightWords? light) =>
      _lightWords[figure] = light;

  /// The light words of [figure], as its image reported them; null: none (or not read).
  LightWords? figureLight(FigureRef figure) => _lightWords[figure];

  /// The light layers drawn over [backdrop] (a drawing's light sources cut as figures).
  List<LayerLight> layerLights(Backdrop backdrop) => switch (backdrop) {
        ImageBackdrop(:final drawing) => [
            ...?_sceneLights[drawing]?.whereType<LayerLight>(),
          ],
        _ => const [],
      };
}
