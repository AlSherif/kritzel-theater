// SPDX-License-Identifier: AGPL-3.0-or-later

/// `particles`, a part of `theater` (ADR-0023; the named cut of plan effect-forms): the engine
/// that moves and draws particles. `domain/` says how a field is described (`LitRecipe`,
/// `PaperRecipe`), which light its particles take (`ParticleLight`) and how lit paper turns;
/// `presentation/` draws fields of light (`LitParticles`) and of paper (`LitPaper`) from their
/// atlases. It knows no weather, no material and no effect: what rain, dust or a snowball is, is
/// `weather`'s. It reads the light rig, the detail budget and the particle budget from `effects`.
///
/// The entry the other parts of `theater` use, trimmed to what they import (guard
/// `test/architecture/theater_entries_test.dart`); `scripts/check_boundaries.py` enforces it.
/// See docs/modules/theater.md, "Structure (level 2)".
library;

export 'domain/lit_paper.dart' show PaperPiece, PaperRecipe;
export 'domain/lit_recipe.dart' show LitBlend, LitKind, LitLayer, LitRecipe;
export 'domain/particle_light.dart' show ParticleLight;
export 'presentation/lit_field.dart' show LitField;
export 'presentation/lit_paper.dart' show LitPaper, LitPaperAtlas;
export 'presentation/lit_particles.dart' show LitParticles;
export 'presentation/weather_atlas.dart' show WeatherAtlas, WeatherSprite;
