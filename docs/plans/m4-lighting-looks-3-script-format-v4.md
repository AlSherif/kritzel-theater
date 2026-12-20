---
type: Plan
title: "M4 · Lighting & looks · 3/6 · Script format v4: looks per scene, lights, the toolkit and transitions"
description: "One storage format bump v3 -> v4 (CLAUDE.md hard rule: JSON Schema, fixtures, migration) that holds the writer's look and light choices, by the looks spike's parameter table: per scene a look (weather incl. neutral, season, time of day with its strength, mood look, light sources on or off, sky bodies hidden by time or as drawn) referring to look definitions by id; the story's opening and closing; scene transitions fade, cross-fade, paper dissolve, iris and paper wipe with pace, colour and edge, replacing Curtain and Fade everywhere; new steps look (a change within a scene), glow, focus, light, particles (magic, impact, smoke and custom toolkit particles), wash (the toolkit's colour wash) with their end steps; thunder and rainbow as stage effect kinds and an effect variant id on stage effects; the LookVocabulary port the writer will read. Definition ids are open strings (an unknown id is kept and plays the axis's neutral look). The theater plays the transitions and the opening and closing (the curtain component goes) and accepts the new steps without drawing them yet (plans 4 and 5). ADR-0022 amendment v4, ADR-0026 (looks are data)."
tags: [plan, stories, script, format, migration, theater, transitions, lighting, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T12:00:00Z }
contract_version: 3
plan_id: script-format-v4
milestone: M4
batch: "Lighting & looks"
revision: 1
mode: detailed
baseline: de8cf59
---
# M4 · Lighting & looks · 3/6 · Script format v4: looks per scene, lights, the toolkit and transitions

Ticket: none. TASKS.md, M4, batch "Lighting & looks", line 3 (replaces the lighting spike's "format v4 with
migration" line). Input: the [lighting spike's parameters](../evaluations/lighting.md#parameters-for-format-v4), the
[looks spike's](m4-lighting-looks-1-looks-spike.md) "Parameters for format v4" and "Definitions" (binding, plan 1
Decision 7), and the owner, 2026-12-20 (FIRST_DRAFT.md, "Lighting & looks"): "the writer and the story are king";
"the writer can also switch off everything else: all light sources, weather mood etc. when it fits the story at that
point"; "Transitions: fine but the writer can pick everything, including opening and closing"; "make everything
extensible now if you can". Batch plan 3 of 6. Mode **detailed**: a persisted, versioned format changes and the
curtain goes everywhere.

## Outcome and scope
- **Outcome:** `stories/script` holds the v4 model (Decision 2) with its validation and limits; `stories/library`'s
  codec writes v4 (`storyFormatVersion = 4`), reads v1–v3 through the migrations, `story.v4.schema.json`, fixtures
  `test/fixtures/stories/v4/`; `LookVocabulary` (port) and `LookId` in `stories/script`; the theater opens, changes
  scenes and closes with the new transitions (`StageTransition` from the lighting spike wired into the stage),
  `CurtainComponent` deleted, and completes the other new steps at once (drawn by plans 4 and 5).
- **Acceptance:** codec round-trips v4; every v1, v2 and v3 fixture migrates to its v4 counterpart (tested); a v3
  document with a v4 key is rejected at its path; validation rejects out-of-range toolkit values, a malformed look id,
  a focus on a role not in the cast, a `crossFade` as the opening; widget tests on the stage show a paper dissolve
  opening, a fade through the night colour between scenes and a slow closing fade (phone and tablet, portrait and
  landscape); stored stories and the sample show still play; the app shows no curtain anywhere.
- **Non-goals:** no grades, glows, sky-body hiding or toolkit drawing on the stage (plans 4 and 5), no definitions or
  vocabulary implementation (plan 4), no writer change (plan 6; it keeps writing v3-style steps, mapped into v4 by the
  model's defaults); no family override settings (plan 4); no `.story` import (before the beta).

## Repository and architecture
- `lib/features/stories/script/domain/`: `story_script.dart` (`StoryScript` with `mood` `StoryMood`, `style`
  `StoryStyle`; `Scene`), `backdrop.dart` (`SceneTransition` = `Cut` | `Fade` | `Curtain` | `Pan`),
  `timeline_step.dart` (`StageEffectStep`/`StageEffectKind` sparkle, night, day, light, rain, wind, clouds, snow;
  `StageEffectEnd`), `script_validation.dart`, `script_limits.dart` (`TimingDefaults.curtain`, `fade`),
  `script_length.dart`; `script/script.dart` (entry, re-exported whole by `stories.dart`).
- `lib/features/stories/library/data/story_storage_codec.dart` (`storyFormatVersion = 3`, migrations v1 → v2 → v3 on
  a copy), `schema/story.v1–v3.schema.json`, fixtures `test/fixtures/stories/v1–v3/`, `test/features/stories/library/
  story_fixtures.dart`.
- Theater: `stage/domain/stage_port.dart` (`beginScene`, `effect`), `stage/domain/timeline_runner.dart`,
  `stage/presentation/theater_game.dart`, `curtain_component.dart`, `theater_probe.dart` (`curtainClosed`,
  `veilOpacity`), `effects/presentation/stage_transition.dart` + `shaders/stage_transition.frag` (prototype),
  `performance/domain/stage_preview.dart` and `stage_set_show.dart` (they build `Curtain`s); `lib/app/demo/
  sample_show.dart`; tests listed by `grep -rln "Curtain\|curtainClosed" lib test integration_test tool`.
- The writer (after plan 5 of "Story writing"): `stories/writing/data/llm/` maps answers to v3 steps; it keeps
  compiling (a `Scene` without a look gets the model default, Decision 4).
- Rules: ADR-0003 (the story model is the contract), ADR-0006 (every key written, unknown keys rejected, migration on a
  copy), ADR-0022 with amendment v3 and the owner's standing rule (each new kind of step, effect or mark is a bump).

```mermaid
flowchart LR
  v3[("v3 JSON")] -- "migrate (new): Curtain and Fade to transitions, opening and closing, scene looks from effects and mood" --> v4[("v4 JSON (new)")]
  v4 --> codec["story_storage_codec (changed)"] --> script["stories/script v4 model (changed): SceneLook, transitions, lighting steps, LookId"]
  script --> vocab["LookVocabulary port (new, implemented by the theater in plan 4)"]
  script --> runner["TimelineRunner (changed): opening, closing, new steps to StagePort"]
  runner --> stage["TheaterGame (changed): StageTransition wired, curtain gone"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Ids, not enums, for looks | `extension type const LookId(String id)` with `LookId.isWellFormed` (lower camel case, optional one dot for variants: `^[a-z][A-Za-z0-9]{0,39}(\.[a-z][A-Za-z0-9]{0,39})?$`); weathers, seasons, times of day, mood looks, effect variants, wash and particle presets are `LookId`s referring to the theater's definitions (plan 4); built-in fallback ids as constants in `script` (`LookIds.neutralWeather` = `neutral`, `noSeason` = `none`, `day`, `noMood` = `none`); validation checks the syntax only; an unknown well-formed id is kept, stored and plays as its axis's neutral look (plans 4–5). Step kinds, targets, transitions and toolkit parameters stay closed in the model (a new one is a format bump) | The owner: "make everything extensible now"; a new look is then data, not a format bump (ADR-0026); the pure gate can't know the definitions, so the writer checks ids against the vocabulary (plan 6) and the theater falls back | owner, isaqb |
| 2. The v4 model | Per the looks spike's table, at least: `Scene.look` (`SceneLook`: `weather`, `season`, `time`, `timeStrength` (`soft`, `normal`, `strong`), `mood`, `lightSources` (`auto`, `off`), `skyBodies` (`auto`: sun hidden at night times, moon and stars by day; `asDrawn`)); `StoryScript.opening` and `closing` (`ShowTransition`); `SceneTransition` = `Cut` \| `Pan` \| `Change` (`kind` `fade`, `crossFade`, `paperDissolve`, `iris` (optional `StagePoint`), `paperWipe` (a `StageDirection`); `pace` `quick`, `normal`, `slow`; `colour` `black`, `night`, `paper`; `edge` `crisp`, `soft`, `dreamy`); steps `LookStep` (changes one or more axes within a scene, with a pace), `GlowStep` (target, strength `off`/`soft`/`normal`/`strong`, optional colour id or `changing`), `FocusStep` (target, hint `glow`/`spotlight`/`shimmer`/`pointer`, strength; for the next line), `LightStep` (from, to, colour id, strength), `ParticlesStep` (`magic`, `impact`, `smoke` or `custom` with a `ParticleSpec`; from, to or direction, strength), `WashStep` (`WashSpec`, strength), `LightingEnd` (ends a glow, light or wash by target, or all); `StageEffectKind` gains `thunder` and `rainbow`; `StageEffectStep.variant` (`LookId?`). Targets: sealed `LightTarget` = `RoleTarget(RoleId)` \| `PointTarget(StagePoint)` \| `LightSourceTarget(kind, index)` (a light source of the scene's backdrop by its light word, plan 2) \| `FigureTarget(FigureRef)` (a scenery figure, e.g. a sky body). `ParticleSpec` and `WashSpec` hold the toolkit's parameters with the spike's ranges (shape from a closed set or a `FigureRef` sprite; 1–5 colours `#AARRGGBB`; speed, direction, rate, reach, spread, lifetime, gravity). Where the spike's table differs in names or adds a field, the table wins and the execution notes record it | One bump for everything the writer chooses (lighting spike: "Format v4 holds the writer's choices; everything the theater can work out stays out of the format"); the owner: "the story is king … then have an optional override" (overrides are stage settings, plan 4) | owner, spikes |
| 3. Migration v3 → v4 | On a copy after v1 → v2 → v3: `opening` and `closing` = the spike's defaults (the curtain goes everywhere, owner 2026-12-19), the first scene's transition becomes `Cut` (the opening covers it); every other `Curtain` → `Change(fade, normal, night, soft)`; `Fade(d)` → `Change(fade, nearest pace to d, paper, soft)`; `Scene.look`: weather from the scene's lasting stage effects at its start (rain → `rainy`, snow → `snowy`, clouds → `cloudy`) else the story mood's default weather (lighting spike's `moodLook`), season `none`, time `night` if the scene's first lasting time effect is `night` else `day`, `timeStrength` `normal`, mood = the story mood's look id, `lightSources` `auto`, `skyBodies` `auto`; steps unchanged (`night`, `day` effects keep switching the time within a scene); `variant` null | Old stories play with the new looks the owner asked for ("every scene has a weather") and keep every line, role and step; the curtain is gone by decision | owner, spike |
| 4. Model defaults | Code-built scripts (Try on stage, Play through, the sample show, the writer of plan 5) get `SceneLook.plain` (`neutral`, `none`, `day`, `normal`, `none`, `auto`, `auto`) and the default transitions unless they set them; the JSON has no defaults (every key written and required, ADR-0006) | Shows built by code look as before until a plan chooses looks; the stored form stays explicit | ADR |
| 5. Validation | New `ScriptIssueKind`s for a malformed `LookId`, a value out of range (toolkit, strengths), a target role not in the cast, a focus or glow on a role off stage (warning), a `crossFade` as opening or closing, an `iris` point outside the stage; caps in `ScriptLimits` (lighting steps per scene, particle rate × lifetime within `ParticleBudget`'s 150 per effect); `estimateLength` counts transitions by pace, a `LookStep` by its pace, the others as no time (focus lasts a line) | The gate stays the one place every script passes (ADR-0003) | ADR |
| 6. `LookVocabulary` | Pure port in `stories/script/domain/look_vocabulary.dart`: `enum LookAxis { weather, season, time, mood, variant, wash, particles }`, `LookEntry(LookId id, LookAxis axis, Map<String, String> labels, String writerHint, {String? effectKind})`, `abstract interface class LookVocabulary { Future<List<LookEntry>> entries(LookAxis axis); }`; exported from `script.dart`; implemented by the theater from its definitions in plan 4 (wired in `lib/app`, as `StoryStage`, ADR-0023) | The writer (`stories`) must not import the theater; the definitions stay the theater's single source (isaqb check) | isaqb |
| 7. Theater now | `TimelineRunner` plays `opening` before the first scene and `closing` after the last; `StagePort.beginScene` performs `Change` kinds with `StageTransition` (the spike's shader, the alpha fade where shader filters are missing, L10); the closing stays dark until the player leaves; `CurtainComponent` and `TimingDefaults.curtain` deleted; `TheaterProbe.curtainClosed` replaced by `transitionCovered` (the integration tests that read it change with it); the new steps reach `StagePort.effect`, which completes at once in `TheaterGame` (a debug-only note) until plans 4–5 draw them | The curtain goes everywhere now (owner, 2026-12-19); every new step already has a path to the stage | owner |
| 8. Docs | ADR-0022 amendment "v4" (Decisions 1–5, the migration), ADR-0006 note (open look ids are not a format change; a new step kind still is), new ADR "Looks are data" (number: the next free one, 0026 expected; Decisions 1 and 6 plus plan 4's definitions; status accepted, owner's approval of 2026-12-20), ADR index; `stories.md` ("Storage format v4", the script's model diagrams with the new steps and `SceneLook`), `theater.md` (transitions instead of the curtain), architecture §8 (looks as data), §12 (scene look, time of day, season, mood look, effect variant, colour wash, custom particles, opening, closing) | ADR-0003/0006 | rule |

## Tasks
### T1 — Script model, vocabulary port and validation
- Paths: `lib/features/stories/script/domain/*` (new `look.dart` or `scene_look.dart`, `lighting_step.dart`,
  `look_vocabulary.dart` as fits), `script/script.dart`, `test/features/stories/script/*` (unit tests for every new
  type, range, issue and the length estimate).
- Check: `flutter test test/features/stories/script`; `flutter analyze` (callers break until T2–T3: do T1–T3 in one
  commit if needed, as script-format-v3 did).

### T2 — Codec v4, schema, fixtures and migration
- Paths: `story_storage_codec.dart`, `schema/story.v4.schema.json` (v1–v3 kept), `test/fixtures/stories/v4/good`
  (every v3 good fixture migrated, plus `every_feature_v4.json` with every v4 field) and `v4/bad` (the v3 bad ones in
  v4 form plus new ones for each new rule), `v3/bad/v4_*`, the schema and migration tests, `story_fixtures.dart`.
- Check: every v1, v2 and v3 fixture migrates to its v4 counterpart; the schema test validates v4 fixtures;
  `DriftStoryLibrary` round-trip of a v4 story.
- Stop if: a stored v3 story can't be migrated without losing a line, role or step (report the case).

### T3 — Theater: transitions, opening, closing, new steps accepted
- Decision 7: `theater/stage/**`, `theater/effects/presentation/stage_transition.dart`, `theater/performance/domain/
  {stage_preview.dart,stage_set_show.dart}`, `lib/app/demo/sample_show.dart`, `tool/story_player*`,
  `test/eval/story_format.dart` or its successor in `stories/writing/data/llm/` (only what the model change forces),
  `integration_test/**` that read `curtainClosed`; widget tests of the stage (opening, between scenes, closing) at
  phone and tablet sizes, portrait and landscape.
- Check: `flutter test test/features/theater test/app`; the Android integration files that use the probe, locally on
  an emulator.

### T4 — Docs and delivery
- Decision 8; `TASKS.md` (this line ticked; the curtain lines that remain closed); `docs/log.md`. Batch pipeline:
  `/code-review` medium, PR, CI green, merge, next branch `feat/scene-looks`.
- Check: OKF validator; `python3 scripts/check_boundaries.py` 0; SPDX.

## Verification
All gates of CLAUDE.md "Build & test"; fixtures and migration tests; the stage's widget tests; Android integration
suite in CI (stories, sample show, try on stage). No local iOS run (no native change). Owner acceptance (optional): a
story saved before the update plays with the new opening and the scene fades instead of curtains.

## Authority
Repository edits as listed (`stories/script`, `stories/library`, `theater`, `lib/app/demo`, `tool/`, tests,
fixtures, docs). No new dependency, no AI budget. VCS writes as the batch pipeline describes. Blocking questions: none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the format stays owned
by `stories` (ADR-0003), looks are referred to by open ids, the vocabulary is a `stories` port the theater implements
(no new module dependency), the definitions stay theater data (plan 4).

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.").
