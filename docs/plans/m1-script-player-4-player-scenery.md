---
type: Plan
title: "M1 · Script + player · 4/4 · Player scenery: backdrops, scene transitions and scrolling travel"
description: The theater stage renders image and canvas backdrops, performs cut, fade, curtain and pan transitions (with carry-over of shared roles) and the scrolling travel, as specified by the story_script model.
tags: [plan, theater, flame, backdrops, transitions, travel, m1]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T16:00:00Z }
contract_version: 3
plan_id: player-scenery
milestone: M1
batch: "Script + player"
revision: 1
mode: detailed
baseline: d031f1eb43c75aca689cad48609377511d67b181
---
# M1 · Script + player · 4/4 · Player scenery: backdrops, scene transitions and scrolling travel

Ticket: none. TASKS.md, M1: "Player: backdrops (image, canvas with items), scene transitions (cut, fade, curtain, pan
with carry-over), scrolling travel". Batch plan 4 of 4; **builds on [platform-ci](m1-script-player-1-platform-ci.md),
[timeline-runner](m1-script-player-2-timeline-runner.md) and [flame-player](m1-script-player-3-flame-player.md)** (all merged before this starts; baseline is
then that `main`). Executed under the
CLAUDE.md "Batch pipeline" rule. Mode **detailed**: the visual semantics of transitions and travel are defined by the
script model and must match it exactly; pan carry-over has tricky state.

## Outcome and scope
- **Outcome:** `TheaterGame` renders each scene's backdrop and performs its transition and travel the way
  `story_script` documents them; the sample show (flame-player) then shows all of it. No change to the runner, the script
  model or the public interface.
- **Acceptance:** Flame tests below pass; all gates pass; manual run of the sample show (owner, deferred).
- **Non-goals:** no new transition kinds, no parallax, no camera zoom, no change to `story_script` or the sample.

## Repository and architecture
- Semantics source (authoritative): `lib/features/story_script/domain/backdrop.dart` (`Backdrop`, `ImageBackdrop`,
  `CanvasBackdrop` items painted back to front, `Fill.paper`, `SolidFill`/`GradientFill` ARGB ints, `Cut`, `Fade`
  "fades through the paper color", `Curtain` "closes and opens", `Pan` doc incl. carry-over and "a pan into a scene with
  a travel pans to the travel's tile", `Travel` doc: opens on `tile`, scrolls through `screens` repeats, figures appear
  to move `toward` the given side, stops on the scene's backdrop, roles keep screen positions).
- Stage from flame-player: `lib/features/theater/presentation/theater_game.dart` (`beginScene` currently cuts onto paper,
  `scroll` only waits), figure components, placeholders, `TheaterImages.drawing`, ADR-0007 geometry (1600 × 900).
  If flame-player landed with different names, follow the code and record it.

### Behavior (binding)
- **Backdrop layer** below the roles. `ImageBackdrop`: the drawing scaled to fit inside the stage (contain), centered,
  on paper color; a missing or undecodable drawing shows plain paper. `CanvasBackdrop`: the fill (solid, or vertical
  gradient top → bottom) plus its items as static figure sprites (placeholder if missing) at their `StagePoint` (foot
  line), `scale` × base height, `facing`, in list order back to front; items never animate.
- **Cut:** new backdrop and `onStage` roles appear at once.
- **Fade (duration d):** the whole view fades to paper color in d/2, switches scene, fades back in d/2.
- **Curtain (d):** two curtain halves close from the sides in d/2, switch behind them, open in d/2. The curtain is
  drawn above roles and captions are cleared by the runner anyway.
- **Pan (toward side s, d):** the camera moves toward s: the old view (backdrop and roles) slides out to the side
  opposite s while the new view slides in from side s, both over d. Roles
  that were on stage at the end of the previous scene **and** are in the new scene's `onStage` stay visible and glide
  from their old screen position to their new placement over d (facing switches at the start); other old roles leave
  with the old view, other new roles arrive with the new view. If the new scene has a travel, the new view during the
  pan is the travel's tile (the scene's backdrop appears at the end of the scroll).
- **Travel (screens n, toward s, duration d):** the scene opens on `tile`; `scroll` moves a strip of n tile repeats
  followed by the scene's backdrop so that figures appear to move toward s (the scenery moves opposite to s), at
  constant speed over d, and stops with the scene's backdrop exactly in view. Roles keep their screen positions and
  may animate (the runner runs `during` steps in parallel).
- Every Future completes when its visual ends, on the game clock.

### Diagram
```mermaid
stateDiagram-v2
  [*] --> Transition: beginScene(i, scene)
  state Transition {
    [*] --> Cut
    [*] --> Fade: fade out d/2, switch, fade in d/2
    [*] --> Curtain: close d/2, switch, open d/2
    [*] --> Pan: views slide over d, shared roles glide
  }
  Transition --> Travel: scene.travel != null, view shows tile
  Transition --> Timeline: no travel, view shows backdrop
  Travel --> Timeline: scroll ends on backdrop, during steps ended
  Timeline --> [*]: next beginScene or end
```
All states exist in the runner since timeline-runner; this plan gives Transition and Travel their visuals (new). No structural
change; level-1 diagram unchanged. Copied into the theater module page in T3.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Image backdrop fit | Contain on paper | The child's whole drawing stays visible; cover would crop ~20 % of an A4 landscape drawing. Flag to owner | planner |
| Curtain look | Two painted cloth halves from the sides (red stage curtain, simple gradient) | Reads as "theater" for kids; no assets needed | planner |
| Pan carry-over matching | A role carries over if it is on stage at the end of the old scene and listed in the new `onStage` | Exactly the `Pan` doc in `story_script` | model |
| Travel strip | n tile repeats then the backdrop, constant speed | Matches the `Travel` doc ("stops on the scene's own backdrop") | model |

## Tasks
### T1 — Backdrop layer
- Paths: `lib/features/theater/presentation/` (new `backdrop_component.dart` or similar; `theater_game.dart`).
- Check: `flutter analyze` → no issues.

### T2 — Transitions and travel
- Paths: `lib/features/theater/presentation/` (new `transition_*.dart` / `travel_component.dart` or similar;
  `theater_game.dart`).
- Check: `flutter analyze` → no issues.

### T3 — Tests and docs
- Tests in `test/features/theater/` (`flame_test`, game clock advanced by hand): image backdrop contained and centered
  (both aspect cases), missing drawing → paper; canvas fill colors (solid, gradient ends) and items at their positions,
  scale and facing in list order; cut is immediate; fade reaches paper at d/2 and full view at d, Future completes at
  d; curtain closed at d/2, open at d; pan: shared role glides from old to new position, an old-only role is gone and a
  new-only role in place at d, pan into a travel scene shows the tile; travel: tile in view at start, backdrop exactly
  in view at d, role positions unchanged, Future completes at d.
- Integration: extend `integration_test/sample_show_test.dart` with screenshots of the image backdrop, the composed
  canvas, mid-curtain, mid-fade, mid-pan (carried-over role between the views) and mid-travel, on iOS and Android,
  phone and tablet (`platform.yml`).
- Docs: `docs/modules/theater.md` "Scenes" section with the behavior summary and the state diagram (no markings);
  `docs/log.md` entry; `TASKS.md` link this plan and tick the scenery line; `docs/plans/index.md` if not listed.
- Check: `flutter test test/features/theater` → all pass; okf validator conformant.

### T4 — Delivery (batch pipeline)
Branch `feat/player-scenery` from `main` (after flame-player's merge). Commits: `feat(theater): add backdrops, scene
transitions and travel`, `docs: …`, final execution-notes commit. Then the CLAUDE.md batch pipeline as in timeline-runner's T5
(gates, `/code-review` medium, push, PR with decisions and answered questions, wait for `ci.yml` and `platform.yml`
green, merge commit, `main` pull, local branch deletion, prune).

## Verification
Same local gates as timeline-runner; on GitHub `ci.yml` and `platform.yml` green with the scenery screenshots of all
four devices linked in the PR. Deferred, manual (owner; pending in the PR): the sample show on a phone and a tablet shows the
image backdrop, the composed canvas, curtain, fade and pan (with the fox gliding across) and the travel.

## Authority
Edits to the paths in T1–T3, adjacent tests under `test/features/theater/` and `integration_test/`; the checks above. Agreed extensions
(owner, batch approval 2026-12-08, CLAUDE.md "Batch pipeline"): no dependency changes; **external runs:** GitHub
Actions runs on this branch and PR and `gh run download` of its artifacts; **VCS and remote:** branch
`feat/player-scenery`, commits, push, one PR to `main`, CI status reads, merge with a merge commit after green CI,
local branch deletion, `main` pull, prune; **judgement** as in timeline-runner. No force push, no push to `main`, no change to
repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval with platform-ci, timeline-runner, flame-player,
player-scenery; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- Start 2026-12-08 on `feat/player-scenery` = `main` 1ccec48 + 5 notes-only flame-player commits (kept). No
  pre-existing uncommitted work. `main` CI 48005474120 green; Platform 48005474175 still running at start.
- T1+T2 done (f8d62ab): `backdrop_component.dart`, `curtain_component.dart`, `stage_tween.dart`, `theater_game.dart`
  (layers scenery / roles / curtain / veil; `views`, `curtainClosed`, `veilOpacity`, `activity`, `activityProgress`,
  `sceneIndex`, `@visibleForTesting pauseWhen`), `FigureComponent.face`, `TheaterScreen` passes `scenes`. Decisions:
  `TheaterGame` takes `scenes` so backdrop item sprites and drawings are decoded before the show (reason: scene changes
  never wait for images; internal constructor, not the module interface); drawings decoded at most 2048 px on the
  longer side (reason: phone photos would cost ~50 MB each); roles stay in the world and are shifted with their view
  during a pan instead of being re-parented (reason: no remove/re-add of figures, simpler state); a carried role's size
  factor returns to 1 during the glide (reason: scale is per scene, a new scene starts at base size); pan uses ease
  in-out, travel is linear (constant speed per the model), fade linear, curtain halves ease in-out.
- T3 done (f8d62ab tests, then test + docs commits): `test/features/theater/scenery_test.dart` (18 tests),
  existing tests adapted: `theater_game_test` scenes use `Cut` (the default `Curtain` now takes 2 s of game time),
  `theater_screen_test.openTheater` pumps past the opening curtain, `MapImages` gains drawings. Integration:
  `scenery-{image,pan,travel,canvas,fade,curtain}-en` via `pauseWhen` (curtain taken on replay, so no rotation is in
  the frame); the first screenshot waits for the route transition and a steady view size (fixes the distorted iPhone
  `sample-caption-en`). Docs: theater "Scenes" section + state diagram, log, TASKS ticked. Local gates: format, analyze,
  `flutter test` 213 passed, boundaries 0, SPDX 0, licences ok, okf conformant (1 known warning). Note: the meadow
  image backdrop shows plain paper in the sample (DemoImages has no drawing; sample unchanged per non-goals).
- Intent: push `feat/player-scenery` to origin and open one PR to `main` (main Platform 48005474175: 5/6 jobs green, ios-test (tablet) still running).
- Pushed dd5cbc2; PR #6 https://github.com/AlSherif/kritzel-theater/pull/6 (draft body). Runs: CI 48008106988, Platform 48008106921.
- `/code-review` medium (7 findings: 1 important, 6 nits). Fixed: decode race after removal (important), decoder
  disposal on failure, `scenes` required, curtain paints cached, last frame reported to `pauseWhen` + replaced
  `pauseWhen` fails, `sceneryAt` limit 2 min. Not fixed: (a) integration test imports `theater_game.dart` — reason: the
  module-boundary rule governs modules, tests already use theater internals and `check_boundaries.py` skips test dirs;
  (b) memory/rendering of all pre-decoded drawings and off-screen travel views — reason: a story has at most 3 scenes
  (≤ 6 backdrops), off-screen views are clipped draws; follow-up in TASKS candidates. Local gates: 215 passed.
- Intent: push the fix commit (supersedes Platform 48008106921, CI 48008106988 green on dd5cbc2).
- Pushed d2cc05f (old Platform run cancelled by concurrency). Runs: CI 48008786229, Platform 48008786252.
- Platform 48008786252: android-test phone+tablet, ios-test tablet, both builds green; CI 48008786229 green. Screenshots checked (Android phone/tablet, iPad portrait): pan shows paper meadow sliding out and the forest sliding in with the fox between; travel mid-strip with hedgehog entering; canvas forest with trees, both roles and caption; fade veil over the forest; curtain halves nearly closed on replay over the oak scene; image backdrop = paper with both roles. Waiting for ios-test (phone).
- ios-test (phone) green too (Platform 48008786252 success, no launch-hang retry); iPhone sample-caption-en no longer distorted. PR body set from pr-summary. Intent: merge PR #6 with a merge commit at head d2cc05f.
- Merged PR #6 as b4dbaced1a08d997f508bbc8f9dea9ced115fcf0 (merge commit, head d2cc05f). Closing notes on local branch `docs/close-m1-batch` (not pushed; the owner decides how to land them).
- Done: merged as b4dbaced1a08d997f508bbc8f9dea9ced115fcf0 (PR #6), 2026-12-08. Not to be resumed.
