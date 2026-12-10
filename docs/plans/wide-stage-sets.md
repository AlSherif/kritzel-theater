---
type: Plan
title: "Wide stage sets: a row of screens with repeating tiles, and a play-through preview"
description: A stage set becomes an ordered row of up to three screens (each the size of the stage) with an optional repeating tile on the way into a screen; the editor adds, orders and deletes screens and tiles; a play-through walks the screens as scenes joined by Pan transitions, a tile becoming the next scene's Travel, and the same figure placed on two screens glides across. Uses the script as it is (Pan, Travel) and the stage set format v1 from plan stage-sets, so no format change.
tags: [plan, stories, stage-sets, story-script, pan, travel, preview, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:00:00Z }
contract_version: 3
plan_id: wide-stage-sets
revision: 1
mode: detailed
baseline: 303046d
---
# Wide stage sets

Ticket: none. TASKS.md, M2.6: "Wide stage sets". Owner decision 2026-12-10 (FIRST_DRAFT.md, "Library and stage sets",
item 5). Architecture: ADR-0015 (`docs/architecture/adr/0015-role-free-figures-and-stage-sets.md`) items 3 and 5. Batch
plan 6 of 7, after [stage-set-from-image](stage-set-from-image.md). Mode **detailed**: it maps a new user-facing
structure onto the script's scene transitions and must stay within the script rules without a format change.

## Outcome and scope
- **Outcome:** in the stage set editor the family adds screens (up to three), orders and deletes them, and between
  two screens optionally sets a **repeating tile** (a figure, usually a background plate, or a paper fill, repeated
  1 to 8 times) that scrolls by on the way into the next screen. Every screen is edited like the single screen today.
  **"Play through"** (editor, Stage sets tab, try on stage with a stage set) shows the screens one after another:
  the curtain opens on the first, the camera pans to each next one (through the tile, if set); a figure placed on two
  screens glides across with the pan, other figures stay with their screen.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the screen strip and of a pan in the
  play-through.
- **Non-goals:** a free, fluid camera (later), more than three screens (Q8, open question to the owner), stories
  (M4), any script or storage format change.

## Repository and architecture
- `story_script/domain/backdrop.dart` (verified at the baseline): `Pan(toward, duration)` — "roles on stage at the end
  of the previous scene that are also in the new scene's `onStage` stay visible and glide to their new placement;
  other old roles leave with the old view, other new roles arrive with the new view; not allowed on the first scene; a
  pan into a scene with a travel pans to the travel's tile"; `Travel(tile: Backdrop, screens, toward, duration,
  during)` — "the scene opens on `tile`; the backdrop scrolls through `screens` repeats and stops on the scene's own
  backdrop; roles keep their screen positions". `ScriptLimits`: `maxScenes = 3`, `maxCharacters = 4`,
  `maxTravelScreens = 8`, `maxTravelDuration = 30 s`, `maxLength = 90 s`.
- `stories` (after plans 3 and 5): `StageSet.screens` (format v1 already holds several screens and `travelIn`),
  `StageSetLimits.maxScreens = 3`, `StageSetFlats` (slots `screen` and `tile`), `buildStageSetShow` (one scene so far),
  `StageSetEditorScreen`, `StageSetsTab`, `TryOnStageScreen`.

### Behavior (binding)
- **Mapping to the script** (`stories/domain/stage_set_show.dart`): screen *k* → scene *k* with
  `ImageBackdrop(flat of screen k)`; scene 1 enters with `Curtain`, scene *k > 1* with `Pan(toward: StageSide.right)`;
  a screen's `travelIn` → that scene's `Travel(tile: ImageBackdrop(tile flat), screens: repeats, toward:
  StageSide.right)`; each scene's `onStage` = the live figures placed on that screen.
- **One figure, one role:** live placed figures with the same `FigureRef` on several screens are one cast member
  (its first appearance decides its place in the cast order); that is what makes it glide across a pan. A fixed silent
  placement is flattened on its screen even if the same figure is live elsewhere. Cast order and the four-member cap
  (with extras) count distinct live figures over all screens; overflow is painted still into each screen's preview
  flat (plan 3's rule).
- **Play-through timeline:** scene 1 opens with the narrator's opening line; on every screen each live figure's first
  appearance says hello (makes sounds) or wiggles; actors and movable figures bounce; each later scene starts with
  the narrator's "On we go!" (new string) so no scene is empty; the last scene ends with the ending line and the
  actors' and movable figures' exits. The script must validate (`validateScript`): ≤ 3 scenes, ≤ 90 s estimated
  length; if the estimate would exceed the cap, greetings on later screens become wiggles.
- **Tiles:** `StageTravel.tile` is a `PaperScreenBase` or a `PlateScreenBase` (any figure may be chosen; it is shown
  contained and centred on paper like a plate base, no placed figures); its flat is the slot `tile` of the screen it
  leads into; repeats 1..8; only from the second screen on (format rule from plan 3).
- **Editor:** a screen strip (thumbnails in order, the current one highlighted; "Add screen" up to three, starting as
  a copy of the current screen's base without figures; move left/right; delete with a confirmation, not the last one);
  between two thumbnails a "way" chip: none, or a tile (pick a figure or paper fill, repeats stepper 1–8). Phone
  portrait: the strip scrolls horizontally above the panel; tablet or landscape: the strip sits under the canvas.
- **Tab and try on stage:** a multi-screen stage set's tile shows its first screen with a "3 screens" badge; "Play
  through" plays all screens; try on stage with a multi-screen stage set plays the play-through, extra figures entering
  on the first screen.

### Diagram
```mermaid
flowchart LR
  s1["screen 1 → scene 1 (Curtain)"] -- "Pan right (same figure glides)" --> s2["screen 2 → scene 2"]
  s2 -- "Pan right to the tile" --> t["tile flat → Travel(repeats)"]
  t -- "stops on" --> s3["screen 3 → scene 3"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Format | none changed (script) and stage set format v1 as planned in plan 3 | `Pan` and `Travel` already express it; v1 was designed with screens and `travelIn` | owner item 5, repo |
| Screens per stage set | at most 3 | one show (Q8: ≤ 3 scenes) can visit every screen (open question) | Q8, planner |
| Moving between screens | the same figure placed on two screens glides | uses `Pan`'s carry-over as it is; no hidden rules | repo, planner |
| Pan direction | always toward the right | the row reads left to right; a free camera comes later | owner item 5, planner |
| Empty later scenes | narrator's "On we go!" | a scene needs a step; short and neutral | planner |

## Tasks
### T1 — Show builder for several screens
- Paths: `lib/features/stories/domain/{stage_set_show.dart, stage_set_flats.dart}`, `stage_set.dart` (limits only if
  needed).
- Tests: two and three screens (transitions, `onStage`, travel from a tile, carry-over by figure, fixed flattened
  where silent), cast cap and overflow over screens, length cap fallback, every built script validates.

### T2 — Editor, tab, try on stage
- Paths: `lib/features/stories/presentation/{stage_set_editor_screen.dart, stage_set_canvas.dart, stage_sets_tab.dart,
  try_on_stage_screen.dart}`, new widgets for the strip and the tile chip, `lib/core/l10n/app_{en,de}.arb`.
- Tests (four sizes): add, move, delete screens (not the last), tile chip with repeats, save and reload, badge, play
  through.
- Integration: `integration_test/wide_stage_sets_test.dart` (new): two screens from two scanned drawings' plates, the
  same figure on both, a tile between them, play through; `TheaterProbe` sees the pan and the travel and the figure on
  both scenes; screenshots `wide-stage-set-editor-<locale>`, `wide-stage-set-pan-<locale>`.

### T3 — Docs
- `docs/modules/stories.md` (screens, tiles, play-through mapping), `docs/architecture/architecture.md` §12 (Screen,
  Travel wording), `docs/log.md`, `TASKS.md` (tick). `document-with-okf` impact check.

### T4 — Delivery
Branch `feat/wide-stage-sets`. CLAUDE.md batch pipeline; close-out onto `docs/learned-inpainting`.

## Verification
- Local gates from CLAUDE.md "Build & test".
- CI: `checks`; `platform` Android phone + tablet; iOS nightly (pending in the PR).
- Manual (owner, pending): a three-screen stage set with a tile played through on a phone and a tablet.

## Authority
Edits to the paths in T1–T3, adjacent tests and l10n; the checks above. Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/wide-stage-sets`. No dependency changes; no script or
storage format change is expected (if one turns out to be needed, it is a storage format bump with JSON Schema,
fixtures and migration per CLAUDE.md, decided and recorded by the executing session as the batch pipeline allows);
no force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
