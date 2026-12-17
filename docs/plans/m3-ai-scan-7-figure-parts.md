---
type: Plan
title: "M3 · AI scan · 7/7 · Find a figure's parts"
description: "An action on one figure (figure sheet, AI results pager) or on several figures of an image (chosen with the existing figure chooser) asks the AI for the figure's parts: label, short description, rough box, attach point, what it is attached to and the kind of connection. The parts are stored in the figure's description, shown on the figure with an undo, and are the groundwork for animating parts and re-attaching cut-out parts in M6. Runs only if the owner says go after plan 2's evaluation."
tags: [plan, drawings, ai, parts, ui, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T19:00:00Z }
contract_version: 3
plan_id: figure-parts
milestone: M3
batch: "AI scan"
revision: 1
mode: detailed
baseline: 0ee9a6c
---
# M3 · AI scan · 7/7 · Find a figure's parts

Ticket: none. TASKS.md, M3: "The AI scan's JSON schema and the metadata store leave room for parts per figure …", as
the owner decided on 2026-12-15: parts are not part of the scan but "a direct action to be executed on one or more
selected figures. That way the main scan stays focused and only where needed we do an additional scan." Batch plan 7
of 7 (last); builds on plan 2 (`DrawingAnalyzer.findParts`, the parts request and its evaluation, ADR-0017), plan 3
(description v2 with the empty `parts` field, the run rows, consent and send notice) and plan 5 (shared field rows,
undo rule, pager). Mode **detailed**: a new persisted table, a new request to an external service from the app, and
new UI.

**Precondition:** the owner said go for this plan at plan 2's T5 (recorded in plan 2's execution notes and its PR). If
the owner said no, this plan is not executed: its execution notes carry "Dropped by the owner at plan 2 T5 … Not to be
resumed." and plan 6 closed the batch.

## Owner decisions this plan rests on (2026-12-15)
- **Purpose:** the main use is animation, and parts also serve composition. (a) A part is marked inside its figure
  (name, description, outline or box) and animated there. (b) A part is cut out as a figure of its own and attached
  again through a relationship that marks the attachment point on both figures and says what kind of attachment it is,
  so characters can be recomposed with new parts and the joint adjusted. This plan records the AI's groundwork for
  both; cutting parts out, outlines, relationships between figures, joints and weights are the M6 parts spike.
- Parts are a separate request per figure, run only on the figures the family picks.

## Outcome and scope
- **Outcome:** "Find parts (AI)" / "Teile finden (KI)" works on one figure from the figure sheet and the AI results
  pager, and on several figures of an image from the image menu. The parts are saved with the figure and shown on it,
  with an undo back to what was there before.
- **Acceptance:** unit tests (record, apply, undo, re-run), widget tests (four sizes, de and en), the integration test
  with a fake analyzer; CI green; the owner's check on a device with their key (pending manual acceptance).
- **Non-goals:** no animation and no use of parts in the theater; no cutting out of parts, no outlines, no
  relationships between figures (M6 parts spike); no editing of a part's box or attach point by hand (only removing a
  part); parts are never asked for automatically, also not after a scan.

## Repository and architecture
- After plans 2–5: `DrawingAnalyzer.findParts(PartsInput)` / `estimateParts`, `FigureParts`, `PartFinding`,
  `PartLink`, `partsFormatVersion` (`drawings/domain/drawing_analysis.dart`, `drawings/data/ai/`); figure description
  v2 with `parts` (empty) in `metadata_codec.dart`; the scan record table `drawing_analyses` (schema 9); the run rows
  with waiting / running / done / failed and "try again", "Stop", `ensureAiConsent`, `AiSendNotice.forRequests` (plan
  3); `FigureFields` with the undo rule `canUndo` / `beforeValue` (plan 5, `drawings/domain/stored_analysis.dart`).
- `DrawingFigureChooser` (`drawings/presentation/drawing_figure_chooser.dart`, exported): a drawing with its figures'
  outlines, numbered and tappable, the marked ones hatched; used today by "stage set from an image". CLAUDE.md "Reuse
  screens and flows": the parts selection uses it, not a new selection UI.
- Everything stays inside `drawings`; no new module dependency (`drawings → ai_access` exists).

```mermaid
flowchart LR
  S["figure sheet / AI results pager (changed): Find parts"] --> R
  M["image menu: Find parts of figures (new)"] --> C["DrawingFigureChooser (unchanged)"] --> R
  R["parts run: consent, send notice, one request per figure (new)"] --> A["DrawingAnalyzer.findParts (plan 2)"]
  R --> L["DrawingLibrary.applyParts (new)"]
  L --> D[("figure description v2 parts + figure_part_analyses (new, schema 10)")]
  S --> O["parts row + overlay on the sprite (new)"]
  O --> D
```

## Decisions
1. **Record (drift schema 9 → 10, new table `figure_part_analyses`):** `figure_id` (PK → figures, cascade),
   `analysed_at`, `model`, `format_version` (`partsFormatVersion`), `language`, `result_json` (the parts the AI
   returned), `before_json` (the figure's parts before this run). Additive migration; nothing existing changes.
2. **Where parts live:** in the figure description v2 `parts` (plan 3), each with `label`, `summary`, `box` and
   `attach` in 0..1 of the figure's sprite, `attachedTo` (index or null = body), `link`. No format version change.
3. **Applying (`DrawingLibrary.applyParts(figureId, FigureParts)`, one transaction):** writes the record (before =
   current parts) and replaces the description's `parts`. A run is always explicitly asked for, so it replaces the
   parts after the confirmation (Decision 5), also parts the family edited; undo brings them back.
4. **Undo and edits:** the parts row follows plan 5's undo rule with the parts list as one field: undo shows while the
   current parts equal the record's result and differ from `before`, and writes `before` with `byFamily: true`.
   Removing a part (✕ on its chip) is a family edit of the field.
5. **Entry points:**
   - Figure sheet and the pager's figure page: the parts row of `FigureFields` has "Find parts (AI)" when the figure
     has none, and "Find again" in its menu when it has some.
   - Image menu: "Find parts of figures" (`drawingFindParts`) opens a screen with `DrawingFigureChooser`; actors are
     marked at the start, a tap toggles; the button reads "Find parts of N figures". Figures that already have parts
     show a small mark in the list below the chooser.
   - Before sending: `ensureAiConsent`, then `AiSendNotice.forRequests` for the N requests. If any chosen figure
     already has parts: "3 of 5 figures already have parts. Find them again? This replaces them." Then the run rows
     of plan 3, one row per figure, "Stop" ends after the current request; nothing is retried automatically. If plan
     3's run rows are tied to the scan session, extract them into a shared widget (executor decides, records).
6. **Request input:** the library builds `PartsInput` from the stored sprite (laid on white, scaled as plan 2
   defines) with the figure's name and `what`. Only the figure goes out: a cut of the paper area, within the privacy
   rule (consent and `data_collection: deny` through the gateway).
7. **Display:** the parts row shows the labels as chips; while it is open, the sprite above shows each part's box,
   attach point and a line to its parent part (`presentation/parts_overlay.dart`, a `CustomPainter`); tapping a chip
   highlights that part. A short summary like "left wing · joint at the shoulder" as the chip's tooltip.
8. **Failures:** as plan 3 (friendly per-figure messages; not connected opens the AI settings behind the gate).
   Nothing about requests is logged (the existing guard test covers the new code).

## Tasks
### T1 — Schema 10, record, apply, undo
`drawings/data` (drift table, migration 9 → 10, `applyParts`, record read), the port additions in
`drawings/domain`, `build_runner` output; unit tests: migration (empty table), apply (record, replace), undo, re-run
keeps the latest record, removing a part.
### T2 — Parts row and overlay
`figure_fields.dart` (parts row), `parts_overlay.dart`, `figure_sheet.dart`, `ai_results_pager.dart`; strings in
`app_en.arb` / `app_de.arb`; widget tests at four sizes in both languages (row empty and filled, overlay, undo).
### T3 — Run from the image menu
`images_tab.dart` (`drawingFindParts`), a screen `find_parts_screen.dart` with `DrawingFigureChooser`, the run rows,
confirmation; widget tests at four sizes; integration test `integration_test/figure_parts_test.dart` with a fake
analyzer: image menu → choose two figures → find parts → figure sheet shows the parts → undo → empty again.
Screenshots `figure-parts-<locale>`.
### T4 — Docs
ADR-0017 amendment (the parts action, record, undo), `docs/modules/drawings.md` (schema 10, the parts flow),
glossary ("part"), `TASKS.md` (tick the parts line with this plan's link; the M6 parts spike line notes the parts the
AI found as its input), `docs/log.md`, `CLAUDE.md` "Batches" (no batch current; the AI scan batch done with its PRs;
next: M4 planning — the offline batch comes after M4's story flow).
### T5 — Delivery
Branch `feat/figure-parts`; batch pipeline; as the last plan of the batch, the close-out on `docs/close-ai-scan`,
pushed, opened as a docs-only PR and merged once green (CLAUDE.md). Local iOS: the affected integration files on the
iPhone and iPad simulators.

## Verification
Local gates (`build_runner` for the drift change; its output committed), `flutter test`, boundaries, SPDX, docs
validator; integration files on Android and the iOS simulators; CI `checks`, `platform`. Each UI change at phone and
tablet sizes in portrait and landscape. Pending manual acceptance: the owner finds parts of a few figures on a device
with their key.

## Authority
Edits to the paths in T1–T4, adjacent tests and generated files; the schema bump with its migration. Batch pipeline
for VCS. Stop if a needed change touches `ai_access`'s public interface beyond what plans 2 and 3 added (ask first).

## Review
Revision 1 — self-reviewed by the planning session (2026-12-15), after the owner's parts decision; the architecture
check of the batch covers it (inside `drawings`, existing dependency, data owned by `drawings`).
Approved by the owner on 2026-12-15 (the batch of seven, with the evaluation run of up to 2 USD on the owner's key).

## Execution notes (nonbinding)
- Start: baseline 0ee9a6c, now on `feat/figure-parts` from origin/main 0ec9db5 (plans 1–6 merged as PRs #78, #79, #81, #83, #85, #86; CI PRs #80, #82, #84) with plan 6's three close-out commits. Files changed before the first edit: none. Owner's go at plan 2's T5 (2026-12-16): parts only on explicit request per figure or set of figures; conditions: suggestions only, no request under about 200 px (say so), re-measure on the cut-out on white. Adapted to plans 2–6: drawings is at schema 9 (plan 6 bumped `stories.sqlite` only), so the new table makes it 10; shared rows in `lib/core/widgets/field_row.dart`; nothing the AI returns is cut or dropped. Task 0 first (coordinator): the three fixes in plan 5's code from TASKS.md ("Before the batch closes or at M4 planning").
- Task 0 done (three `fix(drawings)` commits, TASKS.md line ticked): (1) `setFigureDescription` / `setDrawingDescription` throw a `StateError` and leave a description a newer version wrote as it is (both the family's and the AI's path; the UI's failed-write handling shows "That didn't work"); (2) decided: keep the value from before the AI first changed it (`AppliedFigure.firstBefore`, `firstBeforeDescription`, `AppliedAnalysis.firstBeforeDrawing`; a field that still holds the previous analysis's value carries that record's "before") rather than offering no undo, because the family can then always get back what they had; (3) a failed write puts back only its own field's value, text and mark (figure and picture fields). Tests: `analysis_library_test` (newer description, second analysis), `ai_results_test` (two failed-write tests). The "found by the AI" mark (optional): not taken, line left open (it needs a stored mark per figure; the scan record can't tell a figure the cut assist made from one the review matched).
- T1 done: schema 9 → 10 (`figure_part_analyses`: `figure_id` PK cascade, `analysed_at`, `model`, `format_version`, `language`, `result_json`, `before_json`; schema dump v10, generated helpers, migration test with data and the upgraded library), `data/parts_record_codec.dart` (record version 1, extras kept), `StoredParts` (`canUndo`, `undone`, `firstBefore`) in `domain/stored_analysis.dart`, port `partsRecord` / `applyParts` (one transaction; replaces the parts as the AI's and drops the family's parts mark, other fields kept; unknown id or plate → ArgumentError, a newer description → StateError). Decision: a second run's "before" follows Task 0's rule (the parts from before the AI while they still are the previous run's answer). Tests: `parts_library_test.dart` (8), migration v9 → v10 (2).
- T2 and T3 done: parts row in `FigureFields` (figure sheet and the pager's figure pages: "Find parts (AI)", "Find again" in the row's menu, chips with tooltip, ✕ removes a part and moves its children to its parent, undo; under 200 px "too small", no send), `parts_overlay.dart` (boxes, attach points, line to the parent; chip tap highlights), `figure_parts_run.dart` (`FigurePartsRun`, own class beside `AiScanRun` because that run is tied to pictures and scan records; failure messages shared), `figure_parts_widgets.dart` (`findPartsWithAi`: one question with the send notice and the "N of M already have parts … replaces them" line, then consent, then the progress rows), `find_parts_screen.dart` (image menu `drawingFindParts`, `DrawingFigureChooser`, actors big enough chosen first, marks for too small / has parts; stays open after the run with its marks refreshed). Decisions: the overlay sits in the parts row on its own sprite (the sheet's and pager's sprites belong to other widgets), shown whenever there are parts — a deviation from Decision 7's "the sprite above"; the replace warning is inside the single question dialog; `PartsInput` is built by the run from `spriteBytes` (no new port method); the menu entry is always shown (the screen says when no figure is big enough). Tests: `test/features/drawings/figure_parts_test.dart` (24: rules, run, sheet and image menu at four sizes × de/en, remove / find again / cancel, failure and retry, pager), integration `integration_test/figure_parts_test.dart` (en, de; screenshots `figure-parts-chooser-<locale>`, `figure-parts-<locale>`; passes on the iPhone 18 Pro simulator).
- Re-measure done (owner-accepted real requests, key read only inside the command): `KRITZEL_EVAL_PARTS=cutout` in the eval harness (each expected actor cut out as the app cuts it, sprite on white exactly as `PartsInput` is prepared); `meta/muse-ember-1.1@minimal` and `anthropic/claude-haiku-5.5@medium`, budget 0.50 USD: 34 requests, **0.0170 USD** spent, 17/17 valid each (one of 18 actors gave no cut), Muse Ember 5.6 parts per figure in 2.5 s, Haiku 3.8 in 6.2 s; under 200 px still valid but coarser or invented → the 200 px threshold stays (no plan change). Raw answers in `docs/evaluations/ai-scan/parts-cutout/`, section in `docs/evaluations/ai-scan.md`; overlays local in `build/eval/parts-cutout/`; the key is in no file.
- T4 done: ADR-0017 fifth amendment (finding parts; also the three fixes), `docs/modules/drawings.md` (schema 10, "Finding parts", level-2 node, AI scan row), glossary "Part", TASKS.md (parts line ticked, M6 spike input note, batch done line, the owner's device checks of the batch as a new open line), `docs/log.md`, CLAUDE.md "Batches" (none current; AI scan done with PRs #78–#86 and #87, this plan's PR number expected; next M4's story flow, then the offline batch). OKF validator conformant.
- Checks: format, `flutter analyze` (no issues), `flutter test` (1612 passed, 1 skipped: the paid eval), `check_boundaries.py` (0 violations), `check_spdx.py` (0), `check_licenses.sh` (all allowed), `build_runner build` (no diff), OKF validator (conformant, 2 tolerated warnings). Local iOS (iPhone 18 Pro and iPad Pro 13-inch (M5) simulators, iOS 27.2): `figure_parts_test`, `ai_scan_test`, `library_views_test` all passed on both; simulators shut down. A first iPhone run failed in `de` only: `tester.pageBack()` finds the back button by its English tooltip; the test pops the screen's navigator instead.
- `/code-review` (medium): two findings, both in plan 6's `stories` code already on main (PR #86), confirmed and fixed here as `fix(stories)` commits: (1) "One stage set per picture" made at most six stage sets (`images.take(maxScreens)` also on that path): it now takes every picture, and one stage set from more than six pictures says it uses the first six (`fromImagesCapped`, de + en; widget test); (2) describing a stage set again with the same answer dropped the field's change (undo gone, later analyses took it for the family's): a field still holding the previous analysis's value now carries that change, and a changed answer keeps the value from before the AI first changed it as "before" (the same rule as Task 0's fix 2; tests in `stage_set_analysis_test.dart`, one existing expectation updated on purpose). Rerun: stories, architecture and `ai_results_test` 311 passed; format and analyze clean.
- Intent: push `feat/figure-parts` with `-u origin` and open the PR (title `feat(drawings): find a figure's parts with the AI`); no merge (the coordinator watches CI).
- Pushed `feat/figure-parts` (head 81f862a) and opened PR #87 (https://github.com/AlSherif/kritzel-theater/pull/87); runs on 81f862a: CI 49997208727, Platform 49997208783, CLA 49997208631 (passed). Not merged; the coordinator watches CI. This commit stays local.
- Intent: merge PR #87 with a merge commit at head 81f862a (CI green per the coordinator).
- Merged PR #87 with a merge commit: c6312fd76677cb52f5d9f21ec33ab3497d7c6514 (state MERGED). Close-out on `docs/close-ai-scan` from origin/main with the notes commits cherry-picked; `feat/figure-parts` deleted locally (it differed from this branch only in this file) and on the remote by GitHub; `git fetch --prune`.
- Done: delivered and merged as PR #87 on 2026-12-17; the batch "AI scan" is closed (PRs #78, #79, #81, #83, #85, #86, #87); pending: the owner's device checks with a key (TASKS.md). Not to be resumed.
