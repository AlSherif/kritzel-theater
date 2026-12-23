---
type: Plan
title: "M4 · Single plan · Review fixes for Lighting & looks"
description: "The first of three single plans for the architecture review of the batch 'Lighting & looks' (owner, 2026-12-23: 'f1: yes F6: sure why not. plan in all of the fixes as recommended'): one reading of the light and glow words, LightTags in resources, used by drawings, stories and theater (F2); the boundary check covers lib/app and declares tool/ as a harness (F3); the stories barrel stops handing out the stage set write port, the developer installer gets one narrow operation on SampleStories and one cast check (F4); one way to the look catalog for the stage, the writer and the settings preview (F5); exhaustive switches for the seven twin enums of the lighting steps and a test over every script enum the theater mirrors (F8); one docs pass with F6's rules (F7). No persisted format change, no new module, part or module dependency, no behaviour change except F4's narrower port. The part maker (F1) and the scene's look in the editor (F6) follow as their own single plans."
tags: [plan, review-fixes, resources, drawings, stories, theater, app, checks, docs, lighting, looks, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-23T10:00:00Z }
contract_version: 3
plan_id: review-fixes-lighting-looks
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: aa0574f1f505fbaec78e33e8f86e2a14f19267f7
---
# M4 · Single plan · Review fixes for Lighting & looks

Ticket: none. Source: [architecture review "Lighting & looks"](../evaluations/architecture-review-lighting-looks.md)
(PR #186), findings F2–F8. **The owner's decision**, 2026-12-23: "f1: yes F6: sure why not. plan in all of the fixes
as recommended". That approves every finding's recommended fix. They are placed in three single plans, run one after
another:
1. this plan: F2, F3, F4, F5, F7, F8, and F6's rules written down;
2. [story-maker-part](m4-single-story-maker-part.md): F1, the part `maker` above `writing`;
3. [editor-scene-looks](m4-single-editor-scene-looks.md): F6, the editor shows the scene's look, and the stage loses its mode without looks.

All three run after the running plan replace-real-drawings (`docs/plans/m5-single-replace-real-drawings.md`, PR #187) and its history
rewrite, and before the M5 batch "Easy AI access & content safety". Plan 2 must merge before M5 plan 2 at the latest.

Mode **detailed**: a new shared value in `resources` read by three modules, a public port gains an operation and two
barrel exports are withdrawn, the boundary checker gets new rules, and a cross-module wiring changes (the writer's look
vocabulary). No new module, part or module dependency. No data ownership change, no persisted format change (the
light words are stored as they are). Runs in the worktree `../kritzel-theater-next`, branch
`feat/review-fixes-lighting-looks` from `origin/main`. The baseline above predates replace-real-drawings. The executor
rebases its reading on `main` as it is when it starts, and adapts paths that plan renamed (see "Adapting to
replace-real-drawings").

## Outcome and scope
1. **F2 · One reading of the light and glow words.** A value `LightTags` in `resources` (kind = the first light word;
   glow = the glow words; `optional`; colour = the first glow word that isn't `optional`). Every reader uses it:
   - `drawings`: `DrawingLight`, `plateLights`, `light_fields.dart`;
   - `stories/stage_sets`: `LibraryLightLookup`, the screen lights;
   - `stories/writing`: `story_material.dart`, `story_request.dart`, `staging_mapping.dart`;
   - `theater`: `lightWordsOf`, `LightWords`.
   The stories record typedef `LightWords` goes. The theater's `LightWords` becomes a typedef of `LightTags`. The light
   *kinds* (how a kind glows, `lightKindOf`) stay theater rules.
2. **F3 · The boundary check sees `lib/app` and `tool/`.**
   - A Dart file under `lib/` outside `modulesRoot` and the shared folders may import modules only through their
     public entries. That is checked and self-tested.
   - `tool/` is declared a harness in `architecture-rules.json`: internals allowed, reported as a count. Architecture §8
     describes it.
   - A `TASKS.md` line asks M5 plan 4 to give the developer player its own application id.
3. **F4 · No stage set write port outside `stories`.**
   - `stories.dart` stops exporting `StageSetLibrary` and `stageSetLibraryProvider`.
   - The developer installer removes test material through one operation on `SampleStories`.
   - Both sample paths (the home's sample story and the test pack's count) use one cast check from `SampleStories`.
4. **F5 · One way to the look catalog.**
   - `lookCatalogProvider` is the only source.
   - The writer's vocabulary is wired from it in `stageOverrides()`.
   - The settings preview gets it from its caller.
   - `bundledLookCatalog` is no longer exported. It stays only as the provider's loader.
5. **F8 · Twin enums can't throw on stage.**
   - The seven `values.byName` mappings in `lighting_steps.dart` become exhaustive `switch` expressions, so a value
     added on the script's side fails the theater's build, not the show.
   - One test maps every value of the eleven script enums that the theater mirrors. These are the seven above plus
     `StoryMood` → `EffectMood`, `StoryStyle` ↔ `EffectStyle`, and `FigureEffectKind` and `StageEffectKind` → `EffectKind`,
     whose `byName` calls in `theater_game.dart` plan 3 replaces.
6. **F7 · Docs drift fixed, F6's rules recorded:**
   - `CLAUDE.md`'s two lines;
   - architecture §5 rows, §8 (F3), §11 sizes and rules;
   - the `writing` size line in `docs/modules/stories.md`;
   - `docs/modules/theater.md`, `resources.md`, `drawings.md`, where they name what changed;
   - an ADR-0020 note for `LightTags`.

**Out of scope:** F1 (plan 2) and F6's editor change, the removal of the stage's no-looks mode and the move of the
lighting wiring out of `theater_game.dart` (plan 3). This plan does **not** edit `theater_game.dart` (Decision 2), so
F6's rule "the lighting wiring leaves it the next time a plan touches it" falls to plan 3. Also out of scope: the
developer player's application id (M5 plan 4), the light kinds' list in `story_request.dart` (`_lightKinds`,
`lightKindWord`: the writer format's naming of the script's open `LightSourceTarget` kinds, not the light words'
reading; see Decision 1), and any format or schema change.

## Repository and architecture
- **F2, the vocabulary:** `lib/features/resources/domain/tag_set.dart` (`TagCategory.light`, `glow`,
  `lightCategories`, the fixed words at :115–125; `TagSet.words`). The barrel `resources.dart` exports `TagCategory`,
  `TagSet` with `show`. The readers, with their current carriers, are listed in the review's F2 evidence. Some details
  it doesn't give:
  - `drawings/library/domain/drawing_lights.dart`: `DrawingLight(box, kind, glow, finding)` with `optional`, built in
    `plateLights` from a scan finding's `lightWords`/`glowWords`, not from a `TagSet`;
  - `stories/stage_sets/domain/screen_lights.dart:56` defines the record typedef, used by `LightLookup.figureLight`,
    the screen lights' `kind`/`glow` fields, `writing/domain/story_request.dart` (`StoryPlace.lights`,
    `describeLights`, `_lightText`) and `writing/data/llm/staging_mapping.dart:508`;
  - `theater/stage/domain/theater_images.dart:91` has the class `LightWords(kind, {glow})` with `optional`, `colour`
    and value equality, exported by `theater.dart` and `stage/stage.dart`; it is constructed in
    `performance/presentation/stage_theater_images.dart` (also `lightWordsOf(TagSet?)`), `lib/app/demo/demo_images.dart:76`,
    `tool/story_player/lights_bench.dart`, `tool/story_player/bundle.dart:150` and tests.
- **F3:** `scripts/check_boundaries.py` (666 lines). `check_file` skips an import unless both ends are in a module
  (`if not src or not tgt: continue`, :359). `run` walks every `*.dart` outside `DART_SKIP_DIRS`, so `tool/` files are
  read but never checked. The self-test (`_self_test`, :541) builds small trees with `expect(...)`.
  `architecture-rules.json` has `compositionRoots` (`lib/main.dart`, `lib/app/app.dart`) and
  `shared: [{path: lib/core}]`. Today `lib/app` imports only module entries (checked by grep at the baseline).
  `tool/` imports internals of four modules (about 65 distinct `package:` targets).
- **F4:** `lib/app/developer/test_pack_install.dart`: it deletes stories with `testMark` (`SystemMark('test')`, defined
  there) through `StoryLibrary`, and stage sets with a `test-` id through `StageSetLibrary` (:174–177). `_canPlay`
  (:247) copies `homeSampleStory`'s cast check (`lib/app/sample_install.dart:204`). The port `SampleStories`
  (`stories/library/domain/sample_stories.dart`, one method `install`) is implemented by `PackSampleStories`
  (`library/data/pack_sample_stories.dart`, over `SampleStageSets` and `StoryLibrary`) and provided by
  `sampleStoriesProvider`. Users of the two exports outside `stories`: only the installer in `lib/`; several tests
  (`test/app/{sample_install,test_pack_install,sample_pack}_test.dart`, `test/features/theater/performance/try_on_stage_screen_test.dart`,
  `test/features/drawings/library_tabs/library_tab_harness.dart`) import them through the barrel.
- **F5:** `theater/looks/presentation/look_providers.dart` (top-level `_bundled` cache, `bundledLookCatalog()`,
  `lookCatalogProvider`). Users:
  - `TheaterLookVocabulary([catalog])` falls back to `bundledLookCatalog()`;
  - `lib/app/stage_wiring.dart` wires `const TheaterLookVocabulary()` through `stories`' `lookVocabularyOverrides(LookVocabulary)`
    (`writing/presentation/look_vocabulary_provider.dart`: `overrideWithValue`);
  - `StagePreview` (`theater/stage/presentation/stage_preview.dart:28`, `looks = bundledLookCatalog`) is built by
    `stage_settings_section.dart:156` without `looks`;
  - `theater_screen.dart:175` reads the provider.
  - The theater barrel exports neither `lookCatalogProvider` nor `bundledLookCatalog`.
- **F8:** `theater/stage/presentation/lighting_steps.dart:197,274,315,341,383–385`. The script enums are in
  `stories/script/domain/lighting.dart:85–107` (`FocusKind`, the focus step's `hint` in `timeline_step.dart:425`;
  `ParticlesKind`, `WashRegion`, `WashMotion`, `WashBlend`, `ParticleShape`, `ParticleSource`). The theater's twins are in
  `effects/domain/toolkit.dart`, `effects/domain/light_rules.dart:242` (`FocusHint`) and
  `effects/presentation/directed_particles.dart:15` (`DirectedKind`). The older pairs (`StoryMood`, `StoryStyle`, and
  `FigureEffectKind`/`StageEffectKind` from `timeline_step.dart:203,317` into `effects/domain/effect_look.dart`'s
  `EffectKind`) are mapped in `theater_game.dart:79,80,256,270,1071,1150,1162`.
- **Adapting to replace-real-drawings** (not on `main` at the baseline; PR #187, then its implementation). It changes:
  - `lib/app/developer/` ("Load demo pack" beside "Load test stories");
  - `lib/app/sample_install.dart`;
  - `tool/story_player/` labs;
  - test support files (`test/support/real_photos.dart` → `test_photos.dart`, and more);
  - `CLAUDE.md` ("Kids' privacy");
  - architecture §8.
  Where a task here touches one of these, it works on `main`'s version. If "Load demo pack" also deletes or replaces
  stage sets through `StageSetLibrary`, F4's new operation covers it too.

```mermaid
flowchart LR
  subgraph resources_["resources"]
    LT["LightTags (new)<br/>of(TagSet), fromWords(light, glow)<br/>kind, glow, optional, colour"]
  end
  subgraph drawings_["drawings"]
    DL["DrawingLight, plateLights,<br/>light_fields.dart (changed)"]
  end
  subgraph stories_["stories"]
    SS["stage_sets: LightLookup, screen lights,<br/>LibraryLightLookup (changed; typedef gone)"]
    WR["writing: story_material, story_request,<br/>staging_mapping (changed)"]
    SAMP["library: SampleStories (changed)<br/>+ removeMarked, + castOnDevice"]
    LV["writing: lookVocabularyOverrides (changed: from a provider)"]
  end
  subgraph theater_["theater"]
    TLW["stage: LightWords = typedef of LightTags (changed)<br/>performance: lightWordsOf (changed)"]
    LCP["looks: lookCatalogProvider (the one source)"]
    TLV["TheaterLookVocabulary (changed)"]
    LS["stage: script_twins.dart (new switches)"]
  end
  subgraph app_["lib/app"]
    SW["stage_wiring.dart (changed)"]
    TPI["developer/test_pack_install.dart (changed)"]
  end
  DL --> LT
  SS --> LT
  WR --> LT
  TLW --> LT
  SW -- "vocabulary from the provider" --> LV
  TLV --> LCP
  TPI -- "removeMarked, castOnDevice" --> SAMP
```

## Decisions
The owner's decision above settles *what* is fixed. The *how* below follows the review's proposals and was checked
with `isaqb-software-architect` in planning mode (see "Review").

| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | `LightTags`' shape and home (F2) | `final class LightTags` in a new `lib/features/resources/domain/light_tags.dart`, exported by `resources.dart` with `show LightTags`. API: `LightTags(String kind, {List<String> glow = const []})` (glow unmodifiable); `static LightTags? of(TagSet? tags)` (null without a light word; kind = the first light word, glow = the glow words, as stored); `static LightTags? fromWords(List<String> light, List<String> glow)` (the scan finding's lists; null when `light` is empty); `static const optionalWord = 'optional'`; getters `optional`, `colour` (the first glow word that isn't `optional`, null for none); value equality and `hashCode` over kind and glow in order; `toString`. Pure Dart, no dependency. | The review's proposal. `fromWords` because `drawings`' plate lights come from scan findings, not a `TagSet`. Admission rule (ADR-0020, "identical for at least two kinds"): the same words describe two kinds of resources, a figure (its tags) and a drawing (the light findings its plate keeps, `fromWords`), and three modules read them; this is their one reading, no kind-specific field (isaqb G2: the ADR-0020 note says so). The light *kinds* (`sun` → `LightSourceKind.sun`, glow rules) stay in `theater/effects`. The writer's `_lightKinds`/`lightKindWord` names the script's open `LightSourceTarget` kinds for the LLM, a different rule. It stays, recorded as out of scope; `TASKS.md` carries a line to name those kinds once in `stories/script` at the next writer change (isaqb G3). Rejected: a carrier per module (the copy F2 is about). |
| 2 | The carriers after F2 | `drawings`: `DrawingLight` holds `final LightTags light` and keeps `kind`, `glow`, `optional` as forwarding getters (constructor `DrawingLight({required box, required LightTags light, required finding})`); `plateLights` builds it with `LightTags.fromWords`; `light_fields.dart` uses `LightTags.optionalWord` instead of its `_optional`. `stories/stage_sets`: the typedef goes; `LightLookup.figureLight` returns `Future<LightTags?>` (`LibraryLightLookup` uses `LightTags.of(tags)`); the screen lights carry `final LightTags light` instead of `kind`/`glow` (the stories barrel's `ScreenLight` types change shape; their users are `stories` and `theater`'s `stage_theater_images.dart`). `stories/writing`: `StoryPlace.lights` is `List<LightTags>`; `story_material.dart` uses `LightTags.of` for the figure facts' `light`/`glow`; `story_request.dart`'s `_lightText` uses `optional` and the glow words minus `optional` from it (its text output stays byte-identical); `staging_mapping.dart` imports `LightTags` from `resources` instead of `LightWords`. `theater`: `theater_images.dart` replaces the class with `typedef LightWords = LightTags;` (the barrels keep exporting `LightWords`, so `lib/app/demo`, `tool/` and `theater_game.dart` compile unchanged), and `lightWordsOf(tags)` returns `LightTags.of(tags)`; `stage_theater_images.dart` passes the screen light's `light` straight through. | Fewest moving names. The typedef keeps `theater_game.dart` untouched, which leaves F6's wiring rule to plan 3, the plan that changes the game anyway. Rejected: renaming every theater use now (it touches `theater_game.dart` for a type name, which would trigger the 1,250-line rule in a plan sized as "no behaviour change"). |
| 3 | The checker's new rules (F3) | (a) In `check_file`: when the source lies under `lib/` but in no module and no `shared` path (the composition root and anything else under `lib/`), and the target lies in a module, the target must be that module's public entry (`<module>/<module>.dart`); otherwise report `"<file>:<line>: outside the modules, imports <module>'s internal <path>; use <module>.dart"`. (b) `architecture-rules.json` gains `"harness": ["tool"]`: files under a harness path are exempt from (a) and from every module rule, and the checker counts their imports of module internals and prints one line (`harness tool: N imports of module internals in M files`), never a violation. (c) Self-test cases: a file in `lib/app` importing a module's `data/` file → violation; importing the entry → none; a `tool/` file importing a `data/` file → no violation and counted. Generated files (`*.g.dart`) under `lib/` outside modules don't exist today; the rule applies to them too. | The review's proposal: the exemption becomes visible instead of accidental. Rejected: forbidding internals in `tool/` (the labs measure renderers directly, by design), or leaving `lib/app` to convention (2,113 lines with the developer installer). |
| 4 | F4's narrow operations | `SampleStories` gains `Future<({int stories, int stageSets})> removeMarked(SystemMark mark, {required String stageSetIdPrefix})` (deletes every stored story whose marks contain `mark` and every stage set whose id starts with `stageSetIdPrefix`; returns the counts; a story that can't be read is skipped and left as it is) and `Future<bool> castOnDevice(StoryId id)` (true when the story is stored, scripted, and every cast member's figure is in `drawings`' `FigureCatalog`; false otherwise, also on any error). `PackSampleStories` implements both (its provider passes the stage set library and `figureCatalogProvider`'s catalog; `stories → drawings` is an allowed arrow). `test_pack_install.dart` calls `removeMarked(testMark, stageSetIdPrefix: 'test-')` and `castOnDevice`; `homeSampleStory` calls `castOnDevice`; `_canPlay` goes. `stories.dart` withdraws `StageSetLibrary` and `stageSetLibraryProvider` (and the barrel's comment names the read port `StageSetCatalog` as the only stage set port for other modules); tests outside `stories` that need them import `stage_sets`' files directly (tests are not checked by the boundary rules). `testMark` and the `test-` prefix stay in `lib/app/developer` (ADR-0029: test material is the composition root's concern). `removeMarked` refuses the reserved marks the app itself gives (`SystemMark.sample`, `SystemMark.draft` and any other reserved one `SystemMark` defines: an `ArgumentError`) and an empty prefix; a guard test in `test/architecture/` (beside `developer_build_guard_test.dart`) fails when any file under `lib/` other than `lib/app/developer/` calls `removeMarked` (isaqb G1: the port is exported to every module allowed on `stories`, so the bulk delete must not become the new open write path). | The review's proposal, with the mark passed in so `stories` doesn't learn what "test" means. One operation instead of a `replace: true` flag on `install`, because the test pack removes before it installs two packs (the own manifest, then the pushed one). The cast check moves into `stories` (the story's cast is its data, the figure lookup is an allowed port). |
| 5 | F5's one source | `look_providers.dart`: the cache becomes private to the provider's loader (`_bundledLookCatalog()`, still keeping the catalog, not the Future, for the reason in its comment); `lookCatalogProvider` stays the only public way; `bundledLookCatalog` is no longer exported by `looks/looks.dart` (tests that used it read the provider or call the bundled source). `TheaterLookVocabulary` takes a required `Future<LookCatalog> Function() catalog` (an intended change of a constructor `theater.dart` exports; its users are `lib/app/stage_wiring.dart` and tests, isaqb G4) and gains `static LookVocabulary of(Ref ref) => TheaterLookVocabulary(() => ref.read(lookCatalogProvider.future))`. `stories`: `look_vocabulary_provider.dart` gains `List<Override> lookVocabularyOverridesFrom(LookVocabulary Function(Ref ref) build)` (`overrideWith`), exported beside `lookVocabularyOverrides`, which stays for tests that pass a fixed vocabulary. `stageOverrides()` wires `lookVocabularyOverridesFrom(TheaterLookVocabulary.of)`. `StagePreview.looks` becomes required; `stage_settings_section.dart` passes `() => ref.read(lookCatalogProvider.future)` (it is in the theater's `stage` part, which may use `looks`). `app_overrides_test.dart` keeps checking that the wired vocabulary lists the bundled ids and that an override of `lookCatalogProvider` reaches both the stage and the writer's vocabulary (new case). | The review's proposal. Additive in `stories` (no incompatible change to its public function). Rejected: the theater importing `stories`' provider to wire itself (wiring belongs in the shell, ADR-0023's pattern). |
| 6 | F8's switches and the pair test | A new `lib/features/theater/stage/presentation/script_twins.dart` with seven functions (`focusHintOf(FocusKind)`, `directedKindOf(ParticlesKind)`, `toolkitShapeOf(ParticleShape)`, `particleSourceOf(script ParticleSource)`, `washRegionOf`, `washMotionOf`, `washBlendOf`), each an exhaustive `switch` expression without a default. `lighting_steps.dart` calls them. Where a script value has no twin today (if `ParticlesKind.custom` maps to no `DirectedKind`), the function keeps today's behaviour exactly and says so in a comment. A new `test/features/theater/stage/twin_enums_test.dart` maps every value of each of the eleven script enums (the seven, plus `StoryMood` → `EffectMood`, `StoryStyle` ↔ `EffectStyle`, `FigureEffectKind` and `StageEffectKind` → `EffectKind`, reached by `byName` until plan 3) and expects the same name. | The review's recommended option (build-time failure) plus its cheaper option as the guard for the three pairs this plan doesn't touch. The file sits in `stage/presentation` because `DirectedKind` is in `effects/presentation`. |
| 7 | F7 and F6's rules | One docs pass (T6), with the sizes measured on the branch. F6's three rules go into architecture §11's `theater` bullet as rules from now on: (1) the lighting wiring leaves `theater_game.dart` for `StageLights`/`LightingSteps` the next time a plan touches the file (planned: plan 3); (2) a new stage feature comes as its own layer, not into the game; (3) `stage` is revisited when it passes about 9,000 lines, the candidate being a part `lighting` with `StageLights`, `LightingSteps`, `FigureLightGlow` and `SceneLookLayer`. The same three go into `docs/modules/theater.md`'s size section. | The review's F6 "Rules now"; the owner's "as recommended". |

Nonblocking assumption: any test whose expectation (not its constructor, import or type name) has to change for F2,
F5 or F8 is a behaviour change. It stops that task: note it and find the cause. F4 is the exception, because its
narrower port is the one intended change.

## Tasks
Commit after each task (Conventional Commits, scope `resources`, `drawings`, `stories`, `theater`, `app`, `ci` or
`docs`; one concern per commit; no Co-Authored-By or session lines) and append a line to the execution notes.

### T0 — Start
- Behavior: create the branch from `origin/main` (pulled). Read `git log aa0574f..origin/main --stat` to see what
  replace-real-drawings and anything else changed in this plan's paths, and note the adaptations in the execution
  notes. If the previous plan left its closing notes commit to cherry-pick (CLAUDE.md "Batch pipeline"), do that first.
- Check: `git status` clean; `python3 scripts/check_boundaries.py` → 0 violations on `main`.

### T1 — F2: `LightTags` and its readers
- Behavior: Decisions 1–2. Texts the writer sends and widgets show stay byte-identical.
- Paths: `lib/features/resources/domain/light_tags.dart` (new), `resources/resources.dart` (export and the library
  comment's list), `drawings/library/domain/drawing_lights.dart`, `drawings/ai_scan/presentation/light_fields.dart`,
  the drawings barrel if it re-exports from these files, `stories/stage_sets/domain/screen_lights.dart`,
  `stage_sets/data/library_light_lookup.dart`, `stage_sets/stage_sets.dart`, `stories/stories.dart` (exports),
  `stories/writing/data/story_material.dart`, `writing/domain/story_request.dart`, `writing/data/llm/staging_mapping.dart`,
  `theater/stage/domain/theater_images.dart`, `theater/performance/presentation/stage_theater_images.dart`, adjacent
  tests. New `test/features/resources/light_tags_test.dart`: `of` (no light word → null; first light word; glow as
  stored; unknown words kept), `fromWords`, `optional`, `colour` (skips `optional`, null without a colour), equality.
- Check: `flutter test test/features/resources test/features/drawings test/features/stories test/features/theater` →
  pass with only type and constructor changes; `grep -rn "typedef LightWords = ({" lib` → nothing.
- Stop if: a theater file other than `theater_images.dart` and `stage_theater_images.dart` must change for F2 (then
  `theater_game.dart` would be touched; note it and keep it out).

### T2 — F8: exhaustive switches and the pair test
- Behavior: Decision 6; no behaviour change.
- Paths: `lib/features/theater/stage/presentation/script_twins.dart` (new), `lighting_steps.dart`,
  `test/features/theater/stage/twin_enums_test.dart` (new).
- Check: `flutter test test/features/theater` → pass; `grep -n "byName" lib/features/theater/stage/presentation/lighting_steps.dart` → nothing.

### T3 — F5: one way to the look catalog
- Behavior: Decision 5. The writer, the stage and the preview see the same catalog.
- Paths: `lib/features/theater/looks/presentation/look_providers.dart`, `theater_look_vocabulary.dart`,
  `looks/looks.dart`, `theater/theater.dart` (comment only, if it names `bundledLookCatalog`),
  `theater/stage/presentation/stage_preview.dart`, `stage_settings_section.dart`,
  `stories/writing/presentation/look_vocabulary_provider.dart`, `stories/stories.dart` (export),
  `lib/app/stage_wiring.dart`, `test/app/app_overrides_test.dart` (the new override case), adjacent tests
  (`test/features/theater/looks/theater_look_vocabulary_test.dart`, `test/features/theater/performance/stage_preview_test.dart`,
  `test/features/theater/stage/stage_settings_screen_test.dart`).
- Check: `flutter test test/app/app_overrides_test.dart test/features/theater test/features/stories/writing` → pass;
  `grep -rn "bundledLookCatalog" lib` → only `look_providers.dart` (private loader) or nothing.

### T4 — F4: the narrow port
- Behavior: Decision 4.
- Paths: `lib/features/stories/library/domain/sample_stories.dart`, `library/data/pack_sample_stories.dart`, the
  provider of `sampleStoriesProvider` (wherever it is defined), `stories/stories.dart` (withdraw the two exports; the
  library comment), `lib/app/developer/test_pack_install.dart`, `lib/app/sample_install.dart` (`homeSampleStory`),
  tests: `test/features/stories/library/` (new cases for `removeMarked` and `castOnDevice` in the sample stories'
  test file, or a new `sample_stories_test.dart`), `test/app/{test_pack_install,sample_install,sample_home,sample_pack}_test.dart`,
  and the tests that imported the two names through the barrel (import from `stage_sets` files instead).
  The guard test `test/architecture/test_material_guard_test.dart` (new; Decision 4).
- Check: `flutter test test/app test/architecture test/features/stories/library test/features/theater/performance test/features/drawings/library_tabs` → pass;
  `grep -rn "StageSetLibrary\|stageSetLibraryProvider" lib --include=*.dart | grep -v "lib/features/stories/"` → nothing.

### T5 — F3: the checker
- Behavior: Decision 3.
- Paths: `scripts/check_boundaries.py` (rule, harness count, self-test cases, the usage text at the top),
  `architecture-rules.json` (`"harness": ["tool"]`), `docs/architecture/architecture.md` §8 (a short "Harness code"
  paragraph: `tool/` may import module internals for labs, benches and pack builders, never shipped, counted by the
  checker) and the "Dependency rules" paragraph under §5 (the rule for `lib/app` is now checked).
- Check: `python3 scripts/check_boundaries.py --self-test` → passes; `python3 scripts/check_boundaries.py` → 0
  violations and the harness line (note the count); CI's `checks` job runs both already.
- Stop if: `lib/app` on `main` imports a module internal (a real finding: fix it in this task if it is a one-line import
  change through the entry, otherwise note it and ask).

### T6 — F7: one docs pass, F6's rules, sizes
- Behavior: Decision 7. Measure hand-written lines on the branch (`find lib/features/<module>[/<part>] -name '*.dart' ! -name '*.g.dart' ! -name '*.steps.dart' | xargs wc -l`)
  for `stories` and its parts, `theater` and its parts, and `theater_game.dart`. Write them with the date.
- Paths and changes:
  - `CLAUDE.md`: the `theater` parts line gains `looks` (`looks` → `effects`; `stage` → `looks`, `effects`;
    `performance` → `stage`, `looks`, `effects`, as `architecture-rules.json` has it). The "Batches" line names this
    plan as current and the next two single plans, then M5.
  - `docs/architecture/architecture.md`:
    - §5: the app shell row: `stage_wiring.dart` also wires `LookVocabulary` from `lookCatalogProvider`;
    - §5: the `drawings` row's interface: `DrawingLight`, `FigureCatalog.lights`;
    - §5: the `resources` row: `LightTags`;
    - §5: the `stories` row: no stage set write port outside;
    - §11: the `stories` bullet: `writing`'s measured size and that plan 2 splits it;
    - §11: the `theater` bullet: sizes, F6's three rules, `theater_game.dart` at its measured size above the line
      until plan 3.
  - `docs/modules/stories.md`: the "Size (D9)" line (the measured count, the method, plan 2 as the step); the
    `stage_sets` light lookup's type; the `SampleStories` operations.
  - `docs/modules/theater.md`: `LightWords` as a typedef of `LightTags`; the catalog's one source; the size rules.
  - `docs/modules/resources.md`: `LightTags`.
  - `docs/modules/drawings.md`: `DrawingLight` holds `LightTags`.
  - `docs/architecture/adr/0020-resources-share-a-vocabulary.md`: a dated note "`LightTags`: the one reading of the
    light and glow words (review "Lighting & looks" F2)", stating the admission rule's reasoning in two sentences.
  - `TASKS.md`: tick F2–F5, F7, F8 under the review's line, with the measured sizes.
  - `docs/log.md`: an entry for the day.
- Check: `python3 scripts/check_boundaries.py` → 0 violations (diagrams included); the docs validator → conformant,
  the known warnings only.

### T7 — Documentation impact (document-with-okf)
- Run `document-with-okf` as an impact check on the branch diff and apply its targeted updates (e.g. glossary rows for
  `LightTags`, §6 runtime views that name the vocabulary's wiring).
- Check: docs validator; boundary check.

### T8 — Gates, review, device run, delivery
- Local gates (worktree, PATH from `CLAUDE.local.md`): `flutter pub get`; `python3 scripts/fetch_assets.py --check`;
  `dart run build_runner build` (no diff); `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`;
  `flutter analyze`; `flutter test`; `python3 scripts/check_boundaries.py` and `--self-test`; `python3 scripts/check_spdx.py`;
  `scripts/check_licenses.sh`; the docs validator.
- `/code-review` at medium effort on the branch; fix confirmed findings (list unfixed ones in the PR).
- Device run (Android emulator only: no native change, so iOS is left to the nightly run):
  - an own clone of the `Pixel_7` AVD (never the owner's AVDs or devices), cold boot, animations off,
    `DEVICE_SETTLE=".github/scripts/android_settle.sh <serial>"`;
  - build once (`.github/scripts/write_test_entry.sh`, `flutter build apk --debug --target integration_test/suite_entry.dart`);
  - run with `APP_BINARY=… .github/scripts/run_integration_tests.sh` the affected files: `app_test`,
    `sample_stories_test`, `sample_show_test`, `stage_preview_test`, `make_story_test`, `one_tap_story_test`,
    `ai_scan_test`, `plates_test`;
  - stop only the processes this session started, and delete the clone afterwards.
- Delivery:
  - note the intent in the execution notes;
  - push `feat/review-fixes-lighting-looks`;
  - open the PR: title `refactor: review fixes for "Lighting & looks" (F2–F5, F7, F8)`, body from `pr-summary`, links
    in head-commit form, no "Generated with" line;
  - note the PR URL and the run ids in the execution notes, as a local commit that isn't pushed.
  Don't merge; the coordinator watches CI.

## Verification
| Acceptance | Check |
| --- | --- |
| F2: one reading | `light_tags_test.dart`; `grep` finds no other `TagCategory.light]` reads with `.first` outside `light_tags.dart` in `lib/features` (the AI scan's own writing of the words excepted); the writer's request texts unchanged (`story_request_test.dart`, `staging_test.dart` pass unchanged) |
| F3: checker | `--self-test` with the new cases; 0 violations; the harness count printed |
| F4: narrow port | the `grep` of T4; `test_pack_install_test.dart` and the sample tests pass; the new port cases |
| F5: one source | the new `app_overrides_test.dart` case (an overridden catalog reaches the stage and the writer); `grep` of T3 |
| F8: no throw on stage | `twin_enums_test.dart` (eleven script enums); `flutter analyze` (exhaustive switches) |
| F7 | the boundary check over the diagrams; the docs validator; the sizes in §11 |
| No behaviour change (except F4) | the existing unit, widget and integration tests pass with only type, import and constructor changes; the device run |
| All | `CLAUDE.md` gates; `/code-review`; CI `checks` and `platform` (Android) green on the PR (pending at hand-back) |

iOS: no native change, so the nightly run covers iOS (`CLAUDE.md` "Targets").

## Authority
- Edits: the repository paths above, plus adjacent tests and generated files.
- Checks: the local checks above, and the Android emulator clone, created and deleted by this session.
- VCS: branch `feat/review-fixes-lighting-looks`, commits, push, one PR. No merge.
- Not allowed: dependency changes, money, accounts, repo settings.
- Stop and hand back if a step needs an owner decision that `CLAUDE.md` reserves: a new top-level module, moved data
  ownership, an incompatible change to a persisted format, money, accounts.

Blocking questions: none.

## Open questions (with the default used if the owner doesn't answer)
- **Q1 · The developer player's own application id (F3):** the review places it in M5 plan 4 (build flavours). This
  plan adds only a `TASKS.md` line for that plan's revision. Default: as the review says, with M5 plan 4. The
  alternative is now, a small change in `tool/` and the Android/iOS project files, but that is a native change, which
  would need a local iOS run.

## Review
Revision 1 — self-review done (stranger test). `isaqb-software-architect` check in planning mode on 2026-12-23 over the three plans: sound, no new module, module arrow, cycle or data ownership change; `stories` stays at seven enforced parts (eight with the planned `sharing`). Six low findings, all folded in: G1 `removeMarked` refuses reserved marks and a guard test keeps it in `lib/app/developer` (plan 1, Decision 4); G2 `LightTags`' admission named by its two kinds (plan 1, Decision 1); G3 the writer's light source kinds named once in `stories/script` later (a `TASKS.md` line); G4 the exported `TheaterLookVocabulary` constructor and `TheaterProbe.active` changes recorded as intended (plans 1 and 3); G5 the remembered way to create a story keeps its preference key (plan 2, Decision 1); G6 `StageLighting` stays inside `stage` (plan 3, Decision 5). Approved by the owner's decision of
2026-12-23 quoted above ("plan in all of the fixes as recommended"); the open question has a default and blocks nothing.
The written plans with their defaults were approved by the owner on 2026-12-23 ("Okay", answering "Do you approve the three plans in PR #188 with these defaults?").

## Execution notes (nonbinding)
- T0 (2026-12-23): branch `feat/review-fixes-lighting-looks` from `origin/main` `1c69bff9` (the history rewrite of 2026-12-23 changed the ids: the baseline `aa0574f` is `ca25a1fd` on `main`, #188's merge). No notes commit left to cherry-pick (replace-real-drawings closed with #191). Adaptations from `git log ca25a1fd..1c69bff9`: `lib/app/developer/test_pack_install.dart` gained "Load demo pack" (`installDemoPack`), which installs without deleting stage sets and uses `_canPlay` too, so F4's `castOnDevice` replaces it there as well; test support is `test/support/test_photos.dart`; `CLAUDE.md`, architecture §8 and the module pages changed lines this plan doesn't touch. Boundary check on `main`: 0 violations. No uncommitted changes before the first edit.
- T1 (2026-12-23): `LightTags` in `resources/domain/light_tags.dart` (exported with `show`), its cases added to the existing `test/features/resources/light_tags_test.dart` (the file already held the light and glow category tests of plan glow-tags; a second file of the same name wasn't sensible). `DrawingLight` holds `light` with forwarding getters; the screen lights carry `light`; the record typedef is gone; theater's `LightWords` is a typedef of `LightTags`; `theater_game.dart` untouched. Decision: `FigureFacts.glow` now comes from `LightTags.of`, so a figure with glow words but no light word has no glow words in its facts; they were never sent (the request writes a light only with a light word, and the tags leave `light:`/`glow:` out), so only `familyTexts`' blocked-word list loses words that aren't sent. Check: `flutter test test/features/resources test/features/drawings test/features/stories test/features/theater` → 3,012 passed; `grep "typedef LightWords = ({"` → nothing.
- T2 (2026-12-23): `theater/stage/presentation/script_twins.dart` with the seven exhaustive switches; `lighting_steps.dart` calls them (no `byName` left). `ParticlesKind.custom` → `directedKindOf` throws an `ArgumentError` as `byName` did (unreachable: custom particles play by their spec first); `ParticleSource.target` → `point` as before. `twin_enums_test.dart` maps the seven through the switches and checks the four older pairs by name, naming the values without a twin that the game plays itself (`FigureEffectKind.rest`, `StageEffectKind.thunder`/`rainbow`). Check: `flutter test test/features/theater test/app/app_overrides_test.dart test/features/stories/writing` → 782 passed (with T3).
- T3 (2026-12-23): `lookCatalogProvider` is the one way to the look catalog (`_bundledLookCatalog` private, no longer exported); `TheaterLookVocabulary(catalog)` takes a required loader and gains `of(Ref)`; `stories` gains `lookVocabularyOverridesFrom` (exported beside `lookVocabularyOverrides`); `stageOverrides()` wires `TheaterLookVocabulary.of`; `StagePreview.looks` is required and `StageSettingsSection` became a `ConsumerWidget` that passes the provider's catalog (its screen test now pumps inside a `ProviderScope` with the test catalog). `app_overrides_test.dart`: the wired writer lists the bundled `stormy`, and an overridden catalog reaches the provider the stage reads and the writer's vocabulary on every axis. Check: as T2, 782 passed; `grep bundledLookCatalog lib` → only the private loader.
- T4 (2026-12-23): `SampleStories.removeMarked(mark, stageSetIdPrefix:)` (refuses `SystemMark.known` and an empty prefix, skips what can't be deleted) and `castOnDevice(id)`; `PackSampleStories` takes `stageSetLibrary:` and `figures:` (its provider passes `stageSetLibraryProvider` and `figureCatalogProvider`). The barrel no longer exports `StageSetLibrary` and `stageSetLibraryProvider` (its comment names `StageSetCatalog` the only stage set port for other modules); 17 tests and integration tests that used them through the barrel import the `stage_sets` files directly. `test_pack_install.dart`: "Load test stories" calls `removeMarked(testMark, stageSetIdPrefix: testIdPrefix)` (new constant `testIdPrefix = 'test-'`, also for the id checks) and `castOnDevice`; "Load demo pack" (from replace-real-drawings) uses `castOnDevice` too; `_canPlay` and the `library`/`stageSets`/`catalog` parameters of `installTestPack` (and `catalog` of `installDemoPack`) went. `homeSampleStory` asks `castOnDevice`, after checking the story is stored, so a deleted sample story needs no stage set or figure store, as before (adjustment: without the check, `app_test`'s sample button built the on-device stores through the port's provider); `sample_home_test.dart` overrides the stage set library for the case with the story stored. New `test/features/stories/library/sample_stories_test.dart` and the guard `test/architecture/test_material_guard_test.dart` (calls of `.removeMarked` only in `lib/app/developer/`; the port's doc avoids the string `developer/`, which the developer build guard counts). Check: `flutter test test/app test/architecture test/features/stories/library test/features/theater/performance test/features/drawings/library_tabs` and the changed stage set, writing, editor and tool tests → pass; `grep StageSetLibrary\|stageSetLibraryProvider` in `lib` outside `stories` → nothing.
- T5 (2026-12-23): `check_boundaries.py`: a Dart file under `lib/` outside the modules and `shared` paths may import a module only through its entry (message `outside the modules, imports <module>'s internal <path>; use <module>.dart`); `"harness": ["tool"]` in `architecture-rules.json` exempts `tool/` and prints `harness tool: 98 imports of module internals in 12 files`; four self-test cases (an internal import from `lib/app`, entries from `lib/app` and `lib/main.dart`, shared code, a harness file counted). `lib/app` on `main` imports no internal (0 violations). Architecture §5 "Dependency rules" names the checked app shell rule, §8 gains "Harness code" and the developer builds entry names `removeMarked` and its guard (F4's doc line, written here with §8). The `TASKS.md` line for M5 plan 4 (the developer player's own application id) was already written by the planning (under the review's line), so nothing added. Check: `--self-test` passed; 0 violations.
- T6 (2026-12-23): docs pass. `CLAUDE.md`: the `theater` parts line with `looks`; the batches line names replace-real-drawings merged (#190, #191, history rewritten) and the three review-fix plans as current. Architecture §5 (app shell row: `stage_wiring.dart` also wires `LookVocabulary` from `lookCatalogProvider`; `drawings`: `FigureCatalog.lights` with `DrawingLight`/`LightTags`; `resources`: `LightTags`; `stories`: `removeMarked`, `castOnDevice`, no stage set write port), §11 (`stories` and `theater` sizes of 2026-12-23, plan 2 as the step, F6's three rules, `theater_game.dart` 1,353 above the line until plan 3). Module pages: `stories` (size line with the method, `SampleStories`' operations, the light lookup's `LightTags`, `lookVocabularyOverridesFrom`), `theater` (`LightWords` typedef, the catalog's one source, a size paragraph with F6's rules and F8's switches), `resources` (`LightTags`, users), `drawings` (`DrawingLight` holds `LightTags`); ADR-0020 note; `TASKS.md` line ticked with the sizes; `docs/log.md`. Sizes (hand-written, `*.g.dart`/`*.steps.dart` left out): `stories` 29,348 (`writing` 10,048, `stage_sets` 8,560, `library` 4,452, `script` 3,731, `one_tap` 1,885, `ai_wishes` 536); `theater` 17,661 (`stage` 7,708, `effects` 7,397, `performance` 1,319, `looks` 1,193); `theater_game.dart` 1,353. Check: boundary check 0 violations (diagrams included); docs validator conformant, 3 known warnings.
- T7 (2026-12-23): `document-with-okf` impact check on `origin/main..HEAD`: three targeted updates: the glossary's "Light source" row names `LightTags`; `docs/modules/theater.md` "Depends on" names `LightTags`; an ADR-0029 note for F4's narrow port (the ADR still described the replacement through the stage sets' store). No runtime view (§6) names the look vocabulary's wiring, so nothing there. Check: docs validator conformant (3 known warnings); boundary check 0 violations.
- T8 (2026-12-23) code review: `/code-review` at medium effort on the branch: one finding, confirmed and fixed: `removeMarked` skipped a failed delete, so "Load test stories" could report success while an old test story stayed (a sample install never overwrites a stored one; the old loop failed the install). Now a failed delete throws and `installTestPack`'s `try` returns `TestPackFailed` as before; doc and test (`a failed delete throws instead of leaving test material behind`). This supersedes T4's "skips what can't be deleted". Gates: `fetch_assets --check` 20 verified; `dart format` 0 changed; `flutter analyze` no issues; `check_boundaries --self-test` passed, 0 violations; `check_spdx` 0; `check_licenses.sh` passed (MIT, BSD, Apache-2.0 only); docs validator conformant (3 known warnings); full `flutter test` 3,936 passed, 22 skipped, 1 failed (the new review test, run mid-edit), then `flutter test test/features/stories/library/sample_stories_test.dart test/app test/architecture` 182 passed.

- T8 (2026-12-23) device run: an own clone of `Pixel_7` (fresh data, cold boot, animations off, `android_settle.sh`: settled at load 0.38), the suite built once (`write_test_entry.sh`, debug APK), the runner on eight files: `ai_scan_test` (125 s), `app_test` (10 s), `make_story_test` (45 s), `one_tap_story_test` (84 s), `plates_test` (43 s), `sample_show_test` (74 s), `sample_stories_test` (135 s), `stage_preview_test` (86 s), all passed at attempt 1 (41 screenshots, kept outside the repo). Emulator stopped, clone deleted. `build_runner build`: no diff. Next: push `feat/review-fixes-lighting-looks` and open the PR "refactor: review fixes for "Lighting & looks" (F2–F5, F7, F8)".
- T8 (2026-12-23) delivery: pushed `feat/review-fixes-lighting-looks` at f68c427a; PR https://github.com/AlSherif/kritzel-theater/pull/192 (body from pr-summary, head-commit links). CI runs on f68c427a: CI 51381129708, Platform 51381129567, CLA 51381129871 (completed). Not merged here: the coordinator watches CI and merges. This notes commit stays local (no rerun of the platform run).
- Done: 2026-12-23, merged as PR #192 (merge commit fd051e6d) after CI passed on 53d8f966 (main merged in: docs/log.md conflict with PR #189, both entries kept); branch deleted, main pulled. Not to be resumed.
