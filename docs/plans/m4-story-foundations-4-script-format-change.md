---
type: Plan
title: "M4 · Story foundations · 4/5 · M4 script format change"
description: "One storage format bump (story format v2 with JSON Schema, fixtures and one v1 → v2 migration) and the matching LLM format, for everything the story spike decided: placement scale 0.1–3, cast cap 6, stage and figure effects with the effects spike's parameters, ways up and down, a transform step and a role's figure per scene, journeys whose travellers stay mid-stage, an 'as drawn' facing, a scene's stage set screen as an opaque ScreenRef resolved by stories (review B4), the optional recording reference on say as ClipRef with the TheaterClips port, a free-text stageWish, stored text limits, and the story's source drawings and origin. ADR-0022 under ADR-0003 records the rules, including the owner's overwrite-or-copy rule for used stage sets. With review A10 (TagSet in stage set descriptions, codec v2) and A14, and the stage set editor's ways up and down plus exploration U22 and U27."
tags: [plan, story_script, stories, theater, format, migration, effects, adr, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T22:00:00Z }
contract_version: 3
plan_id: script-format-change
milestone: M4
batch: "Story foundations"
revision: 1
mode: detailed
baseline: dc6733f
---
# M4 · Story foundations · 4/5 · M4 script format change

Ticket: none. TASKS.md, M4: "M4 script format change" (decided 2026-12-18, FIRST_DRAFT.md "Decided after the story
spike" decision 4 and the owner's viewing F1–F4), the two lines "**Part of the M4 script format change**" (a cast
member's starting size; the "as drawn" look), "Action effects on whole figures v1" (the effect step; macros and part
fallbacks stay open), "Story card shows its source drawing" (only the stored ids), review B4 with the owner's rule
("Overwrite" or "Save as a new copy"), A10 and A14, exploration U22 and U27, and the spike's slicing step "Format
change" (`TheaterClips`, ADR-0021). Batch plan 4 of 5, after plan 3 (effects-spike) is merged: its
`docs/evaluations/effects.md` fixes the effect kinds and parameters. Mode **detailed**: a persisted format, a public
contract between LLM, player and editor (ADR-0003), a migration.

## Outcome and scope
- **Outcome:** `story_script` can express every decided feature; `validateScript` checks them; the storage format v2
  holds them with a JSON Schema, fixtures and a migration from v1 (every v1 story and fixture still loads); the theater
  plays them; `stories` resolves screen references before validating and playing; the LLM format prototype
  (`test/eval/story_format.dart`) writes them, so the developer player shows stories with effects, scale, vertical ways
  and transformations from the spike's answers (re-mapped, no new requests).
- **Acceptance:** codec round trips, schema tests for v1 and v2 fixtures, migration test of every v1 fixture; flame and
  runner tests per new step; the stage set "try on stage" shows the same start sizes as before (now from placement
  scale); boundary check 0; all gates; the developer player plays re-mapped spike stories with the new features.
- **Non-goals:** no story store (plan 5; the overwrite/copy and delete dialogs that need stored stories come there), no
  `ScriptAuthor` and no move of the LLM format into `lib/` (writer plan, B8), no macros ("hit") and no part-aimed
  effects with fallbacks (writer / M6), no multi-tile loops inside a scene and no speaker-cue style per story (owner:
  not now), no mouths (TASKS "Mouths": no format change needed), no recording UI or `audio` module.

## Repository and architecture
- Model: `story_script/domain/story_script.dart` (`Placement(role, at, facing)`, `Facing {left, right}`, `StageSide
  {left, right}`, `MediaRef`), `timeline_step.dart` (`SayStep.recording: MediaRef?` already in v1, `ScaleStep` 0.5–2,
  gestures), `backdrop.dart` (`ImageBackdrop`, `CanvasBackdrop`, `Pan.toward`, `Travel(tile, screens, toward, …)`),
  `script_limits.dart` (`maxCharacters = 4`), `script_validation.dart` (`ScriptIssueKind`).
- Storage: `stories/library/data/story_storage_codec.dart` (after plan 2), `schema/story.v1.schema.json`, fixtures
  `test/fixtures/stories/v1/`, `_migrate` stub ready for "v1 → v2" (codec comment). `say.recording` is already stored
  (nullable).
- Stage sets: `ScreenDirection {left, right, up, down}` exists in the stage set format, but the editor offers only
  left/right "until the M4 script format change" (`stage_sets/domain/stage_set.dart` ~line 77); the start
  `ScaleStep` is built in `stage_preview.dart` and `stage_set_show.dart`.
- Theater: `TimelineRunner`, `StagePort` (`beginScene`, `scroll`, `animate`, `wait`, captions), `TheaterImages`
  (`figure`, `drawing`), `FigureComponent`; the effect components from plan 3 in `theater/presentation/effects/`;
  `AudioPlayback` and `Clip` from plan 1.
- Stage set description codec (`stage_set_description_codec.dart`, v1, tags as `category:word` strings; review A10).

```mermaid
flowchart LR
  llm["LLM format prototype (changed, test/eval)"] --> script["StoryScript v2 model (changed, story_script)"]
  codec["storage codec v2 + migration v1→v2 (changed, stories/library)"] <--> script
  script --> resolve["resolveScreens (new, stories): ScreenRef → flat image, palette"]
  resolve --> validate["validateScript (changed)"]
  validate --> runner["TimelineRunner (changed): effects, transform, clips"]
  runner --> stage["StagePort (changed) → TheaterGame + effects (plan 3)"]
  runner --> clips["TheaterClips port (new) → AudioPlayback (plan 1)"]
  stagesets["stage set editor (changed): ways up/down, U22, U27"] -. "screens" .-> resolve
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Placement scale | `Placement.scale` (default 1.0, range 0.1–3, the stage set's range); `ScaleStep.factor` range widens to 0.1–3 (absolute to the base size, as today); a figure keeps its scene scale while entering, panning and travelling; `buildPreviewScript` and `buildStageSetShow` use placement scale instead of a start `ScaleStep` | Owner F2; replaces the M2 "starting size" workaround | owner |
| 2. Cast cap | `ScriptLimits.maxCharacters = 6` (a limit, checked by validation; the format holds any number) | Decision 4 | owner |
| 3. Stage effects | `StageEffectStep(kind, intensity, colour?, duration, lasting)` and `StageEffectEnd(kind?)` (or the effects spike's equivalent): kinds from `effects.md` (at least sparkle, night, day, light, rain, wind, clouds, snow); `colour` null = from the drawing; a lasting effect holds until the scene ends or a later step ends or replaces it. The exact fields follow the spike's parameter list; record any deviation | Effects spike | spike |
| 4. Figure effects | `FigureEffectStep(role, kind, strength, direction?, duration)` with the spike's kinds (bow, stretch, squash, tilt, shake, wobble, hop/jump, fall over, grow, shrink); anchored at the feet; existing `BounceStep`, `WiggleStep`, `SpinStep`, `FlipStep`, `ScaleStep` stay as they are (no rename in this bump) | Action effects v1; one bump | owner |
| 5. Ways up and down | `StageSide` stays for enter/exit; `Pan.toward` and `Travel.toward` become `StageDirection {left, right, up, down}`; v1 values map 1:1; the theater pans and scrolls along y; the stage set editor offers up and down | Decision 4, TASKS (3) | owner |
| 6. Transformations | `Placement.figure: FigureRef?` (the role's figure in this scene; null = the cast figure) and `TransformStep(role, to: FigureRef, look)` with a look from the spike's kinds (default sparkle); `ScriptedStory.figures` includes every scene and transform figure | Decision 5 (characters), F3 | owner |
| 7. Journeys (F1, F4) | `Travel.travellers: List<RoleId>`: these roles stay mid-stage, walking or hopping, while the backgrounds move; the scene's other placements arrive with the target backdrop; v1 travels migrate with every role on stage as a traveller (today's "roles keep their screen positions" kept for old stories). F4 needs no field: the writer and stories pick the travel tile (the way's tile, or a `GradientFill` of the start and end colours) | Owner's viewing | owner |
| 8. "As drawn" | `Facing.asDrawn`: a figure that hasn't moved shows its sprite as drawn (no turn); after a move the display rule of ADR-0012 applies | TASKS line "figure drawn from above"; the cheaper of the two options | TASKS |
| 9. Screen reference (B4) | `ScreenBackdrop(ScreenRef)` as a new `Backdrop` variant; `ScreenRef` is an opaque string (`story_script` never parses it; `stories` writes `<stageSetId>/<screenId>`). `stories` resolves before `validateScript` (`resolveScreens`, a pure function over a `ScreenResolver` port in the `library` part, implemented over `stage_sets`): a screen becomes `ImageBackdrop` of its current flat image (fixed figures painted in) plus its palette; live figures come from the story's own cast and placements. Edits: a story plays the screen as it is now. Unresolvable (deleted set or screen, import without snapshot): paper fill, and the later story editor offers to pick a screen. A `ScreenBackdrop` that reaches the theater unresolved plays paper. The resolved script is a play-time copy, **never stored**: the stored script keeps its `ScreenRef`s (architecture check) | Review B4; theater stays ignorant of stage sets | review, owner |
| 10. Edit and delete of used stage sets (rules) | Written into ADR-0022 now, built in plan 5: saving a stage set that stories use asks "Overwrite" (N stories play the change) or "Save as a new copy" (asks a new name; the copy is the saved edited version, the stories keep the original); deleting a used stage set or screen names the stories behind the parent gate, then proceeds, and those stories play paper (Decision 9) | Owner, 2026-12-18 | owner |
| 11. Recording reference | `MediaRef` is renamed `ClipRef` (Dart only; the stored key `say.recording` keeps its shape); `TheaterClips.clip(ClipRef) → Future<Clip?>` in `theater/domain`; the runner plays a line's clip through `AudioPlayback` when one resolves (timeout: its duration plus a margin), otherwise the voice; `TheaterScreen` takes an optional `TheaterClips` (default: none). Nothing provides clips yet; tested with a fake | ADR-0021, spike slicing | spike |
| 12. Texts | `Scene.stageWish: String?` (free text, kept, never played); stored limits in validation: title and role name 1,000, line text 2,000, stage wish 2,000 code points (asked limits stay in the LLM format) | Decision 8, TASKS "Per-field length limits" | owner |
| 13. Story metadata | `Story.sources: List<DrawingRef>` (the pictures it came from, for the story card in plan 5) and `Story.origin` (`ResourceOrigin {madeHere, imported, demo}` added to `resources`: its first user; drawings and audio follow at import) | Owner: "only the origin is recorded now"; one bump instead of two | spike, owner |
| 14. Palette for effects | `TheaterImages.palette(DrawingRef) → Future<List<int>?>` (main colours as ARGB, or null); `stories` implements it from `FigureCatalog.drawingMetadata` for image backdrops and from the plate's drawing for screens; every other implementer (the sample show's `lib/app/demo/demo_images.dart`, test fakes) returns null or its own colours. A changed public port of `theater`, decided here and recorded in ADR-0022 | Effects take the drawing's colours (plan 3) | spike |
| 15. Version and migration | Storage v2: `schema/story.v2.schema.json`, fixtures `test/fixtures/stories/v2/` (good and bad), `_migrate` v1 → v2: placements get `scale: 1.0`, `figure: null`; travels get `travellers` = the roles on stage at that point; directions unchanged; scenes `stageWish: null`; story `sources: []`, `origin: "madeHere"`. Every key written and required, as ADR-0006 rules | ADR-0006 | ADR |
| 16. A10, A14 | Stage set descriptions keep tags as `TagSet` (from `drawings`); `stage_set_description_codec` v2 migrates the string form on read; A14: the glossary and an ADR-0017 note say the scan's stage set title and setting are suggestions copied once | Owner placed them here | owner |
| 17. U22, U27 | After "Let the AI describe this stage set" → "Check the results", the editor opens scrolled to the described fields; the editor's "Add figures" filter names each drawing by its title (the AI's or the family's) with a readable thumbnail and leaves out drawings without figures | The editor is touched for ways up/down anyway | owner |

## Tasks
### T1 — `story_script` model and validation
- Decisions 1–8, 9 (the variant only), 11 (rename), 12; new `ScriptIssueKind`s (out-of-range scale, unknown effect
  kind, transform of an unknown role, traveller not on stage, text over its stored limit, …); `ScriptedStory.figures`.
- Paths: `lib/features/story_script/**`, `test/features/story_script/**`, every user of renamed or changed types.
- Check: `flutter test test/features/story_script`; analyze clean.

### T2 — Storage format v2
- Decisions 13, 15; codec, schema v2, fixtures, migration test over all v1 fixtures; `story_schema_test.dart` for both
  versions; `docs/modules/stories.md` "Storage format v2".
- Check: codec, schema and migration tests green.

### T3 — Theater
- Placement scale, vertical pan and travel, travellers, transform with its look, `asDrawn`, stage and figure effect
  steps through `StagePort` (one new method, e.g. `effect(step)`, or `animate` widened; record) onto plan 3's
  components, palette lookup, `TheaterClips` and the runner's clip branch (Decision 11).
- Paths: `lib/features/theater/**`, `test/features/theater/**`, `integration_test/` if a flow changes.
- Check: runner and flame tests per new step; the existing scene, travel and speaker-cue tests green.

### T4 — `stories`: screens, palette, stage set editor
- `resolveScreens` + `ScreenResolver` (Decision 9; `library` part, implemented over `stage_sets`), `TheaterImages.palette`
  (Decision 14) in `StageTheaterImages`, placement scale in `stage_preview.dart` and `stage_set_show.dart`, the editor's
  ways up and down (way sheet, path strip, try on stage), U22, U27 (Decision 17). If the `writing` or `sharing` part
  is needed for any file, create it with its barrel.
- Check: widget tests of the editor at phone and tablet sizes, portrait and landscape; the stage set integration tests
  in CI; boundary check 0.

### T5 — A10 and A14
- Decision 16; codec v2 with migration and tests; glossary and ADR-0017 note.

### T6 — LLM format prototype and developer player
- `test/eval/story_format.dart`: schema and mapping for scale, effects (kinds from the spike), transform with figure per
  scene, directions, travellers, screen references, `stageWish`; the dry-run tests; `story_player_bundle_test.dart`
  re-maps the committed raw answers (no requests) and writes v2 stories; the format needs that are now met disappear
  from the mapping report.
- Check: `flutter test test/eval/story_eval_dry_run_test.dart`; the developer player plays three re-mapped stories with
  effects on an Android emulator.

### T7 — Docs
- ADR-0022 "Story script format v2" (under ADR-0003; Decisions 1–15 with B4's rules and the owner's overwrite/copy
  rule), accepted; ADR-0006 amendment (v2), ADR-0021 note (`ClipRef`, `TheaterClips` built), ADR index;
  `docs/modules/story_script.md`, `stories.md`, `theater.md`; architecture §5 rows, §8 if needed, §12 terms (screen
  reference, traveller, stage effect, figure effect, as drawn); `TASKS.md`: the format change line and the two "Part
  of" lines ticked, "Action effects on whole figures v1" annotated (step built; macros and part fallbacks open), U22
  and U27 ticked; `docs/log.md`.
- Check: OKF validator conformant.

### T8 — Delivery
- The batch pipeline: branch `feat/script-format-change`, `/code-review` medium, PR, CI green, merge; no local iOS run
  unless a native file changes; next plan's branch `feat/story-store` with the `Done` line.

## Verification
All gates; migration of every v1 fixture; the schema test for v2; runtime evidence on an Android emulator through the
developer player and the stage set integration tests in CI (vertical way, placement scale); Android integration tests
in CI. Owner acceptance (pending in the PR): watching re-mapped stories with effects and a transformation on the phone.

## Authority
Repository edits as listed; local checks, simulators and emulators. No new dependency, no paid request. VCS writes as
the batch pipeline describes. A storage format bump with migration is decided here (CLAUDE.md allows it with schema,
fixtures and migration). Blocking questions: none.

## Review
Revision 1 — self-review; architecture check with `isaqb-software-architect` (planning mode) on the batch, findings
folded in; submitted for approval with the batch.

## Execution notes (nonbinding)
- Approved by the owner 2026-12-18 with the recommendations; plan 1 at revision 2 for role voices on every synthesized voice.
- Start 2026-12-19 on `feat/script-format-change` (from `origin/main` 2619bf2, with plan 3's two close-out notes
  commits); the worktree was clean (no foreign changes). Adapted to plans 1–3: the effect fields follow
  `docs/evaluations/effects.md` ("Parameters for the format change"); `TheaterClips` sits next to plan 1's
  `AudioPlayback`/`Clip`; the stage set parts are plan 2's `stories/stage_sets` and `stories/library`.
- T1 done: `story_script` v2 model and validation. Decisions taken: the story's mood and style are
  `StoryScript.mood` (`StoryMood`, default cheerful) and `StoryScript.style` (`StoryStyle`, default paper), because the
  theater gets only the script (effects.md: "per story, not per step"); `StageEffectStep(kind, target?, intensity,
  colour?, at?, direction?, duration?)` and `StageEffectEnd(kind?)` as the spike lists them (a step lasts a sparkle's
  burst or a lasting kind's 1 s fade-in, `stepDuration`; an end takes no time); `FigureEffectStep` and `TransformStep`
  are `GestureStep`s (one role, on stage, one child per role in a group), a figure effect's duration defaults to the
  kind's own length; `TransformLook {sparkle, spin, none}` (sparkle default; spin and none are the cheap alternatives
  from the spike's kinds); during a travel only the travellers are on stage (`travellerNotOnStage`, an arriving role
  entered during the travel is `roleAlreadyOnStage`); new issue kinds `textTooLong`, `travellerNotOnStage`,
  `effectTargetNotAllowed`; limits: scale 0.1–3, cast 6, lasting effect up to 60 s, texts 1,000/2,000/2,000 code
  points. `MediaRef` renamed `ClipRef`; `ScreenRef` and `ScreenBackdrop` added. `ResourceOrigin` added to `resources`.
- T2 done: storage format v2 (`storyFormatVersion = 2`), `schema/story.v2.schema.json` (v1 kept), the migration
  v1 → v2 (`_V1ToV2`, on a copy: `sources: []`, `origin: "madeHere"`, `mood: "cheerful"`, `style: "paper"`,
  `stageWish: null`, `scale: 1.0`, `figure: null`, `travellers` = the scene's placed roles, once each); it rejects at
  its path what only v2 knows in a v1 document (a v2 key, step type, backdrop type, `up`/`down`/`asDrawn`), as the v1
  decoder did. Fixtures: `test/fixtures/stories/v2/good` (the three v1 fixtures as migrated plus `every_feature.json`
  = `everyTypeStory()`), `v2/bad` (the v1 set in v2 shape plus five v2 defects), four new `v1/bad/v2_*` fixtures; v1's
  `newer_version.json` (a v1 story claiming version 2) now reads as a broken v2 document (`$.story.sources`). Tests:
  schema per version, round trip, migration of every v1 fixture to its v2 counterpart. `Story.sources` and
  `Story.origin` added. The stories.md section follows in T7.
- T3 done: `StagePort.effect(step)` (one new method for `StageEffectStep`/`StageEffectEnd`; a lasting kind's
  step takes its 1 s fade-in, a sparkle its burst, an end none), figure effects and transformations through
  `animate` (they are `GestureStep`s); `TheaterImages.palette`; `TheaterClips` + the runner's clip branch (resolve
  → `AudioPlayback.play` raced against the stage clock's `wait(duration + 1 s)`, stopped on timeout; no clip,
  an error or no playback → the voice); `TheaterScreen(clips:)` builds an `AudioPlayerPlayback` only with clips.
  `TheaterGame(mood:, style:)`; effects layers: `StageEffects.back` behind the figures, `front` above, ended at each
  scene change. Placement scale and figure kept per scene (an exit and a new entrance keep them); pans and travels
  along x or y; travellers walk in place during a travel, the other placements arrive with the target backdrop;
  `asDrawn` unturned until the first move (`drawnFacing` for flips and sides). Explicit figure-effect durations are
  exact (the mood's pace is undone). The theater barrel exports `TheaterClips` but not `Clip`/`ClipFormat` (they
  clash with Flutter's `Clip`; exported when something provides clips). Tests: `runner_effects_clips_test.dart`,
  `format_v2_stage_test.dart`, `sprite_turn_test.dart` (as drawn), travel tests with travellers.
- T4 done: `ScreenResolver` + `resolveScreens` (`library/domain/screen_resolution.dart`; a play-time copy, each
  screen asked once, unresolvable or failing → paper, palettes by flat image) and `StageSetScreenResolver`
  (`library/data`, over `StageSetLibrary` + `StageSetFlats` + `FigureCatalog`: the stored flat image, painted when
  its recipe changed; a plate's drawing's measured colours, a paper fill's own); screen references
  `<stageSetId>/<screenId>` (`screenRefOf`/`screenOfRef` in `stage_sets/domain/screen_refs.dart`, exported with
  `StageSetFlats` and `FlatId` from the stage_sets barrel). No caller plays stored stories yet: the store (plan 5)
  wires the resolver. "Try on stage" and "Play through" place figures at their scale (`placementScale`, no start
  `ScaleStep`, same start sizes); a travel's travellers are the roles that stood on the screen before. Ways go all
  four directions (`StageSetLimits.wayDirections`; the way sheet and the "Add scene" dialog already listed them);
  live figures share the painted range 0.1–3 (they no longer clamp to 0.5–2 when going live); the cast hint and
  cap say six. U22: `StageSetEditorScreen(showDescription:)` scrolls to the described fields after "Check the
  results". U27: the editor's drawing chips name a drawing by its title (else its date) with a 48 px thumbnail
  and leave out drawings without figures.
- T5 (A10) done: stage set descriptions keep their tags as a `TagSet` (`SceneFigureText`, `StageSetAnalysis`,
  `StageSetDescription`, `editDescription`); the description codec writes v2 (`{"words": {category: [...]},
  "extra": {...}}`) and reads v1's `category:word` list (a v1 row is rewritten as v2 on its next store); `TagSet`
  compares by its tags (`drawings`, for undo and equality). The stage_sets domain imports `TagSet` through the
  `drawings` barrel (`show TagSet`): the barrel has no domain-only entry and the boundary check allows it (decision:
  no new entry point for one type). Two older tests read up/down ways and the 0.1–3 range now (T4 follow-up).
- T5 (A14) done: ADR-0017 note "the stage set title and setting are suggestions" (copied once into a draft, never
  read back) and the glossary term "Suggested stage set title and setting".
- T6 done: the prototype's mapping writes format v2 (`test/eval/story_format.dart`): placement scale and the figure
  per scene, transform steps (an unknown target figure stays a spin and a need), stage effects by kind
  (`stageEffectOf`; thunder, rainbows and a shaking stage go into the scene's `stageWish` with the answer's wish),
  figure effects (`figureEffectOf`) and a sparkle on a role, ways up and down for pans, a journey's travellers (the
  roles that start the scene), the cap six, the story's mood. The request keeps its shape (decision: the recorded
  answers stay comparable) and gains a `mood` choice and the effect words in the instructions; screen references
  stay the writer's (the eval has no stage set library, so places still map to plates). The bundle test maps the
  recorded answers afresh (no request): 176 v2 stories (the committed v1 scripts: 178; two answers now cast a sixth
  role that acts off stage and are invalid, the cap of four had dropped it). Needs of these stories, v1 → v2:
  1,726 → 169 (left: a size when entering 126, a way in or out up or down 36, three sizes outside 0.1–3, four
  effects without a kind). The overlay keeps only the stage wishes. Developer player on an Android emulator
  (Pixel 7, API 37): `library-frog-c` (haiku, the frog turns into the princess), `room-goodnight-change` (haiku,
  stretch, night falls with moon and stars at the end; overlay wishes off for this check) and `meadow-dance-c`
  (glm, a dancer falls over, the stage sparkles before the last line) play as written; no errors in the log.
  The stage set integration test now goes down for its third screen and checks the placement scale.
- T7 done: ADR-0022 (accepted; decisions 1–15 as built, with the overwrite-or-copy rule), ADR-0006 amendment, ADR-0021
  and ADR-0017 notes, ADR index; module pages `story_script`, `stories` ("Storage format v2" with screen resolution,
  the description codec v2, the editor's U22/U27, ways in four directions, scale 0.1–3, cast six), `theater`
  ("Effects" wired in; clips, palettes, vertical pans and travels, travellers, as drawn), `resources`
  (`ResourceOrigin`); architecture §5 rows, §8 "Story format and stage sets", §9, glossary terms; `TASKS.md` (the
  format change line, both "Part of" lines, U22 and U27 ticked; "Action effects", the story card's sources and the
  per-field limits annotated; a new line for the two format needs left: an entering role's size and enter/exit up
  or down); the effects evaluation's "How to watch" note; `docs/log.md`. OKF validator: conformant (the 2 known
  warnings).
- T8 checks (2026-12-19): format clean, `flutter analyze` clean, `flutter test` 2,118 passed (3 skipped: the opt-in
  evals), boundary check 0, SPDX 0, licences OK, `build_runner` output current, OKF conformant. Android emulators
  (Pixel 7 phone and Pixel Tablet, API 37): `wide_stage_sets_test` (way down, placement scale), `stage_preview_test`,
  `stage_set_drafts_test`, `stage_sets_from_image_test`, `sample_show_test`, `speaker_cues_test` all passed on both
  (on the phone `sample_show` and `wide_stage_sets` again after the review fixes). No local iOS run: no native file
  changed (Dart only). `/code-review` medium on the branch: 4 findings, all confirmed and fixed with tests: the
  sample show's fox didn't travel along (no `travellers`), a play-through's extras didn't travel into screen 2, a
  role carried across a pan kept its old figure (a placement's figure or the cast figure after a transformation),
  and a transformation dropped a kept pose and a walk in place; with the pan fix a kept pose now also ends at a pan
  (it lasts until the scene end).
- Push intent: `git push -u origin feat/script-format-change`, then the PR "feat: story script format v2" with the
  body from pr-summary.
- Pushed `feat/script-format-change` (head 6f000e6c2c19be37ef3ebf0c3b9cb7f2238236ec, upstream set); PR #110
  https://github.com/AlSherif/kritzel-theater/pull/110; runs: CI 50462461872, Platform 50462461879, CLA 50462461858
  (completed). Waiting for CI; then merge, cleanup and the `Done` line on `feat/story-store`.
- CI green at head 6f000e6 (checks, platform, the six Android shards, android-build, cla); `android-test (tablet 3/3)`
  passed after one rerun (the first attempt failed before any test: Maven Central answered 429 while Gradle
  configured `:audioplayers_android`, infrastructure). PR #110 merged with a merge commit as
  5f47704e5dea472cfc45b7a1c158b31ae2cc986a.
- Done: merged as PR #110 (5f47704), 2026-12-19; ready for plan 5 (story-store) on `feat/story-store`. Not to be resumed.
