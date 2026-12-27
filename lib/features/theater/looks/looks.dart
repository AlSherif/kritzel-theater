// SPDX-License-Identifier: AGPL-3.0-or-later

/// `looks`, a part of `theater` (plan scene-looks, Decision 1; ADR-0028 "Looks are data"): the
/// look definitions and how a scene's look is chosen. `domain/` holds the definition model
/// ([LookDefinition]), the [LookCatalog] with its fallbacks, the [LookSource] port and
/// [resolveSceneLook] (a scene's look, the story's mood and the family's setting → the effects'
/// `StageLook`); `data/` the bundled files' source ([BundledLookSource]) and their codec with
/// `schema/looks.v2.schema.json` (version 1: `looks.v1.schema.json`); `presentation/` [lookCatalogProvider] (the one way to the
/// definitions) and [TheaterLookVocabulary] (the writer's `LookVocabulary`). Uses the part `effects` (the
/// renderers' parameter types stay there).
///
/// The entry the other parts of `theater` use (the module's own public entry is `theater.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/theater.md, "Looks".
library;

export 'domain/look_catalog.dart' show LookCatalog;
export 'domain/look_definition.dart' show DefinitionAxis, LookDefinition;
export 'domain/look_source.dart' show LookFile, LookSource;
export 'domain/resolve_scene_look.dart'
    show lookAfter, resolveSceneLook, stepVariant;
export 'presentation/look_providers.dart' show lookCatalogProvider;
export 'presentation/theater_look_vocabulary.dart'
    show TheaterLookVocabulary, lookEntries;
