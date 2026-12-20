---
type: Plan
title: "M4 · Story writing · 9/11 · Manual adjustment in the story editor"
description: "The story editor's second step: per scene, the family drags a role's start place and pinches its size on the theater's own stage view, swaps the figure that plays a role (for the whole story or one scene), swaps a scene's backdrop for another stage set screen or paper, and swaps a prop; each change is a pure, validated edit operation in stories/script with undo and redo in the editor session. The theater exports a scene start view for editing; drawings' figure chooser and stories' screen chooser are reused. No AI, no format change."
tags: [plan, editor, theater, stories, script, ui, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: manual-adjustment
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 9/11 · Manual adjustment in the story editor

Ticket: none. TASKS.md, M4: "Manual adjustment" (the last step of the owner's order of 2026-12-18), "Story editor v1"
(decided 2026-12-18: "v1 offers dragging a figure's start place and pinching its size per scene, no manual timing"; swap
figures, props and backdrops without regenerating), "Regenerate story or one scene, edit line text, swap
figure↔role" (the swap). Batch plan 9 of 11, after plan 8. Mode **detailed**: a new exported view of the theater
used by another module, new edit operations on the central contract.

## Outcome and scope
- **Outcome:** in `StoryEditorScreen` (plan 8) a "Stage" view per scene shows the scene's start exactly as the show
  does (backdrop, placed roles at their place and size); dragging a role moves its start place, pinching changes its
  start size (0.1–3); "Swap figure" opens `drawings`' figure chooser and sets the role's figure for the whole story
  (cast) or this scene only (placement figure); "Swap backdrop" opens a stage set screen chooser (or paper);
  "Swap prop" for a placed movable figure. Every change goes through a pure edit operation in `stories/script`
  (`moveStart`, `scaleStart`, `swapRoleFigure`, `swapSceneFigure`, `swapBackdrop`) and the session's undo and redo.
- **Acceptance:** widget tests drag and pinch a role on phone and tablet (portrait and landscape) and see the saved
  script change; an invalid edit (a size outside 0.1–3, a figure already cast elsewhere if the rules forbid it) is
  refused with a reason and changes nothing; integration test: edit → stage view → drag, pinch, swap the figure →
  save → play: the role starts where and as big as set, played by the new figure; undo restores.
- **Non-goals:** no timing edits, no adding or deleting scenes or steps, no moves during a scene (only the start), no
  new stage sets from the editor, no AI in the editor (the change round lives in the review).

## Repository and architecture
- After plan 8: `editor` (session, `StoryEditorScreen`), `stories/script/domain/script_edits.dart`, `Placement(at,
  scale 0.1–3, facing, figure?)`, `CastMember.figure`, `ScreenBackdrop(ScreenRef)` (ADR-0022), `stageSetCasting`;
  `theater/stage` (Flame `TheaterGame`, `StagePreview` used by the Stage settings), `theater/performance`
  (`TheaterImages` from `drawings` and `stories`); `drawings`' `DrawingFigureChooser`; the stage set editor's canvas
  (`stories/stage_sets/presentation/stage_set_canvas.dart`) has drag and pinch gestures over a 16:9 screen.

```mermaid
sequenceDiagram
  participant E as StoryEditorScreen (editor)
  participant V as SceneStartView (theater, new export)
  participant S as script_edits (stories/script)
  E->>V: scene, images, selected role
  V-->>E: onMove(role, StagePoint) / onScale(role, factor)
  E->>S: moveStart / scaleStart (pure, validated)
  S-->>E: new script or EditRefused
  E->>V: rebuilt scene (undo stack updated)
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The stage view | `theater` exports `SceneStartView(scene, images, {selected, onMove, onScale, onTap})`: the stage's own rendering of a scene's start (same geometry, 16:9 letterbox, figure base height, `asDrawn`), with gesture callbacks; it never edits the script itself | Owner: the editor is "composed of the theater stage"; what the family sees is what plays. Rejected: reusing the stage set canvas (other geometry and model); its gesture handling may be copied | owner |
| 2. Edit operations | In `stories/script/domain/script_edits.dart`: `moveStart(script, scene, role, StagePoint)`, `scaleStart(…, double)`, `swapRoleFigure(script, role, FigureRef)`, `swapSceneFigure(script, scene, role, FigureRef?)` (null = the cast figure again), `swapBackdrop(script, scene, Backdrop)`; each validates its own input and the result with `validateScript`'s rules for that scene; refusals as `EditRefused(reason)` | ADR-0023: every rule in `stories/script`, so a second editor can't break a story | ADR |
| 3. Choosers | Figures: `drawings`' `DrawingFigureChooser` (exported); screens: a `stories` chooser of stage set screens (exported from `stage_sets`, reusing the "Add scene" picker if it fits) plus "Paper" | Reuse rule | CLAUDE.md |
| 4. Undo | The editor session keeps a list of scripts (bounded, e.g. 50 steps); undo and redo take turns as in the AI results review; leaving with changes asks | Pattern of `review_controller.dart` | precedent |
| 5. Usage | Saving updates `story_uses` (figures, screens, recordings) through the store as always; a swapped-out figure is no longer "used in" the story | ADR-0020 | ADR |

## Owner's answers (revision 2)
- The batch close-out moves to plan 11 (sample stories); "Make a new story from this" (plan 7) opens a copy that this
  plan's editor can adjust. Otherwise no change.

## Tasks
### T1 — Edit operations
- Paths: `stories/script/domain/script_edits.dart`, unit tests for every operation and refusal.

### T2 — `SceneStartView`
- Paths: `theater/stage/presentation/scene_start_view.dart` (or `performance`), the theater barrel, widget tests (the
  view matches the show's first frame for a scene; gestures report stage coordinates; phone and tablet).

### T3 — Editor UI
- Paths: `lib/features/editor/**`, l10n, widget tests (drag, pinch, swaps, refusals, undo/redo; phone and tablet,
  portrait and landscape).

### T4 — Integration test
- `integration_test/manual_adjustment_test.dart` (the acceptance walk, phone and tablet).

### T5 — Docs and delivery
- `editor.md` (stage view, operations, the sequence above without markings), `theater.md` (`SceneStartView`),
  `stories.md` (operations), ADR-0023 note (the stage view as the editor's composition point), architecture §5 rows;
  `TASKS.md`; `docs/log.md`.
- Batch pipeline: branch `feat/manual-adjustment`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/sample-stories` (plan 11, which now carries the batch close-out).

## Verification
All gates of CLAUDE.md "Build & test"; tests above; Android suite in CI. No native change. Owner acceptance (pending):
adjust a generated story on the phone and the tablet and play it.

## Authority
Repository edits as listed. No new dependency. VCS writes as the batch pipeline describes. AI budget: none. Blocking
questions: none.

## Review
Revision 1 — self-review; submitted for approval with the batch.
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-20: branch `feat/manual-adjustment` from `origin/main` 369217e plus three notes commits (plan 8's
  close-out, the inpainting spike's Done line; kept); no uncommitted changes before the first edit. Adjustments to what
  earlier plans delivered: scenes are named by `Scene.id` (a `String`, as `LinePath` does); `DrawingFigureChooser`
  marks figures inside one drawing, so the figure chooser is "pick a drawing, then tap its figure" with it; the "Add
  scene" dialog adds a screen to a stage set and doesn't fit choosing one, so the screen chooser is a new `stories`
  sheet (stage sets' screens on `StageSetCanvas`, plus "Paper"); a "prop" in a script is a role (a stage set's movable
  figure cast by `stageSetCasting`), so "Swap prop" is the same "Swap figure" on that role; the rules don't forbid two
  roles with one figure, so that swap is allowed.
- T1 done: `script_edits.dart` `moveStart`, `scaleStart`, `swapRoleFigure`, `swapSceneFigure`, `swapBackdrop` by
  scene id; new refusals `noSuchScene`, `noSuchRole`, `notPlaced` (a role that enters later has no start), `offStage`,
  `scaleOutOfRange`; each result checked like the line edits (no new blocking issue). Decisions: the role's cast figure
  given to `swapSceneFigure` stores null (same meaning, one form); `swapBackdrop` leaves a travel's tile. 10 unit tests.
- T2 done: `theater/stage/presentation/scene_start_view.dart` `SceneStartView(cast, scene, images, selected, onTap,
  onMove, onScale)`, exported with `theaterImagesProvider` (the library's `StageTheaterImages`, `performance`).
  Decisions: it takes the cast too (figures and names; the plan's signature had only the scene); it is the
  `TheaterGame` itself, paused, cut into a copy of the scene without travel or steps (a travel scene shows its stage
  after the travel: own backdrop, every placement) and stepped one frame per change; one finger moves, two fingers
  size about the foot point (one gesture is one edit; a pinch beside the figures sizes the chosen role); places are
  rounded to 0.001 and sizes to 0.01; targets are at least 48 px; a refused edit puts the figure back after the
  parent's frame; the game is rebuilt only when the figures to decode change. 15 widget tests (four sizes).
- T3 done: `stories` `showScreenChooser` (paper plus every stage set's screens on `StageSetCanvas`; returns a
  `ScreenBackdrop` by `screenRefOf` or paper); `editor` "Lines | Stage" per scene: the stage is `SceneStartView` on
  `theaterImagesProvider`, the scene's screen resolved through `playableStoriesProvider` (cached per screen, paper until
  resolved), role chips, "Swap figure" (asks "the whole story / only this scene" when the role starts on stage; a role
  that enters later is swapped for the story), "Use the story's figure again", "Swap background"; the controller's
  `moveRole`, `scaleRole`, `swapFigure`, `swapFigureInScene`, `swapSceneBackdrop` go through the session's undo; refusals
  of place and size say "That doesn't fit on the stage". Figure chooser `figure_chooser_sheet.dart`: drawings strip
  (`DrawingThumbnail`) + `DrawingFigureChooser`. Architecture level 1 gained `editor → theater` and `editor →
  drawings` (both allowed already). Tests: controller (each edit one undo step, refusals change nothing, screen
  resolution), `story_editor_stage_test.dart` (drag, pinch, save, undo/redo at four sizes; swaps and background at
  phone and tablet; real in-memory libraries). Decision: no extra size buttons (the plan asks for pinch only).
- T4 written: `integration_test/manual_adjustment_test.dart` (Stories tab → Edit → Stage → drag, pinch, the wolf for
  the whole story → Save → Play from the scene: the show's first frame has the fox where and as big as set, as the
  wolf's wide sprite; undo three times restores; leaving without saving keeps what was saved; a held voice keeps the
  show at its first line; screenshot `editor-stage`). It passes on an iPhone 18 Pro simulator clone (iOS 27.2) before
  the review fixes (the first run needed `flutter build ios --config-only`: a stale SwiftPM package at iOS 15).
- T5 docs done: `editor.md` (the stage, the sequence), `theater.md` (Scene start view, interface, parts table),
  `stories.md` (the operations, `showScreenChooser`), ADR-0023 note and index, architecture §4 and §5 (level 1
  `editor → theater`, `editor → drawings`, rows, glossary), `TASKS.md` (story editor v1 and the swap line ticked),
  `docs/log.md`. Docs validator conformant (the 2 known warnings).
- Checks: format, analyze, boundaries, SPDX, licences clean. `/code-review` medium on the branch: 5 findings, all
  confirmed and fixed with tests: a scene changed while the stage loaded showed the old one (begins with the current
  scene); a finger lifted from a pinch made the figure jump (a restarted gesture counts from where the fingers are); a
  gesture applied when a finger was added was dropped by the rebuild (kept while fingers are down); a one-finger drag
  beside the figures moved the chosen role (only a pinch falls back to it); stage changes to what is there already
  counted as edits (the controller returns the script unchanged).
- Checks after the review fixes: full `flutter test` 2804 passed / 9 skipped (a first full run found the English
  string "Scan a drawing", fixed to "picture"); format, analyze, boundaries, SPDX, licences clean; `build_runner` not
  needed (no drift change). iOS (no native change; the affected files on own simulator clones, iOS 27.2, deleted
  afterwards): `manual_adjustment_test` and `record_in_place_test` pass on an iPhone 18 Pro and an iPad Pro 13-inch
  (M5). Intent: push `feat/manual-adjustment` to `origin` and open the PR against `main`.
- Pushed `feat/manual-adjustment` (head 3db94ef) and opened PR #135
  (https://github.com/AlSherif/kritzel-theater/pull/135); runs: CI 50601790416, Platform 50601790433, CLA 50601790547
  (completed). This note stays local until the merge (no notes-only push).
- PR #135 green on 3db94ef after one rerun of the failed Platform jobs (infrastructure and a timing flake: android-build
  hit a Maven Central 429; `android-test (tablet 2/3)` failed in `integration_test/make_story_test.dart` line 67,
  `clock.elapsed` 30.04 s against `lessThan(30 s)`; both passed on the rerun; the timing filed in `TASKS.md`).
  Merged with a merge commit as ffa70c4; `feat/manual-adjustment` deleted locally after checking only this plan file
  differed; the next plan's branch `feat/sample-stories` was created from `main` with these notes.
- Done: the editor's stage (move, size, swap figures and the background, the background chooser, the figure chooser),
  merged as PR #135 (ffa70c4). Open: the owner's device check (adjust a generated story on the phone and the tablet and
  play it). Not to be resumed.
