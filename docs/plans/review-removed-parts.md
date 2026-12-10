---
type: Plan
title: "Review: removed parts become figures, plus review fixes (unsaved changes, smooth edges, repaint)"
description: Pixels erased or lassoed away from a figure in the review become figures of their own above a minimum size instead of being thrown away; leaving the review with unsaved changes asks first; saved sprite edges are smoothed instead of stepping; the review canvas stops repainting every outline on every rebuild.
tags: [plan, drawings, review, mask-editing, m2.5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T10:00:00Z }
contract_version: 3
plan_id: review-removed-parts
revision: 1
mode: compact
baseline: df69b84
---
# Review: removed parts become figures, plus review fixes

Ticket: none. TASKS.md, M2.5: "Review: a part erased or cut away from a figure becomes a figure of its own"; with the
M2 follow-ups that touch the same code: "Review: leaving with unsaved changes asks first", "Review: masks are edited at
≤ 1024 px and scaled up nearest-neighbour on save … smooth the edge", "Review canvas repaints every outline on every
rebuild". Batch plan 2 of 8. Mode **compact**: changes inside the review of `drawings` (domain rules, controller,
save path); no persisted format, interface or dependency changes.

## Change
**Goal.** Owner, 2026-12-09 (FIRST_DRAFT.md, "Owner feedback, part 2"): erasing or cutting a part away should not
throw the pixels away; the part becomes a figure (so it can be merged with other parts, e.g. into a background
element); small specks are still dropped.

**Rules (binding, `lib/features/drawings/domain/review.dart`, `mask_ops.dart`):**
- *Erase* (`ReviewSession.brush(add: false)`) and *Lasso −* (`lasso(add: false)`): the removed pixels (`old mask
  minus new mask`) fall into 8-connected components (`MaskOps.components`); each component with at least
  `minKeptPartShare = 0.002` of the working image area (the segmenter's minimum component share, `_minComponentShare`
  in `opencv_segmenter.dart`) becomes a new `ReviewFigure.suggested` (pre-sorted like any new figure), added after
  the edited figure. Smaller components are dropped. The edit and its new figures are one undo step. The edited
  figure stays selected; the hint line says how many parts were kept ("1 removed part kept as a new figure" /
  "2 removed parts …", localized). Erasing a figure away entirely keeps today's rule (the figure is deleted), and
  its removed pixels are not kept (that is a delete, not a cut).
- *Cut* already keeps every part as a figure (parts below 1 % of the figure merge back); unchanged. *Remove* stays a
  delete.
- The removed pixels of a brush stroke are what the stroke covered inside the figure, so a long erase across a
  scribble may give one thin figure: that is intended (the family deletes or merges it).

**Unsaved changes:** `ReviewSession` gets `isDirty` (the history index differs from the index at load or last save;
`markSaved()` after a successful save). Back, the app-bar close and system back (`PopScope` in `review_screen.dart`)
ask when dirty: "Save", "Discard", "Cancel" (big buttons, localized). "Next" already saves.

**Smooth sprite edges on save (`lib/features/drawings/data/opencv_figure_cutter.dart`, `cutOutSync` and
`maskToDrawing` or a sibling):** the working mask is scaled to the drawing's size with linear interpolation and
thresholded at 128 (a smooth binary contour instead of 2 px steps); the stored mask PNG stays binary; the sprite's
alpha is that mask blurred with a Gaussian of σ = 0.7 px (a 1–2 px soft edge). `readMaskSync` already thresholds a
sprite's alpha at 128, so reloading is unchanged.

**Repaint:** `_FiguresPainter.shouldRepaint` in `review_canvas.dart` compares `selected` with `setEquals` (and
`figures` by identity, as today), so a rebuild without changes doesn't repaint every outline.

**Files:** `lib/features/drawings/domain/review.dart`, `mask_ops.dart` (if a helper is needed),
`lib/features/drawings/presentation/review_controller.dart`, `review_screen.dart`, `review_canvas.dart`,
`lib/features/drawings/data/opencv_figure_cutter.dart`, `lib/core/l10n/app_en.arb` + `app_de.arb`; tests in
`test/features/drawings/review_session_test.dart`, `review_screen_test.dart`, `opencv_figure_cutter_test.dart`,
`mask_ops_test.dart`; `integration_test/review_test.dart` (one erase that keeps a part, then a merge); docs
`docs/modules/drawings.md` ("Reviewing figures": tools and save), `docs/log.md`, `TASKS.md` (tick the M2.5 line and
the three M2 follow-ups).

## Check
- Unit: erase across a figure's thin neck keeps the cut-off part as a new figure, a speck-sized erase keeps none, a
  lasso − keeps its area as a figure, one undo restores the original figure and removes the new ones, erasing a figure
  away keeps nothing; `isDirty` after an edit, clean after undo back to the start and after `markSaved`.
- Cutter: a working mask with a diagonal edge, scaled 2×, has no 2-pixel stair steps (the contour's run lengths
  alternate 1/1 instead of 2/2) and the sprite alpha has values strictly between 0 and 255 only on the edge band.
- Widget (phone and tablet, portrait and landscape): back with changes shows the dialog; "Discard" closes, "Cancel"
  stays, "Save" saves and closes; back without changes closes at once; the kept-parts hint appears.
- Local gates (CLAUDE.md "Build & test"); CI `checks` and `platform` (Android phone + tablet on the PR; iOS in the
  next nightly, reported as pending).

## Delivery
Branch `feat/review-removed-parts` (prepared by the previous close-out). CLAUDE.md batch pipeline: gates,
`/code-review` medium, push, PR, `checks` and `platform` green, merge commit, close-out onto
`feat/segmentation-refinement`.

## Authority
Edits to the files above and adjacent tests and generated l10n; the checks above. Agreed extensions (owner batch
approval): **no dependency changes**; **external runs** and **VCS and remote** as in [speaker-cues](speaker-cues.md)
for branch `feat/review-removed-parts`; **judgement** as in the CLAUDE.md batch pipeline. No force push, no push to
`main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-10, as part of the M2.5 batch (ADR-0011 to ADR-0014 included).

## Execution notes (nonbinding)
- Start 2026-12-10 in worktree `kritzel-theater-next`, branch `feat/review-removed-parts` at origin/main 0bf4b30 + 3
  speaker-cues close-out docs commits; tree clean, no user changes. Baseline df69b84 → 0bf4b30: no changes to
  `drawings`. No open "Nightly platform run failed" issue.
- Removed parts (9623596 repaint, 6540b19 kept parts, c1ac075 unsaved changes): done. Decisions: the removed pixels
  (not the islands left in the figure) become figures, as the binding rule says; the check's "cut-off part" of a neck
  erase is read as the erased neck. `MaskOps.components` got `minArea` (only big parts are built as masks).
  `isDirty` compares the history's current state with the saved one by identity instead of an index (survives the
  50-step trim; same meaning). The leave dialog's "Save" saves and closes the review even with more drawings ahead
  (leaving means leaving); "Cancel" reuses the shared `cancel` string.
- Smooth edges (commit after a9fd22e): done. Deviation: linear interpolation + threshold alone reproduces the stair
  steps at whole scales (measured: slope 1:2 at 2× still moves 2 px every 4 rows), so the scaled mask is smoothed with
  a Gaussian of σ = 0.7 working pixels (only when scaled up) before the 128 threshold; a figure too thin to survive
  falls back to the nearest-neighbour scaling so it is never dropped on save. The check uses an edge of slope 1:2 at
  2× (an exact 45° edge at exactly 2× puts the ideal contour through pixel centres, a tie any rounding decides) plus a
  45° edge at the usual 1400/1024 scale. Sprite alpha: σ 0.7 px with a transparent border; `FigureCut` doc updated.
- Integration test (one erase keeps a part, merged back, leave dialog "Discard") and docs (drawings module page, log,
  TASKS ticks) done. The new integration test also passes on the host (`flutter test integration_test/review_test.dart
  -d flutter-tester`; the two screenshot tests can't run there). Gates green: format, analyze, flutter test 612,
  boundaries, SPDX, licences, docs validator (2 known warnings).
- Intent: push `feat/review-removed-parts` to origin (carries the 3 speaker-cues close-out commits) and open one PR to `main`.
- Pushed dc59bc4; PR #33 https://github.com/AlSherif/kritzel-theater/pull/33. Runs: CI 48454786188, Platform 48454785799 (CLA 48454786173 completed). Next: /code-review medium on the branch, fix confirmed findings, then merge once `checks` and `platform` are green.
- `/code-review` medium (5 findings). Fixed: (1) smoothing wiped out parts narrower than 3 working px → added back
  at nearest-neighbour scale, the thin-figure fallback is gone (null only for an empty mask); (2) back during a busy
  phase could open the leave question that the save's end then popped → back is held while busy, the question only
  opens while editing; (3) a role chosen again made the review dirty → no-op roles add no step; (4, partly) thin
  sprite lines faded → alpha opaque inside the mask, soft only outside. Not fixed: the soft edge still ends at the
  tight box's border (padding the box would float figures, the stage stands them on the box bottom); (5) every erase
  stroke above 0.2 % of the image making a figure is the owner's binding rule (plan: "intended"), left as is and
  listed in the PR. New tests; gates green (flutter test 614; integration tests for the erase and the cat on the host).
- Intent: push the fixes to `feat/review-removed-parts` (PR #33) and update the PR body.
- Pushed e177b2a (PR body updated). Runs: CI 48455940799, Platform 48455940835 (CLA 48455937704 success); on dc59bc4 CI 48454786188 success, Platform 48454785799 cancelled (superseded).
- Platform 48455940835 on e177b2a failed on android-test (tablet) only, in `integration_test/speaker_cues_test.dart` (from PR #32): the cue was read after the screenshot, when the line had already ended (pausing stops Flame, not the timeline). Fixed in its own commit: cue and bubble are captured at the freezing frame; same assertions. Not runnable on the host (plugins). Intent: push to `feat/review-removed-parts`.
- Pushed 4caddbb. Runs: CI 48458831735, Platform 48458831728 (CLA 48458827886 completed).
- Intent: merge PR #33 with a merge commit (head 4caddbb; `checks` and `platform` green).
- Merged PR #33 as 798bcc6 (merge commit, head 4caddbb; `checks` and `platform` green: Android phone and tablet, APK build). The session hit the usage limit after the merge; the orchestrator did the close-out onto `feat/segmentation-refinement`. Pending: iOS in the next nightly run; the owner checks sprite edges, kept erased parts and the leave dialog on a real phone.
- Done: merged as PR #33 (798bcc6), 2026-12-10. Not to be resumed.
