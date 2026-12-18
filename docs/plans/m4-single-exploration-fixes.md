---
type: Plan
title: "M4 · Single plan · Fixes from the agent's UI/UX exploration"
description: "Fixes for the exploration findings U17–U21, U23, U25, U26 and U28 (owner, 2026-12-18) plus the follow-up of ai-review-fixes: back in the multi-picture review goes to the previous picture, leaving a scan with unreviewed pictures asks, a removed part can be undone, the daily cost limit is at least one cent, the stage set's AI fields get redo, both gate dialogs fit in phone landscape, full-height sheets keep the status bar free and have a close button, chip remove targets are 48 px, after a stage set flow the family lands where it started with an Open action, and a figure put back into the background is never offered again by the cut assist."
tags: [plan, drawings, stories, ai_access, review, scanning, ai-scan, stage-sets, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T18:00:00Z }
contract_version: 3
plan_id: exploration-fixes
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: 588f354
---
# M4 · Single plan · Fixes from the agent's UI/UX exploration

Ticket: none. Owner, 2026-12-18, on the [exploration](../evaluations/ui-exploration-story-spike.md)'s findings: "I
approve the order and small fixes etc as proposed. Open Question for cut out: fix that soon." The small fixes are
U17–U21, U23, U25, U26 and U28; "cut out" is the `TASKS.md` follow-up of
[ai-review-fixes](m4-single-ai-review-fixes.md): a figure put back into the background opens its AI finding again
(`reopenDeletedFindings`), so the cut assist offers it again.

Mode **detailed**: it changes the stored scan record (a version bump with a read rule for old records), the review's
and the scan session's navigation, and the parent gate and consent dialogs. It touches `drawings` (parts `review`,
`scanning`, `ai_scan`, `library`, `library_tabs`), `stories` (stage set editor and flows), `ai_access` (cost gate,
consent dialog) and `lib/core/widgets`; no new module dependency, no new module, no change to the story formats.
It runs in `../kritzel-theater-next` (no batch is running), while a docs-only architecture spike runs in
`../kritzel-theater-spike` (it touches only `docs/evaluations/` and `docs/index.md`).

## Outcome and scope
Each item names its finding; the exploration report has the steps and screenshots.

1. **U17 · Back in the multi-picture figure review goes to the previous picture.** In `FigureReviewScreen` with
   several drawings, back (app bar, Android system back, iOS swipe) on picture n > 1 opens picture n − 1 again, the
   way this screen opens a drawing in its mode (Decision 2). With unsaved changes the leave dialog's "Discard" drops
   this picture's changes and goes to the previous picture; "Save" stays as today (saves, goes on). On picture 1 back
   leaves as today, but when later pictures haven't been reviewed it asks first (Decision 3).
2. **U20 · Leaving a scan session never drops pictures silently.** In the scan screen, back while the next photo is
   loading ("Looking for the paper …") goes to the previous photo when there is one (as back in a crop step since
   PR #98), else it is ignored until the step shows. Back from photo 1, or close, with drawings saved in this session
   and pictures left asks first (Decision 3); with nothing saved it leaves as today.
3. **U18 · A removed part can be undone.** Removing a part chip (figure page of "Check the AI's results", the figure
   sheet) shows a snack bar "Part removed" / "Teil entfernt" with "Undo" / "Rückgängig", which writes the parts list
   back as it was before the removal (same order). The parts record's existing undo to the AI's answer stays as it is.
4. **U19 · The daily cost limit is at least one cent.** The settings field refuses a limit under 0.01 USD (error text
   "At least 0.01 USD" / "Mindestens 0,01 USD"); `CostGate` asserts `dailyLimitUsd >= minLimitUsd` (0.01); a stored
   limit under it (typed before this fix) is read as 0.01. Amounts keep two decimals.
5. **U21 · The stage set's AI fields get redo.** "Let the AI describe this stage set": each field the AI set gets the
   same undo ↔ redo pair as "Check the AI's results" (PR #98): after an undo a redo puts the AI's value back, as long
   as the field still holds the value from before the AI. Undo of the title gives the title from before the AI; when
   there was none the title is empty and the card shows the default name, as today (that part of U21 is correct).
6. **U23 · Both gate dialogs fit in phone landscape.** The parent gate's hold circle shrinks to the height there is
   (never clipped, still at least 96 px; the label stays inside); the consent dialog's content scrolls, and its
   agree/decline buttons come after the three points ("What is sent", "To whom", "When") in the scrolling content
   whenever the dialog can't show all of it at once, so a parent can't agree without passing them.
7. **U25 · Full-height sheets keep the status bar free and have a close button.** Every modal bottom sheet that can
   grow to full height (`isScrollControlled: true`: figures tab, review, stage sets tab, way sheet) uses
   `useSafeArea: true`; the figure sheet (and any of these sheets without one) gets a close button (48 px, top end,
   tooltip "Close" / "Schließen").
8. **U26 · Chip remove targets are 48 px.** One shared removable chip in `lib/core/widgets` gives the remove "×" a
   48 × 48 px touch target (the visible icon may stay small); used for part chips, the AI's tag chips and the tag
   editor's chips. Tapping next to the × no longer removes.
9. **U28 · After a stage set flow the family lands where it started.** "Make a stage set" from a picture and "Make a
   stage set from these" on the AI results' last page open the editor on top of the screen they started from (the
   pager no longer closes first). Discard returns there. Save returns there too, with a snack bar "Stage set saved" /
   "Kulisse gespeichert" and an "Open" / "Öffnen" action that opens the saved stage set in the editor. Several sets
   saved at once (one per photo) keep their count message, without "Open".
10. **Re-offer · A figure put back into the background stays background.** "Not a figure: back to the background"
    records the figure's AI finding as rejected in the scan record (Decision 1), so the cut assist ("Cut out the N
    figures the AI found") and the reopen rule never offer it again for that scan. A new analysis of the picture
    starts a new record without rejections. Deleting a figure from the Figures tab keeps reopening its finding (it is
    meant to be cut again).

**Out of scope:** U22, U24, U27, U29, U30 (rest of M4) and U31–U35 (UI design exploration), as placed by the owner;
"Edit a figure and ask the AI again"; any change to how the cut assist finds figures.

## Decisions
1. **Rejected findings in the scan record.** `AppliedAnalysis` gets `rejected` (the finding indices the family put
   back into the background, sorted, default empty). `reopenDeletedFindings` reopens only findings not in `rejected`;
   the cut assist's offer and `unmatched` leave rejected ones out. The library gets one operation for the put-back,
   e.g. `DrawingLibrary.putBackIntoBackground(FigureId)` (deletes as `deleteFigure`, and in the same transaction
   moves the figure's matched finding into `rejected`; refuses the automatic plate and a figure not matched to a
   finding, which go through `deleteFigure` unchanged). `FigureDeleter` gets the matching method, which repaints the
   plate as `delete` does, and the pager uses it. The applied record's JSON gets `rejected`; this is a stored-format
   change of the scan record: bump its record version (the one `isNewerAnalysisRecord` compares), read old records
   with `rejected` empty, keep A8's rule (never write over a newer record), update the record's fixtures and the
   `drawings` module page. No drift schema change is expected (the applied record is stored as JSON); if the executor
   finds it isn't, a schema bump with migration is allowed.
2. **Back in the review reopens the drawing as the screen opens it.** `FigureReviewScreen._open(index − 1)` with the
   same mode: in "edit" mode a drawing whose figures were saved opens with those figures, and saving again replaces
   them (the mode's existing rule; no duplicates). The executor confirms this with a test before relying on it; if a
   saved drawing would be segmented again instead, it shows the saved figures the way "Edit cut-outs" does.
3. **One "leave with unreviewed pictures" question.** A shared dialog in `drawings` (`askToLeave`-style, keys
   `leaveUnreviewed…`): "Stop here?" / "Hier aufhören?", "N pictures are saved but their figures aren't cut yet. You
   can cut them later in the Pictures tab." / German equivalent, buttons "Stop" / "Aufhören" and "Continue" /
   "Weitermachen" (big buttons). Used by the review (U17, picture 1 with later pictures not yet reviewed) and the scan
   session (U20). Photos not yet saved are still dropped on "Stop", as today; the text says so when there are any.
4. **Redo for stage sets by the same pure rule as drawings.** In `stories/domain/stage_set_analysis.dart`, next to
   `canUndo`, add `canRedo`/`redone` for `StoredStageSetDescription`, following `library/domain/stored_analysis.dart`
   from PR #98 (a redo writes the AI's value as the family's; no new stored state); the editor passes `onRedo` to
   `FieldRow`.
5. **Undo of a part removal is a snack bar, not a history.** No undo stack for the figure page: the snack bar's Undo
   restores the list from before the last removal while the snack bar shows (one level), as elsewhere in the app.
6. **Minimum limit in the domain.** `CostGate.minLimitUsd = 0.01` is the rule; the settings field and the prefs
   adapter use it.

## Tasks
- **T1 Re-offer (Decision 1, item 10).** Paths: `lib/features/drawings/library/domain/` (`stored_analysis.dart`,
  `apply_rules.dart`, `drawing_library.dart`), `library/data/drift_drawing_library.dart` and the record codec,
  `library/presentation/library_providers.dart` (`FigureDeleter`), `ai_scan/presentation/ai_results_pager.dart`, the
  cut assist's offer (where it reads `unmatched`), fixtures under `test/`. Tests: rule tests (rejected not reopened,
  old record reads with none, round trip), library test (put-back moves the finding, refuses plate and unmatched
  figure, newer record refused), pager test (put-back calls the new method).
- **T2 Review and scan navigation (Decisions 2, 3; items 1, 2).** Paths: `review/presentation/review_screen.dart`,
  `scanning/presentation/scan_screen.dart` (and `scan_session.dart` if the loading state needs it), the shared dialog
  (e.g. `lib/features/drawings/library/presentation/` or `review/presentation/`, exported as the parts rules allow),
  ARB files. Tests: widget tests (back on picture 2 opens picture 1 with its saved figures; Discard goes back; picture
  1 with unreviewed later pictures asks; back during loading; leaving with saved drawings asks, with none leaves) at
  phone and tablet sizes, portrait and landscape.
- **T3 Parts and chips (Decision 5; items 3, 8).** Paths: a new `lib/core/widgets/removable_chip.dart`,
  `ai_scan/presentation/figure_fields.dart`, `library/presentation/tag_editor.dart`, the figure sheet's parts if
  they are built elsewhere, ARB files. Keep the existing keys (`figurePartRemove-$i`, `aiTagRemove-$id`,
  `tagRemove-$tag`) on the remove target. Tests: the remove target is at least 48 × 48 (`tester.getSize`), a tap
  next to it doesn't remove, removal shows the snack bar and Undo restores the list.
- **T4 Cost limit and stage set redo (Decisions 4, 6; items 4, 5).** Paths: `ai_access/domain/cost_gate.dart`,
  `ai_access/data/cost_gate_prefs.dart`, `ai_access/presentation/ai_settings_screen.dart`,
  `stories/domain/stage_set_analysis.dart`, `stories/presentation/stage_set_editor_screen.dart`, ARB files. Tests:
  unit (limit rule, stored 0.001 read as 0.01, `canRedo`/`redone` cases as in PR #98), widget (field refuses 0.001;
  undo turns into redo and back in the editor).
- **T5 Dialogs and sheets (items 6, 7).** Paths: `lib/core/widgets/parent_gate.dart`,
  `ai_access/presentation/consent_dialog.dart`, the sheets in `library_tabs/presentation/figures_tab.dart`,
  `review/presentation/review_screen.dart`, `stories/presentation/stage_sets_tab.dart`,
  `stories/presentation/stage_set_path.dart`. Tests: widget tests at a phone landscape size (e.g. 844 × 390): hold
  circle fully inside the dialog, consent buttons below all three points, no overflow; figure sheet at full height
  starts below the top padding and closes with its button.
- **T6 Stage set flows land where they started (item 9).** Paths: `stories/presentation/stage_set_from_images.dart`,
  `stories/presentation/stage_set_editor_screen.dart` (a save result the flow can read, e.g. the saved `StageSetId`
  popped as the route's result), `ai_scan/presentation/ai_results_pager.dart` (`_makeStageSet` no longer pops
  first), ARB files. Tests: widget tests for save (snack bar with Open, Open shows the editor with the set) and
  discard (back on the starting screen) from the Pictures tab and from the pager's last page.
- **T7 Integration tests and docs.**
  - Extend `integration_test/review_test.dart` or `scan_test.dart` (two pictures: back from picture 2 to picture 1),
    `ai_scan_test.dart` (put a figure back, then the cut assist doesn't offer it), `figure_parts_test.dart` (remove a
    part, Undo), `stage_set_drafts_test.dart` (save from the last page: snack bar, Open; discard: back on the pager),
    `ai_settings_test.dart` (limit 0.001 refused).
  - `docs/modules/drawings.md` (rejected findings, review back, leave question), `docs/modules/stories.md` (redo,
    the flows' landing rule), `docs/modules/ai_access.md` (minimum limit), `docs/log.md`.
  - `TASKS.md`: this plan's line is already there (the coordinator's notes commit); tick it with the plan link when
    done, and tick the follow-up line "A figure put back into the background …" as done by this plan.
  - Adjacent tests, generated l10n, generated drift code and fixtures may change as needed.

## Checks (from the worktree root)
- `flutter pub get`, `dart run build_runner build` (if drift code changed), `dart format --output=none
  --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`, `flutter test`,
  `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`, the okf
  validator: all clean.
- The changed integration test files on a local Android emulator, phone and tablet; CI runs Android phone and tablet.
  No native change, so no local iOS suite (CLAUDE.md "Targets"); the nightly run covers iOS.
- `/code-review` at medium on the branch; confirmed findings fixed, the rest listed in the PR.

## Delivery
Branch `feat/exploration-fixes` in `../kritzel-theater-next`, Conventional Commits with scopes `drawings`, `stories`,
`ai_access`, `core` (docs: `docs`), PR via pr-summary with head-SHA links, merge commit once CI is green. The
spike's PR touches no file of this plan. Pending manual check for the owner: back in the multi-picture review, the
cost limit, the gate dialogs in phone landscape, and putting a figure back then cutting the AI's figures, on a phone.

## Execution notes (nonbinding)
- Approved by the owner 2026-12-18 ("i also approve the exploration fixes"), revision 1; rebased onto dc6733f (PR #103, docs only) before execution.
- Baseline: 588f354; actual base dc6733f (PR #103, docs only) plus the four notes commits up to f5d5990. Worktree clean before the first edit.
- T1 done: `AppliedAnalysis.rejected`, `rejectFinding` (pure, `apply_rules.dart`), `reopenDeletedFindings` and `findingsToCut` leave rejected findings closed; `DrawingLibrary.putBackIntoBackground` (refuses the automatic plate, an unmatched figure and a newer record), `FigureDeleter.putBackIntoBackground` (an unmatched figure falls back to `delete`: the pager also offers the put-back for `foundByAi` figures without a match), pager uses it; record version 1 → 2 (`applied_json.rejected`, absent in v1 = none). No drift schema change. There are no JSON fixtures for the scan record: the v1 read is tested by rewriting a stored row as v1 (`analysis_library_test.dart`).
- T2 done: back on drawing n > 1 of the review opens n − 1 in the same mode (edit mode reloads its saved figures, saving again replaces them: tested); "Discard" goes back too; "Save" in the leave dialog kept as before (saves, then closes/goes on to the AI's results, as the plan says). Drawing 1 with later drawings not left forward (saved or skipped) asks `askToLeaveUnreviewed` (`library/presentation/leave_unreviewed.dart`, exported by `library.dart`: both `review` and `scanning` may use `library`). Scan: back while a photo is read goes to the previous photo once it is read (`ScanSession._backPending`), ignored while the first photo is read or a drawing is stored; leaving with drawings saved asks (names the unsaved photos). Decision: the summary's explicit "Done" button doesn't ask (an explicit choice, the summary lists the saved drawings); only back does.
- T3 done: `RemovableChip` (`lib/core/widgets/removable_chip.dart`, its own chip shape with a 48 × 48 `IconButton` for the ×; the label toggles selection) for part chips, the AI's tag chips and the tag editor, keys kept on the remove button. Removing a part shows "Part removed" with "Undo" (`figurePartRemoved`/`figurePartRemovedUndo`), which writes the parts back as before; when the undo to the AI's answer was offered before the removal, the put-back counts as a redo so that undo shows again. Adjustment: the figure sheet's content gets its own `ScaffoldMessenger` + transparent `Scaffold` (the sheet is then always full height), since a snack bar of the page's messenger shows behind a modal sheet (the test checks Undo is hit-testable).
- T4 done: `CostGate.minLimitUsd` (0.01) with the assert and `CostGate.limitOf` (a stored limit under a cent reads as one cent, used by `CostGatePrefs`); the settings field refuses 0 < x < 0.01 with "At least 0.01 USD" (`aiCostGateLimitTooSmall`). Stage set redo: `StoredStageSetDescription.canRedo`/`redone`, `canUndo(afterRedo:)`, `redoStageSetField`; the store got `redoAnalysis` and `undoAnalysis(afterRedo:)` (stories-internal port `StageSetLibrary`; one transaction like the undo, no new stored state); the editor tracks its redone fields and passes `onRedo` to all four rows.
- T5 done: parent gate on a short screen (height after padding under 560) lays the texts beside the hold circle, which shrinks to the height there is (96–132 px, label in a `FittedBox`); the consent dialog's buttons moved into the scrolling content after the three points (`aiConsentButtons`). New `showFullSheet` (`lib/core/widgets/full_sheet.dart`: `useSafeArea`, `SheetTop` with the drag-handle look and a 48 px close button "Close"/"Schließen", optional own `ScaffoldMessenger`) for all four full-height sheets (figures tab `figureSheetClose`, review `figurePanelClose`, stage sets tab `stageSetSheetClose`, way sheet `waySheetClose`); it replaces T3's hand-made messenger wrapper of the figure sheet. Tests: `test/core/parent_gate_test.dart` (5 sizes incl. 844 × 390, en/de), consent buttons after the points, figure sheet below a 47 px top padding with a working close.
- T6 done: the editor already popped the saved `StageSet`; `makeStageSetFromImages` reads it and shows "Stage set saved"/"Kulisse gespeichert" with "Open"/"Öffnen" (`stageSetSaved`, `stageSetSavedOpen`), which reads the set as stored now and opens `StageSetEditorScreen(stageSet:)`; the pager's `_makeStageSet` no longer pops first, so the whole flow (also one per photo with its count note) runs on top of the last page. Tests from a start button (4 sizes) and from the pager's last page: discard and save come back, Open shows the saved set.
- T7 done: integration tests extended: `scan_test` (back with saved drawings asks; review back from picture 2 to 1, back on 1 asks, Stop), `ai_scan_test` (put back an AI figure from its results page: removed, finding rejected, cut assist offer unchanged), `figure_parts_test` (48 px ×, remove, Undo), `stage_set_drafts_test` (discard and save come back to the last page, Open opens the saved set), `stage_sets_from_image_test` (save comes back to the Images tab with Open), `ai_settings_test` (0.001 refused; the screen is opened again before typing 0.01, as a second typing into one field gets the old text back from Android's keyboard). Docs: `drawings.md`, `stories.md`, `ai_access.md`, architecture §8, `log.md`; `TASKS.md` lines ticked.
- `/code-review` medium on the branch: 2 findings, both confirmed and fixed: (1) "Save" in the review's leave question closed the whole multi-drawing review; it now saves and goes back like "Discard" (saving the only drawing left still closes / goes on to the AI's results); (2) a back pressed while an unreadable photo is read was lost (went on or ended the round); it now goes to the previous photo. Tests added for both.
- Checks: `dart format` clean, `flutter analyze` clean, `flutter test` 1871 passed (3 skipped), `check_boundaries` 0 violations, `check_spdx` 0, `check_licenses` ok, okf validator conformant (2 known warnings). Integration tests on local Android emulators (Pixel 7 phone, Pixel Tablet): the six changed files, 25 tests each, all passed (phone: four files before the code-review fixes, which they don't exercise, the other two after). No iOS run (no native change).
- Push intent: push `feat/exploration-fixes` to origin, then open the PR.
- Pushed `feat/exploration-fixes` at 22ef514; PR #104 (https://github.com/AlSherif/kritzel-theater/pull/104) opened. Runs on 22ef514: CI 50397290691, Platform 50397289715, CLA 50397290115 (completed). This note stays an unpushed local commit (a push would restart the ~35-minute platform run); per CLAUDE.md it goes to the close-out branch after the merge. Next: wait for CI green, merge with a merge commit, then the close-out.
- Done: merged as PR #104 (merge commit 92c96759a25d83b2908acdc37243b593c482f0e5). Pending: the owner's phone check (back in the multi-picture review, the cost limit, the gate dialogs in phone landscape, put a figure back then cut the AI's figures). Not to be resumed.
