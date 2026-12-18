---
type: Plan
title: "M4 · Single plan · Fixes from the owner's AI scan device check"
description: "From the owner's device check of the AI scan (2026-12-18): a figure the AI found wrongly can be put back into the background from the AI results review; the back arrow in a multi-photo scan and in the AI results review goes to the previous picture instead of leaving; and each AI value's undo gets a redo back to the AI's value."
tags: [plan, drawings, ai-scan, review, scanning, undo, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T12:00:00Z }
contract_version: 3
plan_id: ai-review-fixes
milestone: M4
batch: "Single plan"
revision: 2
mode: detailed
baseline: 1af60f6
---
# M4 · Single plan · Fixes from the owner's AI scan device check

Ticket: none. Owner, 2026-12-18, after the device check of the AI scan ("AI scan looks pretty good, parts scan too …
Parental cost gate looks fine too"):
- "it should be possible to remove figures found by the ai that are wrong, just delete them … deleting bad one should
  be added right now. although i guess setting them to unmoving works, but some things just need to go back to being
  part of the background."
- "When scanning pictures (multiple) the back arrow should go to the previous picture not cancel."
- "when resetting ai scan input you should also be able to put back again (undo <-> redo arrows)."

Mode **detailed**: it deletes stored data (a figure, its files and records), touches the parent-gate rule and changes
the scan session's photo rule. It stays inside `drawings` (parts `ai_scan`, `scanning`, `library_tabs`, `library`); no
new module dependency, no schema change. It runs as a side task in `../kritzel-theater-fixes`, in parallel with the
batch plan personal-voice (which works in `theater`).

## Outcome and scope
1. **Back to the background.** Each figure page of "Check the AI's results" (`AiResultsPager`) gets a button
   "Not a figure: back to the background" / "Keine Figur: zurück in den Hintergrund". After a plain confirmation
   (no parent gate, Decision 2) the figure is deleted exactly as the Figures tab deletes one (record, files, analyses, parts), and the
   picture's automatic background plate is painted again without that cut-out, so its area shows the original drawing
   again. The pager drops the page and shows the next one (or the previous one at the end); a picture whose last
   figure goes keeps its picture page.
2. **Back goes to the previous picture.**
   - Scan session with several photos: the app bar's back arrow and Android's system back in a crop step go to the
     previous photo's crop step (its corners as saved). Saving it again replaces the drawing saved for it in this
     session. On the first photo, back asks as today (or leaves when nothing was saved). "Cancel"/close stays as it is.
   - AI results review: back goes to the previous page; on the first page it leaves. "Done" still leaves from any page.
3. **Undo ↔ redo for AI values.** Each field the AI set shows today a small undo while it holds the AI's value. After
   an undo it shows a redo arrow that puts the AI's value back, as long as the field still holds the value from
   before the AI. A hand edit ends both (as today for undo). Same for the parts record's undo on the figure page.

**Out of scope** (into `TASKS.md`, T4): editing a figure and sending it to the AI for a new assessment; the story
generation entry point (owner, same day; see T4); any change to how the cut assist finds figures.

## Decisions
1. **One delete rule, in the library part.** Deleting a figure and repainting its drawing's automatic plate is one
   operation, used by the Figures tab and by the pager. Today `figures_tab.dart` deletes, then calls
   `plates.refresh(figure.drawing)` itself. Move this into one call in `library/presentation` (e.g.
   `deleteFigureAndRepaint(ref, figure)` next to the plate providers, or a method on a small library service; the
   executor picks the Riverpod-idiomatic form) and use it in both places. The automatic plate is never deleted this
   way (`deleteFigure` already refuses it). Stage sets that used the figure behave as after a delete from the Figures
   tab today (no new rule).
2. **No parent gate (owner, 2026-12-18):** "no parent gate, this is not a delete anyway it's a correction of a bad
   scan." Putting an AI-found figure back into the background is a correction of the scan, not a delete in the sense
   of CLAUDE.md's parent-gate rule. A plain one-tap confirmation dialog ("Put this figure back into the background?" /
   "Diese Figur zurück in den Hintergrund geben?", Yes/No, big buttons) guards against an accidental tap; no
   `confirmByParent`. The Figures tab's delete keeps its parent gate. CLAUDE.md's "Targets" sentence on the parent gate
   gets the clarification (T4) and `FIRST_DRAFT.md` the dated decision.
3. **Photos stay until the session ends.** `ScanSession` today discards each photo once its step is done. To allow
   back, a saved or skipped photo is kept (still only in the app's temporary storage, never logged) until the
   session ends (`done`, `cancel`, `dispose`), then discarded with the rest. Unreadable photos are still discarded at
   once. Re-saving a photo deletes the drawing saved for it in this session (`deleteDrawing`) and adds the new one, so
   no duplicate appears; drawings of this session have no figures yet at that point. Back is not offered once the
   session reached `done` (the AI step and review follow there). The session's doc comment and
   `docs/modules/drawings.md` say the new rule.
4. **Redo by a pure rule.** In `library/domain/stored_analysis.dart` add, next to `canUndo`/`undone`, `canRedo`
   (`AppliedFigure`, `AppliedAnalysis`, `StoredParts`): true when the field holds the value from before the AI and that
   differs from the AI's value; `redone` gives the AI's value. No new stored state: the stored analysis already holds
   both values. The widgets (`DrawingFields`, `FigureFields`) show undo or redo from these rules, never both.

## Tasks
- **T1 Back to the background (Decisions 1, 2).** Paths: `lib/features/drawings/library/presentation/` (the shared
  delete call), `library_tabs/presentation/figures_tab.dart` (use it), `ai_scan/presentation/ai_results_pager.dart`
  (button, plain confirmation, page list update), `lib/core/l10n/app_en.arb` + `app_de.arb`. Tests: unit/widget test that the pager's
  action deletes the figure and calls the plate repaint once, the confirmation's "No" changes nothing, no parent gate shows, the page list shrinks
  correctly (middle, last figure, last page); widget tests at phone and tablet sizes, portrait and landscape.
- **T2 Back goes to the previous picture (Decision 3).** Paths: `scanning/presentation/scan_session.dart`,
  `scanning/presentation/scan_screen.dart` (PopScope / app-bar back per step), `ai_scan/presentation/ai_results_pager.dart`
  (PopScope + leading back to the previous page). Tests: `ScanSession` unit tests (back keeps and restores the
  previous photo, re-save replaces the drawing, end discards every kept photo, unreadable photos still go at once);
  widget tests for both screens' back at phone and tablet sizes.
- **T3 Undo ↔ redo (Decision 4).** Paths: `library/domain/stored_analysis.dart`, `ai_scan/presentation/drawing_fields.dart`,
  `ai_scan/presentation/figure_fields.dart`, the ARB files (a "Put the AI's value back" / "Wert der KI wiederherstellen"
  tooltip). Tests: unit tests for `canRedo`/`redone` (AI value, before value, hand edit, equal values); widget tests
  that undo turns into redo and back.
- **T4 Integration test and docs.**
  - Extend `integration_test/ai_scan_test.dart` (it covers "Check the AI's results" with the fake gateway) by:
    put a figure back into the background (confirm, no gate), back from a figure page to the previous page, undo then redo a
    name. Extend `integration_test/scan_test.dart` with two photos: save the first, back from the second, save the first
    again, finish: one drawing per photo.
  - `docs/modules/drawings.md` (session photo rule, the delete rule, redo); `docs/log.md`.
  - `TASKS.md`: this plan's line (under M4, linked); in the "AI scan" device-check line note what the owner checked on
    the phone on 2026-12-18 (AI scan, parts scan, cost gate: fine) and what is still open; new lines: "Edit a figure
    and ask the AI again (owner, 2026-12-18)" under M4; and in the M4 prompt-screen line the owner's entry point:
    "The Stories tab has a 'Generate story' button: a story from pictures, from stage sets or from figures, with or
    without a prompt (more options later); the same screen opens from the Pictures, Stage sets and Figures tabs
    (owner, 2026-12-18; reuse-screens rule)." Record that entry point and Decision 2 in `FIRST_DRAFT.md` with the date.
  - `CLAUDE.md` "Targets", the parent-gate sentence: add "(putting an AI-found figure back into the background is a
    correction of the scan, not a delete: no gate; owner, 2026-12-18)".
  - Adjacent tests, generated l10n and fixtures may change as needed.

## Checks (from the repository root of the worktree)
- `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`,
  `flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`,
  `scripts/check_licenses.sh`, the okf validator: all clean.
- The changed integration test files on the Android emulator (phone) locally; CI runs Android phone and tablet. No
  native change, so no local iOS suite (CLAUDE.md "Targets").
- `/code-review` at medium on the branch; confirmed findings fixed.

## Delivery
Branch `feat/ai-review-fixes` (this worktree), Conventional Commits with scope `drawings` (docs: `docs`), PR via
pr-summary with head-SHA links. Merge with a merge commit once CI is green. `TASKS.md` and `docs/log.md` are also
changed by the batch's close-out: whichever merges second rebases first (CLAUDE.local.md: chain them). Pending manual
check for the owner: the three fixes on the phone.

## Execution notes (nonbinding)
- Start 2026-12-18 on `feat/ai-review-fixes` (head aab55fc, three plan commits on 1af60f6), working tree clean; worktree `../kritzel-theater-fixes`.
- T1 done: `FigureDeleter` + `figureDeleterProvider` in `library/presentation/library_providers.dart` (exported by `library.dart`; a plain class so tests can fake it), used by the Figures tab and the pager's "Not a figure: back to the background" (plain Yes/No dialog, no gate); pages keyed by id (`findChildIndexCallback`) so a removed page doesn't hand its state to the next.
- T2 done: `ScanSession.back`/`canGoBack`, photos kept until the round ends (`_discardRound` at `done` and `cancel`), re-save replaces via `deleteDrawing` (a failed delete is ignored); `PopScope` on the scan screen and the pager. Adjustment: the plan says "on the first photo, back asks as today", but today's scan screen has no question on back (it leaves at once); kept as it is. Skip on a revisited photo keeps its earlier save.
- T3 done: `canRedo`/`redone` (+ description, drawing, parts variants); `FieldRow.onRedo` (`lib/core/widgets/field_row.dart`, a path the plan didn't name: the shared row widget). Decision: a redo writes the AI's value as the family's (no library interface change, Decision 4's "no new stored state"); so undo can follow a redo, `canUndo…` take `afterRedo` (the widgets remember which rows they redid while open); reopened later, a redone field counts like a hand pick of the AI's value (no undo, no redo), as the existing rule "even when they pick the AI's value again" requires.
- T4 docs done: drawings.md, log.md, TASKS.md (plan line, device-check note, new lines "Edit a figure and ask the AI again" and the reopened-finding follow-up found here: `reopenDeletedFindings` lets the cut assist offer a figure put back again), FIRST_DRAFT.md, CLAUDE.md; integration tests extended (`ai_scan_test.dart`, `scan_test.dart`).
- Checks 2026-12-18: format, analyze, `flutter test` (1750 passed, 3 skipped), boundaries (0 violations), SPDX, licences, okf validator (conformant, 2 tolerated warnings) clean; `scan_test.dart` and `ai_scan_test.dart` pass on an Android emulator (Pixel 7, emulator-5580).
- Code review (medium) on the branch: 2 findings. Fixed: "back to the background" showed on every figure page, also for figures the AI never matched (a hand-cut figure could go without the gate); now only for figures matched to a finding or cut by the cut assist (`applied != null || foundByAi`), with a widget test. Not fixed (out of the plan's scope, needs a stored-format change): the finding of a figure put back opens again (`reopenDeletedFindings`), so the cut assist may offer it again; in TASKS.md as a follow-up and listed in the PR.
- Push intent 2026-12-18: push `feat/ai-review-fixes` to `origin` (github.com/AlSherif/kritzel-theater; origin/main still 1af60f6, no rebase needed) and open a PR to `main`.
- Pushed 87e1286 to `origin/feat/ai-review-fixes`; PR #98 https://github.com/AlSherif/kritzel-theater/pull/98 opened; CI runs: CI 50199659532, Platform 50199659527, CLA 50199659584 (done). Waiting for CI (orchestrator watches; merge with a merge commit once green).
- CI on PR #98 (Platform 50199659527): `android-test (tablet 1/3)` failed at `ai_scan_test.dart:237` ("Figure 2 of 3" not shown after the swipe), en only (de passed on the same device); passed locally on a Pixel Tablet emulator. Cause: the swipe covered exactly half the width, the snap threshold, so a fling whose speed a slow emulator lost snapped back. Fix: swipe three quarters of the width. `ai_scan_test.dart` and `scan_test.dart` pass on local Pixel Tablet and Pixel 7 emulators; format and analyze clean.
- Pushed 1e2742a; PR #98 body refreshed (head-SHA links); new runs: CI 50205571947, Platform 50205571958, CLA 50205569972 (done).
- Merged origin/main (45aaeef, PR #99) into the branch as 5928aaf instead of a rebase: the branch was already published and the skill forbids force pushes; conflicts in TASKS.md and docs/log.md resolved keeping both sides (ARB files merged clean, valid JSON). Gates after the merge: format, analyze, `flutter test` (1817 passed, 3 skipped), boundaries, SPDX, okf validator clean; `ai_scan_test.dart` passed on the Pixel 7 emulator. Pushed 5928aaf (no force); PR body links refreshed; runs: CI 50206802025, Platform 50206802033, CLA 50206798958 (done); PR #98 mergeable.
- Done: merged as PR #98 (merge commit 3db3e21) once green; closed with the batch "Story spike" close-out
  (`docs/close-story-spike`). Pending: the owner's phone check of the three fixes. Not to be resumed.
