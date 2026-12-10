---
type: Plan
title: "Orientation model: view and heading replace left/right, the theater turns figures by view"
description: ADR-0012 and its implementation - a figure stores its view (side, top, front, none) and the heading it is drawn pointing at, replacing FigureFacing left/right (drift schema v3 with migration side 0°/180°); the theater learns the orientation through its image port and turns a figure towards its motion by view (mirror, rotate or not at all); the script's Facing keeps its format and now means the direction a figure looks on stage.
tags: [plan, drawings, theater, stories, figure-model, adr, migration, m2.5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T10:00:00Z }
contract_version: 3
plan_id: figure-orientation
revision: 1
mode: detailed
baseline: df69b84
---
# Orientation model: view and heading replace left/right

Ticket: none. TASKS.md, M2.5: "ADR + plan: orientation model"; replaces the facing half of the M2 follow-up "Theater:
a cast member's starting size … and figures drawn facing left" (the starting size stays in TASKS: it needs a script
format change). Owner request 2026-12-09 (FIRST_DRAFT.md, "Owner feedback after the M2 batch", item 1). Batch plan 5
of 8 (after [figure-roles](figure-roles.md), which introduced the drift migration tooling). Mode **detailed**: a
persisted schema change, a changed theater port used by `stories` and `lib/app`, a changed meaning of a script field,
and stage behaviour on every move.

## Outcome and scope
- **Outcome:** the family says how a figure is drawn: from the side (looking left or right), from above (pointing in
  one of eight directions), from the front, or without a direction. On stage a side figure mirrors to look where it
  walks, a top-view figure (a boat, a spaceship) rotates to point where it moves, a front or undirected figure doesn't
  turn. Figures drawn looking left now walk the right way.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of a top-view figure turning in the PR.
- **Non-goals:** no AI orientation (M3 fills the same fields), no per-story override, no starting size in `Placement`,
  no movable parts (M6), no change to the storage format or the LLM format.

## Repository and architecture
- `drawings`: `FigureFacing {left, right}` on `Figure.facing`, `FigureDraft.facing`, `LayoutItem.facing` (the look
  wanted on stage), `SetupFigure.facing`; stored as `figures.facing` and in layout items JSON (`row_codec.dart`);
  set in `roles_panel.dart` (left/right toggle); composer shows `flipped: item.facing != figure.facing`.
- `stories/presentation/preview_backdrops.dart`: `stageFacing(drawn, wanted)` compensates for sprites drawn looking
  left, because the theater assumes every sprite looks right (`TheaterImages.figure` doc: "facing right").
- `theater`: `TheaterImages` port (`figure(FigureRef) → bytes`, `drawing(DrawingRef) → bytes`), implemented by
  `stories/presentation/library_theater_images.dart` and `lib/app/demo` (`DemoImages`); `FigureComponent` mirrors via
  the turn layer (`_turn.scale.x`), `walkTo` faces the walking direction by x, wiggle/spin reset `_turn.angle` to 0;
  `BackdropComponent` mirrors items facing left.
- `story_script`: `Facing {left, right}` on `Placement` and `BackdropItem`; storage format v1 writes `"left"|"right"`.
  No stored stories exist yet (the story store is M4); the sample show's figures are drawn looking right.

### Architecture decision (ADR-0012, binding)
- **The orientation is figure data, owned by `drawings`:** `FigureOrientation(view, headingDeg)` with `FigureView
  {side, top, front, none}`; heading in whole degrees, counter-clockwise, 0° = pointing right, 90° = up (as drawn).
  Side view: heading 0 (looks right) or 180 (looks left) only; top view: 0..359 (the UI offers 45° steps); front and
  none: no heading (null).
- **The theater learns it through its image port, not through the script:** `TheaterImages.figure(FigureRef)` returns
  `FigureImage?` (`bytes` + `SpriteOrientation`, the theater's own pure type mirroring `FigureOrientation`; `stories`
  and the demo map to it). So the script and its formats stay unchanged, and a swapped figure brings its own
  orientation.
- **The script's `Facing` means the look on stage** ("looks right/left"), independent of how the sprite is drawn; the
  theater compensates. Safe now because no stored stories exist and every existing script was built for sprites drawn
  looking right, where both meanings agree. `story_script` docs change, its code doesn't.
- **Rejected:** orientation in the script's cast and backdrop items (a storage format v2 and LLM format change for a
  property of the drawing, duplicated per story); keeping left/right with a "top view" flag (can't express a boat
  pointing up).

### Behavior (binding)
- **Display rule** (pure, implemented twice: `theater/domain` for the stage and `drawings/domain` for the composer
  and review previews, which can't use the theater; both tested against the same case table), for a wanted look
  `left|right`:
  - side: mirrored iff the drawn look (heading 180 → left) differs from the wanted look;
  - top: rotated by (wanted angle − heading), wanted angle 0° for right and 180° for left;
  - front, none: mirrored iff the wanted look is left (right = as drawn).
- **On the stage:**
  - Placements, pan carry-over and backdrop items use the display rule.
  - Moves (`enter`, `exit`, `move`): side turns to look along x as today; top rotates to point along the motion
    vector (angle from the move's start to its target in stage space, y up), turning the shortest way over
    min(250 ms, a quarter of the move) at its start, and keeps that rotation afterwards; front and none don't turn.
  - The heading rotation lives on its own layer, so wiggle and spin (which reset `_turn.angle` to 0) keep it; `flip`
    stays a mirror for every view.
  - Walk bob: side, front and none bob as today; top-view figures glide without a bob.
- **Schema v3 (drift):** `figures.facing` → `view` (`side|top|front|none`) + `heading_deg` (nullable int); migration
  2 → 3: `right` → side/0, `left` → side/180; layout items keep `"facing": "left"|"right"` (it already meant the
  wanted look; the composer's `flipped` result is the same for side figures, and all migrated figures are side).
  Domain: `FigureFacing` is replaced by `FigureOrientation` on figures and drafts, and by `StageFacing {left, right}`
  on `LayoutItem` and `SetupFigure`. `autoArrange` and `originalSetup` give each figure its drawn look (side: from
  the heading; others: right).
- **Roles panel:** "How is it drawn?": four big view tiles (side, from above, from the front, no direction); side shows
  the left/right toggle; from above shows eight arrow buttons around the figure's thumbnail; new figures default to
  side/right. de + en strings.
- **stories:** `stageFacing` is removed; layout items and show figures pass the wanted look straight into `Facing`;
  `LibraryTheaterImages.figure` returns the sprite with its mapped orientation. `DemoImages` returns side/0.

### Diagram
```mermaid
flowchart LR
  panel["roles panel (changed: view + heading)"] --> lib[("figures: view, heading_deg (changed, schema v3)")]
  lib --> adapter["stories: LibraryTheaterImages (changed)"]
  adapter -- "FigureImage: bytes + SpriteOrientation (changed port)" --> game["theater: TheaterGame"]
  game --> rule["display + motion rule by view (new, theater/domain)"]
  rule --> fig["FigureComponent (changed: heading layer, no bob for top)"]
  script["story_script Facing = look on stage (doc change)"] --> game
```
No new module dependency; the level-1 diagram is unchanged.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Model | view + heading in degrees | owner proposal | owner 2026-12-09 |
| Path to the theater | image port, not script | no format change; the orientation belongs to the drawing | isaqb-software-architect (planning), planner |
| Script `Facing` meaning | look on stage, theater compensates | removes the `stageFacing` workaround; no stored stories to migrate | planner |
| Heading convention | counter-clockwise, 0° = right, 90° = up | owner's "right = 0°, left = 180°" plus the usual maths direction | owner, planner |
| Top-view steps in the UI | 45° (eight arrows) | big touch targets; finer angles add little for kids' drawings | planner |
| Walk bob for top view | none | a hop seen from above looks wrong | planner |

## Tasks
### T1 — ADR-0012
- `docs/architecture/adr/0012-figure-orientation.md` (accepted with the owner's batch approval), ADR index,
  architecture §9.

### T2 — drawings: model, schema v3, UI
- `lib/features/drawings/domain/figure.dart`, `scenery_layout.dart`, `stage_layout.dart`, `review.dart`, a display
  rule file in `domain/`, `drawings.dart` exports; `data/drawings_database.dart` (+ `.g.dart`), `row_codec.dart`,
  `drift_drawing_library.dart`, `drift_schemas/drawings/` (v3), generated helpers; `presentation/roles_panel.dart`,
  `backdrop_composer_screen.dart`, `figure_sprite.dart` if it shows the look; l10n.
- Tests: migration 2 → 3 (left/right rows), domain display-rule table, `stage_layout_test.dart` (drawn look),
  roles panel widget tests at four sizes (view tiles, side toggle, eight arrows).

### T3 — theater
- `lib/features/theater/domain/theater_images.dart` (`FigureImage`, `SpriteOrientation`), the display and motion rule
  in `domain/`, `presentation/figure_component.dart` (heading layer, bob), `theater_game.dart`,
  `backdrop_component.dart`, `theater.dart` exports; `test/features/theater/theater_fakes.dart` and the game tests:
  side figure drawn left walks right mirrored, top figure rotates along a diagonal move and keeps its heading through
  a wiggle and a spin, front figure never turns, backdrop item rule, pan carry-over.

### T4 — stories, demo and docs
- `lib/features/stories/presentation/preview_backdrops.dart`, `library_theater_images.dart`, `try_on_stage_screen.dart`
  as needed; `lib/app/demo/` (`DemoImages`); their tests.
- `integration_test/stage_preview_test.dart`: set one figure to "from above" in the review and play it on stage;
  screenshot `top-view-turn-<locale>` mid-move.
- Docs: `docs/modules/drawings.md` (data model, roles panel), `theater.md` (port, turning by view, layers),
  `story_script.md` (meaning of `Facing`), `stories.md`, architecture §12 (glossary: Orientation), `docs/log.md`,
  `TASKS.md` (tick the line; reword the M2 follow-up to the starting size only).

### T5 — Delivery
Branch `feat/figure-orientation`. CLAUDE.md batch pipeline; close-out onto `feat/saved-backdrops`.

## Verification
- Local gates (generated code current, migration tests).
- CI: `checks`; `platform` Android phone + tablet on the PR; iOS nightly (pending in the PR).
- Manual (owner, pending): a boat or spaceship drawing from above moves and turns on a phone.

## Authority
Edits to the paths in T1–T4, adjacent tests and generated files; the checks above. Agreed extensions (owner batch
approval): **no dependency changes**; **external runs** and **VCS and remote** as in [speaker-cues](speaker-cues.md)
for branch `feat/figure-orientation`; **judgement** as in the CLAUDE.md batch pipeline. No force push, no push to
`main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-10, as part of the M2.5 batch (ADR-0011 to ADR-0014 included).

## Execution notes (nonbinding)
- Start 2026-12-10: worktree `kritzel-theater-next`, branch `feat/figure-orientation` at a31f62d (origin/main 3e0a230
  + 2 figure-roles close-out notes commits); clean tree, no user changes; no open "Nightly platform run failed" issue.
  Baseline df69b84 → main 3e0a230 brought schema v2 (figure-roles), so the migration is v2 → v3 as planned.
- T1 done: ADR-0012 (accepted), ADR index, architecture §9.
- T2 + T3 done (one commit, the modules change together): `FigureOrientation`/`StageFacing` + display rule in
  `drawings/domain/figure_orientation.dart`; schema v3 (`view`, `heading_deg`) with `from2To3`, dump v3, generated
  helpers, v2→v3 migration tests; roles panel "How is it drawn?" (`view-*` tiles, `facing-*` toggle kept,
  `heading-<deg>` arrows around the thumbnail, now `ReviewFigureThumb` in `figure_thumb.dart`); theater
  `FigureImage`/`SpriteOrientation` port, `sprite_turn.dart` rules, heading layer in `FigureComponent`, backdrop
  items by rule; shared case table `test/support/orientation_cases.dart`. Decisions: front/none figures enter as
  drawn (they never turn, `enterFacing`); top-view backdrop items rotate about their centre above the foot point;
  theater tests live in `orientation_test.dart` + `sprite_turn_test.dart` and reuse `theater_game_test.dart`'s
  fakes (repo practice) instead of a new `theater_fakes.dart`.
- T4 integration test: `stage_preview_test.dart` sets the sheet's owl to top/90 in the review (controller, like the other role settings there), casts it on the first layout and freezes the stage 120 ms after the closing narrator line (exit turn) for `top-view-turn-en`; the flow is English only, so one screenshot instead of one per locale. Not run locally (needs a device); CI runs it.
- T4 docs done: drawings (schema v3, roles panel, composer, public interface), theater (port, "Orientation", layers, backdrop items, pan), story_script (`Facing` = look on stage), stories, architecture §8/§12, log, TASKS (line ticked, M2 follow-up reworded to the starting size, new follow-up: a top-view figure placed without a move points right/left, not as drawn). Impact check done by hand (grep for facing/mirror/TheaterImages across docs) instead of a document-with-okf run; validator conformant (2 known warnings).
- Local gates on 0c-head: build_runner current, format, analyze, boundaries, SPDX, licences, `flutter test` 709 passed. Intent: first push `git push -u origin feat/figure-orientation` (carries the 2 figure-roles close-out notes commits), then open the PR to `main`.
- Pushed ef080d8 (upstream set). Intent: open the PR `feat: orient figures by view and heading (ADR-0012)` to main.
- PR #37 opened: https://github.com/AlSherif/kritzel-theater/pull/37 (head ef080d8). CI runs: CI 48568413517, Platform 48568413461, CLA 48568413706. `/code-review` medium on origin/main...feat/figure-orientation started in the background; next: fix confirmed findings, push, wait for green, merge.
- `/code-review` medium (5 findings, unverified at that level) checked and handled:
  1. *important, confirmed:* a flipped top-view figure kept the flip's mirror on its next move, so it moved
     backwards → `walkTo` for top views drops the mirror; test added.
  2. *important, confirmed:* a top-view figure's `facing` went stale after a move (flip worked from the old look)
     → the look follows the move's horizontal direction; same test.
  3. *nit, partly confirmed:* top views in the original setup and auto-arrange point right, not as drawn. That is
     the binding display rule and already in ADR-0012 + a TASKS follow-up; doc comments in `stage_layout.dart`
     made explicit.
  4. *nit, confirmed:* the composer drew a turned top-view item outside its border and touch area → the item turns
     about its centre inside its turned bounds (drags stay unturned); widget test added.
  5. *nit, not a format change:* the meaning of `Facing` changed without a storage version bump. Deliberate per the
     approved ADR-0012 (no stored stories exist yet); the exemption is now in `Facing`'s Dart doc as well.
  Gates rerun: format, analyze, boundaries, SPDX, `flutter test` 711 passed. Intent: push the fixes to
  `feat/figure-orientation` (PR #37).
- Pushed 7effb8b (review fixes); PR body refreshed. CI runs on 7effb8b: CI 48569669081, Platform 48569669104, CLA 48569663170 (success). Earlier run on ef080d8: CI 48568413517 success, Platform 48568413461 superseded. Next: wait for green, merge with a merge commit, close-out onto `feat/saved-backdrops`.
- CI on 7effb8b green: CI 48569669081 success; Platform 48569669104 success after one rerun (attempt 1: android-test phone, native SIGSEGV in a DartWorker isolate during scan/cut-out in `stage_preview_test`, unrelated to this PR, tracked in TASKS.md); CLA 48569663170 success. Intent: merge PR #37 with a merge commit, --match-head-commit 7effb8b.
- Done: PR #37 merged 2026-12-10 as 855877f (merge commit); `checks` and `platform` green (Platform after one infrastructure-like rerun, crash tracked in TASKS.md); review findings fixed; iOS nightly run and the owner's phone check of a figure drawn from above pending. Not to be resumed.
