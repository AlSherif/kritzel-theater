---
type: Plan
title: "Wide stage sets: a path of up to six screens, looping segments, and a play-through"
description: A stage set becomes a path of up to six screens (each the size of the stage); every way from one screen to the next goes left, right, up or down and may pass a looping segment of one to three tiles that keeps scrolling for a while; the editor adds, orders and deletes screens and sets each way; a play-through walks the screens as scenes joined by Pan in the way's direction, a loop becoming the next scene's Travel, and the same figure placed on two screens glides across. Uses the script as extended by plan script-directions-and-loops and the stage set format v1 from plan stage-sets.
tags: [plan, stories, stage-sets, story-script, pan, travel, preview, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:30:00Z }
contract_version: 3
plan_id: wide-stage-sets
revision: 1
mode: detailed
baseline: 303046d
---
# Wide stage sets

Ticket: none. TASKS.md, M2.6: "Wide stage sets". Owner decisions 2026-12-10 (FIRST_DRAFT.md, "Library and stage sets",
item 5 and "Owner answers"). Architecture: ADR-0015 (`docs/architecture/adr/0015-role-free-figures-and-stage-sets.md`)
items 3 and 5. Batch plan 7 of 8, after [script-directions-and-loops](script-directions-and-loops.md) (up/down,
segments, six scenes). Mode **detailed**: it maps a new user-facing structure onto the script's scene transitions and
must stay within the script rules.

## Outcome and scope
- **Outcome:** in the stage set editor the family builds a **path of screens** (up to six): each new screen is reached
  from the previous one by a **way** that goes **left, right, up or down**, so a stage set can run as a row, a
  column or a winding path (the castle at the bottom, the tower above it, the dragon's cave to the right). A way may
  pass a **loop**: one to three tiles (figures, usually background plates, or paper fills) that keep scrolling for 1
  to 8 screens before the next screen stops in view. Every screen is edited like the single screen today. **"Play
  through"** (editor, Stage sets tab, try on stage) shows the screens in path order: the curtain opens on the first,
  the camera pans along each way (through its loop, if set); a figure placed on two screens glides across, other
  figures stay with their screen.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the path strip and of a vertical pan.
- **Non-goals:** a free, fluid camera; branching paths; stories (M4); further format changes.

## Repository and architecture
- After [script-directions-and-loops](script-directions-and-loops.md): `Pan(toward: StageDirection)`,
  `Travel(tiles: 1..3, screens: 1..8, toward: StageDirection)`, `ScriptLimits.maxScenes = 6`, `maxCharacters = 4`,
  `maxLength = 90 s`, `maxTravelDuration = 30 s`. `Pan` carries roles present in both scenes' stage across; a pan into
  a scene with a travel pans to the travel's first tile.
- After plans 3 and 5 (`stories`): `StageSet.screens` (1..6), `StageScreen.way: ScreenWay?` (`toward:
  ScreenDirection`, `loop: List<ScreenBase>` 0..3, `loopScreens` 0 or 1..8; the format v1 already holds all of it),
  `StageSetFlats` (slots `screen`, `tile-0..2`), `buildStageSetShow` (one scene so far), `StageSetEditorScreen`,
  `StageSetsTab`, `TryOnStageScreen`.

### Behavior (binding)
- **Path, not grid:** the screens are an ordered list; each way names only the direction from the previous screen.
  Screens never need to fit a grid (going right then left reaches a new screen, not the first one).
- **Mapping to the script** (`stories/domain/stage_set_show.dart`): screen *k* → scene *k* with
  `ImageBackdrop(flat of screen k)`; scene 1 enters with `Curtain`; scene *k > 1* with `Pan(toward: <way.toward as
  StageDirection>)`; a way with a loop → that scene's `Travel(tiles: [flats of the loop's tiles], screens:
  loopScreens, toward: way.toward)`; each scene's `onStage` = the live figures placed on that screen.
- **One figure, one role:** live placed figures with the same `FigureRef` on several screens are one cast member (the
  first appearance decides its place in the cast order); that makes it glide across a pan. A fixed silent placement is
  flattened on its screen even if the same figure is live elsewhere. The four-member cap (with extras) counts
  distinct live figures over all screens; overflow is painted still into each screen's preview flat (owner,
  2026-12-10: no limit in the editor, a hint above four; M4 raises the cap).
- **Play-through timeline:** scene 1 opens with the narrator's opening line; each live figure's first appearance says
  hello (makes sounds) or wiggles; actors and movable figures bounce; each later scene starts with the narrator's "On
  we go!" (new string); the last scene ends with the ending line and the actors' and movable figures' exits. Every
  built script must validate: ≤ 6 scenes, ≤ 90 s estimated length (if the estimate would exceed it, greetings after
  the first screen become wiggles, then loops are shortened to fit `maxTravelDuration` and the length).
- **Loop tiles:** each is a `PaperScreenBase` or a `PlateScreenBase` (any figure, shown contained and centred on paper,
  no placed figures); flats in the slots `tile-0..2` of the screen the way leads into.
- **Editor:** a path strip (thumbnails in order with an arrow between each pair showing the way's direction; the
  current screen highlighted; "Add screen" up to six, choosing its direction with four big arrow buttons and starting
  with the current screen's base; move earlier/later; delete with a confirmation, not the last one); tapping an arrow
  opens the way: direction, loop on/off, up to three tiles (pick a figure or a paper fill), screens stepper 1–8. Phone
  portrait: the strip scrolls horizontally above the panel; tablet or landscape: under the canvas.
- **Tab and try on stage:** a stage set with several screens shows its first screen with a "N screens" badge; "Play
  through" plays all; try on stage with such a stage set plays the play-through, extra figures entering on the first
  screen.

### Diagram
```mermaid
flowchart LR
  s1["screen 1 → scene 1 (Curtain)"] -- "way right: Pan right" --> s2["screen 2 → scene 2"]
  s2 -- "way up with loop: Pan up to tile A" --> loop["Travel up: tiles A, B repeating"]
  loop -- "stops on" --> s3["screen 3 → scene 3"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Screens per stage set | up to 6 | the owner's number; Q8 raised to six scenes in the previous plan | owner 2026-12-10 |
| Arrangement | a path: each way goes left, right, up or down | covers a row, a column and winding sets with one rule; a fixed row or column per set can't climb a tower and walk on; a grid adds placement rules nobody asked for | owner 2026-12-10 (vertical movement), orchestrator's lean, planner |
| Looping "set of screens" | a loop of 1–3 tiles on a way → `Travel.tiles` | the owner's "set of screens which just keeps scrolling"; almost free once the script cycles tiles | owner 2026-12-10, planner |
| Moving between screens | the same figure placed on two screens glides | uses `Pan`'s carry-over as it is | repo, planner |
| Cast cap | no editor limit, hint above four, first four cast | M4 raises `maxCharacters` with its script format change | owner 2026-12-10 |
| Empty later scenes | narrator's "On we go!" | a scene needs a step; short and neutral | planner |

## Tasks
### T1 — Show builder for a path of screens
- Paths: `lib/features/stories/domain/{stage_set_show.dart, stage_set_flats.dart}`, `stage_set.dart` (helpers only).
- Tests: two to six screens in all four directions (transitions, `onStage`, travel from a loop with one and three
  tiles, carry-over by figure, fixed flattened where silent), cast cap and overflow over screens, length fallbacks,
  every built script validates.

### T2 — Editor, tab, try on stage
- Paths: `lib/features/stories/presentation/{stage_set_editor_screen.dart, stage_set_canvas.dart, stage_sets_tab.dart,
  try_on_stage_screen.dart}`, new widgets for the path strip and the way sheet, `lib/core/l10n/app_{en,de}.arb`.
- Tests (phone and tablet, portrait and landscape): add screens in each direction up to six, move, delete (not the
  last), way sheet with loop tiles and screens, save and reload, badge, play through.
- Integration: `integration_test/wide_stage_sets_test.dart` (new): three screens from scanned drawings' plates (right,
  then up with a two-tile loop), the same figure on the first two, play through; `TheaterProbe` sees a horizontal pan,
  a vertical pan, the travel and the figure in both scenes; screenshots `wide-stage-set-editor-<locale>`,
  `wide-stage-set-pan-up-<locale>`.

### T3 — Docs
- `docs/modules/stories.md` (path of screens, ways, loops, play-through mapping), `docs/architecture/architecture.md`
  §12 (Screen, Way), `docs/log.md`, `TASKS.md` (tick). `document-with-okf` impact check.

### T4 — Delivery
Branch `feat/wide-stage-sets`. CLAUDE.md batch pipeline; close-out onto `docs/hole-filling-spike`.

## Verification
- Local gates from CLAUDE.md "Build & test".
- CI: `checks`; `platform` Android phone + tablet; iOS nightly (pending in the PR).
- Manual (owner, pending): a six-screen stage set with a vertical climb and a loop, played through on a phone and a
  tablet.

## Authority
Edits to the paths in T1–T3, adjacent tests and l10n; the checks above. Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/wide-stage-sets`. No dependency changes; no script or
storage format change is expected (the previous plan made it; if another one turns out to be needed, it is a storage
format bump with JSON Schema, fixtures and migration per CLAUDE.md, decided and recorded by the executing session as
the batch pipeline allows); no force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
