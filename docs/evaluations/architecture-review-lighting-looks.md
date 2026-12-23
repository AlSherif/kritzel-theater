---
type: Evaluation
title: "Architecture review of the M4 batch \"Lighting & looks\""
description: "Review of what the batch 'Lighting & looks' (PRs #172 looks-spike, #173 glow-tags, #174 script-format-v5, #175 scene-looks, #176 lights-and-toolkit, #177 writer-looks, close-out #178) and the single plans right after it (#182 ai-wishes-and-test-stories with the part stories/ai_wishes, ADR-0029 and lib/app/developer; #185 tablet-effects in tool/story_player) changed: the parts theater/looks and stories/ai_wishes, ADR-0028 as built (open look ids, LookVocabulary, the definition files and LookCatalog), story format v5 with its codec split, the scan record v3 under ADR-0026, the light words across drawings, stories and theater, data ownership, the checker's reach, docs against code, sizes (stories/writing 7,836 → 10,040 lines, past D9's mark again; theater 10,902 → 17,590), the status of E1–E8, what the M5 batch needs, and where the open topic of figure size classes and stage zones would touch the architecture; 8 findings (2 medium, 6 low) with evidence, a proposed fix and its cost."
tags: [evaluation, architecture, review, stories, theater, drawings, resources, looks, lighting, robustness, extensibility, lighting-looks, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-22T23:30:00Z }
---

# Architecture review of the M4 batch "Lighting & looks"
Status: review done 2026-12-22 on `main` at 3b0842b (the batch's plans 1–6 and close-out PR #178 merged, then the
single plans ai-wishes-and-test-stories and tablet-effects), with the `isaqb-software-architect` lens. It reports
findings only; which of them go into `TASKS.md` or into the plans of the next batch is the owner's call. The owner
decided on 2026-12-23: all fixes as recommended (see [The owner's decisions](#the-owners-decisions-2026-12-23)).
Scope: `git diff 97ca607..3b0842b` for the batch's PRs #172 looks-spike, #173 glow-tags, #174 script-format-v5, #175
scene-looks, #176 lights-and-toolkit and #177 writer-looks (plans `docs/plans/m4-lighting-looks-*`), and the single
plans that ran right after it in the same areas: #182 [ai-wishes-and-test-stories](../plans/m4-single-ai-wishes-and-test-stories.md)
(the part `stories/ai_wishes`, [ADR-0029](../architecture/adr/0029-ai-wishes-and-developer-only-test-material.md),
`lib/app/developer/`) and #185 [tablet-effects](../plans/m4-single-tablet-effects.md) (`tool/story_player/`). Read
against [ADR-0028](../architecture/adr/0028-looks-are-data.md), [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md),
[ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md), [ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md),
the ADR-0017 amendment "Lights and glows", ADR-0022's "v5", the module pages, [architecture.md](../architecture/architecture.md),
`architecture-rules.json` and `CLAUDE.md` "Project specifics". The range also holds #180 (iOS start upright), #181
and #184 (docs) and #183 (the Android release keep rule for ONNX Runtime); none changed the app's structure.

Context taken as decided (not re-proposed): ADR-0028 "Looks are data", including what stays closed (a change's kind,
pace, colour and edge, night strength, light sources, sky bodies, a particle shape, a step's targets); ADR-0029's
placement of "Load test stories" in the composition root and of the wishes in `stories/ai_wishes`; the speaker's light
replacing the per-figure dimming (plan 5, Decision 8); the stage playing "as before" when no look definitions are
given (plan 4); the M5 batch's plans at revision 2, with the gateway's one repair loop in its plan 1 (D3, E4).

## Summary
The batch built what ADR-0028 promised, and kept the boundaries. Looks are open ids in the story (`LookId`, form
checked by the script), the theater owns their definitions in a new enforced part `theater/looks` (six versioned JSON
files with a schema, a `LookCatalog` with fallbacks and a `LookSource` port for later uploads), and the writer learns
them through the pure `LookVocabulary` port of `stories/script`, which `theater` implements and the shell wires next
to `StoryStage`, checked by `app_overrides_test`. Format v5 came in one bump with schema, fixtures, a v4 → v5
migration and a test that a frozen v4 reader keeps v5 stories; the codec was split by direction as E8 asked
(`story_storage_codec.dart` 1,222 → 82 lines plus reader, writer, migrations and the lighting reader and writer). The
scan record v3 is now under ADR-0026, the last of the drawings records. Lights are computed, never stored: drawings
keep the light words in the figure's tags and the plate lights in the scan record, stage sets map them per screen
through a `LightLookup` port, the theater reads them through `TheaterImages.lights`. The new part `stories/ai_wishes`
stores its list in device preferences under ADR-0026 and is reached only by `writing`. The boundary check reports 0
violations across seven modules and 21 enforced parts (5 in `audio`, 6 in `drawings`, 6 in `stories`, 4 in
`theater`); no new dependency, no database schema change. All eight "One-tap story" findings are done.

What needs attention is size and one copied rule. **`stories/writing` passed D9's mark again** (10,040 lines; the
part was cut to 7,836 by E1 one batch ago), mostly from the writer's LLM format 2 (F1, the owner's decision). **The
light and glow words are read in five places** across `drawings`, two parts of `stories` and `theater`, with two
different types both named `LightWords` (F2); the open topic of size classes would add the same pattern. The rest is
small: the boundary check doesn't look at `lib/app` or `tool/` (F3), the stories barrel now hands the stage set write
port to every module (F4), the look catalog has three ways in (F5), `theater` grew 61 % in one batch with
`theater_game.dart` past its "no more" line (F6), docs drift (F7), and seven pairs of twin enums are mapped by name at
play time, where a mismatch throws on stage (F8).

| Id | Severity | Finding | Size | Fits |
| --- | --- | --- | --- | --- |
| F1 | medium | `stories/writing` holds 10,040 lines (7,836 before the batch; the LLM format 1,420 → 2,926, `staging_mapping.dart` 1,140 the largest file of `stories`), past D9's mark of about 8,000; M5's plans 1–3 change the writer and "Make a story" next | XS (decision), S (split) | The owner's decision now; the split as a single plan before M5 starts (at the latest before M5 plan 2) |
| F2 | medium | The light and glow words (vocabulary in `resources`) are read in five places with the same rule (kind = first light word, `optional`, colour = the other glow word): `drawings` (`DrawingLight`, `light_fields.dart`), `stories/stage_sets` (`LightWords` record, `LibraryLightLookup`), `stories/writing` (`story_material.dart`, `story_request.dart`), `theater` (`LightWords` class, `lightWordsOf`) | S | A review-fixes single plan before M5 (with F3–F5, F7, F8) |
| F3 | low | `scripts/check_boundaries.py` skips every import of a file outside `lib/features` (`if not src or not tgt: continue`): `lib/app` (2,113 lines, now with the developer installer) is clean by convention only; `tool/` (12 files, 6,189 lines) imports module internals, `data/` included, with no rule | XS | The review-fixes plan |
| F4 | low | The stories barrel exports the stage set write port (`StageSetLibrary`, `stageSetLibraryProvider`, PR #182) so the developer installer can delete `test-` stage sets; `theater` and `editor` can now write stage sets | XS | The review-fixes plan |
| F5 | low | Three ways to the look catalog: `lookCatalogProvider` (the stage), `bundledLookCatalog()` (the writer's vocabulary, the settings preview) and a top-level mutable cache; an override or a second `LookSource` changes what the stage plays but not what the writer may name | XS | The review-fixes plan, at the latest the extensibility spike |
| F6 | low | `theater` 10,902 → 17,590 lines (+61 %; `stage` 4,829 → 7,635, `effects` 4,774 → 7,397); `theater_game.dart` 1,144 → 1,353, past §11's "gets no more" (1,250); `stage_lights.dart` 983; the stage has two modes (with and without looks) | XS (rules) | Rules now; a mark for `stage` |
| F7 | low | Docs drift: `CLAUDE.md`'s parts line without `theater/looks` and its "Batches" line still naming ai-wishes as next; §11 sizes (`theater` 15,200, `writing` 7,810, `theater_game.dart` 1,250); §5's app shell and `drawings` rows; the `writing` count (9,763 vs 9,900 at the close-out by the same method) | XS | The review-fixes plan |
| F8 | low | Seven twin enums of the script and the theater's toolkit (`FocusKind`/`FocusHint`, `ParticlesKind`/`DirectedKind`, `ParticleShape`/`ToolkitShape`, `ParticleSource`, `WashRegion`, `WashMotion`, `WashBlend`) are mapped with `values.byName(x.name)` in `lighting_steps.dart`; a value added on one side throws on stage, and no test pins the pairs | XS | The review-fixes plan |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## The owner's decisions (2026-12-23)
> "f1: yes F6: sure why not. plan in all of the fixes as recommended"

Placed as follows (three single plans, one after another, after the plan replace-real-drawings and its history
rewrite, before the M5 batch):
- **F2, F3, F4, F5, F7, F8 and F6's rules:** single plan [review-fixes-lighting-looks](../plans/m4-single-review-fixes-lighting-looks.md).
- **F1, the recommended option** (a part `maker` above `writing`): single plan [story-maker-part](../plans/m4-single-story-maker-part.md),
  before M5 plan 2 at the latest.
- **F6, yes to the look in the editor**, and so the stage's mode without looks goes: single plan
  [editor-scene-looks](../plans/m4-single-editor-scene-looks.md). It is kept apart from the first plan because it is
  the only user-visible change and it touches `theater_game.dart`, where F6's rule moves the lighting wiring out.
- The lines for the M5 plans' revisions (item 3 of the recommended order) are in `TASKS.md` under this review.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 7 modules, 5 parts in `audio`, 6 in `drawings`, 6 in
  `stories`, 4 in `theater` (21 enforced parts; 18 at the last review, then `one_tap` by PR #165, `ai_wishes` and
  `looks` in this range); `--self-test` passes. Docs validator: conformant, the 2 known warnings. `flutter test
  test/architecture test/app/app_overrides_test.dart`: 33 tests pass (the new `developer_build_guard_test.dart`
  included).
- `architecture-rules.json`: `parts.stories` gains `ai_wishes: []` and `writing → ai_wishes`; `parts.theater` gains
  `looks: [effects]`, `stage → looks`, `performance → looks`. Module arrows unchanged; `theater → resources`, allowed
  before, is now used (lights read from tags) and drawn in the level-1 diagram.
- Hand-written lines in `lib/features` (every `.dart` file, `*.g.dart` and `*.steps.dart` left out), before → after
  (76,634 → 89,109, +16 %):

| Module | domain | data | presentation | total (files) |
| --- | --- | --- | --- | --- |
| `stories` | 8,364 → 10,537 | 5,668 → 8,397 | 9,508 → 9,744 | 24,044 → 29,268 (118 → 141) |
| `drawings` | 8,213 → 8,389 | 10,231 → 10,377 | 10,207 → 10,391 | 29,050 → 29,559 (141 → 143) |
| `theater` | 2,065 → 4,489 | 55 → 275 | 8,696 → 12,589 | 10,902 → 17,590 (54 → 79) |
| `audio` | 1,194 | 3,422 | 2,591 | 7,392 (62) |
| `ai_access` | 1,135 | 854 | 1,434 | 3,464 (30) |
| `editor` | 73 | – | 1,133 | 1,221 (6) |
| `resources` | 524 → 578 | – | – | 561 → 615 (7) |

- By part: `stories` `writing` 7,836 → 10,040, `stage_sets` 8,306 → 8,576, `library` 3,489 → 4,368, `script`
  2,407 → 3,731, `one_tap` 1,885, `ai_wishes` 536 (new); `theater` `stage` 4,829 → 7,635, `effects` 4,774 → 7,397,
  `performance` 1,268 → 1,325, `looks` 1,189 (new); `drawings` `library` 11,391 → 11,704, `ai_scan` 5,787 → 5,982,
  the other four unchanged. `lib/app` 1,635 → 2,113 (`developer/` 446 new), `lib/core` 1,203. `tool/`:
  `story_player/` 2,653 → 5,058, `story_player_main.dart` 316 → 366, `test_pack/` 582 (new).
- `stories/writing` by layer: `domain` 3,207, `data` 3,912 (`data/llm` 2,926: `staging_mapping.dart` 1,140 new,
  `story_llm_mapping.dart` 710 → 908, `story_llm_format.dart` 316, `story_llm_answer.dart` 214, `translation_format.dart`
  175, `staging_format.dart` 108 new, `story_llm_instructions.dart` 65), `presentation` 2,782, entry 139. By flow:
  "Make a story" and its review about 2,500 (`story_maker_screen.dart` 796, `story_review_screen.dart` 653,
  `story_maker_controller.dart` 548, `writing_widgets.dart` 230, `story_doors.dart` 172, `library_trip.dart` 95),
  translation about 700, the writer (request, modifiers, `WriteStory`, material, the LLM format, the adapter) the rest.
  `story_request.dart` 642 → 787 (plan 6, Decision 8 set a cap of 750).
- Largest files: `tool/story_player/looks_lab.dart` 1,674 (new), `tool/story_player/lighting_lab.dart` 1,617 (1,591);
  in the app `theater/stage/presentation/theater_game.dart` 1,353 (1,144), `stories/writing/data/llm/staging_mapping.dart`
  1,140 (new), `stories/stage_sets/presentation/stage_set_editor_screen.dart` 1,078, `drawings/review/data/imaging/opencv_figure_cutter.dart`
  1,050, `drawings/ai_scan/presentation/figure_fields.dart` 1,028 (1,008), `theater/stage/presentation/stage_lights.dart`
  983 (new), `drawings/review/domain/review.dart` 957, `story_llm_mapping.dart` 908, `stories/script/domain/script_validation.dart`
  792. `story_storage_codec.dart` 1,222 → 82 (reader 475, migrations 480, writer 354, shared JSON 215, lighting reader
  256, lighting writer 194).
- Barrel width (names exported with `show`): `stories` 72 → 82 (plus `script` whole; new: `AiWishesScreen`,
  `StoryAudience`, the three `ScreenLight` types, `StageSetLibrary`, `stageSetLibraryProvider`, the vocabulary's
  provider, overrides and unwired default), `theater` 19 → 24 (`TheaterLookVocabulary`, `LayerLight`, `LightWords`,
  `PlateLight`, `StageLightSource`), `drawings` 131 → 132 (`DrawingLight`); the others unchanged.
- Persisted formats: story storage format v4 → v5 (`story.v5.schema.json`, 1,837 lines, no `additionalProperties:
  false`; fixtures `test/fixtures/stories/v5/` good, bad and `newer_for_v4`; migration v4 → v5; the v4-read test on a
  frozen JSON port of the v4 codec); the writer's LLM format 1 → 2; scan request format 3 and assessment format 2; scan
  record v3 (unknown keys kept on every object, a newer record read and never rewritten); look definitions v1 (six files
  in `assets/theater/looks/`, `looks.v1.schema.json`); the wish list v1 (`shared_preferences` `stories.aiWishes`, at
  most 200 rows); the stage setting `theater.weatherLooks`; the test pack manifest (developer builds only).
  `drawings.sqlite` 13, `stories.sqlite` 4 and `audio.sqlite` 1 unchanged.
- New dependencies: none (`pubspec.yaml` gains only the looks' asset folder).
- Use cases (`…_use_case.dart`): 11, unchanged; the batch changed processes inside `WriteStory` (staging, wishes) and
  added no new process outside the composition root's developer installer (ADR-0029).

## Findings

### F1 (medium): `stories/writing` passed D9's mark again
**Evidence.**
- D9's mark ("revisit `stories` when `writing` passes about 8,000 lines", architecture §11) was met one batch ago by
  E1's part `one_tap`: `writing` 7,836 lines at 97ca607. It now holds 10,040 (+28 %); the close-out handed the
  question here (`TASKS.md`, "Revisit `stories/writing` (D9)"; [stories](../modules/stories.md), "Size (D9)").
- The growth is the writer's: the LLM format 2 (`data/llm` 1,420 → 2,926; `staging_mapping.dart` 1,140 is the largest
  file of `stories`), the look choices and lights in the request (`story_request.dart` 642 → 787, past plan 6's own cap
  of 750; `look_choices_text.dart`), the adapter's repair of unknown look ids and staging hints, and the wish hooks of
  PR #182 (`familyTexts`, `_recordWishes`).
- The drop stories.md plans for (the gateway takes the writer's and the translator's send-retry-repair loops in M5
  plan 1) is about 150–250 lines; `writing` stays above the mark after it. M5 plans 1–3 all touch `writing` next
  (plan 1 the adapter in `data/`, plan 2 the audience in `presentation/`, plan 3 the language check).
- The part still holds three flows with different reasons to change: the writer (request, LLM format, `WriteStory`,
  modifiers, material; changes with every format or model change), "Make a story" with its review (changes with the
  maker's screens; M5 plan 2 adds the audience there), and translation (its own port and LLM format).

**Proposal.** The owner decides one of three, all without a new module or module arrow:
- **Recommended: a part `maker` above `writing`** (`maker → writing, library, stage_sets, script`; `one_tap → maker`
  too, since its screens open the maker): `StoryMakerScreen`, `StoryMakerController`, `StoryReviewScreen`, the
  maker's widgets, doors and trip (about 2,500 lines) move; `MakerInputs`/`briefOf` stay with `WriteStory` in
  `writing`. `writing` keeps the writer and translation (about 7,550 lines, below the mark, and lower after M5 plan 1).
  One entry in `parts.stories`, the level-2 diagram, `CLAUDE.md`'s parts line, an ADR-0018 amendment. Size S, no
  behaviour change; the same move E1 made for `one_tap`.
- **Alternative: a part `translation`** (about 700 lines) after M5 plan 1 has moved its loop into the gateway:
  cheaper, but `writing` stays above 9,000.
- **Alternative: a new mark** (about 11,000 lines, or when `sharing` starts) and no split now.
Placement: the decision now; the split as one single plan before the M5 batch starts, at the latest before M5 plan 2
(which changes the maker's screens), so M5's plans are revised against the new layout.

### F2 (medium): five readers of the light and glow words
**Evidence.** `resources` owns the vocabulary (`TagCategory.light` and `glow` with their fixed words,
`resources/domain/tag_set.dart:40-54,115-119`). The words are then read with the same rule, "the kind is the first
light word, `optional` is a glow word, the colour is the other glow word", in five places, with three carrier types:
- `drawings`: `DrawingLight` (`library/domain/drawing_lights.dart:12-27`, `optional`), `plateLights`, and
  `ai_scan/presentation/light_fields.dart:92` (`_optional`).
- `stories/stage_sets`: `typedef LightWords = ({String kind, List<String> glow})`
  (`stage_sets/domain/screen_lights.dart:56`) and `LibraryLightLookup.figureLight` (`stage_sets/data/library_light_lookup.dart:27-35`,
  first light tag and the glow tags).
- `stories/writing`: `story_material.dart:270-277` (a `_lightTag` filter, `light ... firstOrNull`, `glow`) and
  `story_request.dart:759-762` (`optional`, the colour as the non-`optional` glow word).
- `theater`: a class also named `LightWords` (`stage/domain/theater_images.dart:91-102`, `optional`, `colour`, "the
  theater's own copy"), `lightWordsOf(TagSet)` (`performance/presentation/stage_theater_images.dart:104`), and the
  kinds in `effects/domain/light_sources.dart` (`lightKindOf`, `lightWordKind`).
A new glow word (say `flicker`) or a second colour would have to change four modules; until then the theater and the
writer would read it as the colour. Each module owning its model is right; what is copied here is the reading of one
stored vocabulary that already lives in `resources`, next to `TagSet`, which all three modules import. The open topic
of size classes (below) would be the next description value read the same way by `stories` and `theater`.

**Proposal.** One value beside the vocabulary: `LightTags` in `resources/domain/tag_set.dart` (or its own file),
`LightTags.of(TagSet)` → `kind`, `glow`, `optional`, `colour`, with value equality; `drawings`' `DrawingLight`,
`stage_sets`' `LibraryLightLookup` and screen lights, `writing`'s material and request, and the theater's
`lightWordsOf` use it; the stories typedef goes, the theater's `LightWords` becomes a typedef of it (or is replaced).
Kinds stay a theater rule (`light_sources.dart` decides how a kind glows). No format change (the words are stored as
they are). ADR-0020's admission rule holds: the tags are already shared there, this is their one reading. Size S.
Placement: the review-fixes single plan before M5.

### F3 (low): the boundary check doesn't look at `lib/app` and `tool/`
**Evidence.** `check_edge` is called only when both ends lie in `lib/features` (`scripts/check_boundaries.py`, the
`if not src or not tgt: continue` in `check_file`); `DART_SKIP_DIRS` doesn't skip `tool`, but its files are never
"sources". So:
- `lib/app` (2,113 lines; the developer installer `test_pack_install.dart` 284 lines is new) imports only module
  entries today, by convention; `compositionRoots` names `lib/main.dart` and `lib/app/app.dart`, but nothing checks
  the other 15 files.
- `tool/` imports internals of four modules in 12 files (6,189 lines), `data/` layers included:
  `stories/library/data/story_storage_codec.dart`, `drift_story_library.dart`, `stories/stage_sets/data/stories_database.dart`,
  `ai_access/data/open_router_client.dart`, `theater/looks/data/bundled_look_source.dart`,
  `drawings/library/data/imaging/opencv_metadata.dart`, and about 30 files of `theater/effects`. The labs became
  measuring instruments (tablet-effects' "Measure all"), and `tool/story_player/` doubled (2,653 → 5,058).
- The developer player has the app's bundle id, so running it on a phone replaces the installed app and its data
  (tablet-effects' execution notes: not measured on the owner's iPhone for that reason).

**Proposal.** In the checker: a file under `lib/` outside `modulesRoot` and the shared folder may import only module
entries (a self-test case); `tool/` declared as a harness in `architecture-rules.json` (`"harness": ["tool"]`, internals
allowed, reported as a count) and described in architecture §8, so the exemption is visible instead of accidental.
Give the developer player its own application id with M5's build flavours (plan 4). Size XS (checker), the id with
plan 4. Placement: the review-fixes plan; the id as a line for M5 plan 4.

### F4 (low): the stage set write port in the stories barrel
**Evidence.** PR #182's code review made "Load test stories" replace the stored `test-` stage sets; for that
`stories.dart` now exports `StageSetLibrary` (`stage_sets/domain/stage_set_library.dart`) and
`stageSetLibraryProvider` (`stories.dart`, the last two `stage_sets` exports). Before, other modules got the read port
`StageSetCatalog` only (the narrow read ports ADR-0023 asks for). Every module allowed on `stories` (`theater`,
`editor`) can now save and delete stage sets; only `lib/app/developer/test_pack_install.dart:176-177` uses it.
`_canPlay` there also repeats `homeSampleStory`'s cast check (its own comment says so).

**Proposal.** One narrow operation on the port the installer already gets, `SampleStories` (stories' sample
installer): `removeTestMaterial()` (stories with the mark `test`, stage sets with a `test-` id) or a `replace: true`
flag on its install; withdraw the two exports; reuse the cast check from `stories`. Size XS. Placement: the
review-fixes plan.

### F5 (low): three ways to the look catalog
**Evidence.** `theater/looks/presentation/look_providers.dart`: a top-level `LookCatalog? _bundled` cache,
`bundledLookCatalog()` reading it, and `lookCatalogProvider` (a `FutureProvider` over the same function). The theater
screen reads the provider (`theater_screen.dart:175`); `TheaterLookVocabulary` (the writer's port) and the settings'
`StagePreview` (`stage_preview.dart:28`) call `bundledLookCatalog()` directly. A test that overrides the provider
plays other looks than the writer is offered, and ADR-0028's second source (uploaded definitions, the extensibility
spike: "a later source may add ids") would reach the stage but not the writer, whose ids would then be refused as
unknown and repaired away.

**Proposal.** One source: the vocabulary takes its catalog function from the provider (`stageOverrides()` wires
`TheaterLookVocabulary(() => ref.read(lookCatalogProvider.future))` through a provider-based override), the preview
gets it from its caller; `bundledLookCatalog` stays the provider's loader only. Size XS. Placement: the review-fixes
plan, at the latest the extensibility spike.

### F6 (low): `theater` grew 61 % in one batch
**Evidence.** `theater` 10,902 → 17,590 lines (`stage` 4,829 → 7,635, `effects` 4,774 → 7,397, `looks` 1,189 new).
§11 says `theater_game.dart` (about 1,250 lines) "gets no more" (D9); plan lights-and-toolkit took it from 1,250 to
1,353 (the lighting wiring), beside the new `stage_lights.dart` (983), `scene_look_layer.dart` (508),
`lighting_steps.dart` (415), `scene_change.dart` (214) and `figure_light_glow.dart`. The stage now has two modes: with
look definitions (`useLooks`, from the theater screen and the settings preview) and without (the editor's
`SceneStartView`, previews of other modules, older tests), where glows, hiding, the corner sky and the time's light
don't play; plan 4 chose that so nothing changes where no looks are wired. The structure inside is sound: the game
hands the look steps to `SceneLookLayer` and the lighting steps to `LightingSteps`, and the definitions live in
`looks`.

**Proposal.** No split now. Rules: the lighting wiring leaves `theater_game.dart` for `StageLights`/`LightingSteps`
the next time a plan touches it (back under 1,250); a new stage feature comes as its own layer; revisit `stage` when it
passes about 9,000 lines (the candidate is a part `lighting` with `StageLights`, `LightingSteps`, `FigureLightGlow`
and `SceneLookLayer`, about 1,900 lines). A product question for the owner when the editor is next touched: should a
scene's start in the editor show its look? If yes, the mode without looks can go. Size XS.

### F7 (low): docs drift
**Evidence.**
- `CLAUDE.md` "Parts inside a module": "`theater` has enforced parts too (`effects`; `stage` → `effects`;
  `performance` → `stage`, `effects`)" without `looks` (the `stories` line has `ai_wishes`). "Batches" still says
  "next: the single plan ai-wishes-and-test-stories", then tablet-effects (both merged).
- Architecture §11: `theater` "about 15,200 lines … `stage` 5,730" (17,590; 7,635), `theater_game.dart` "about 1,250
  lines … gets no more" (1,353); the `stories` bullet ends with `writing` "about 7,810 … the next mark stays about
  8,000" and `stories` "about 24,020" (10,040; 29,268), with no line after "Lighting & looks".
- §5: the app shell row lists `stage_wiring.dart` as "the theater as `stories`' `StoryStage`" (it also wires
  `LookVocabulary`); the `drawings` row's interface omits `DrawingLight` and `FigureCatalog.lights`.
- [stories](../modules/stories.md) "Size (D9)" and `TASKS.md` say 9,763 lines for `writing` "every `.dart` file,
  `wc -l`"; the same count at the close-out merge e1e194b gives 9,900 (the note was taken before plan 6's last commits).

**Proposal.** One docs pass (the two `CLAUDE.md` lines, §5, §11, the stories size line). Size XS. Placement: the
review-fixes plan (or the follow-up PR of this report).

### F8 (low): twin enums mapped by name at play time
**Evidence.** ADR-0028 keeps a particle shape, a step's focus hint and the toolkit's regions, motions and blends
closed, and each module keeps its own type (right by ADR-0023). `stories/script/domain/lighting.dart:85-107` and
`theater/effects/domain/toolkit.dart:16-108`, `light_rules.dart:242`, `effects/presentation/directed_particles.dart:15`
define seven pairs with the same names; `theater/stage/presentation/lighting_steps.dart:197,274,315,341,383-385` maps
them with `X.values.byName(step.y.name)`. A value added to the script (a format bump with its reader, which the
format's owner may do) without the theater's twin throws `ArgumentError` on stage while a valid story plays; a
renamed value does the same. No test pins the pairs (the focus test checks three hints by name), and
`theater_game.dart:16` and `tool/story_player/looks_lab.dart:19` import `stories` with `hide` of five names because
the twins clash.

**Proposal.** Exhaustive `switch` expressions instead of `byName` (seven small functions in `lighting_steps.dart` or
`effects`), so a new script value fails the theater's build, not the show; or, cheaper, one test that maps every value
of each script enum. Size XS. Placement: the review-fixes plan.

## Status of the previous review's findings (E1–E8) and older open ones

| Id | Status | Evidence |
| --- | --- | --- |
| E1 | fixed, mark passed again | The part `one_tap` above `writing` (PR #165, `writing` 7,836); `writing` grew back to 10,040 (F1) |
| E2 | fixed | One write path `WriteStory` (`writing/domain/write_story_use_case.dart`); plan 6's staging and PR #182's wishes went into it once, for the maker and both one-tap ways (its test runs a maker and a one-tap input through the real adapter) |
| E3 | fixed | A review save updates kept figure rows in place (`drawings.sqlite` 13, PR #164) and a guard test reads the figure-keyed tables; the scan record v3 is kept through a save (glow-tags' `scan_record_test.dart`) |
| E4 | placed | D3 and both loops in M5 plan 1; the writer's loop now also repairs unknown look ids and staging hints (see "What the next batches need") |
| E5 | fixed | `integration_test/support/start_app.dart` applies `appOverrides()`, `integration_app_guard_test.dart` checks every file; the new `ai_wishes_test.dart` uses it |
| E6 | fixed | The trip's collecting rule in `writing/presentation/library_trip.dart`; `library_home_screen.dart` 335 → 253 |
| E7 | fixed, drifted again | The docs pass of PR #164; new drift in F7 |
| E8 | applied | The codec split in plan 3; the light rows as `light_fields.dart`, not in `figure_fields.dart` (1,008 → 1,028); `ai_scan` still stores three kinds of record (scan, parts, assessment), so no split |
| D3 | placed | M5 plan 1 |
| D4 | placed | Unchanged: one delivery path before LaMa and the beta (`TASKS.md`) |
| D7 | half | The samples' update rule waits for the samples' v5 rewrite (`TASKS.md`, "After the batch Lighting & looks") |
| A13 | placed | Offline batch / the gateway's second provider (M5), unchanged |

## ADR-0028 and ADR-0026 as built
- **Open ids.** `LookId` (`stories/script/domain/look_id.dart`, an extension type, the ADR's pattern) for weathers,
  seasons, times, moods, variants, wash and particle presets, glow colours; the script checks the form only, `LookIds`
  holds the neutral ids and those the migration writes. Unknown well-formed ids round-trip through the codec
  (fixtures) and play as the axis's neutral look (`resolveSceneLook`, 12 tests). Matches the decision.
- **The definitions.** `theater/looks` keeps each definition's whole JSON object (unknown keys stay with it) and reads
  typed values from it in pure `look_values.dart`; the codec skips a broken definition, reads a newer file as far as
  understood, takes a fallback for an unknown closed value and keeps its notes on the catalog (nothing logged; the
  no-logging guard caught a `debugPrint` once). `LookCatalog.merge` lets later sources add ids, never replace a
  built-in. One gap: the catalog's three ways in (F5).
- **The vocabulary port.** `LookVocabulary` is pure, in `stories/script`; `TheaterLookVocabulary` implements it,
  `stageOverrides()` wires it, `app_overrides_test` checks the wired one and that the unwired one throws, so a writer
  without looks fails visibly. The writer checks the answer's ids with `unknownLookIds` beside the port, gives one
  repair round, then keeps and counts unknown ids (never dropped, as the owner's rule asks); in a change round only
  the answer's own ids count. The ids are text in the LLM format, so a new definition needs no schema change.
- **What stays closed** (rule 2a): changes, night strength, light sources, sky bodies, particle shape, focus hint,
  toolkit regions, motions and blends; outside a step an unknown value plays its fallback and is written back, inside
  a step it is invalid in v5 (a newer reader turns the step opaque). The twins on the theater's side are F8.
- **The scan record v3** keeps unknown keys on every object and unknown words of its closed lists under their key,
  reads a newer record and never rewrites it (`applyAnalysisTo` returns null for it, "back to the background" deletes
  only the figure). With it every drawings record follows ADR-0026; the stage set screens' format is the last record
  not yet under it ("at its next change", rule 6), see the open topic below.
- **Format v5's audience** is in the story; "Write again" doesn't carry it yet (a follow-up for M5 plan 2).
- **The wish list** (`PreferencesAiWishLog`) reads under ADR-0026 (unknown keys and kinds kept when written again, a
  newer list read and never written) and its filter keeps words of the family's texts out (ADR-0029); a failing log never fails a
  story.

## What the next batches need

| Batch item | Structure today | Prerequisite |
| --- | --- | --- |
| M5 plan 1 (provider port, one repair loop) | the writer's adapter repairs schema errors, unknown look ids and staging hints (`compactAnswer`, "own ids only" in a change round, unknown ids kept after the repair); the translator has its own loop | the gateway's consumer check must take the writer's staging check as it is, including "never block, keep after the repair"; the plan's baseline (e2b967d) predates this, so its revision re-reads `openrouter_script_author.dart` |
| M5 plan 2 (audience setting) | `StoryAudience` in format v5; a new draft starts as `child`; "Write again" doesn't carry it | carry it through `StoryToWrite` (the follow-up in `TASKS.md`); F1's split first if the maker's screens move |
| M5 plan 3 (language check) | the writer's texts and the staging words travel together in the answer | check story texts only; look ids and staging words are not text (the wish filter draws the same line) |
| M5 plan 4 (build flavours) | the developer player shares the app's bundle id; developer builds by a define (ADR-0029) | the player's own application id (F3); the release APK job of the ONNX keep rule's follow-up |
| The extensibility spike | one `LookSource`; the stage set screens' format not under ADR-0026 | F5 first; uploaded definitions reach both the stage and the writer; the stage set format at its next change |
| AI scan wishes (follow-up of PR #182) | `drawings` can't depend on `stories` | if the wish model is shared, it goes to `resources` (pure, already shared by both) or each module keeps its own; decide when planned |
| `.story` sharing (before the beta) | v5 reader with extras and opaque steps; looks by id | an imported story's unknown look ids play neutral and are reported (rule 4); lights are computed from the receiver's drawings, so a shared story without them plays unlit, as intended |

## The open product topic: figure size classes and stage zones
The owner raised it on 2026-12-22 (not decided; a spike is proposed): figures sized by what they are rather than by
how big they were drawn, and zones of the stage (horizon, ground, sky, water) so the writer places and moves actors
where they fit. Where it would touch the architecture:
- **Who owns a figure's size.** `drawings`: the AI scan's `SizeClass` (tiny … huge) on each finding and in the
  figure's description (`drawings/library/domain/description_vocabulary.dart:112`), corrected by the family in the AI
  results. The rule "size class → height on the stage" lives in `stories/stage_sets/domain/start_size.dart`
  (`StartSize`, a name-matched copy of the enum, and `startHeightShares`), used by the stage set editor and by the
  writer's material (`startScale` in the request). The base figure height is two mirrored constants
  (`StageFrame.figureHeightShare` in `drawings/library/domain/stage_layout.dart:19`, `StageGeometry.figureHeight` in
  `theater/effects`). The theater plays the script's `scale` and knows no size class. A homogenizing rule (same kind,
  same class; smaller toward the horizon) belongs in `stories` as a pure rule beside `start_size.dart`, read through
  F2's pattern (one reading of the description value in `resources` or `drawings`, not a copy per module).
- **Who owns stage zones.** `stories/stage_sets`, per screen: a horizon line and sky, ground and water boxes, stored
  with the screens (versioned JSON in `stories.sqlite`, `screens_version`: a version bump with a migration, which also
  brings the stage set format under ADR-0026 as rule 6 asks) or, when the AI finds them, in the stage set description
  (`description_json`, its own version). The producer could be the stage set analysis (`stage_sets/data/ai`,
  contact sheets) or a horizon in the drawings' scan (scan request format 4, scan record v4, then mapped into the screen like
  the plate lights through a `LightLookup`-style port). The theater's toolkit already has `WashRegion.sky` and
  `ground` at fixed fractions; with zones those regions could follow the screen.
- **What it costs in formats.** Baked in (recommended for the spike): the writer's mapping and the stage set editor
  turn size class and zones into the script's existing `scale` and positions, and `stories/script`'s validation stays
  as it is: the writer's LLM format 3 (the places carry their zones, the figures their class; in `writing`, F1's
  part), the stage set screens' version bump, no story format change. Played live (the stage clamps movement to
  zones, walks along the ground, rescales by depth): the zones and classes must travel with the story so a `.story`
  file plays the same elsewhere, which means story format v6 (an additive key on the scene or backdrop and on the cast
  entry, a schema, fixtures and a migration), and validation of a step's target against its scene's zones in
  `stories/script`. Reading them at show time through `StageSetCatalog` (like `flatLights`) would avoid v6 but make a
  shared story play differently without its stage set.
- **Recommendation for the spike:** try the baked-in way first on the live-check stories, measure how often the writer
  breaks a zone, and decide v6 only if the stage itself must enforce zones. No new module and no new module arrow is
  needed either way.

## Verdict
The batch is sound. It turned a large feature (looks, lights, a new format version and a new writer format) into
data where the owner asked for extensibility, kept the theater as the owner of how things look and the story as the
owner of what happens, and added the new part `looks` and the port `LookVocabulary` along the patterns ADR-0023 set.
Nothing breaks a boundary, a data owner or a format rule. Two things deserve a decision before the M5 batch changes
the writer and the maker: where `writing`'s flows live (F1) and one reading of the light words (F2), which the size
class topic would otherwise copy again. The low findings are cheap and fit one small single plan.

## Recommended order
1. Now: the owner decides F1 (and says whether the size class and zone spike is wanted before or after M5).
2. Before the M5 batch starts: one single plan "review-fixes-lighting-looks" with F2, F3, F4, F5, F7 and F8 (about a
   day, no behaviour change except F4's narrower port), then F1's split as its own single plan (S, no behaviour
   change). If the owner prefers to start M5 at once, F1's split must come at the latest before M5 plan 2, and the
   review-fixes plan can run between M5 plans 1 and 2 (it touches no M5 file except `CLAUDE.md`).
3. In the revision of M5 plan 1: the writer's staging repair as the consumer's check (see the table above); in M5 plan
   4: the developer player's own application id (F3).
4. F6's rules from now on; F5 at the latest with the extensibility spike.

## In good shape
- **Boundaries:** 0 violations across 7 modules and 21 parts; domain purity over the import closure, including the
  new model entry `effects/effects_model.dart` that lets `looks`' domain import `effects` without its widgets.
- **The contract:** format v5 in one bump with schema, fixtures and a migration; a v4 document's key under a name v5
  now uses is moved aside to `<key>V4`, not dropped; the frozen v4 reader proves older apps keep v5 stories.
- **Looks as data:** six definition files with a schema, read under ADR-0026; the renderers stay code; old stories get
  better looks when the definitions improve; the writer sees every id without a schema change.
- **Lights without new data:** computed per show from the tags and the scan record; a family's edit of a light word
  counts at once; the plate lights' "cut" rule is one tested line.
- **Ports:** `LookVocabulary` and `LightLookup` are narrow and pure; `TheaterImages.lights` answers from the preview, a
  stored flat or a whole drawing, so Play, Play through, the editor's views and Try on stage share one path.
- **Privacy:** the wish list stays on the device, filtered against the family's texts, copied only by hand;
  developer-only test material has three guard layers and a bundle check on built apps (ADR-0029).
- **Measured:** each stage plan ran the lab or bench on an emulator (raster within ± 20 % of the spike), plan 5's
  speaker-cue regression was found by CI, reproduced the CI way and fixed at its cause; "Measure all" makes the tablet
  check one step.

## Checks run
- `python3 scripts/check_boundaries.py` and `--self-test`: pass (0 violations).
- `okf_validate.py docs`: conformant, 2 known warnings.
- `flutter test test/architecture test/app/app_overrides_test.dart`: 33 tests, all pass (network, no-logging, OpenCV
  memory, channel home, search field, table ownership, integration app, figure links and developer build guards; the
  app's wiring with the look vocabulary and the fail-safe defaults).
- Line counts: `git show <rev>:<file> | wc -l` over every `.dart` file in `lib/` and `tool/` at 97ca607 and 3b0842b
  (generated `*.g.dart` and `*.steps.dart` left out).
