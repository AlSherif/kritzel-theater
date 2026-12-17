---
type: Plan
title: "M3 · AI scan · 5/7 · Check the AI's results: a pager with per-field edit and undo"
description: "After an analysis the family swipes through the drawing and each figure; every field the AI filled can be edited in place and has a small undo back to its value before the AI. Built from the library's existing field widgets, which the figure sheet then shares, so the same fields look and behave the same everywhere. Edits and undos count as the family's and are never overwritten by a later analysis."
tags: [plan, drawings, ai, review, ui, undo, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T18:00:00Z }
contract_version: 3
plan_id: ai-results-review
milestone: M3
batch: "AI scan"
revision: 1
mode: detailed
baseline: 0ee9a6c
---
# M3 · AI scan · 5/7 · Check the AI's results: a pager with per-field edit and undo

Ticket: none. Owner decision 2026-12-15: "Apply directly. Review step afterwards where you can swipe through all elements
and then per field can edit and have a small 'undo' button to revert to pre-AI state. This should be done in a simple
economical easy to use way." Batch plan 5 of 7; builds on plan 3 (scan record with before/after values, family-edited
fields, description v2, `setDescription`) and plan 4 (figures found by the AI). Mode **detailed**: a new user-facing
flow over persisted values with undo semantics, reused in the figure sheet.

## Outcome and scope
- **Outcome:** right after an analysis (both entry points of plan 3) the family lands in "Check the AI's results": page
  1 the drawing, then one page per figure; each AI-filled field shows its value, a tap edits it, a small undo restores
  the value it had before the AI. The image menu offers the same pager later ("AI results") for analysed drawings. The
  library's figure sheet shows the same fields with the same widgets (name, role, sounds, orientation, size, what,
  description, tags by category, colours) and the same undo while a scan record exists.
- **Acceptance:** widget tests (four sizes, both languages, light text scale 1.0 and 1.3), unit tests for the undo
  rules, an integration test through the flow; CI green.
- **Non-goals:** no re-analysis of a single field or figure; no editing of masks here (the review does that); no stage
  set fields (plan 6).

## Repository and architecture
- Existing widgets: `figure_sheet.dart` (sprite, name, default role with "makes sounds", the family's tags, measured
  colours), `figure_panel.dart` (review: name and view tiles), `role_tiles.dart`, `tag_editor.dart` (the family's tags:
  chips with ✕, add field, suggestions), `figure_thumb.dart` / `figure_sprite.dart`. Library port after plan 3:
  `analysis(drawingId) → StoredAnalysis?` (before/after per field), `updateFigure(…, byFamily)`, `setDescription(…,
  byFamily)`, figure and drawing metadata v2.
- CLAUDE.md "Reuse screens and flows": the fields are built once and used by the pager and the figure sheet.

```mermaid
flowchart LR
  A["after analysis (plan 3) / image menu 'AI results' (new)"] --> P["AiResultsPager (new): drawing page, figure pages"]
  P --> FF["FigureFields / DrawingFields (new, shared)"]
  S["figure sheet (changed: uses FigureFields)"] --> FF
  FF --> U["undo to 'before' (StoredAnalysis)"]
  FF --> L["DrawingLibrary: updateFigure / setDescription, byFamily (plan 3)"]
```

## Decisions
1. **Shared field widgets** (`presentation/figure_fields.dart`, `drawing_fields.dart`): one compact row per field —
   label, value, a tap target that edits in place (text field, role tiles, orientation tiles from `figure_panel.dart`,
   size class as five big chips, category tags as chips with the category's localized label), and the undo button.
   Order for a figure: name, default role + makes sounds, orientation, size class, what, description, tags by category,
   colours (read-only: measured). Drawing: title, description, tags by category, stage set title, setting. The
   family's own tags (`tag_editor.dart`) stay a separate block below and are never touched by the AI.
2. **Undo rule:** the undo button shows on a field whose current value equals the AI's value from the record and
   differs from the "before" value; tapping it writes the "before" value with `byFamily: true` (the family chose it, so
   a later analysis keeps it). A field the family edited shows no undo (its edit is the decision); the AI value is not
   offered back (re-analysis exists). Fields with no record show no undo.
3. **Pager:** `presentation/ai_results_pager.dart`, a `PageView` with big previous/next buttons and a page dot row,
   "Done" on every page; page 1 shows the drawing's thumbnail, figure pages the sprite large; landscape and tablets
   show the image left and the fields right. Figure pages follow the drawing's own order (left to right by box); a
   figure found by the AI (plan 4) is marked "found by the AI" on its page. Writes happen at once
   (like the figure sheet today); no save button.
4. **Entry points:** after an existing drawing's analysis (plan 3's summary gets "Check the results"), after the review
   of new photos ("Check the AI's results" on the review's done step for analysed drawings), and the image menu entry
   `drawingAiResults` for analysed drawings.

## Tasks
### T1 — Shared fields and undo rule
`figure_fields.dart`, `drawing_fields.dart`, a small pure helper for the undo rule (`domain/` or the widget's view
model; the rule itself in `drawings/domain/stored_analysis.dart` as `canUndo(field)` / `beforeValue(field)`); unit
tests for the rule (AI value kept, family edit, undo then re-analysis keeps it).
### T2 — Figure sheet on the shared fields
`figure_sheet.dart` uses `FigureFields`; existing figure sheet tests keep passing with updated finders where keys move
(keys keep their names where possible).
### T3 — Pager and entry points
`ai_results_pager.dart`, `images_tab.dart`, the plan-3 summary and review done step, strings (de, en); widget tests at
four sizes; integration test `integration_test/ai_scan_test.dart` extended: analyse → pager → edit a name, undo a role,
swipe through → library shows the result. Screenshots `ai-results-<locale>`.
### T4 — Docs
ADR-0017 amendment (review and undo), `docs/modules/drawings.md`, glossary ("AI results"), `TASKS.md` (new line ticked:
"Check the AI's results: pager with per-field edit and undo (owner, 2026-12-15)"), `docs/log.md`.
### T5 — Delivery
Branch `feat/ai-results-review`; batch pipeline; close-out onto `feat/stage-set-drafts`. Local iOS: the affected
integration files on the iPhone and iPad simulators.

## Verification
Local gates, `flutter test`, integration files on Android and the iOS simulators, CI `checks`, `platform`. Each UI
change checked at phone and tablet sizes in portrait and landscape (widget tests and screenshots).

## Authority
Edits to the paths in T1–T4 and adjacent tests. No dependency, schema or codec change (plan 3 made them); if one turns
out necessary, it is a version bump with migration as CLAUDE.md requires, recorded. Batch pipeline for VCS.

## Review
Revision 1 — self-reviewed by the planning session, after the architecture check of the batch (2026-12-15).
Approved by the owner on 2026-12-15 (the batch of seven, with the evaluation run of up to 2 USD on the owner's key).

## Execution notes (nonbinding)
- Start: baseline 0ee9a6c, now on `feat/ai-results-review` from origin/main 3736bbc (plans 1–4 merged as PRs #78, #79, #81, #83; CI PRs #80, #82, #84) with plan 4's three close-out commits. Files changed before the first edit: none. Adapted to plans 3–4: the record's `AppliedFigure.fields` (before/after per figure field) and `description`/`AppliedAnalysis.drawing` (whole descriptions before/after) are the undo source; per-field family marks are `Figure.familyEdited` and `editedByFamily` of the descriptions; the "found by the AI" mark of plan 4 is not saved (its Decision 4), so the pager can't show it for saved figures (deviation, see T3).
- T1 done: the undo rule in the domain: `AppliedFigure.canUndo`/`beforeValue` (figure fields), `canUndoDescription`/`undoneDescription`, `AppliedAnalysis.canUndoDrawing`/`undoneDrawing`, with `sameField`/`withFieldFrom` on both descriptions and `TagSet.without`; `presentation/figure_fields.dart` (`FieldRow` with the small undo `fieldUndo-<id>`, `FieldText`/`FieldTextInput`, `AiTagChips`, `FigureFields`; `ColourSwatches` moved here), `drawing_fields.dart` (`DrawingFields`), `ai_labels.dart` (category, size class and the 92 fixed tag word labels, de + en ARB strings `tagWord…`); `OrientationChoice` takes an orientation and a thumbnail instead of the review controller, so the figure fields reuse it. Tests: 4 undo-rule tests in `analysis_library_test` (AI value kept, family edit, undo then re-analysis keeps it, drawing fields), `ai_labels_test` (3). Decisions: (a) the role row is one row for default role and "makes sounds" with one undo that puts back whichever of the two still holds the AI's value; (b) a field the family set again to the AI's value offers no undo (the mark decides, as the library's rule); (c) the AI's tags are edited by removing a word (chip ✕) and restored by the undo; adding words stays with the family's own tags (`TagEditor`), so the AI's tag rows need no word picker (simple and economical, owner); (d) typing limits are the scan's asked lengths (what 40, descriptions 300, titles 60, setting 150), a longer AI value allows its own length; (e) a background plate shows only its name and colours.
- T2 done: `figure_sheet.dart` = sprite + `FigureFields` + the family's `TagEditor`; the sheet gets the orientation, the description fields and the undo (record read once with the metadata; a failed read: no undo); `figures_tab.dart` wires `updateFigure(orientation)`, `setFigureDescription` and `analysis`. Keys kept (`figureName` now on the text field inside `FieldTextInput`, `figureSheetRole`, `figureMakesSounds`, `defaultRole-*`, `figureColours`, `figureNamedByAi`); existing figures_tab and ai_scan tests pass unchanged. New `ai_results_test` (sheet: four sizes × de/en with undo, edit, tag removal, size; text scale 1.3 without a record).
- T3 done: `ai_results_pager.dart` (`AiResultsPager`: per drawing a picture page and its cut-outs left to right, plates left out; `PageView` with kept-alive pages so typed text survives a swipe; big "Back"/"Next", page dots (a "3 / 14" count above 12 pages), "Done" in the app bar; landscape and tablets: image left, fields right); entry points: the analysis result's "Check the results" (`aiAnalyzeCheck`, primary; "Done" became a text button), `FigureReviewScreen.checkAiResults` (from the scan screen when its AI run started: the last save replaces the review with the pager for the analysed drawings, else it closes as before), the image menu's "AI results" (`drawingAiResults`, analysed drawings only); strings de + en. Tests: `ai_results_test` pager at four sizes × de/en (undo the title, rename, swipe, back keeps the text, done), text scale 1.3 phone + tablet, "Check the results" after an analysis; `review_screen_test` (2: goes on to the pager / closes without an analysis); `integration_test/ai_scan_test.dart` (a) after the review: undo the first figure's AI name (and role/view where the AI changed them), swipe, rename the next, page to the end, done, the library has it; screenshots `ai-results-<locale>`; (b) "Check the results" after the menu analysis. Decisions: (a) the review has no done step, so "after the review" means its last save goes on to the pager (owner: "review step afterwards"); (b) the pager shows every cut-out of the drawing, also ones the AI didn't match (no undo there), so the family swipes through all elements; (c) pages load once; edits go to the library at once. Deviation: no "found by the AI" mark on figure pages: plan 4 keeps that mark in the review only (not saved), so the pager can't know it.
- T4 done: ADR-0017 third amendment (where, shared fields, undo rule, tags, typing limits), `docs/modules/drawings.md` ("Checking the results", structure table, layout), glossary ("AI results"), `TASKS.md` (new line ticked; English-tag and check-results lines ticked with plan 5's part), `docs/log.md`. OKF validator conformant (2 known warnings), boundaries 0, SPDX 0.
- Gates (2026-12-17, before the review): format, analyze, boundaries 0, SPDX 0, OKF conformant (2 known warnings), full `flutter test` 1505 passed / 1 skipped. Local iOS, first round (iPhone 18 Pro, iOS 27.2): `review_test` and `library_views_test` passed; `ai_scan_test` failed in (a) and (c): the review's "N figures saved" note lay over the pager's "Next" (real: the bar is now the Scaffold's `bottomNavigationBar`, so a note shows above it; widget test asserts "Next" is hittable with the note shown), and (c) now lands in the pager after the review (test taps "Done").
- Code review (`/code-review` medium on the branch): 2 findings, both confirmed and fixed: the figure sheet showed the description rows before (or without) the stored description, so an early tap or a failed read wrote a description holding only that field, wiping the AI's others and marking them the family's; and the loaded description then overwrote what was typed. Now the rows appear only once the metadata is read (a failed read: no rows; the sheet handles the error itself). Tests: pending read → no rows, then rows with the stored values and an edit keeps the rest; failed read → no rows.
- Final checks (head before the push): format, analyze, boundaries 0, SPDX 0, licences allowlisted only, OKF conformant (2 known warnings), full `flutter test` 1509 passed / 1 skipped. Local iOS (iOS 27.2) on the final code: `ai_scan_test` passed on iPhone 18 Pro and iPad Pro 13-inch (M5) (the phone needed the swipe to start from the heading scrolled back into view: a test fix); `review_test` passed on both (before the review fixes, which don't touch the review); `library_views_test` passed on both (iPhone on the final sheet code). Simulators shut down.
- Push intent: `git push -u origin feat/ai-results-review`, then the PR against `main`.
- Pushed `01ec32e` (`feat/ai-results-review`); PR #85 https://github.com/AlSherif/kritzel-theater/pull/85 against `main`. Runs on the head: CI 49969162937, Platform 49969162945, CLA 49969163270 (completed). Waiting for CI; this note stays local until the next push.
- Merge intent: PR #85 with a merge commit (CI green on `01ec32e`: checks, android-build, six android shards, platform, cla).
- Merged: PR #85 as `d1ee571` (merge commit), 2026-12-17.
- Done: plan ai-results-review delivered and merged (PR #85, `d1ee571`); notes moved onto `feat/stage-set-drafts`. Not to be resumed.
