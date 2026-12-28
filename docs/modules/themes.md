---
type: Module
title: themes
description: How the app looks, for whom, and paints it (ADR-0031) - the look's definitions (presets, themes, media) as versioned data files with a tolerant reader, the family's chosen look, the rules of pace, first visit and the grown-ups' graphite variant, and the bundled reading fonts and pen fonts with their licences; later the painter, the components and the look's settings. Uses no module; used only from presentation code and the app shell. Parts definitions, media, components, settings.
tags: [module, themes, design, presets, media, fonts, licences, definitions]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-28T12:00:00Z }
---

# themes
**Responsibility:** how the app looks, for whom, and paints it ([ADR-0031](../architecture/adr/0031-themes-module.md),
the [design system](../design-system.md)). Built by the batch "Themes & design"; plan
[themes-module](../plans/m5-themes-design-1-themes-module.md) laid the base: the module, its parts and rules, the
definitions, the family's choice, the fonts and the golden test harness. Nothing on screen uses it yet; the painter
(plan [media-painter](../plans/m5-themes-design-2-media-painter.md)), the components and the theme on `MaterialApp`
(plan [theme-components](../plans/m5-themes-design-3-theme-components.md)) and the settings section (plan
[look-setting](../plans/m5-themes-design-5-look-setting.md)) follow. Knows no figure, drawing, story or AI audience.

**Owns data:**
- the definitions, read-only, as versioned files in `assets/themes/`: `themes.json` (three themes), `media.json` (five
  media on four renderers), `presets.json` (four presets); format `kritzel-theater.themes`, version 1, JSON Schema
  `lib/features/themes/definitions/data/schema/themes.v1.schema.json`;
- the reading fonts in `assets/themes/fonts/<family>/` (Chewy, Schoolbell, PermanentMarker, ComingSoon, PlaypenSans),
  each beside its `LICENSE.txt` and `credits.txt`, with their sources and hashes in `assets/themes/fonts/sources.json`
  (fetched by `tool/themes/fetch_fonts.py`);
- the pen fonts' stroke data in `assets/themes/strokes/<id>.json` (`hsans`, `tech`, `osmo`, `relief`), each beside
  `<id>.LICENSE.txt` and `<id>.credits.txt` (made by `tool/themes/strokes/convert.py` from the fonts' SVG sources,
  which are fetched at pinned revisions and not committed);
- the family's choice in `shared_preferences`: `themes.preset` (kept as stored, even an unknown id), `themes.graphite`,
  `themes.lessMotion`, `themes.sounds`.

**Public interface:** `lib/features/themes/themes.dart`:
- the model: `PresetId` (open id; `kids` is the fallback), `LookPreset`, `ThemeDefinition` with the closed
  `ThemeShapes` (`paperStrips`, `bookPages`, `neonMarks`), `MediumDefinition` with the closed `MediumRenderer`
  (`fingerPaint`, `colouredPencil`, `graphite`, `neon`), `LookCatalog` (`presetOrDefault`, `presets`, `theme`,
  `medium`, `problems`), `DefinitionProblem`, `builtInKidsPreset`, the port `LookSource`;
- the choice: `LookChoice` (`preset`, `graphite`, `lessMotion`, `sounds`; defaults `kids`, `random`, off, on),
  `GraphiteUse`, the port `LookChoiceStore`;
- the rules: `paceFor(preset, thing, firstVisit:)` with `DrawnThing`, `Pace` and `LookTimes`; `fitWriting` and
  `writingSeconds` (a heading keeps its limit, pen lifts included); `ScreenVisits` and `ScreenVisit` (first visit in
  this run, one random draw per visit); `graphiteVariantFor(use, picturesScreen:, visit:)` with `GraphiteVariant`;
- the providers: `lookSourceProvider`, `lookCatalogProvider` (read once per run), `lookChoiceStoreProvider`,
  `initialLookChoiceProvider` (for the shell to override with the choice read before the first frame),
  `lookChoiceProvider` (`LookChoiceNotifier.choose`), `currentPresetProvider`;
- `registerThemeLicences()`: every font and stroke file on the licences page, called by the shell beside the voices'
  and the cut-out model's licences.

**Depends on:** no module. Packages: `flutter_riverpod` (`presentation/`), `shared_preferences` (`data/`).
**Used by:** the app shell (the licences); later the `presentation/` code of `ai_access`, `audio`, `drawings`,
`stories`, `theater` and `editor` (allowed by `architecture-rules.json`; `domain/` and `data/` never, guard
`test/architecture/themes_use_guard_test.dart`).

**Rules (ADR-0026, ADR-0031):**
- The reader keeps unknown keys (`extras`) and ignores them; a definition with a broken value, an unknown renderer or
  an unknown shape language is skipped and reported; the rest load.
- A preset that names a missing theme, medium or font is skipped and reported, so asking for it gives `kids`; a
  missing `kids` preset is replaced by the built-in one (`builtInKidsPreset`, the design system's values).
- An unknown stored preset id is kept in the store and shown as `kids`.
- Problems stay on the catalog (`LookCatalog.problems`) for tests and labs; nothing is logged.

**Internal layout:**
- `definitions/`: `domain/` `look_definitions.dart` (the model), `look_catalog.dart` (`LookCatalog` with its fallbacks,
  the built-in kids preset), `look_source.dart`, `look_choice.dart`, `look_rules.dart`; `data/` `look_codec.dart` (the
  tolerant reader), `bundled_look_source.dart` (`BundledLookSource`, `lookCatalogOf`), `bundled_fonts.dart` (the font
  list), `preferences_look_choice_store.dart`, `schema/themes.v1.schema.json`; `presentation/` `look_providers.dart`,
  `theme_licences.dart`; entries `definitions/definitions.dart` and `definitions/definitions_model.dart` (domain only).
- `media/`, `components/`, `settings/`: only their entries until their plans.

**Tests:** `test/features/themes/` (reader, catalog, rules, store, font licences, the golden swatch boards per preset
in `goldens/`); the golden harness `test/support/golden.dart` (bundled fonts loaded, a tolerant comparator, the phone
and tablet sizes). The golden files are Linux's (plan Decision 10: macOS differed on about 9 % of a board's pixels):
only a Linux run compares them, elsewhere the comparison is skipped with a note; `.github/workflows/goldens.yml` writes
them on Linux and uploads them as the artifact `look-goldens`, by hand or on a pull request that changes them.

## Structure (level 2)
Refines the `themes` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
Each part is a folder `lib/features/themes/<part>/` with its own layers and an entry `<part>/<part>.dart`;
`themes.dart` exports from the part entries. `python3 scripts/check_boundaries.py` enforces the parts (config
`parts.themes` in `architecture-rules.json`).

```mermaid
%% arch:level-2 themes
flowchart LR
  subgraph themes_["themes (level-1 block; public entry themes.dart)"]
    definitions["definitions<br/>model, rules, reader and schema, bundled source,<br/>choice and its store, font licences"]
    media["media<br/>the painter (plan media-painter)"]
    components["components<br/>scope, ThemeData, components (plan theme-components)"]
    settings["settings<br/>first start, the section Look (plan look-setting)"]
  end
  media --> definitions
  components --> media
  components --> definitions
  settings --> components
  settings --> definitions
```
