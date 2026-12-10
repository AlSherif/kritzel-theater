---
type: Plan
title: "Script: pans and travel up and down, looping tile segments, six scenes (storage format v2)"
description: The script model learns vertical camera moves and longer loops - Pan and Travel move left, right, up or down (a new StageDirection; enter and exit keep StageSide), a Travel repeats a segment of one to three tiles instead of one, and a story may have up to six scenes (Q8 changed by the owner on 2026-12-10); storage format v2 with JSON Schema, fixtures and a v1 → v2 migration; the theater pans and scrolls vertically and cycles the segment's tiles.
tags: [plan, story-script, stories, theater, storage-format, migration, pan, travel, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:30:00Z }
contract_version: 3
plan_id: script-directions-and-loops
revision: 1
mode: detailed
baseline: 303046d
---
# Script: pans and travel up and down, looping segments, six scenes

Ticket: none. TASKS.md, M2.6: "Script: up and down, looping segments, six scenes". Owner answers 2026-12-10 to the
M2.6 planning questions (FIRST_DRAFT.md, "Library and stage sets", "Owner answers"): up to six screens, upward movement
through scenes "as soon as possible", and "a screen or set of screens which just keeps scrolling, repeating itself
for a while". Batch plan 6 of 8, after [stage-set-from-image](stage-set-from-image.md) and before
[wide-stage-sets](wide-stage-sets.md), which builds the stage set side on it. Mode **detailed**: a change of the
central contract (ADR-0003) and of the persisted storage format (ADR-0006), with migration.

## Outcome and scope
- **Outcome:** a script can pan and travel **up and down** as well as left and right; a travel can repeat a
  **segment of up to three tiles** (screen A, B, C, A, B, …) instead of one tile; a script may have **up to six
  scenes**. Stories in storage format v1 still load (migrated to v2). The theater plays all of it.
- **Confirmed at the baseline** (`lib/features/story_script/domain/backdrop.dart`): `Travel` already is "a screen that
  keeps scrolling, repeating itself, then stops on the scene's backdrop"; `Pan` carries roles present in both scenes
  across. Both only know `StageSide {left, right}` (`story_script.dart`), and `Travel` holds one `tile`; so vertical
  moves and segments need this format change (CLAUDE.md hard rule).
- **Acceptance:** tests below; `checks` and `platform` green.
- **Non-goals:** the stage set editor and play-through ([wide-stage-sets](wide-stage-sets.md)); diagonal or free
  camera moves; entering or leaving from the top or bottom (`EnterStep.from`, `ExitStep.toward` keep `StageSide`); the
  LLM format (it doesn't exist yet; M4 builds it on this model, TASKS.md); raising `maxCharacters` or adding
  `Placement.scale` (M4 script format change).

## Repository and architecture
- `story_script`: `story_script.dart` (`enum StageSide { left, right }`), `backdrop.dart` (`Pan(toward: StageSide)`,
  `Travel(tile, screens, toward: StageSide, duration, during)`), `script_limits.dart` (`maxScenes = 3`,
  `maxTravelScreens = 8`, `maxTravelDuration`), `script_validation.dart` (`tooManyScenes`, travel checks, canvas
  items of the tile), `script_length.dart`, barrel `story_script.dart`.
- `stories`: `data/story_storage_codec.dart` (`storyFormatVersion = 1`, `_migrate` prepared for "version 2 adds its
  v1 → v2 step here", encoder and decoder of `pan` and `travel`), `data/schema/story.v1.schema.json` (`$defs/side`),
  `domain/story.dart` (`Story.figures` reads the travel tile's canvas items), `domain/stage_preview.dart`;
  fixtures `test/fixtures/stories/v1/{good,bad}`; tests `story_storage_codec_test.dart`, `story_schema_test.dart`,
  `story_test.dart`, `story_fixtures.dart`.
- `theater/presentation/theater_game.dart`: `_pan` (horizontal slide, `dir` from `StageSide`), `scroll(Travel)` (a
  strip of `screens` tile views then the backdrop, views mounted only when visible), `_opening` (`travel.tile`),
  scene images (`scene_drawings.dart`: backdrop and travel tile); tests `scenery_test.dart`, `theater_game_test.dart`,
  `scene_images_test.dart`, `orientation_test.dart`, `speaker_cue_test.dart`.
- `lib/app/demo/sample_show.dart` and `test/features/story_script/sample_script.dart` (use `Pan`/`Travel`).

### Contract (binding)
- **`story_script`:** new `enum StageDirection { left, right, up, down }` (exported). `Pan({StageDirection toward =
  StageDirection.right, …})`; `Travel({required List<Backdrop> tiles, required int screens, StageDirection toward =
  StageDirection.right, …})`: `tiles` (1..`ScriptLimits.maxTravelTiles` = 3) repeat in order, view *i* of the strip
  shows `tiles[i % tiles.length]`, `screens` stays the number of views that scroll by (1..8), the default duration
  stays `travelPerScreen × screens`. `Travel.tile` is removed. `ScriptLimits.maxScenes = 6` (owner, 2026-12-10,
  superseding the 3-scene part of Q8; the 30–90 s length and the four characters stay). Validation: new issue kinds
  for a tile count outside 1..3; every tile's canvas items are checked like the old tile's; the doc comments of `Pan`
  and `Travel` describe up and down ("the camera moves up: the old view slides out downwards, the new one comes in
  from the top"; a vertical travel scrolls the strip vertically).
- **Storage format v2 (`stories`):** `storyFormatVersion = 2`; new `data/schema/story.v2.schema.json` (v1 stays as the
  record of version 1): `$defs/direction` (`left`, `right`, `up`, `down`) for `pan.toward` and `travel.toward`,
  `$defs/side` unchanged for enter and exit; `travel` has `tiles` (array of backdrops, `minItems: 1`; the count cap is a
  script rule checked at save and play, ADR-0006) instead of `tile`. Migration `v1 → v2` in `_migrate`: every scene's
  `travel.tile` becomes `travel.tiles: [tile]`; directions keep their strings. The decoder reads only v2 after
  migration; a v3 document is "newer version".
- **Fixtures:** new `test/fixtures/stories/v2/{good,bad}`: good `full.json` (a pan up, a travel down over a two-tile
  segment, six scenes), `minimal.json`, `invalid_script.json` (loads, fails validation: four tiles); bad: every v1 bad
  case carried over to v2, plus `bad_direction.json` (`pan.toward: "diagonal"`) and `side_up.json` (`enter.from:
  "up"`), and `newer_version.json` at version 3. The v1 fixtures stay and must decode through the migration.
- **Theater:** `_pan` moves along y for `up`/`down` (stage height, ADR-0007 geometry), carried-over roles glide as
  today; `scroll` builds the strip along the travel's axis and cycles `tiles`; the opening view of a scene with a
  travel is `tiles.first`; scene images preload every tile.

### Diagram
```mermaid
flowchart LR
  v1[("story v1: pan/travel toward side, travel.tile")] -- "_migrate v1→v2 (new)" --> v2[("story v2: toward direction, travel.tiles (new)")]
  v2 -- "decode" --> model["story_script: StageDirection, Travel.tiles, maxScenes 6 (changed)"]
  model -- "validateScript" --> theater["theater: vertical pan and scroll, cycling tiles (changed)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Six scenes | `maxScenes` 3 → 6 | owner wants about six screens per stage set and a show visits each | owner 2026-12-10 (supersedes the 3-scene part of Q8) |
| Up and down | new `StageDirection` for camera moves; `StageSide` stays for enter/exit | figures enter from the wings, the camera moves anywhere; extending `StageSide` would allow entering from the top, which the stage doesn't do | owner 2026-12-10; split: planner |
| Looping "set of screens" | `Travel.tiles` (1..3), cycled per view | almost free in the theater (views are built per index) and it is in the same format bump | owner 2026-12-10; planner |
| Format change placement | its own plan before wide-stage-sets | isolates the contract change (story_script, storage, theater) from the stage set UI; each session stays a manageable size | planner |
| Length cap | 30–90 s unchanged | not asked to change; a six-screen play-through fits with short greetings | Q8 |
| LLM format | none to update | it doesn't exist yet; M4 builds it on this model | repo |

## Tasks
### T1 — Model, limits, validation
- Paths: `lib/features/story_script/domain/{story_script.dart, backdrop.dart, script_limits.dart,
  script_validation.dart, script_length.dart}`, `story_script.dart` (barrel); callers in `lib/app/demo/sample_show.dart`,
  `lib/features/stories/domain/{story.dart, stage_preview.dart}` and the stage set show from plans 3–5.
- Tests: `test/features/story_script/{script_validation_test.dart, script_length_test.dart, sample_script.dart}`:
  six scenes valid, seven break; tile counts 0 and 4 break; tile canvas items checked; vertical directions accepted.

### T2 — Storage format v2
- Paths: `lib/features/stories/data/{story_storage_codec.dart, schema/story.v2.schema.json (new)}`,
  `test/fixtures/stories/v2/` (new), `test/features/stories/{story_storage_codec_test.dart, story_schema_test.dart,
  story_test.dart, story_fixtures.dart}`.
- Tests: v2 round trip; every v1 good fixture decodes via the migration and re-encodes as v2 equal to its v2
  counterpart where one exists; every bad fixture fails with the expected problem; schema validates the v2 good
  fixtures and rejects the bad ones as before.
- Stop if: an existing v1 fixture can't be migrated losslessly (report it; don't change v1 fixtures).

### T3 — Theater
- Paths: `lib/features/theater/presentation/{theater_game.dart, scene_drawings.dart}`, tests
  `test/features/theater/{scenery_test.dart, theater_game_test.dart, scene_images_test.dart}`.
- Tests: pan up and down move the views along y and carry roles; travel down scrolls vertically and stops on the
  backdrop; a three-tile segment shows A, B, C, A in order; off-screen views still aren't mounted; `TheaterProbe`
  reports the activity as today.

### T4 — Docs
- `docs/modules/story_script.md` (caps 1–6 scenes, directions, tile segments), `docs/modules/stories.md` (storage
  format v2, migration, schema file), `docs/modules/theater.md` (vertical pans and travel), `docs/architecture/
  architecture.md` §5 table (story_script interface) and §12 (Scene transition, Travel), `FIRST_DRAFT.md` Q8 already
  carries the owner's note (check), `docs/log.md`, `TASKS.md` (tick). `document-with-okf` impact check.

### T5 — Delivery
Branch `feat/script-directions-and-loops`. CLAUDE.md batch pipeline; close-out onto `feat/wide-stage-sets`. The iOS
jobs don't run for this PR (no native change); they run in the nightly run.

## Verification
- Local gates from CLAUDE.md "Build & test"; all story fixture and schema tests.
- CI: `checks`; `platform` Android phone + tablet (the sample show integration test still plays); iOS nightly
  (pending in the PR).

## Authority
Edits to the paths in T1–T4, adjacent tests and fixtures; the checks above. The storage format bump with JSON Schema,
fixtures and migration is approved with this plan (CLAUDE.md hard rule followed). Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/script-directions-and-loops`. No dependency changes, no
force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
