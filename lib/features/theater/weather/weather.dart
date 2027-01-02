// SPDX-License-Identifier: AGPL-3.0-or-later

/// `weather`, a part of `theater` (ADR-0023; review "Lights & stage" H3): the weather renderers
/// and their recipes. `domain/` holds the pure recipes (the lit particles' recipes and the
/// light they take, the forked bolt, the rainbow of light's place, ramp, shimmer and when it
/// comes by itself, the scene weather's air and the mood's motion); `presentation/` the Flame
/// components that draw them (the weather atlas, the lit particles, the rainbow `LightBow`, the
/// thunder's flash) and the stage effects player (`StageEffects`) with the toolkit's custom
/// particles. It reads the light model, the detail budget and the particles' base from
/// `effects`; `scene_look`, `lighting` and `stage` read it.
///
/// The entry the other parts of `theater` use, trimmed to what they import (guard
/// `test/architecture/theater_entries_test.dart`); `scripts/check_boundaries.py` enforces it.
/// See docs/modules/theater.md, "Structure (level 2)".
library;

export 'domain/fire.dart' show FireGlow, FireSize, flameHeight;
export 'domain/light_bow.dart'
    show
        afterRainBow,
        bowAppear,
        bowByItselfSeconds,
        bowFadeOutSeconds,
        bowShimmer;
export 'domain/material_looks.dart'
    show EffectForm, EffectMaterial, materialGlow;
export 'domain/material_recipes.dart' show sparkleColours;
export 'domain/scene_weather.dart' show moodLook;
export 'domain/weather_recipes.dart'
    show LitKind, LitRecipe, LitRecipes, ParticleLight;
export 'presentation/fire.dart' show Fire;
export 'presentation/light_bow.dart' show LightBow;
export 'presentation/lit_field.dart' show LitField;
export 'presentation/lit_particles.dart' show LitParticles;
export 'presentation/materials.dart'
    show MaterialField, builtInImpact, materialBurst, smokeColumn;
export 'presentation/stage_effects.dart' show StageEffects;
export 'presentation/trail.dart' show Trail;
export 'presentation/variant_recipes.dart' show customLitLook;
export 'presentation/weather_extras.dart' show ThunderFlash;
