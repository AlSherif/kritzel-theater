---
type: Plan
title: "Wide stage sets: up to six screens on a horizontal path, one repeating tile, and a play-through"
description: A stage set gets up to six screens (each the size of the stage) on a horizontal path; every way from one screen to the next goes left or right and may pass one repeating tile that keeps scrolling for a while; the editor adds, orders and deletes screens and sets each way; a play-through walks the screens as scenes joined by Pan, a repeating tile becoming the next scene's Travel, and the same figure placed on two screens glides across. The script's scene cap goes from three to six (a limit, no format change); up, down and multi-tile loops wait for the M4 script format change. Last plan of the M2.6 batch.
tags: [plan, stories, stage-sets, story-script, pan, travel, preview, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-11T00:30:00Z }
contract_version: 3
plan_id: wide-stage-sets
revision: 1
mode: detailed
baseline: 303046d
---
# Wide stage sets

Ticket: none. TASKS.md, M2.6: "Wide stage sets". Owner decisions 2026-12-10 (FIRST_DRAFT.md, "Library and stage sets",
item 5, "Owner answers" and "Trimmed batch"). Architecture: ADR-0015
(`docs/architecture/adr/0015-role-free-figures-and-stage-sets.md`) items 3 and 5. Batch plan 6 of 6, the last of the
M2.6 batch, after [stage-set-from-image](stage-set-from-image.md). Mode **detailed**: it maps a new user-facing
structure onto the script's scene transitions, must stay within the script rules and changes a script limit.

## Outcome and scope
- **Outcome:** in the stage set editor the family builds a **row of screens** (up to six): each new screen is reached
  from the previous one by a **way** that goes **left or right** (the castle, then the forest to the right, then the
  dragon's cave further right). A way may pass a **repeating tile** (a figure, usually a background plate, or a paper
  fill) that keeps scrolling for 1 to 8 screens before the next screen stops in view. Every screen is edited like the
  single screen today. **"Play through"** (editor, Stage sets tab, try on stage) shows the screens in path order: the
  curtain opens on the first, the camera pans along each way (through its repeating tile, if set); a figure placed on
  two screens glides across, other figures stay with their screen.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the path strip and of a pan between two
  screens.
- **Non-goals:** **no script or storage format change** (trimmed batch, owner 2026-12-10); ways up and down and loops
  of several tiles (M4 script format change, TASKS.md M4; the stage-set format v1 already holds them, so M4 only widens
  `StageSetLimits`); a free, fluid camera; branching paths; stories (M4).

## Repository and architecture
- **Script today (baseline 303046d, unchanged by plans 1–5):** `Pan(toward: StageSide)` and `Travel(tile, screens,
  toward: StageSide, duration, during)` with `StageSide {left, right}` (`story_script/domain/backdrop.dart`);
  `ScriptLimits.maxScenes = 3`, `maxCharacters = 4`, `maxTravelScreens = 8`, 90 s maximum length
  (`script_limits.dart`), checked by `validateScript` (`tooManyScenes`). `Pan` carries roles present in both scenes'
  stage across; a pan into a scene with a travel pans to the travel's tile. The theater builds a travel's views by
  index and pans along x only, so a horizontal path needs no theater change.
- **Scene cap:** `maxScenes` appears only in `script_limits.dart`, the validation (`script_validation.dart`, the
  `tooManyScenes` doc comment), `test/features/story_script/script_validation_test.dart` ("more than three scenes or
  four characters break the caps", which builds four scenes; the scene-level test excludes `tooManyScenes` and keeps
  passing) and `docs/modules/story_script.md` ("1–3 scenes"). The JSON Schema `story.v1.schema.json` has no
  `maxItems` on scenes, and the storage codec checks shape only (ADR-0006), so raising the cap changes no format.
- **After plans 3 and 5 (`stories`):** `StageSet.screens` (1..6), `StageScreen.way: ScreenWay?` (`toward:
  ScreenDirection`, `loop: List<ScreenBase>`, `loopScreens` 0 or 1..8; format v1 holds directions up and down and up to
  three tiles, `StageSetLimits` allows `left`/`right` and at most one tile), `StageSetFlats` (slots `screen`,
  `tile-0..2`), `buildStageSetShow` (one scene so far), `StageSetEditorScreen`, `StageSetsTab`, `TryOnStageScreen`.

### Behavior (binding)
- **Scene cap 3 → 6** (owner, 2026-12-10, Q8 changed): `ScriptLimits.maxScenes = 6`; the 90 s length, the cast cap of
  four and every other limit stay. A limit, not a format change: stored stories and `.story` files keep format v1.
- **Path, not grid:** the screens are an ordered list; each way names only the direction from the previous screen.
  Going right then left reaches a new screen, not the first one.
- **Mapping to the script** (`stories/domain/stage_set_show.dart`): screen *k* → scene *k* with
  `ImageBackdrop(flat of screen k)`; scene 1 enters with `Curtain`; scene *k > 1* with `Pan(toward: <way.toward as
  StageSide>)`; a way with a tile → that scene's `Travel(tile: <flat of the tile>, screens: loopScreens, toward:
  way.toward)`; each scene's `onStage` = the live figures placed on that screen. A way `up` or `down` or with more than
  one tile can't occur (the limits reject it); the mapping asserts it.
- **One figure, one role:** live placed figures with the same `FigureRef` on several screens are one cast member (the
  first appearance decides its place in the cast order); that makes it glide across a pan. A fixed silent placement is
  flattened on its screen even if the same figure is live elsewhere. The four-member cap counts distinct live figures
  over all screens; overflow is painted still into each screen's preview flat (owner, 2026-12-10: no limit in the
  editor, a hint above four; M4 raises the cap).
- **Play-through timeline:** scene 1 opens with the narrator's opening line; each live figure's first appearance says
  hello (makes sounds) or wiggles; actors and movable figures bounce; each later scene starts with the narrator's "On
  we go!" (new string); the last scene ends with the ending line and the actors' and movable figures' exits. Every
  built script must validate: ≤ 6 scenes, ≤ 90 s estimated length (if the estimate would exceed it, greetings after
  the first screen become wiggles, then repeating tiles are shortened to fit `maxTravelDuration` and the length).
- **Repeating tile:** a `PaperScreenBase` or a `PlateScreenBase` (any figure, shown contained and centred on paper,
  no placed figures); its flat in slot `tile-0` of the screen the way leads into.
- **Editor:** a path strip (thumbnails in order with an arrow between each pair showing the way's direction; the
  current screen highlighted; "Add screen" up to six, choosing left or right with two big arrow buttons and starting
  with the current screen's base; move earlier/later; delete with a confirmation, not the last one); tapping an arrow
  opens the way: direction (left, right), repeating tile on/off, the tile (pick a figure or a paper fill), screens
  stepper 1–8. Phone portrait: the strip scrolls horizontally above the panel; tablet or landscape: under the canvas.
  The way sheet is built so M4 can add the up/down arrows and further tiles without a redesign.
- **Tab and try on stage:** a stage set with several screens shows its first screen with a "N screens" badge; "Play
  through" plays all; try on stage with such a stage set plays the play-through, extra figures entering on the first
  screen.

### Diagram
```mermaid
flowchart LR
  s1["screen 1 → scene 1 (Curtain)"] -- "way right: Pan right" --> s2["screen 2 → scene 2"]
  s2 -- "way right with a tile: Pan right to tile A" --> loop["Travel right: tile A repeating"]
  loop -- "stops on" --> s3["screen 3 → scene 3"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Scope | no script or storage format change; up, down and multi-tile loops in the M4 script format change | the core promise (photo → AI story → show) has never run end to end; one format bump in M4 instead of two | owner 2026-12-10 (trimmed batch) |
| Screens per stage set | up to 6, `maxScenes` 3 → 6 here | the owner's number; a limit, not a format change (no schema `maxItems`, structural codec) | owner 2026-12-10 |
| Arrangement | a horizontal path: each way goes left or right | the script pans and travels left or right only; the format already names up and down for M4 | owner 2026-12-10 (trimmed batch), planner |
| Stage-set format | v1 keeps the general way (up/down, up to three tiles); limits allow left/right and one tile | M4 widens two constants instead of bumping the stage-set format; a stored value outside the limits reads as an error until then | planner (orchestrator's option) |
| Repeating "set of screens" | one tile on a way → `Travel.tile` | the owner's "keeps scrolling, repeating itself"; several tiles need `Travel.tiles` (M4) | owner 2026-12-10 |
| Moving between screens | the same figure placed on two screens glides | uses `Pan`'s carry-over as it is | repo, planner |
| Cast cap | no editor limit, hint above four, first four cast | M4 raises `maxCharacters` with its script format change | owner 2026-12-10 |
| Empty later scenes | narrator's "On we go!" | a scene needs a step; short and neutral | planner |

## Tasks
### T1 — Scene cap
- Paths: `lib/features/story_script/domain/script_limits.dart` (`maxScenes = 6`), `script_validation.dart` (doc
  comment only), `test/features/story_script/script_validation_test.dart` (the cap test builds seven scenes and stays
  within 90 s, e.g. shorter lines, so it still expects exactly `tooManyScenes` and `tooManyCharacters`; a new test: six
  scenes validate), `docs/modules/story_script.md` ("1–6 scenes"; Q8 changed 2026-12-10).
- Check: `flutter test test/features/story_script` and the stories codec tests (fixtures unchanged).

### T2 — Show builder for a path of screens
- Paths: `lib/features/stories/domain/{stage_set_show.dart, stage_set_flats.dart}`, `stage_set.dart` (helpers only).
- Tests: two to six screens going left and right (transitions, `onStage`, a travel from a one-tile way, carry-over by
  figure, fixed flattened where silent), cast cap and overflow over screens, length fallbacks, every built script
  validates; `StageSetLimits` rejects `up`, `down` and a second tile (from plan 3, checked again here).

### T3 — Editor, tab, try on stage
- Paths: `lib/features/stories/presentation/{stage_set_editor_screen.dart, stage_set_canvas.dart, stage_sets_tab.dart,
  try_on_stage_screen.dart}`, new widgets for the path strip and the way sheet, `lib/core/l10n/app_{en,de}.arb`.
- Tests (phone and tablet, portrait and landscape): add screens left and right up to six, move, delete (not the
  last), way sheet with a tile and screens, save and reload, badge, play through.
- Integration: `integration_test/wide_stage_sets_test.dart` (new): three screens from scanned drawings' plates (right,
  then right with a repeating tile), the same figure on the first two, play through; `TheaterProbe` sees the pan, the
  travel and the figure in both scenes; screenshots `wide-stage-set-editor-<locale>`, `wide-stage-set-pan-<locale>`.

### T4 — Docs
- `docs/modules/stories.md` (path of screens, ways, repeating tile, play-through mapping, the limits until M4),
  `docs/architecture/architecture.md` §12 (Screen, Way), `docs/log.md`, `TASKS.md` (tick). `document-with-okf` impact
  check.

### T5 — Delivery (last plan of the batch)
Branch `feat/wide-stage-sets`. CLAUDE.md batch pipeline; as the last plan, close out onto a local
`docs/close-m2.6-batch` branch (not pushed; the owner lands it), with the CLAUDE.md batch paragraph saying the M2.6
batch is done (PR numbers).

## Verification
- Local gates from CLAUDE.md "Build & test".
- CI: `checks`; `platform` Android phone + tablet; iOS nightly (pending in the PR).
- Manual (owner, pending): a six-screen stage set with a repeating tile, played through on a phone and a tablet.

## Authority
Edits to the paths in T1–T4, adjacent tests and l10n; the checks above. Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/wide-stage-sets`, plus the local close-out branch
`docs/close-m2.6-batch`. No dependency changes; **no script or storage format change** (owner, trimmed batch): if one
turns out to be needed, stop and report instead of making it; no force push, no push to `main`, no repo settings.
Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
