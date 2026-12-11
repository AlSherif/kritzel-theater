---
type: Plan
title: "M2 · Capture & extract · 7/8 · Figure review: merge, split, detailed edge editing and role assignment"
description: The review screen in drawings after a scan - candidates over the drawing, merge and split (incl. a cut line), zoom, brush, lasso and GrabCut edge refinement, undo, and the role of each figure (actor, prop or background element, can speak, name, facing), saved to the library.
tags: [plan, drawings, review, mask-editing, ui, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T09:30:00Z }
contract_version: 3
plan_id: figure-review
milestone: M2
batch: "Capture & extract"
revision: 1
mode: detailed
baseline: 7e5240ef0f160863b9920721ce1540038281b53c
---
# M2 · Capture & extract · 7/8 · Figure review: merge, split, detailed edge editing and role assignment

Ticket: none. TASKS.md, M2: "Review screen: merge/split candidates, brush/lasso mask fixes", "Detailed edge editing in
the review", "Role assignment UI", "Save sprites to library (drift)". Batch plan 5 of 6 (after
[figure-segmentation](m2-capture-extract-6-figure-segmentation.md)). Mode **detailed**: the largest UI of M2, used by parent and kid
together on phones and tablets, with editing rules that must be exact (undo, mask maths).

## Outcome and scope
- **Outcome:** after a drawing is scanned (or later, from "My drawings"), the family sees the found figures outlined on
  the drawing, fixes them (merge, split, cut, brush, lasso, refine edge), says what each one is (actor, prop or
  background element; whether an actor can speak; an optional name; which way it faces) and saves; the figures then
  live in the library with sprites and masks.
- **Acceptance:** domain and widget tests below; integration test of scan → review → save on all four devices.
- **Non-goals:** no AI suggestions (M3 pre-fills the same fields), no backdrops (next plan), no stylus pressure.

## Repository and architecture
- `Segmenter`, `Candidate`, `Mask`, `spriteFor` from figure-segmentation; `DrawingLibrary.saveFigures`/`FigureDraft`
  and the domain rules (kind, can-speak, name) from drawing-library; scan flow from drawing-capture, which now
  continues into the review after each saved drawing.
- CLAUDE.md targets: big touch targets, phone and tablet, portrait and landscape, de + en, no hard-coded strings.

### Behavior (binding)
- **Canvas:** the drawing with each candidate's outline in its own colour (kid-friendly palette), selected ones filled
  half-transparent; candidates from a watershed split show a small "split" badge. `InteractiveViewer` zoom (to 8×)
  and pan; all tools act in image coordinates, so zoom gives detail.
- **Tools** (one active at a time, large icon buttons with labels):
  - *Select* (tap; tap again to deselect; multi-select).
  - *Merge* (2+ selected → one figure).
  - *Cut line*: draw a stroke across a figure → the mask is split along the stroke (stroke dilated by 2 px removed,
    then connected components; parts < 1 % merged back); no-op with a hint if it doesn't divide the figure.
  - *Brush add / erase* with three sizes (small, medium, large, scaled by zoom), on the selected figure.
  - *Lasso add / subtract*: closed freehand polygon on the selected figure; *Lasso new*: creates a new figure.
  - *Refine edge*: GrabCut (OpenCV, data) initialised from the current mask: eroded mask = sure foreground, outside the
    dilated mask = sure background, the band between = probable; 3 iterations; the result replaces the mask (undoable).
  - *Delete* the selected figure (only the candidate, not library data; no parent gate needed).
  - *Undo / redo* for every change, at least 30 steps.
- **Mask maths in domain** (pure Dart on `Mask`, tested): union, subtract, polygon fill, brush stamp along a polyline,
  cut by polyline, connected components, crop to box. GrabCut only in `data/`.
- **Roles panel** per figure (bottom sheet on phones, side panel on tablets and in landscape): kind as three big
  toggles with icons (actor, prop, background element); "can speak" switch for actors; name field (optional, 40
  chars); facing flip. **Offline pre-sort** (marked "suggested" until touched): box height > 60 % of the drawing or
  width > 70 % or spanning the bottom edge → background element; area < 2 % → prop; else actor (can speak on).
- **Save** writes all figures via `saveFigures` (sprites from `spriteFor`, masks, boxes, roles). Re-opening a saved
  drawing loads its figures for editing instead of segmenting again (with "find figures again" as an explicit action).
- **Several drawings:** after the scan session, the review runs per drawing in order ("next drawing").

### Diagram
```mermaid
stateDiagram-v2
  [*] --> Loading: open drawing
  Loading --> Editing: segment (new) or load saved figures
  state Editing {
    [*] --> Select
    Select --> Merge
    Select --> CutLine
    Select --> Brush
    Select --> Lasso
    Select --> Refine: GrabCut
    Merge --> Select
    CutLine --> Select
    Brush --> Select
    Lasso --> Select
    Refine --> Select
  }
  Editing --> Roles: tap figure info
  Roles --> Editing
  Editing --> Saving: save
  Saving --> [*]: next drawing or library
```
All new. Copied (unmarked) into `docs/modules/drawings.md` in T4.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Edge refinement | GrabCut from OpenCV (already a dependency) | Snaps a rough edge to the real one without a new dependency; a learned model is an evaluation | owner 2026-12-08, planner |
| Mask editing | pure-Dart domain ops at working resolution (≤ 1024 px), scaled up on save | Testable, fast enough on phones, no native round trip per stroke | planner |
| Pre-sort | size and position heuristics, marked "suggested" | Offline and instant; AI suggestions replace it in M3 | owner |
| Role per figure | stored in the library | Defaults for every story; per-story changes come in M4 | owner, drawing-library |

## Tasks
### T1 — Mask maths and pre-sort (domain)
- `lib/features/drawings/domain/` (mask ops, cut by polyline, pre-sort rules, review history with undo/redo);
  exhaustive unit tests in `test/features/drawings/`.
- Check: `flutter test test/features/drawings` → pass.

### T2 — GrabCut adapter
- `lib/features/drawings/data/` (`refineEdge(drawing, mask)` via OpenCV, off the UI isolate); test on synthetic sheets:
  a mask dilated by 6 px refines back to IoU ≥ 0.9 with the true mask (same host-or-integration rule as earlier plans).

### T3 — Review screen
- `lib/features/drawings/presentation/` (review screen, canvas painter, tool bar, roles panel, controllers/providers),
  scan flow continues into it, "My drawings" opens it; l10n keys (de, en).
- Widget tests at phone and tablet sizes, portrait and landscape: tools switch; merge, cut line, brush, lasso and undo
  change the selected mask as expected (via the controller); roles panel sets kind / can speak / name / facing with
  the domain rules; save calls `saveFigures` with sprites, masks and roles; re-open loads saved figures.
- Integration test `integration_test/review_test.dart` (fake photo source): (a) synthetic sheet with a touching pair:
  scan → review shows the split badge → merge two parts → assign roles → save → "My drawings" shows the figures;
  (b) the real `cat-by-tree-sideways.jpg` (rotate, segment): separate the cat from the trunk (cut line or refine edge,
  whichever the segmentation leaves to do), mark the cat as actor and the trunk as background element, save;
  screenshots `review-tools-<locale>`, `review-roles-<locale>`.
- Check: `flutter test` → all pass; `platform.yml` green.

### T4 — Docs
- `docs/modules/drawings.md` (review behaviour, tool list, state diagram), `docs/log.md`, `TASKS.md` (tick the four
  lines).

### T5 — Delivery (batch pipeline)
Branch `feat/figure-review` (prepared by the previous close-out). CLAUDE.md batch pipeline; close-out onto
`feat/backdrops-and-preview`.

## Verification
Local gates; `ci.yml` and `platform.yml` green with `review_test.dart` on all four devices; screenshots in the PR.
Manual (owner, pending): review real drawings on a phone and a tablet, with a finger and (tablet) a stylus.

## Authority
Edits to the paths in T1–T4 and adjacent tests; the checks above. Agreed extensions (owner batch approval): **no
dependency changes**; **external runs** and **VCS and remote** as in demo-drawings for branch `feat/figure-review`;
**judgement** as in the CLAUDE.md batch pipeline. No force push, no push to `main`, no repo settings. Blocking
questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval of the M2 plans demo-drawings, drawing-library,
drawing-capture, figure-segmentation, figure-review, backdrops-and-preview, including publishing the six real test
drawings in `test/fixtures/drawings/real/`; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- Start 2026-12-09 in worktree `kritzel-theater-next` on `feat/figure-review` (main 950e245 + 3 figure-segmentation close-out docs commits, not yet pushed). No pre-existing changes; no open "Nightly platform run failed" issue. Baseline 7e5240e is older than main; what earlier plans delivered (`Segmenter`/`Candidate`/`Mask`, `spriteFor` in data, `DrawingLibrary.saveFigures`, scan flow with summary) matches the plan's assumptions.
- T1 done: `domain/mask_ops.dart` (subtract, overlap, components, polygon fill, brush stroke, cut along a polyline with the 2 px gap given back and < 1 % parts merged, trim, box-mask placement and scale-up to the drawing), `domain/review.dart` (pre-sort rules, `ReviewFigure`, `ReviewHistory` with 50 steps, `ReviewSession` with merge/cut/brush/lasso/lasso-new/delete/replace-mask/roles, name typing folded into one step), `domain/review_ports.dart` (`FigureCutter` port: prepare, refineEdge, cutOut, readMask); 49 unit tests. Decisions: "spanning the bottom edge" = touches the bottom (1 % tolerance) and is at least a third of the width wide (a narrow figure standing on the edge stays an actor); a cut acts on the selected figure, or with no single selection on the figure the line covers most; pieces the line misses join the nearest part; erasing a figure away deletes it.
- T2 done: `data/opencv_figure_cutter.dart` (`OpenCvFigureCutter`: prepare = working image ≤ 1024 px as PNG; refineEdge = GrabCut on the mask's box + margin, band = 1 % of the long side (≥ 4 px), 3 iterations, empty result or no background → mask unchanged; cutOut = all figures in one isolate, one decode, scale-up via `maskToDrawing`, sprite via `spritePngOf` (refactored out of `spriteForSync`), 8-bit mask PNG; readMask), `figureCutterProvider`. Host test (OpenCV in `flutter test`): 19 figures of the separate and two noisy synthetic sheets, mask dilated by 6 px → IoU 0.97–1.00 after refinement (0.83–0.94 before). Port deviation: `cutOut` takes the list of masks (one isolate and one decode per save instead of one per figure).
- T3 in progress (WIP committed): l10n keys (de, en), `ReviewController`, `ReviewCanvas` (InteractiveViewer to 8×, taps select with the select tool, one-finger strokes for the other tools through a Listener, two fingers zoom; outlines as edge points, selected fill as pixel-run path, cached per mask; split badges as widgets), `RolesPanel`, `FigureReviewScreen` (side panel in landscape and on tablets, bottom sheet on phones in portrait); scan summary gets "Find figures" (replaces the scan route with the review of the session's drawings), "My drawings" opens a drawing's review. Next: widget tests, then the integration test.
- T3 widget tests done (review_screen_test: 4 sizes × candidates/badge/tool sizes/tool switching, merge/cut/brush/erase/lasso ±/lasso new/undo/redo through canvas gestures, roles panel (bottom sheet on phone portrait, side panel elsewhere); save → saveFigures with sprites, masks, roles; re-open loads saved figures without segmenting and keeps ids; find again; refine edge; several drawings in German; missing file; no figures; My drawings opens the review. scan_screen_test: summary → "Find figures" opens the review). Fix found: the AppBar overflowed on a phone in German with "Speichern, weiter" → the next-drawing button says "Next"/"Weiter". Tool bar is a scroll view with all buttons built (not a lazy list). Next: integration test review_test.dart.
- T3 integration test done: `integration_test/review_test.dart` (a) touching-pair sheet on a table photo (`syntheticPhoto(sheet:)` added) → scan → review shows both split badges → merge → actor "Pair" facing left + prop → save → library has 2 figures with PNG sprites and masks → "My drawings" reopens them (en, de; screenshots `review-tools-<locale>`, `review-roles-<locale>`); (b) real `cat-by-tree-sideways` (turned): the segmentation merges the cat with the grey ground scribble (the README's "trunk"), so a cut line under its feet and tail separates it; cat = actor "Cat", largest ground piece = background element, saved. Not runnable locally on a device (no booted simulator; native build is CI-only as before); the same flows ran on the host as widget tests with the real OpenCV at all four sizes (temporary probe, not committed): pass. Interpretation: "My drawings shows the figures" = My drawings opens the drawing's review with the saved figures (it lists drawings, not figures).
- T4 done: drawings module page ("Reviewing figures" with the state diagram, tools, roles, pre-sort, save; public interface and internal layout), log entry, TASKS (four lines ticked; follow-ups: unsaved-changes prompt, smoother sprite edges on save, cat README wording). Docs validator: conformant, 1 known warning.
- Local gates on the final code: format, analyze, flutter test 479 pass, boundaries, SPDX, licences (no dependency change), docs validator (1 known warning). Intent: first push of `feat/figure-review` (carries the 3 figure-segmentation close-out notes commits) and open the PR to main.
- Pushed cfbcc4c; PR #22 https://github.com/AlSherif/kritzel-theater/pull/22 (body from pr-summary, CI pending). Runs: CI 48273530484, Platform 48273530602. Next: /code-review medium.
- /code-review medium: 7 findings (dangling erode/dilate views in refineEdge; failed load blocks the batch; pointer bookkeeping lost on tool change; missing mask file → figure silently deleted on save; role edits dropped while busy; find again drops saved ids; mask work on the UI isolate). CI 48273530484 failed in the host GrabCut test on Linux (noisy-0/tree 0.87; macOS 1.00); locally reproduced on other noisy sheets: GrabCut keeps paper in the band where the figure has paper-light parts. Fixing all now.
- Review fix 1 + CI failure: refineEdge copies the eroded/dilated buffers (were dangling views); after GrabCut, paper-coloured pixels (Lab distance < 20 to the sure background's median) outside the sure foreground are peeled from the result's edge as far as they connect through paper, and loose specks (< 0.5 % of the result, not touching the sure foreground) are dropped. Host test widened to separate + all 4 noisy + 4 touching sheets (34 figures): IoU 0.94–0.99 (was down to 0.87 on noisy sheets).
- Review fixes 2–7: failed load offers Try again / Skip (on to the next drawing or close); a missing mask file is rebuilt from the sprite's alpha (`readMask` accepts sprites), an unreadable saved figure fails the load instead of being dropped on save; find again carries ids and roles over by IoU ≥ 0.5 (`carryOver`); the canvas Listener stays mounted for every tool and a stroke only counts for the tool it started with; roles panel inert while busy; `ReviewFigure.area` cached (taps, sorting). Not moved off the UI isolate (nit 7): TASKS follow-up. Gates: format, analyze, flutter test 488 pass, boundaries, SPDX, docs validator. Intent: push (reruns CI + platform).
- Pushed 84d4f29: CI 48275601656, Platform 48275601965. Platform 48273530602 (cfbcc4c) was cancelled by the new push.
- Run 2 (84d4f29): CI 48275601656 pass, Platform 48275601965 pass (android-build, android-test phone + tablet, ios-test phone; review_test passed on all three; iOS screenshots checked: review-tools/review-roles render as intended). PR body refreshed. Intent: merge PR #22 with a merge commit.
- Merged as 139ed47 (PR #22, merge commit), 2026-12-09; remote branch deleted by GitHub. Close-out on feat/backdrops-and-preview: notes commits cherry-picked.
- Done: merged as 139ed47 (PR #22), 2026-12-09. Not to be resumed.
