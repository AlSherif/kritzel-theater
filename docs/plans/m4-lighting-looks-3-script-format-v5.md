---
type: Plan
title: "M4 · Lighting & looks · 3/6 · Story format v5: looks per scene, lights, the toolkit, transitions and the story's audience"
description: "One storage format bump v4 -> v5 (CLAUDE.md hard rule: JSON Schema, fixtures, migration; ADR-0026's rules) that holds the writer's look and light choices, by the looks spike's parameter table: per scene a look (weather incl. neutral, season, time of day with its strength, mood look, light sources on or off, sky bodies hidden by time or as drawn) referring to look definitions by open id; the story's opening and closing; scene transitions fade, cross-fade, paper dissolve, iris and paper wipe with pace, colour and edge, replacing Curtain and Fade everywhere and written so that a v4 app still plays them as a fade; new steps look, glow, focus, light, particles (magic, impact, smoke and custom toolkit particles), wash with their end steps (opaque steps to v4 apps); thunder and rainbow as stage effect kinds and an effect variant id on stage effects; the story-level audience (child, teen, adult, an open id; the migration writes child) for the batch 'Easy AI access & content safety'; the LookVocabulary port the writer will read. Before v5, the story codec splits into a reader, a writer and the migrations (review 'One-tap story' E8). The theater plays the transitions and the opening and closing (the curtain component goes) and accepts the new steps without drawing them yet (plans 4 and 5). ADR-0022 amendment v5, ADR-0028 (looks are data)."
tags: [plan, stories, script, format, migration, theater, transitions, lighting, audience, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T22:00:00Z }
contract_version: 3
plan_id: script-format-v5
milestone: M4
batch: "Lighting & looks"
revision: 2
mode: detailed
baseline: 0cfd10e
---
# M4 · Lighting & looks · 3/6 · Story format v5: looks per scene, lights, the toolkit, transitions and the story's audience

Ticket: none. TASKS.md, M4, batch "Lighting & looks", line 3 (replaces the lighting spike's "format v4 with
migration" line). Input: the [lighting spike's parameters](../evaluations/lighting.md#parameters-for-format-v4), the
[looks spike's](m4-lighting-looks-1-looks-spike.md) "Parameters for format v5" and "Definitions" (binding, plan 1
Decision 7), and the owner, 2026-12-20 (FIRST_DRAFT.md, "Lighting & looks"): "the writer and the story are king";
"the writer can also switch off everything else: all light sources, weather mood etc. when it fits the story at that
point"; "Transitions: fine but the writer can pick everything, including opening and closing"; "make everything
extensible now if you can". Since revision 1:
- **The format is v5.** One-tap plan 1 ([chain-use-cases](m4-one-tap-story-1-chain-use-cases.md)) took v4 for
  [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md): open system marks, unknown keys kept beside the
  model (`JsonExtras`), unknown steps kept as `OpaqueStep`, newer documents read as far as understood (read-only, an
  edit becomes a new story `basedOn` it). The plan's slug changed from `script-format-v4` to `script-format-v5`
  (renamed before the batch runs, as CLAUDE.md's plan-name rules allow; branch `feat/script-format-v5`).
- **v5 carries the story's `audience`** for the batch "Easy AI access & content safety" (its plan
  [audience-setting](m5-easy-ai-access-content-safety-2-audience-setting.md), Decision 3; owner, 2026-12-21: "All
  stories must be marked with their intended audience"), so that batch needs no format bump of its own.
- **The codec splits** into a reader and a writer file (review "One-tap story"
  [E8](../evaluations/architecture-review-one-tap-story.md#e8-low-sizes-to-watch); owner, 2026-12-21: "fix everything
  as recommended").

Batch plan 3 of 6. Mode **detailed**: a persisted, versioned format changes and the curtain goes everywhere.

## Outcome and scope
- **Outcome:**
  - `stories/script` holds the v5 model (Decision 2) with its validation and limits, `LookVocabulary` (port) and
    `LookId`;
  - `stories/library`: `Story.audience` (`StoryAudience`, Decision 9); the codec in four files (Decision 10) writes
    v5 (`storyFormatVersion = 5`), reads v1–v4 through the migrations and newer documents as far as understood;
    `story.v5.schema.json`, fixtures `test/fixtures/stories/v5/`;
  - the theater opens, changes scenes and closes with the new transitions (`StageTransition` from the lighting spike,
    wired through a component of its own, not into `theater_game.dart`); `CurtainComponent` is deleted; the stage
    completes the other new steps at once (plans 4 and 5 draw them).
- **Acceptance:**
  - the codec round-trips v5; every v1–v4 fixture migrates to its v5 counterpart (tested), the audience `child`
    included;
  - a v4 app opens a v5 document (Decision 11, tested with the v4 reading rules on `v5/newer_for_v4/`): it plays the
    scene changes as fades, keeps looks, opening, closing and audience in its extras and the new steps as opaque
    steps;
  - a v3 document with a v4 or v5 key is still rejected at its path (v1–v3 stay strict);
  - validation rejects out-of-range toolkit values, a malformed look id or audience, a focus on a role not in the
    cast and a `crossFade` as the opening;
  - widget tests on the stage show a paper dissolve opening, a fade through the night colour between scenes and a
    slow closing fade (phone and tablet, portrait and landscape), and the plain quick fade under reduced motion;
  - stored stories and the sample show still play; the app shows no curtain anywhere;
  - the codec's split lands first, without behaviour change (the existing codec tests pass unchanged).
- **Non-goals:**
  - no grades, glows, sky-body hiding or toolkit drawing on the stage (plans 4 and 5);
  - no definitions or vocabulary implementation (plan 4);
  - no writer change (plan 6). It keeps writing its present steps, mapped into v5 by the model's defaults; only its
    `curtain` and `fade` answers map to the new transitions (Decision 7);
  - no family override settings (plan 4); no `.story` import (before the beta);
  - nothing that sets, shows or uses the audience beyond its default and its storage. The setting, the stamp by the
    writers, the chip and the stage's limits are the easy AI access batch's plan 2.

## Repository and architecture
- `lib/features/stories/script/domain/`:
  - `story_script.dart` (`StoryScript` with `mood`, `style`, `extras`; `Scene`);
  - `backdrop.dart` (`SceneTransition` = `Cut` | `Fade` | `Curtain` | `Pan`, each with `extras`);
  - `timeline_step.dart` (`StageEffectStep`/`StageEffectKind`, `StageEffectEnd`, `OpaqueStep`);
  - `script_validation.dart`, `script_limits.dart` (`TimingDefaults.curtain`, `fade`), `script_length.dart`;
  - `script_edits.dart` (edit operations, `Unchanged`; it names `Curtain`);
  - `script_texts.dart` (`storyTexts`/`withTexts`, the translation's text walk);
  - `script/script.dart` (entry, re-exported whole by `stories.dart`).
- `lib/features/stories/library/`:
  - `domain/story.dart` (`Story` with `marks`, `origin`, `basedOn`, `brief`, `extras`, `documentExtras`,
    `newerFormatVersion`; `copyWith`; built only there, in the codec and in `writing/domain/story_session.dart`);
  - `data/story_storage_codec.dart` (1,222 lines: `encodeStory`, `decodeStory`, `_migrate`, `_Encoder` at lines
    150–475, the step table `_stepTypes` and `_Decoder` at 493–1027, `_V1ToV2` and `_V2ToV3` at 1027–1187; documents of
    versions 1–3 read strictly, v4 with extras; imported by 18 files in `lib`, `test` and `tool`);
  - `data/schema/story.v1–v4.schema.json`, fixtures `test/fixtures/stories/v1–v4/`,
    `test/features/stories/library/story_fixtures.dart`;
  - `stage_sets/data/stories_database.dart` (the `stories` table; `format_version` is the writing app's version).
- Theater:
  - `stage/domain/stage_port.dart` (`beginScene`, `effect`), `stage/domain/timeline_runner.dart`;
  - `stage/presentation/theater_game.dart` (1,144 lines, D9: no growth beyond calls), `curtain_component.dart`,
    `theater_probe.dart` (`curtainClosed`, `veilOpacity`);
  - `effects/presentation/stage_transition.dart` + `shaders/stage_transition.frag` (prototype);
  - `performance/domain/stage_preview.dart` and `stage_set_show.dart` (they build `Curtain`s);
  - `lib/app/demo/sample_show.dart`.
- The writer: `stories/writing/data/llm/story_llm_format.dart` names `Curtain` (the only file of `writing` this plan
  touches).
- Every file that names the curtain: `grep -rln "Curtain\|curtainClosed" lib test integration_test tool` (25 files on
  2026-12-21, among them `integration_test/record_in_place_test.dart`).
- Rules:
  - ADR-0003 (the story model is the contract);
  - ADR-0006 (every key written, migration on a copy) as amended by ADR-0026 (unknown keys kept, schemas without
    `additionalProperties: false`, newer versions read as far as understood, opaque steps, open vocabularies);
  - ADR-0022 with amendments v3 and v4 and the owner's standing rule (each new kind of step, effect or mark is a bump;
    open values are not).
- Tests: integration tests start the app through `integration_test/support/start_app.dart` (a guard test checks it);
  CI's emulators run with animations off, which the stage reads as reduced motion. A test about motion turns
  animations on itself (as `integration_test/mouths_test.dart` does).

```mermaid
flowchart LR
  v4[("v4 JSON")] -- "migrate (new): Curtain and Fade to changes, opening and closing, scene looks, audience child" --> v5[("v5 JSON (new)")]
  v5 --> reader["story_format_reader (new, split from the codec)"]
  writer["story_format_writer (new, split from the codec)"] --> v5
  reader --> script["stories/script v5 model (changed): SceneLook, transitions, lighting steps, LookId"]
  reader --> story["Story.audience (new, stories/library)"]
  script --> vocab["LookVocabulary port (new, implemented by the theater in plan 4)"]
  script --> runner["TimelineRunner (changed): opening, closing, new steps to StagePort"]
  runner --> stage["TheaterGame (changed): scene change component, curtain gone"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Ids and open values | `extension type const LookId(String id)` with `LookId.isWellFormed` (lower camel case, optional one dot for variants: `^[a-z][A-Za-z0-9]{0,39}(\.[a-z][A-Za-z0-9]{0,39})?$`). Weathers, seasons, times of day, mood looks, effect variants, wash and particle presets are `LookId`s referring to the theater's definitions (plan 4). Built-in fallback ids are constants in `script` (`LookIds.neutralWeather` = `neutral`, `noSeason` = `none`, `day`, `noMood` = `none`). Validation checks the syntax only; an unknown well-formed id is kept, stored and plays as its axis's neutral look (plans 4–5). The new closed value lists (ADR-0026 rule 5) have a documented fallback each and keep the raw value in the object's extras (rule 2): transition kind → `fade`, pace → `normal`, colour → `paper`, edge → `soft`, time strength → `normal`, `lightSources` → `auto`, `skyBodies` → `auto`. Inside a step, an unknown value in a newer document makes the step opaque (rule 3); in a v5 document it is invalid. A new step kind is still a version bump, and older apps keep it as an opaque step | The owner: "make everything extensible now"; a new look is data, not a format bump (ADR-0028). The pure gate can't know the definitions, so the writer checks ids against the vocabulary (plan 6) and the theater falls back | owner, ADR-0026 |
| 2. The v5 model | Per the looks spike's table, at least: `Scene.look` (`SceneLook`: `weather`, `season`, `time`, `timeStrength` (`soft`, `normal`, `strong`), `mood`, `lightSources` (`auto`, `off`), `skyBodies` (`auto`: sun hidden at night times, moon and stars by day; `asDrawn`)); `StoryScript.opening` and `closing` (`ShowTransition`); `SceneTransition` = `Cut` \| `Pan` \| `Change` (`kind` `fade`, `crossFade`, `paperDissolve`, `iris` (optional `StagePoint`), `paperWipe` (a `StageDirection`); `pace` `quick`, `normal`, `slow`; `colour` `black`, `night`, `paper`; `edge` `crisp`, `soft`, `dreamy`). Steps: `LookStep` (changes one or more axes within a scene, with a pace), `GlowStep` (target, strength `off`/`soft`/`normal`/`strong`, optional colour id or `changing`), `FocusStep` (target, hint `glow`/`spotlight`/`shimmer`/`pointer`, strength; for the next line), `LightStep` (from, to, colour id, strength), `ParticlesStep` (`magic`, `impact`, `smoke` or `custom` with a `ParticleSpec`; from, to or direction, strength), `WashStep` (`WashSpec`, strength), `LightingEnd` (ends a glow, light or wash by target, or all). `StageEffectKind` gains `thunder` and `rainbow`; `StageEffectStep.variant` (`LookId?`). Targets: sealed `LightTarget` = `RoleTarget(RoleId)` \| `PointTarget(StagePoint)` \| `LightSourceTarget(kind, index)` (a light source of the scene's backdrop by its light word, plan 2) \| `FigureTarget(FigureRef)` (a scenery figure, e.g. a sky body). `ParticleSpec` and `WashSpec` hold the toolkit's parameters with the spike's ranges (shape from a closed set with fallback `dot`, or a `FigureRef` sprite; 1–5 colours `#AARRGGBB`; speed, direction, rate, reach, spread, lifetime, gravity). Every new object has `extras` and value equality including them (review D5), so edit operations can return `Unchanged` (One-tap plan 5's note). v5 adds no story text: look ids, transitions and specs are not text, so `storyTexts` is unchanged (if the executing session adds a text field, it joins `storyTexts`, or the fixture walk fails). Where the spike's table differs in names or adds a field, the table wins and the execution notes record it | One bump for everything the writer chooses (lighting spike: "Format v4 holds the writer's choices; everything the theater can work out stays out of the format"; v5 now); the owner: "the story is king … then have an optional override" (overrides are stage settings, plan 4) | owner, spikes |
| 3. Migration v4 → v5 | On a copy after v1 → … → v4 (`story_format_migrations.dart`): `opening` and `closing` = the spike's defaults (the curtain goes everywhere, owner 2026-12-19); the first scene's transition becomes `Cut` (the opening covers it); every other `Curtain` → `Change(fade, normal, night, soft)`; `Fade(d)` → `Change(fade, nearest pace to d, paper, soft)`; extras of a migrated transition move to the new one. `Scene.look`: weather from the scene's lasting stage effects at its start (rain → `rainy`, snow → `snowy`, clouds → `cloudy`), else the story mood's default weather (lighting spike's `moodLook`); season `none`; time `night` if the scene's first lasting time effect is `night`, else `day`; `timeStrength` `normal`; mood = the story mood's look id; `lightSources` `auto`; `skyBodies` `auto`. `audience`: `child` (Decision 9), unless a well-formed `audience` key already sits in the story's extras (a hand-made file), which is kept. Steps are unchanged (`night` and `day` effects keep switching the time within a scene), `variant` null, opaque steps kept as they are | Old stories play with the new looks the owner asked for ("every scene has a weather") and keep every line, role and step; the curtain is gone by decision; every story before the audience setting was written under the child preamble, so `child` is true for it | owner, spike, m5 plan 2 |
| 4. Model defaults | Code-built scripts (Try on stage, Play through, the sample show, the writer until plan 6) get `SceneLook.plain` (`neutral`, `none`, `day`, `normal`, `none`, `auto`, `auto`) and the default transitions unless they set them; code-built stories get `StoryAudience.child`. The JSON has no defaults (every key written and required in v5, ADR-0006) | Shows built by code look as before until a plan chooses looks; the stored form stays explicit | ADR |
| 5. Validation | New `ScriptIssueKind`s for a malformed `LookId`, a value out of range (toolkit, strengths), a target role not in the cast, a focus or glow on a role off stage (warning), a `crossFade` as opening or closing, an `iris` point outside the stage. Caps in `ScriptLimits`: lighting steps per scene, particle rate × lifetime within `ParticleBudget`'s 150 per effect. `estimateLength` counts transitions by pace and a `LookStep` by its pace; the others take no time (focus lasts a line) | The gate stays the one place every script passes (ADR-0003) | ADR |
| 6. `LookVocabulary` | Pure port in `stories/script/domain/look_vocabulary.dart`: `enum LookAxis { weather, season, time, mood, variant, wash, particles }`, `LookEntry(LookId id, LookAxis axis, Map<String, String> labels, String writerHint, {String? effectKind})`, `abstract interface class LookVocabulary { Future<List<LookEntry>> entries(LookAxis axis); }`; exported from `script.dart`. Plan 4 implements it in the theater from its definitions and wires it in `lib/app` (in `appOverrides()`, review E8), as `StoryStage` (ADR-0023) | The writer (`stories`) must not import the theater; the definitions stay the theater's single source | isaqb |
| 7. Theater now | `TimelineRunner` plays `opening` before the first scene and `closing` after the last. `StagePort.beginScene` performs `Change` kinds through a new `stage/presentation/scene_change.dart` component that wraps `StageTransition` (the spike's shader, the alpha fade where shader filters are missing, L10); `theater_game.dart` only calls it (D9). Under reduced motion every change is a plain fade at the `quick` pace. The closing stays dark until the player leaves. `CurtainComponent` and `TimingDefaults.curtain` are deleted. `TheaterProbe.curtainClosed` is replaced by `transitionCovered` (the integration tests that read it change with it). The new steps reach `StagePort.effect`, which `TheaterGame` completes at once (a debug-only note) until plans 4–5 draw them. The writer's existing `curtain` and `fade` answers map to `Change` in `story_llm_format.dart`, as the migration does | The curtain goes everywhere now (owner, 2026-12-19); every new step already has a path to the stage; reduced motion is how CI's emulators run | owner, D9 |
| 8. Docs | ADR-0022 amendment "v5" (Decisions 1–5, 9 and 11, the migration); ADR-0006 note (open look ids and audiences are not a format change; a new step kind still is); new **ADR-0028 "Looks are data"** (the next free number: ADR-0026 is robustness, ADR-0027 the key service; Decisions 1 and 6 plus plan 4's definitions; status accepted, the owner's approval of 2026-12-20), ADR index; ADR-0026 rule 6 "Built" (v5); `stories.md` ("Storage format v5", the codec's files, the script's model diagrams with the new steps and `SceneLook`, `Story.audience`); `theater.md` (transitions instead of the curtain); architecture §8 (looks as data), §12 (scene look, time of day, season, mood look, effect variant, colour wash, custom particles, opening, closing, audience) | ADR-0003/0006/0026 | rule |
| 9. The story's audience | `StoryAudience` in `stories/library/domain` beside `Story`: an open id (`extension type const StoryAudience(String id)`, `^[a-z][a-z0-9-]{0,31}$`, constants `child`, `teen`, `adult`, `isKnown`). `Story.audience`, required in the v5 JSON at story level (`"audience": "child"`), default `child` in the Dart constructor. Kept by `copyWith`, `newVersionOf`, the translation, "save again" and every copy (a test walks them). A well-formed unknown value is kept and stored; a malformed one is rejected (rule 2). No drift column (nothing filters by it; the easy AI access batch's plan 2 has no filter). In the library, not in `script`: the audience is about the story and the AI rules it was written under, not what the stage plays; `stories` never imports `ai_access`'s `AiAudience` (the writing part maps it, the easy AI access batch's plan 2) | One bump instead of two (m5 plan 2, Decision 3); open like marks (ADR-0026); a mark was rejected there (marks say how a story was made) | owner, m5 plan 2 |
| 10. The codec in four files (E8) | First, without behaviour change and in its own commit: `story_storage_codec.dart` stays the entry (format id, version, `StoryFormatException`, `encodeStory`, `decodeStory`), so its 18 importers don't change. `story_format_writer.dart` (the encoder), `story_format_reader.dart` (the decoder, the step table, the read rules for v4 and newer documents), `story_format_migrations.dart` (v1 → v2 → v3, v3 → v4 and the new v4 → v5, each on a copy) and `story_format_json.dart` (the path helpers, patterns, the object view with extras, `withExtras`, shared by both directions). Separate libraries, not `part` files: the direction is then a real boundary, and each file is read and tested alone. Their shared names are public inside `library/data` (private to the part by the boundary check) and not exported from `library.dart`. Then v5 goes into the reader's step table and the writer. No file of the codec above about 800 lines: if the reader passes it, the lighting objects (looks, transitions, lighting steps, targets, specs) get their own reader and writer files | Review E8: the codec (1,222 lines) is the largest file and v5 adds about 400 lines of objects; the migrations are a third concern (upgrade) beside reading and writing | review E8, isaqb |
| 11. A v4 app reads v5 | v5 writes so that a v4 app opens it as far as it understands it (ADR-0026 rule 2). The v4 reader rejects an unknown transition `type` (its `variant` read has no fallback), so v5 writes a `Change` as `{"type": "fade", "durationMs": <the pace's duration>, "change": {"kind": …, "pace": …, "colour": …, "edge": …, "at"?: …, "toward"?: …}}`: a v4 app plays a fade of that length and keeps `change` in the transition's extras. `Cut` and `Pan` are unchanged; v5 never writes `curtain`. `look`, `opening`, `closing` and `audience` are new keys on known objects (v4 extras), the new steps are unknown step types (v4 `OpaqueStep`s), `thunder` and `rainbow` make a v4 stage effect step opaque, `variant` is a new key on a known step (v4 extras). A test reads every v5 good fixture with the v4 rules (kept as a test fixture of behaviour: the v4 decoding as of `0cfd10e`, or the v5 reader in its v4 mode if the split keeps one) and checks it opens, plays its changes as fades and writes back byte-equal | Found in the architecture check: a `{"type": "change"}` transition would make every v5 story unreadable for v4 apps ("This story needs a newer version of the app"), against the owner's robustness rule | isaqb |

## Tasks
### T1 — Split the codec (no behaviour change)
- Decision 10: `story_storage_codec.dart`, the new `story_format_{reader,writer,migrations,json}.dart`; the existing
  codec, schema and migration tests unchanged and green; `story_storage_codec_test.dart` split by direction if it
  helps reading (no test removed).
- Check: `flutter test test/features/stories test/app test/eval/story_eval_dry_run_test.dart`; `flutter analyze`;
  commit on its own (`refactor(stories): …`).

### T2 — Script model, vocabulary port, audience and validation
- Paths: `lib/features/stories/script/domain/*` (new `scene_look.dart`, `lighting_step.dart`, `look_vocabulary.dart`
  as fits; `script_edits.dart`, `script_length.dart`), `script/script.dart`, `stories/library/domain/story.dart` and
  a new `story_audience.dart`, `library/library.dart` (export `StoryAudience` with `show`),
  `writing/domain/story_session.dart` (keeps the audience), `test/features/stories/script/*` and
  `test/features/stories/library/*` (unit tests for every new type, fallback, range, issue, equality, the length
  estimate and the audience through every copy).
- Check: `flutter test test/features/stories/script test/features/stories/library`; `flutter analyze` (callers
  break until T3–T4: do T2–T4 in one commit if needed, as script-format-v3 did).

### T3 — Codec v5, schema, fixtures and migration
- Paths: the codec files of T1, `schema/story.v5.schema.json` (v1–v4 kept; unknown keys allowed),
  `test/fixtures/stories/v5/good` (every v4 good fixture migrated, plus `every_feature_v5.json` with every v5 field and
  an unknown audience), `v5/bad` (the v4 bad ones in v5 form plus one per new rule), `v5/newer_for_v4/` (Decision
  11), `v3/bad/v5_*`, the schema and migration tests, `story_fixtures.dart`.
- Check: every v1–v4 fixture migrates to its v5 counterpart; the schema test validates v5 fixtures; the v4-read test
  of Decision 11; a `DriftStoryLibrary` round-trip of a v5 story; `script_texts_test.dart` (the fixture walk) passes.
- Stop if: a stored v4 story can't be migrated without losing a line, role, step or extra (report the case).

### T4 — Theater: transitions, opening, closing, new steps accepted
- Decision 7: `theater/stage/**` (`scene_change.dart` new, `theater_game.dart` calls only),
  `theater/effects/presentation/stage_transition.dart`, `theater/performance/domain/{stage_preview.dart,
  stage_set_show.dart}`, `lib/app/demo/sample_show.dart`, `tool/story_player*`,
  `stories/writing/data/llm/story_llm_format.dart` (the curtain answer only), `test/eval/story_spike_records.dart`,
  `integration_test/**` that read `curtainClosed` (they start through `start_app.dart`); widget tests of the stage
  (opening, between scenes, closing, reduced motion) at phone and tablet sizes, portrait and landscape.
- Check: `flutter test test/features/theater test/app test/features/editor`; the Android integration files that use
  the probe, locally on a cold-booted emulator with animations off (as CI, `DEVICE_SETTLE` hook).

### T5 — Docs and delivery
- Decision 8; `TASKS.md` (this line ticked; the curtain lines that remain closed); `docs/log.md`. Batch pipeline:
  `/code-review` medium, PR, CI green, merge, next branch `feat/scene-looks`.
- Check: OKF validator; `python3 scripts/check_boundaries.py` 0; SPDX.

## Verification
All gates of CLAUDE.md "Build & test"; fixtures, migration and v4-read tests; the stage's widget tests; Android
integration suite in CI (stories, sample show, try on stage, record in place). No local iOS run (no native change).
Owner acceptance (optional): a story saved before the update plays with the new opening and the scene fades instead
of curtains.

## Authority
Repository edits as listed (`stories/script`, `stories/library`, one file of `stories/writing`, `theater`,
`lib/app/demo`, `tool/`, tests, fixtures, docs). No new dependency, no AI budget. VCS writes as the batch pipeline
describes. Blocking questions: none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the format stays owned
by `stories` (ADR-0003), looks are referred to by open ids, the vocabulary is a `stories` port the theater implements
(no new module dependency), the definitions stay theater data (plan 4).

Revision 2 (2026-12-21, before the batch runs) — adapted to what was delivered since: format v5 instead of v4 (One-tap
plan 1, ADR-0026), the slug `script-format-v5`, ADR-0028 instead of 0026, ADR-0026's rules for every new value
(Decisions 1, 2, 11), the story's `audience` (Decision 9), the codec split (Decision 10, review E8), the scene change
outside `theater_game.dart` (D9), the CI facts (reduced motion, `start_app.dart`). An `isaqb-software-architect` check
in planning mode on the format and the codec split (2026-12-21) found:
- **F1 (high), v4 apps couldn't open v5 stories:** the v4 reader rejects an unknown transition type, so a
  `{"type": "change"}` scene change would make every v5 story unreadable for v4 apps, against ADR-0026 rule 2. Fixed by
  Decision 11 (a change written as a fade with a `change` object) and its test.
- **F2 (medium), the split:** separate libraries rather than `part` files, the migrations as a third file, the entry
  kept for the 18 importers, a split commit before the feature, and an 800-line rule for the reader (Decision 10).
- **F3 (medium), the audience's owner:** `stories/library` (story metadata), not `script` and not `ai_access`; an open
  id with the migration writing `child` and a walk over every copy (Decision 9).
- **F4 (low), closed lists:** every new closed list has a documented fallback and keeps the raw value, and steps turn
  opaque in newer documents (Decision 1).
- **F5 (low), `theater_game.dart`:** the scene change in its own component (Decision 7).
- **Confirmed:** no new module or part dependency. `library → script` already exists, and the theater reads the
  audience later through `PlayableStory`.

These changes only apply decisions the owner has already approved: the batch's approval of 2026-12-20, the review fixes
("E1–E8 -> fix everything as recommended", 2026-12-21) and the audience decision ("All stories must be marked with
their intended audience", 2026-12-21, as planned in the easy AI access batch's plan 2). The rest adapts the plan to
delivered code, so the revision is covered by those approvals. It changes no product behaviour beyond them.

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.");
revision 2 covered by that approval and the owner's decisions of 2026-12-21 named above.

## Execution notes (nonbinding)
- Start 2026-12-22 on `feat/script-format-v5` from `origin/main` 7cdfa04 (plan baseline 0cfd10e; plans 1 and 2 merged since). Worktree clean before the first edit (only the glow-tags close-out commits on the branch).
- T1 done (refactor commit): `story_storage_codec.dart` stays the entry (re-exports the format id, version and exception from `story_format_json.dart`), plus `story_format_json.dart` (shared helpers, `JsonObject`), `story_format_writer.dart` (`StoryFormatWriter`), `story_format_reader.dart` (`StoryFormatReader`, `storyStepTypes`) and `story_format_migrations.dart` (`migrateStory`); no behaviour change: `flutter test test/features/stories test/app test/eval/story_eval_dry_run_test.dart` 1066 passed, analyze clean, boundaries 0, SPDX 0. Decision: the exception and the constants live in the shared file (the reader and the migrations need them without importing the entry; no import cycle).
- T2–T4 done together (one commit, as script-format-v3 did: the callers break until the codec and the theater follow). Model: `look_id.dart`, `scene_look.dart`, `lighting.dart`, `look_vocabulary.dart`, `Change` in `backdrop.dart` (Fade and Curtain removed), the lighting steps in `timeline_step.dart`, `StoryAudience`; codec v5 with `story_format_lighting_reader.dart` and `story_format_lighting_writer.dart` (the reader would have passed ~800 lines), migration v4 → v5, `story.v5.schema.json`, fixtures `v5/` and `v3/bad/v5_*`; theater: `stage/presentation/scene_change.dart` over `StageTransition`, `StagePort.open`/`close`, `CurtainComponent` deleted, the probe's `transitionCovered`. Decisions and adjustments, each with its reason:
  - The spike's parameter table wins where the plan's list differs: a story-level `look {mood, season}` with nullable scene overrides, the scene's `nightStrength` (`TimeStrength`), `lightOn` and `variants` (the table is what plans 4 and 6 build on).
  - One `Change` type for the scene changes, the opening and the closing (no separate show-transition class: same fields; a cross-fade as the opening or closing is the validation issue `crossFadeNotBetween`); the opening and closing are stored as the plain change object.
  - The first scene's transition isn't played (the opening covers it): the migration, the writer's first scene, `scriptFromScene` and code-built shows give it a `Cut`; the estimate counts the opening and the closing instead (so the sample's 45.8 s became 46.8 s).
  - `ParticleSource` has `target` instead of role/point/light (the step's `from` already says which); the focus step's field is `hint` (`FocusKind`).
  - Stories' names that clash with the theater toolkit's (`ParticleSpec`, `WashRegion`, …) are kept (they are the format's words); the developer labs import `stories.dart` with `hide`.
  - A v4 document's key under a name v5 now uses (an unknown key in v4, e.g. `unknown_parts.json`'s scene `look: "moonlit"`) moves aside to `<key>V4` and is kept (nothing dropped; the v5 value may not read from it). A malformed first-scene transition is left as it is, so v4's bad fixtures are still rejected at their paths; a v4 story with thunder (invalid in v4) opens now.
  - The change colour's fallback is paper (Decision 1), the default between scenes stays the night fade (Decision 3's default).
  - Writer (`stories/writing`, two files beyond the plan's one: needed for the removed `Fade`/`Curtain` and to keep looks): `fade` → a paper fade, `curtain` → the night fade, as the migration; thunder and rainbow stay free text until plan writer-looks; lighting steps are not sent in a change round, `rolesOf` counts lighting targets and `lightOn`, and a changed scene keeps its look.
  - A cross-fade snapshots the stage below `SceneChange` into a picture that fades out over the new scene; the wipe's way goes through the shader's `uCentre` uniform (no shader change of layout).
  - `theater_game.dart` gets the calls plus `_coverColour`/`_drawingColours` (the cover's night colour from the scene drawing's palette, `coverColour` in `scene_change.dart`); the stage loads covered only when given an opening (a show); previews (`StagePreview`, `SceneStartView`) load uncovered.
  - The v4-read test (Decision 11) uses a JSON-level port of the v4 decoder and encoder of 7cdfa04 (`test/features/stories/library/v4_reader.dart`: v4's key lists, step types and enums frozen), over every v5 good fixture and `v5/newer_for_v4/sample_show.json` (the sample show as a v5 document).
  - The audience: a new draft starts as `child`; a story written again from a stored one doesn't carry it yet (follow-up in TASKS.md, for the easy AI access batch's plan 2, which maps the AI audience); every copy and edit keeps it (`copyWith`).
- T4 check: the probe and story integration files on an own cold-booted Android phone emulator (API 34, arm64, animations off, `DEVICE_SETTLE` 91 s, the app built once from `suite_entry.dart`): mouths, record_in_place, sample_show, sample_stories, speaker_cues, stage_preview, stories, story_trip, story_versions, wide_stage_sets, make_story, one_tap_story, 12 passed on attempt 1 (41 screenshots). Emulator and build outputs deleted afterwards. The tablet and the rest of the suite run in CI.
- `/code-review` medium: 5 findings, all confirmed and fixed: (1) a change round turned a changed scene's scene change into a paper fade → `keptThroughChange` keeps the old `Change` when the answer says fade; (2) a change round dropped a changed scene's lighting (and opaque) steps and could send a together of one → `sentPart` and the held steps put back where they stood; (3) the opening and closing could push a stored story just under 90 s over the limit → `lengthForLimits` leaves them out of the 90 s limit (the 30 s warning keeps them) (the stage-set show's fit too; its long-show test now uses five later screens); (4) custom particles from a target validated without one → `parameterOutOfRange` unless a preset brings its source; (5) thunder, rainbow and a variant got lost or became an "end all" in a change round → thunder and the rainbow are held back like the lighting steps, variants restored by kind and order. Left: a v4 fade's duration rounds to the nearest pace (at most +0.35 s per fade), recorded in the PR.
- Full local gates on 4d50ff1: format, analyze clean, `flutter test` 3625 passed (20 skipped), build_runner no diff, boundaries 0, SPDX 0, licences, assets, OKF conformant (2 known warnings). Intent: push `feat/script-format-v5` and open the PR.
- Pushed 3ac6d80; PR https://github.com/AlSherif/kritzel-theater/pull/174 opened; CI run 50960912131, Platform run 50960912139 (not waited for).
- Done: merged as PR #174 (1ef7538); CI green, Platform green on 3ac6d80 after rerunning android-test (phone 1/3) (emulator offline during ai_scan_test, infrastructure). Not to be resumed.
