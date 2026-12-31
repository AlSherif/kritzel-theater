// SPDX-License-Identifier: AGPL-3.0-or-later

/// The part `lighting` of `theater` (plan lighting-part; review "Easy AI access & content
/// safety" G2): the stage's drawn lights, the lighting steps, the cast shadows and the covers
/// over painted sky bodies, between `looks` and `stage`. The scene's look and the drawn clouds
/// are the part `scene_look`'s, of which it reads the cloud values only. It knows the stage's
/// components only through its two ports, [LitSprite] (a figure) and [LitBackdrop] (the picture), which `stage` implements. A figure's
/// light is its own object, [SpriteLight] (plan figure-light-owned-by-lighting): the figure builds
/// it from its [SpriteArt] and mounts it; only this part writes it.
library;

export 'domain/stage_light_source.dart'
    show LayerLight, LightWords, PlateLight, StageLightReader, StageLightSource;
export 'domain/stage_setting_reader.dart' show StageSettingReader;
export 'presentation/figure_lighting.dart' show FigureLighting;
export 'presentation/lighting_steps.dart' show LightingSteps;
export 'presentation/lit_backdrop.dart' show LitBackdrop;
export 'presentation/lit_sprite.dart' show LitSprite;
export 'domain/sky_patch.dart' show skyCoverMargin;
export 'presentation/plate_sky_cover.dart' show PlateSkyCover, drawingPixels;
export 'presentation/sprite_light.dart' show SpriteArt, SpriteLight;
export 'presentation/stage_lighting.dart' show StageLighting;
export 'presentation/stage_lights.dart' show StageLights;
export 'presentation/stage_shadows.dart' show FigureShadow, StageShadows;
