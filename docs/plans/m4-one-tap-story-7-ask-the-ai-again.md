---
type: Plan
title: "M4 · One-tap story · 7/8 · Edit a figure and ask the AI again"
description: "After the family changed a figure the AI found (its cut in the review, its name or its parts), 'Ask the AI again' sends that one figure for a new assessment: its cut-out on white with its current name and 'what' as text, a paid request on the vision slot behind the send notice, consent and cost gate; the answer (name, default role, makes sounds, orientation, size class, what, description, tags) is stored at once in a per-figure record (drawings.sqlite schema 12) and applied under the rule that the family's values win, with the undo the AI results already show. A use case in ai_scan; the action sits on the AI results' figure page next to 'Put back into the background' and in the figure sheet. Live check within 0.05 USD."
tags: [plan, drawings, ai-scan, library, ai, figures, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: ask-the-ai-again
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 7/8 · Edit a figure and ask the AI again

Ticket: none. TASKS.md, M4: "Edit a figure and ask the AI again (owner, 2026-12-18): change a figure the AI found (its
cut, its name or parts) and send it for a new assessment, next to putting it back into the background → batch
"One-tap story" (owner, 2026-12-19)". Inputs: [ADR-0017](../architecture/adr/0017-ai-scan.md) (the scan record, matching,
whose value wins, the AI results and their undo, finding parts), the [review](../evaluations/architecture-review-story-writing.md)
("a per-figure scan request in `ai_scan`, through D1's use case"), plans 1, 2 and 6 (the step use cases, the chain, the
parts request with the mouth); plan 1's "Rules for every plan of this batch". Batch plan 7 of 8. Mode **detailed**: a
new AI request, a new persisted record (drift schema bump), paid requests.

## Outcome and scope
- **Outcome:**
  - **Request:** `DrawingAnalyzer.assessFigure(FigureInput)` and `estimateFigure(FigureInput)` (`FigureInput`: the
    figure's sprite laid on white at most 768 px, as `PartsInput` is built, its current name and "what", the app
    language); answer: the scan's figure object without the box (name, role, makes sounds, view and heading, size class,
    what, summary, tags; colours stay measured on the device), in the same portable schema rules and the same parser
    that keeps everything; `figureAssessmentFormatVersion = 1`; result `FigureAssessment` (a `FigureFinding` without a
    box, its model, cost, language, extras).
  - **Record and apply:** table `figure_assessments` (one row per figure, the latest: the answer whole, model, format
    version, language, time, what the apply changed), `drawings.sqlite` schema 12, additive; `DrawingLibrary.
    applyFigureAssessment(figure, assessment)` stores and applies in one transaction with `apply_rules.dart`: only the
    fields the family didn't set, the family's name always kept; the undo rule of the AI results covers the changed
    fields (`AppliedFigure.canUndo` as for a scan's figure).
  - **Use case:** `ai_scan/domain/reassess_figure_use_case.dart` (`estimate`, `run`: `canStore` → `assessFigure` →
    `applyFigureAssessment`; typed failures as the scan's; the answer is stored even when the family left).
  - **Where:** "Ask the AI again" ("Die KI nochmal fragen") on the AI results' figure page next to "Put back into the
    background", and in the library's figure sheet (`FigureFields`' action row); after the review saves a changed
    cut-out of a figure that has a scan finding, the review's "saved" note offers "Ask the AI again" for it. A figure
    under `AnalysisLimits.minPartsLongSide` or a plate isn't sent (the row says it is too small, as for parts).
  - Send notice with the estimate, `ensureAiSend`, progress, failure messages, "Try again" and "Stop" as the parts run.
- **Acceptance:** adapter tests with recorded answers (complete, extras kept, a cut answer invalid); apply tests (the
  family's name and every family-set field stay, the AI's earlier values are replaced, undo goes back to the value
  before this assessment); migration test to schema 12 (`drawings_tables_test.dart` covers the new table); widget tests
  of the action at the four sizes in both languages; integration test `integration_test/ask_the_ai_again_test.dart`:
  rename a figure the AI found, "Ask the AI again" (fake gateway), the description changes, the name stays, undo works;
  phone and tablet. The live check: answers valid for the six photos' actors, names kept when the family's name is sent.
- **Non-goals:** no re-scan of the whole drawing from here (the image menu has it); no change to the scan record or the
  matching; no new slot; no AI-made cut (the cut stays local).

## Repository and architecture
- `drawings/ai_scan/domain/drawing_analyzer.dart` (`DrawingAnalyzer`, `PartsInput`), `ai_scan/data/ai/scan_request.dart`
  (the figure node of the scan schema, reused), `scan_response.dart`, `answer_reading.dart`, `openrouter_drawing_analyzer.dart`,
  `opencv_ai_image.dart` (sprite on white); `library/domain/apply_rules.dart`, `stored_analysis.dart` (`AppliedFigure`),
  `drawing_library.dart`, `library/data/drift_drawing_library.dart`, `drawings_database.dart` (schema 11 →
  12), `scan_record_access.dart` (beside it, a small accessor for the new table); `ai_scan/presentation/
  ai_results_pager.dart` (figure page, "Put back into the background"), `figure_fields.dart`, `figure_parts_run.dart`
  (the run pattern); `library_tabs/presentation/figure_sheet.dart`; `review/presentation/review_screen.dart` (the saved
  note).

```mermaid
sequenceDiagram
  participant P as AI results page or figure sheet (changed)
  participant U as ReassessFigure use case (new, ai_scan/domain)
  participant A as DrawingAnalyzer.assessFigure (new)
  participant L as DrawingLibrary.applyFigureAssessment (new)
  P->>P: notice with estimate, ensureAiSend(vision)
  P->>U: run(figure)
  U->>A: sprite on white + name + what
  A-->>U: FigureAssessment (kept whole)
  U->>L: store record, apply (family's values win)
  L-->>P: changed fields with undo
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. One figure, its cut-out | The figure's sprite on white (as the parts request), not the whole drawing | It assesses what the family changed (the cut); only the cut-out leaves the device | owner, ADR-0017 |
| 2. The family's name as a hint | The current name and "what" go as text; the answer's name is used only when the family didn't set the name | "Whose value wins: the family's" (ADR-0017) | ADR-0017 |
| 3. Own record | `figure_assessments` (latest per figure), not a change to the drawing's scan record | The scan record is per drawing and matched by boxes; a per-figure record follows the parts' pattern and keeps the scan record (and "Lighting & looks"'s v3 of it) unchanged | isaqb |
| 4. Where | On the AI results' figure page next to "Put back into the background", in the figure sheet, and offered after the review saved a changed AI-found figure | "next to putting it back into the background"; reuse the existing screens | owner |
| 5. Always asked | Each send is the family's tap; never automatic after an edit | Paid requests only on request (consent rules) | rule |
| 6. Live check | The app's request on the 18 actors' cut-outs of the six real photos with the `vision` slot's default model, once with the expected names as the family's names; counts: valid, names kept, "what" and role against `expected.json`; at most **0.05 USD** | Proves the request on real cut-outs | owner |
| 7. Docs | ADR-0017 amendment (the per-figure assessment and its record), `drawings.md`, glossary ("assessment"), `TASKS.md`, `docs/log.md` | Decisions in ADRs | rule |

## Tasks
### T1 — Request and answer
- Paths: `lib/features/drawings/ai_scan/domain/drawing_analyzer.dart`, `ai_scan/data/ai/figure_assessment_request.dart`
  (new, reusing the scan's figure node and reader), `openrouter_drawing_analyzer.dart`, `library/domain/
  drawing_analysis.dart` (`FigureAssessment`), recorded answers, tests; every `DrawingAnalyzer` fake gains the two
  methods.
- Check: `flutter test test/features/drawings/ai_scan`.

### T2 — Record and apply
- Paths: `library/data/drawings_database.dart` (schema 12, the table, the migration), the generated code,
  `library/data/figure_assessment_access.dart` (new), `drift_drawing_library.dart`, `library/domain/drawing_library.dart`,
  `apply_rules.dart`, `stored_analysis.dart`, tests (apply, undo, migration, table ownership).
- Check: `dart run build_runner build` (the generated files committed); `flutter test test/features/drawings/library
  test/architecture`.

### T3 — Use case and screens
- Paths: `ai_scan/domain/reassess_figure_use_case.dart` (new), `ai_scan/presentation/ai_scan_providers.dart`,
  `ai_results_pager.dart`, `figure_fields.dart`, a run widget like `figure_parts_run.dart`,
  `library_tabs/presentation/figure_sheet.dart`, `review/presentation/review_screen.dart` (the offer after a save),
  l10n, widget tests (four sizes, both languages), `integration_test/ask_the_ai_again_test.dart` (new).
- Check: `flutter test test/features/drawings`; the integration file on an Android emulator locally; CI runs it.

### T4 — Live check (paid)
- Decision 6; results in `docs/evaluations/ai-scan.md` (section "Asking again for one figure").
- Check: the dry run in CI; live within 0.05 USD. Stop if: the key's usage would pass the cap.

### T5 — Docs and delivery
- Decision 7. Batch pipeline: branch `feat/ask-the-ai-again`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/modifiers-round-2`.

## Verification
All gates of `CLAUDE.md` "Build & test"; adapter, apply and migration tests; widget tests; the integration suite on
Android in CI; the live check. Owner acceptance (pending, a few cents on the owner's key): fix the cut of a figure the AI
found on a new picture, rename it, ask the AI again on the phone and the tablet.

## Authority
Repository edits as listed (`drawings` ai_scan, library, library_tabs, review; `drawings.sqlite` schema 12 with its
migration; generated drift code; l10n; tests; `test/eval/**`; docs). Agreed extension: paid OpenRouter requests with
cut-outs of the six real test photos (`data_collection: deny`), within **0.05 USD** on the owner's key. No new
dependency. VCS writes as the batch pipeline describes. Blocking questions: none.

## Owner answers (2026-12-20)
None of its own (the defaults follow the owner's wording and ADR-0017's rules). On the marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed" For this plan (ADR-0026):
the assessment's parser keeps what it can't map in the record's extras as the scan parser does, and the AI results'
note on unknown elements (plan 2) counts them too; the stored assessment record follows rule (2) (the owner's "yes",
2026-12-20): unknown fields kept and written back, a newer record read as far as understood, tested with both.

Approved by the owner 2026-12-20 with the answers above.

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 2 (glow-tags) asks the scan for `light` and `glow` words and for sky bodies as fixed figures: the per-figure
assessment's request (this plan) reuses the scan's figure node, so it asks the same words; its live check and the
assessment record's format version (to 2, with a migration) are part of that plan's revision.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the request is a second
operation of the existing `DrawingAnalyzer` port in `ai_scan`, the record is owned by `drawings`' library like the
parts record, the process is a use case in `ai_scan/domain`, the screens are the existing AI results and figure sheet
(reuse rule). Approved by the owner 2026-12-20 with the answers above (revision 1).

## Execution notes (nonbinding)
- Start 2026-12-21: branch `feat/ask-the-ai-again` from `origin/main` 1d9b185 (plan 6 merged as PR #157) plus plan 6's
  closing notes commit c2d4149; baseline fe5f95c (since then plans 1–6: `FindParts`, parts format 2 with the mouth,
  descriptions v3, the one-tap chain; the request, record and apply pieces this plan reuses are as it describes);
  worktree clean before the first edit.
- T1 done (bca5aec): `DrawingAnalyzer.assessFigure`/`estimateFigure`, `FigureInput`, `canAssessFigure` (= the parts
  rule), `FigureAssessment` (the `FigureFinding` with model, cost, language; `extras` = the finding's);
  `figure_assessment_request.dart` reuses the scan's figure node: `scanFigureProperties` and `figureFieldLines()` were
  extracted from `scan_request.dart` (the scan's prompt and schema checked byte-identical before/after) and the
  assessment asks them without `box` and `colours` (colours measured on the device; a `box`/`colours` the model sends
  anyway is kept in the extras, never applied); `readFigureFinding` shared with the scan parser; the name and "what" go
  as the parts request's text part (`partsFigureText`, one wording for both); an answer with none of the asked fields is
  invalid output. Every analyzer fake (unit, three integration tests, `tool/marionette_main.dart`) gained the two
  methods. Adapter and parser tests on recorded answers (`assessment_valid.json`, `assessment_extras.json`).
  `flutter test test/features/drawings/ai_scan`: 198 passed.
- T2 done (7395932): table `figure_assessments` (one row per figure: `result_json` = the record's fields and the
  finding's side by side, `applied_json` = the figure's changes as the scan record stores them), `drawings.sqlite`
  schema 12 (additive, `from11To12` creates the table; schema dump and helpers regenerated, the stray
  `test/features/stories/migration_test.dart` that `make-migrations` generated deleted); `FigureAssessmentAccess`
  (its own accessor, the table test counts 10 tables) and `figure_assessment_codec.dart` (record version 1, unknown
  fields kept in `StoredAssessment.unknown`/`appliedUnknown` and written back, a newer record read as far as understood
  and never replaced, a broken one reads as none); `analysis_codec.dart` exposes `findingToJson`/`findingFromJson` and
  `appliedFigureToJson`/`appliedFigureFromJson` (the scan record's JSON unchanged). `DrawingLibrary.assessmentRecord`,
  `applyFigureAssessment`, `canStoreAssessment`; `applyAssessment` = the scan's `applyFinding` (finding index 0).
  Decision: the undo and the next apply follow `latestApplied` (the newer of the drawing's scan entry and the figure's
  assessment), and the scan's apply uses it too, so an undo after any order of scans and assessments goes back to the
  value from before the AI first changed it (the established "first before" rule of PR #86), not to an earlier AI value;
  reason: one undo rule for both records. Decision: a newer description is left as it is (as the scan does), only a newer
  assessment record blocks the send. Tests: library (apply, family wins, undo/before, second assessment, scan after it,
  plate refused, cascade, unknown/newer/broken record), migration v11 → v12 (`migration_test.dart`; the plan's
  `drawings_tables_test.dart` is the table-ownership test, updated). `flutter test test/features/drawings/library
  test/architecture`: 336 passed; migration test 88 passed.
- T3 done (ce7c4d5): use case `ReassessFigure` (`ai_scan/domain/reassess_figure_use_case.dart`: re-reads the figure,
  refuses a figure too small or a newer record before sending, stores and applies, `Reassessed` with the changed-field
  count or `ReassessFailed`), `FigureAssessmentRun` and `askAgainWithAi` (`figure_assessment_widgets.dart`: the parts
  run's question with the send notice, progress, Stop, Retry, Settings, "n changes"), the action in `FigureFields`
  (`figureAskAgain` after the colours, `figureAskAgainTooSmall` under 200 px; pending name/what/summary saved first,
  the answer shown with its undo at once), on the AI results' figure page (the note on unknown elements counts the
  assessment's, `assessmentUnknownsOf`) and in the figure sheet; the review's saved note offers it
  (`reviewSavedAskAgain`) for `ReviewSession.recut` figures the AI found. l10n en/de (`askAgain*`). Decision: offered on
  every cut-out figure in the pager and the sheet, not only AI-found ones; reason: a family-cut figure gains the same
  fresh look, and the rule "the family's value wins" holds either way. Decision: no `reassessFigureProvider`;
  `askAgainWithAi` builds the use case as `findPartsWithAi` does; reason: a provider would have no user. Decision
  (after T4's live check): the "what" goes along only when the family set it; reason: the model repeated a sent "what"
  word for word 26 of 26 times and looked again without it. Tests: `ask_the_ai_again_test.dart` (use case, run, sheet at
  four sizes × en/de, cancel/failure/retry, AI results page at phone and tablet), review session `recut`, review saved
  note offer; `flutter test test/features/drawings`: 1146 passed (before the "what" rule; its file re-run: 14 passed).
  `integration_test/ask_the_ai_again_test.dart` passed on my own Android phone emulator clone (`AskAgain_Phone_Agent`,
  API 34, animations off): 2 passed (its "what sent" expectation changed after that run with the rule; CI runs it);
  the clone deleted afterwards.
- T4 done (5cb2f35): harness `test/eval/assessment_eval.dart` (runner `assessment_eval_test.dart`,
  skipped without a key; dry run `assessment_eval_dry_run_test.dart` in every `flutter test`). Live on
  `meta/muse-ember-1.1` (minimal, German), the 13 actors the app asks (the other 5 of the 18 are under 200 px, so the
  app doesn't offer the action there; deviation from "18 actors": the app's own rule), three passes (after the scan,
  the family's names = expected.json's names, the family's names without "what"; the third pass added after the first
  run showed the "what" repeated): 39 of 39 valid, every name sent kept, every actor an actor, a sent "what" repeated
  26 of 26 (hence T3's "what" rule). Spent 0.0086 USD by the harness's count over both runs (0.0037 + 0.0049); the
  key's usage 3.1296 → 3.1369 USD (+0.0073; cap 0.05). Results in `docs/evaluations/ai-scan.md`, "Asking again for one
  figure".
- T5 docs done (a1aef0e, d3f1af6): ADR-0017 amendment "asking the AI again for one figure", `drawings.md` (structure,
  level-2 diagram labels, data access, data model with `FIGURE_ASSESSMENTS`, the v11 → v12 migration, the section
  "Asking the AI again"), glossary ("Assessment (ask the AI again)"), `TASKS.md` (the task ticked; follow-up: keep the
  parts record across a review save), `docs/log.md`. Docs validator: conformant, 2 known warnings.
- Review (`/code-review` medium on the branch): 3 findings, all confirmed and fixed (5af97e8): (1) a review save
  replaced the figure rows and the cascade deleted the kept figures' assessment records: now read before and written
  back as the metadata is (test added); the parts record has the same pre-existing loss: a `TASKS.md` follow-up, not
  fixed here (outside the plan); (2) the review's late match of an assessed figure to an open finding
  (`applyAnalysisTo`) passed no "before" and looked older than the assessment: it now chains through `latestApplied`
  and drops the superseded assessment record (a newer version's stays; test added); (3) any `StateError` mapped to
  "not stored" without retry: only a newer record is "not stored" now (test added).
- Gates: `dart format` (0 changed), `flutter analyze` (no issues), `dart run build_runner build` (nothing changed),
  `check_boundaries.py` (0 violations), `check_spdx.py`, `check_licenses.sh`, `fetch_assets.py --check`, docs
  validator; full `flutter test` 3320 passed, 16 skipped (live evals without a key; partly before the review fixes).
  After the review fixes: `flutter test test/features/drawings test/architecture test/eval` 1225 passed, 16 skipped.
- Push intent: push `feat/ask-the-ai-again` to `origin` and open the PR (not merged by this session).
- Pushed `feat/ask-the-ai-again` at 75e7f89; PR #158 https://github.com/AlSherif/kritzel-theater/pull/158; runs: CI
  50753649568, Platform 50753649666 (CLA 50753649606 done). Not merged by this session; this note is local only
  (not pushed, to spare a platform rerun).
- Platform fix (coordinator's follow-up, 2026-12-21): PR #158's `android-test (phone 2/3)` failed at
  `cut_out_model_test.dart:107` twice (and `ai_settings_test` once at its withdraw step). Not plan 7's code (it doesn't
  touch the review's load path): the new test file moved `cut_out_model_test` to second place in the shard, starting
  about 2 min after the emulator's cold boot (failed at 2:04 and 2:11 after boot, passed at 2:42 and, in the nightly,
  4:54), when the boot's background work pushes the first model cut past the cut assist's 30 s limit. Fixed in CI, not
  the app (the 30 s is a product rule for real phones): `DEVICE_SETTLE` hook in `run_integration_tests.sh` with
  `android_settle.sh` (waits until the 1-minute load < 2, at most 240 s; self-test cases added), the test names the
  model call's outcome on failure, `ai_settings_test` waits for the Withdraw button. Local check on an own API 34 phone
  clone (2 cores, rebooted, as CI: build-once APK, `SHARD=2/3`): settled after 107 s, all 11 files passed (cut_out_model
  82 s); clone deleted. Gates: format, analyze, runner self-test, SPDX, boundaries, docs validator passed.
- Push intent: push the fix to `feat/ask-the-ai-again` and refresh PR #158's body.
- Pushed the fix at 05bf2a5; PR #158 body refreshed (links, Testing); runs: CI 50772215323, Platform 50772215263 (CLA
  50772209682 passed). Not merged by this session; this note is local only (not pushed, to spare a platform rerun).
- Done: merged as PR #158 (0b5cecd) after the CI fix for the emulator's cold-boot load (android_settle.sh, DEVICE_SETTLE) and one rerun of the known ai_results_test flake. Not to be resumed.
