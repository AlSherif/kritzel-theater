// SPDX-License-Identifier: AGPL-3.0-or-later

/// The part `lighting` of `theater` (plan lighting-part; review "Easy AI access & content
/// safety" G2): the stage's drawn lights, the lighting steps, the cast shadows and the scene look
/// layer, between `looks` and `stage`. It knows the stage's components only through its two ports,
/// [LitSprite] (a figure) and [LitBackdrop] (the picture), which `stage` implements.
library;

export 'domain/stage_light_source.dart'
    show LayerLight, LightWords, PlateLight, StageLightReader, StageLightSource;
export 'presentation/figure_light_glow.dart' show FigureGlow, FigureLightGlow;
export 'presentation/figure_lighting.dart' show FigureLighting;
export 'presentation/lighting_steps.dart' show LightingSteps;
export 'presentation/lit_backdrop.dart' show LitBackdrop;
export 'presentation/lit_sprite.dart' show LitSprite;
export 'presentation/scene_look_layer.dart' show SceneLookLayer;
export 'presentation/stage_lighting.dart' show StageLighting;
export 'presentation/stage_lights.dart' show StageLights;
export 'presentation/stage_shadows.dart' show FigureShadow, StageShadows;
