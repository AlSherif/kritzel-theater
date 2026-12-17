---
type: Plan
title: "M3 · AI scan · 3/7 · Let the AI analyze and name the figures"
description: "Wires the AI scan into the app: 'Let the AI analyze and name the figures' at the end of a scan session (one request per photo, in the foreground, with consent, send notice, progress and retry) and from an image's menu; stores a scan record per drawing (what the AI said and the values it replaced), applies the results directly to the drawing and to the figures it matches by box (fields the family edited are never overwritten), writes the description metadata (codec v2 with categorized tags, summary, size class), marks analysed drawings and asks before analysing again."
tags: [plan, drawings, ai, scan, metadata, migration, privacy, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T18:00:00Z }
contract_version: 3
plan_id: ai-scan
milestone: M3
batch: "AI scan"
revision: 2
mode: detailed
baseline: 0ee9a6c
---
# M3 · AI scan · 3/7 · Let the AI analyze and name the figures

Ticket: none. TASKS.md, M3: "AI scan (owner decisions 2026-12-13 …)" and "The AI scan writes the `description` section
of `figure_metadata` / `drawing_metadata` through ADR-0014 …"; owner decisions 2026-12-15 (plan 2's list, plus below).
Batch plan 3 of 7; builds on plan 1 (scan session controller) and plan 2 (`DrawingAnalyzer`, ADR-0017, the confirmed
default model). Mode **detailed**: data leaves the device, a drift schema change with migration, a metadata codec
version bump, and new rules about whose value wins.

## Owner decisions (2026-12-15)
- The step is called **"Let the AI analyze and name the figures"** ("Von der KI analysieren und benennen lassen").
- **Apply directly:** the AI's values go straight into the drawing and its figures as a first result; the family
  corrects them (the per-field review with undo is plan 5). **What the family set itself is never overwritten.**
- **Analysed things are marked;** analysing again asks first and shows the cost.
- Every request is started by the family, in the foreground, one per photo (its own cost and retry); never in the
  background (CLAUDE.md hard rule).

## Outcome and scope
- **Outcome:** a family can analyse the photos of a scan session right after saving them, and any existing image from
  its menu; names, default roles, "makes sounds", orientation and descriptions appear on the drawing and its figures;
  analysed images carry a mark; the stored scan record makes plan 4 (cut assist) and plan 5 (review with undo)
  possible.
- **Acceptance:** unit, widget (phone + tablet, portrait + landscape, de + en) and integration tests with a fake
  analyzer; migration tests; CI green; the owner's check on a device with their key (pending manual acceptance).
- **Non-goals:** no figures made from unmatched AI boxes (plan 4: they are stored, not shown); no review pager or undo
  UI (plan 5); no stage set drafts (plan 6); no use of `sameAs`; parts only as the empty field in the description (plan 7).

## Repository and architecture
- Scan: `ScanSession` controller (plan 1) and `scan_screen.dart`; its end step lists the saved drawings and opens
  `FigureReviewScreen(drawings: …)`. Review: `review.dart` (`ReviewSession`, `ReviewFigure` with `orientationGuessed`,
  `PresortRules`), `review_controller.dart`, `FigureDraft` (`name`, `defaultRole`, `makesSounds`, box). Library port
  `DrawingLibrary` (`updateFigure(id, defaultRole, name, makesSounds, orientation)`, `figureMetadata`,
  `drawingMetadata`; `setDescription` "comes with M3"). Drift `drawings_database.dart` schema **8**. Metadata codec
  `metadata_codec.dart` (`descriptionVersion` 1; `FigureDescription(what, category, attributes, colours, source,
  editedByFamily)`, `DrawingDescription(title, themes, style, mood, source, editedByFamily)`). Image menu in
  `images_tab.dart` (`drawingShowFigures`, `drawingCutMore`, `drawingReview`, `drawingMakeStageSet`, …).
- `ai_access`: `ensureAiConsent(context)`, `AiSendNotice(request)`; `aiGatewayProvider`. Level-1 diagram in
  `docs/architecture/architecture.md`: `drawings -- "LLM adapter: name figures" --> ai_access`.

```mermaid
sequenceDiagram
  participant F as Family
  participant S as Scan end step / image menu (changed)
  participant C as ensureAiConsent
  participant A as DrawingAnalyzer (plan 2)
  participant L as DrawingLibrary (changed)
  participant R as Figure review (changed)
  F->>S: "Let the AI analyze" (N photos, notice with cost)
  S->>C: consent (gate + dialog once)
  loop each photo, in the foreground
    S->>A: analyze(straightened drawing)
    A-->>S: DrawingAnalysis or failure (retry per photo)
    S->>L: saveAnalysis(drawing, analysis)
  end
  alt new photos (no figures yet)
    S->>R: open review; presort matched to findings
    R->>L: saveFigures + applyAnalysis (fields, descriptions, record)
  else existing image with figures
    S->>L: applyAnalysis (match by box, protect family edits)
  end
```

## Decisions
1. **Scan record (drift schema 8 → 9, new table `drawing_analyses`):** `drawing_id` (PK → drawings, cascade),
   `analysed_at`, `model`, `format_version`, `language`, `result_json` (the parsed `DrawingAnalysis`, text only), and
   `applied_json` (per element — the drawing, and each matched figure by id and finding index — per field: the value
   before and the AI's value; findings left unmatched by index). One row per drawing; analysing again replaces it
   (its "before" values are the values just before that run). Codec in `drawings/data` with typed domain
   `StoredAnalysis` (`analysis`, `analysedAt`, `applied`, `unmatchedFindings`). No image data, no prompt.
2. **Whose value wins (fields):** schema 9 adds `figures.family_edited` (text, comma-separated field names, default
   empty). `updateFigure` gets a `byFamily` flag (default true): the UI's edits mark the field; the AI's apply passes
   false. Migration marks `name` as family-edited where a name exists (it was typed by the family; no AI existed);
   roles, sounds and orientation stay unmarked (they were automatic). Apply rule: a field is set by the AI only if it
   isn't family-edited; an orientation also only if it was guessed or never set; a name also when it equals the name
   the previous analysis set.
3. **Description codec v2** (`descriptionVersion` 2, migration from v1 in the codec): figure `what`, `summary`,
   `sizeClass`, `tags` (`{category: [words]}`), `colours`, `parts` (a list, always empty here; plan 7 fills it with the
   `PartFinding` fields of ADR-0017, box and attach point in 0..1 of the figure's sprite, so that plan needs no format
   change), `source`, `editedByFamily`; v1 `category` → `tags.kind`,
   `attributes` → `tags.form`. Drawing: `title`, `summary`, `tags`, `stageSetTitle`, `setting`, `source`,
   `editedByFamily`; v1 `themes` → `tags.theme`, `style` → `tags.style`, `mood` → `tags.mood`. Domain types change
   accordingly (`metadata.dart`). The port gains `setDescription` for figures and drawings (`byFamily` flag; a
   description with `editedByFamily` is never replaced by an AI apply, field by field as in Decision 2: the family's
   edited keys win).
4. **Matching (pure, `drawings/domain/finding_match.dart`, reused by plan 4):** figure boxes normalized to the
   drawing; greedy one-to-one on IoU ≥ 0.3, best first; then remaining pairs where each box holds the other's centre;
   the rest unmatched. Plates and fixed background figures take part like any figure.
5. **Applying (`DrawingLibrary.applyAnalysis(drawingId, StoredAnalysis)`, data layer, one transaction):** drawing
   description; for each match the fields (Decision 2) and the figure description; the record with before/after
   values. For **new photos** the review applies instead: `ReviewSession` takes the analysis, matches its auto-found
   figures to the findings before the family sees them (name, role, "makes sounds", orientation not guessed), and
   `saveFigures` is followed by `applyAnalysis` for the descriptions and the record.
6. **Flow at the scan end step** (in `ScanSession`): a button "Let the AI analyze and name the figures" with
   `AiSendNotice` for N pictures (additive `AiSendNotice.forRequests(List<AiRequest>)` in `ai_access`, which counts
   pictures and sums the estimates; drawings builds the requests through the analyzer's request builder — or, if that
   leaks `AiRequest` into domain code, the notice takes the count and an `estimate` callback; executor decides and
   records); `ensureAiConsent` first; then one request per photo in order, each row showing waiting / running / done /
   failed with "try again"; "Stop" ends after the current request; leaving the screen stops too. Then "Review figures"
   opens the review with the analyses. "Skip" keeps today's path.
7. **From an image's menu:** "Let the AI analyze" (`drawingAnalyze`); an analysed image shows a small mark on its
   thumbnail (and in the figure sheet: "named by the AI"); analysing again shows "Analysed on {date}. Analyse again?
   This costs about …" first. After the apply: a short summary ("5 figures named, 2 more found" — the latter only
   counted until plan 4).
8. **Failures:** mapped to friendly per-photo messages (not connected → opens the AI settings behind the gate; no
   credit; offline; rate limited; model unsupported → suggests another model in the settings; invalid output → try
   again). Nothing is retried automatically. Nothing about requests is logged (guard test).

## Tasks
### T1 — Schema 9, codec v2, port additions
`drawings_database.dart` (+ steps, generated code), `metadata_codec.dart`, `metadata.dart`, new
`domain/stored_analysis.dart`, `data/analysis_codec.dart`, `drawing_library.dart` (`saveAnalysis`, `analysis`,
`applyAnalysis`, `setDescription`, `updateFigure(byFamily:)`), `drift_drawing_library.dart`. Tests: migration 8 → 9
(names marked, empty table), codec v1 → v2 for both sections, unreadable newer versions read as absent, the apply
rules (every protection case), the record's before/after values, re-analysis replacing the record.
### T2 — Matching
`domain/finding_match.dart` with tests (IoU, centre fallback, one-to-one, empty lists).
### T3 — Review takes an analysis
`review.dart`, `review_controller.dart`, `review_screen.dart`: presort matched to findings; tests for named and
role-set review figures and for the apply after saving.
### T4 — Scan end step and image menu
`scan_session.dart`, `scan_screen.dart`, `images_tab.dart`, `drawing_thumbnail.dart` (mark), `figure_sheet.dart`
("named by the AI" and the family-edited marking through `updateFigure`), `ai_access` notice addition (+ its test),
strings in `app_en.arb` / `app_de.arb`. Widget tests at four sizes in both languages: progress rows, stop, retry,
re-analysis question, failure messages.
### T5 — Integration test
`integration_test/ai_scan_test.dart` with the analyzer overridden by a fake (recorded answers for two demo drawings):
scan two photos → analyse → review shows AI names and roles → save → library shows the mark and names; an existing
image → analyse → names applied, a family-edited name kept; analyse again → question → cancel sends nothing.
Screenshots `ai-scan-*-<locale>`.
### T6 — Docs
ADR-0017 amendment (record, matching, whose value wins, codec v2) and ADR-0014 note (description v2);
`docs/architecture/architecture.md`: level-1 arrow `drawings → ai_access` relabelled "AI scan: describe, name, find
figures" and the context view's OpenRouter exchange ("the straightened drawing; names, roles, descriptions, boxes");
`docs/modules/drawings.md`, `docs/modules/ai_access.md` (first consumer), glossary ("analyse"), `TASKS.md` (tick the AI
scan line and the description-metadata line with this plan's link), `docs/log.md`. Boundary check must still match
the diagram.
### T7 — Delivery
Branch `feat/ai-scan`; batch pipeline; close-out onto `feat/ai-cut-assist`. Local iOS: the affected integration files
(`ai_scan_test.dart`, `scan_test.dart`, `review_test.dart`) on the iPhone and iPad simulators (no native change).

## Verification
Local gates (`build_runner` for the drift change; its output committed), `flutter test`, boundaries (diagram labels),
SPDX, docs validator; integration files above on Android emulator and the iOS simulators; CI `checks`, `platform`.
Pending manual acceptance: the owner analyses a real drawing on a device with their key.

## Authority
Edits to the paths in T1–T6, adjacent tests, generated drift code, the additive `AiSendNotice` constructor in
`ai_access`. No new dependency. Batch pipeline for VCS. Stop if the apply rules can't be kept without changing what
`saveFigures` does for existing callers, or if a change to `ai_access` beyond the notice is needed.

## Review
Revision 1 — self-reviewed by the planning session, after the architecture check of the batch (2026-12-15).
Revision 2 (2026-12-15) — the figure description v2 gets the `parts` field (empty here; filled by plan 7).
Approved by the owner on 2026-12-15 (the batch of seven, with the evaluation run of up to 2 USD on the owner's key).

## Execution notes (nonbinding)
- Start: baseline 0ee9a6c, now on `feat/ai-scan` from origin/main bf1d619 (plans 1 and 2 merged as PRs #78 and #79) with plan 2's four close-out commits. Files changed before the first edit: none. Adapted to what plans 1–2 delivered and the owner's decisions of 2026-12-15/16 (never cut or drop an AI value; tags stored in English; the scan's failure messages; `extras`; findings without a box; default `meta/muse-ember-1.1` with its effort from config).
- T1 done: schema 8 → 9 (`figures.family_edited`, comma-separated field names; table `drawing_analyses` with `analysed_at`, `model`, `format_version`, `language`, `result_json`, `applied_json`; migration marks every stored name), description codec v2 (figure: what, summary, sizeClass, tags `{category: [words]}` incl. unknown categories, colours, parts, editedByFamily as a field list; drawing: title, summary, tags, stageSetTitle, setting, editedByFamily; v1 migrated in the decoder), `domain/stored_analysis.dart` (`StoredAnalysis`, `AppliedAnalysis`, `AppliedFigure`, `Change`), `data/analysis_codec.dart` (record JSON, extras and findings without a box kept), port: `analysis`, `applyAnalysis`, `applyAnalysisTo`, `setFigureDescription`/`setDrawingDescription` (`byFamily`), `updateFigure(byFamily:)`, `FigureDraft.familyEdited`, `Figure.familyEdited`/`namedByAi`, `Drawing.analysedAt`. Tests: `analysis_library_test.dart` (13), migration 8 → 9 (2), codec v1 → v2 and v2 round trips (`metadata_test`). Decisions: (a) **no separate `saveAnalysis`**: `applyAnalysis(drawing, analysis)` stores the record and applies it at once, also to a drawing without figures (every finding then unmatched); the review of new photos then calls `applyAnalysisTo(drawing, {figure: finding})` for the figures it saved, so a paid result is stored the moment it arrives and there is no "pending" state; (b) **limits (owner: never cut an AI value)**: `FigureLimits.maxNameLength` 40 → 1000 (≥ `AnalysisLimits.maxTextLength`, test), the family's typing limit is the new `maxTypedNameLength` 40 (a field showing a longer AI name allows its length, `typedNameLimit`); the AI's tags never go into the family's tags (`figure_tags`, `TagLimits` unchanged): they are stored whole in the description's `tags` and the record, which have no length or count limit; (c) the family's marks are set where the family edits: `updateFigure` (default `byFamily: true`) marks every field whose value changes (a role change that switches "makes sounds" marks both); `saveFigures` keeps a kept figure's marks, adds the draft's and every field the draft changes; (d) apply only sets a value the AI gave (an empty or missing value changes nothing, an empty description isn't stored); a plate takes only a name and a description; "makes sounds" the family set stays when the AI changes the role; the "previous AI name" rule uses the replaced record's applied names and clears the name's mark when it applies; (e) a description's family marks are per field (`FigureDescriptionField`, `DrawingDescriptionField`), v1's single flag maps to all or none; (f) the record has its own JSON version (`analysisRecordVersion` 1); a record this app can't read reads as none.
- T2 done: `domain/finding_match.dart` (`matchFindings`: IoU ≥ 0.3 best first, then mutual centre containment, one to one; `normalizedBox`), 5 tests.
- T3 done: `review.dart` (`ReviewFigure.ai`: the matched finding, the fields still showing the AI's value and the values before; `withFinding`, `withFindings` on the record's unmatched findings by `matchFindings`; `copyWith` with a name or orientation makes that field the family's; `carryOver` keeps the match), `review_controller.dart` (load: fresh figures in edit mode without saved figures and in "Cut more" take the stored analysis; save: drafts hold the values before the AI in the AI's fields, new figures' typed names and picked orientations are marked as the family's, then `applyAnalysisTo` with the saved ids), `figure_panel.dart` ("Named by the AI" under the name while it is the AI's). Tests: 4 in `review_session_test`, the review with an analysis at four sizes in `review_screen_test`. Decision: the review reads the analysis from the library (stored when it arrived) instead of being handed it, so a review opened later from the image menu ("Edit cut-outs" of a drawing without figures) shows the AI's values too. ARB strings for T3 and T4 added together (de + en).
- T4 done: `ai_scan_run.dart` (`AiScanRun`: one request per picture in order, waiting/running/done/failed/stopped, "try again", "Stop" after the running request, leaving stops the same way, each answer stored and applied at once by `applyAnalysis`, the summed estimate), `ai_scan_widgets.dart` (progress rows, failure messages incl. `dailyLimitMessage` and "AI settings" behind the parent gate for not connected / key / credit / model unsupported / daily limit, the image menu's question and progress dialogs, `analysisLanguageOf`), `scan_screen.dart` (the end step under `AiSendNotice.estimated`; "Find figures" and "Scan more" wait while a request runs), `images_tab.dart` ("Let the AI analyze"), `drawing_thumbnail.dart` (mark), `figure_sheet.dart` ("Named by the AI" until the family types another name; the sheet's writes go through `updateFigure`, the family's by default), `ai_access` `AiSendNotice.estimated` (+ test). Tests: `test/features/drawings/ai_scan_test.dart` (run, messages, image menu at four sizes, question in de/en, consent gate, failure with retry and settings, figure sheet de/en), `scan_screen_test.dart` (end step at four sizes, German with "Stop"). Decisions: the run lives in its own `AiScanRun` instead of `ScanSession` (the image menu reuses it; `ScanSession` keeps the photo rules); "N figures named" counts figures whose name came from the AI now (a family name or an unchanged AI name isn't counted); "Try again" and the main button both send failed pictures again (each tap is the family's, under the notice); a widget test that writes from the sheet and then analyses pumps the analysis in the test's zone (a write started there holds the database under `runAsync`; not an app issue).
- T5 done: `integration_test/ai_scan_test.dart`: a fake AI that "sees" what the real segmenter finds (no recorded answers needed, boxes match on every device), two demo drawings (`separateSheets`) scanned and analysed → the review shows the AI's names → saved → names and marks; an image saved without the AI analysed from its menu → the family's name stays; analysing again → question → cancel sends nothing; screenshots `ai-scan-notice|progress|review-<locale>`. Passed on the iPhone 18 Pro simulator (iOS 27.2).
- T6 done: ADR-0017 amendment, ADR-0014 note, architecture §3/§5 labels and table, `drawings.md` (level 2, data model, migration v9, "The AI scan"), `ai_access.md`, glossary ("Analyse"), log; TASKS.md after rebasing on `main`. Boundary check 0 violations, docs validator conformant.
- T7 review: rebased on `origin/main` 2ee3e8d (PR #80; no conflict), TASKS.md ticked (AI scan, description metadata, failure messages; partial notes on English tags, size class, results review) with two follow-ups (stage set name limit 40 vs. 1,000-character figure names; the stage_preview_test flake found by PR #80). `/code-review` medium on `origin/main...feat/ai-scan`: 6 findings, all confirmed and fixed (39be82c): a name the family cleared in the review was re-applied (now `ReviewAi.byFamily` marks the AI's fields the family changed or cleared); plates were matched and took big findings (plates are no longer matched); remaking a plate dropped its family marks (`storePlate` keeps `familyEdited`); "Find figures again" dropped the AI's values (it runs the analysis again, a finding already shown isn't offered twice); a deleted figure kept its finding used (read as open again); an unreadable (newer) description was overwritten by the AI (left as it is). Gates: format, analyze, boundaries (0), SPDX, licences, build_runner (no change), docs validator, `flutter test` 1430 passed before the fixes; iOS before the fixes: `ai_scan_test` iPhone + iPad, `scan_test` and `review_test` iPhone + iPad all passed.
- Delivery: after the fixes `flutter test` 1435 passed; iOS `ai_scan_test` and `review_test` passed again on the iPhone and the iPad (simulators shut down). Pushed `feat/ai-scan` at 717be89; PR #81 https://github.com/AlSherif/kritzel-theater/pull/81 (body from pr-summary, links at 717be89). Runs: CI 49940804483, Platform 49940804461 (in progress), CLA 49940804711 (completed). Not merged; waiting for CI and the orchestrator.
- Merge intent: CI green on 717be89 (Android tablet 3/3 passed on a rerun after a Maven Central download failure); merging PR #81 with a merge commit.
- Merged: PR #81 as 7b9332ea3ed4ef228ce21ce4c6831acec306b619 (merge commit); `feat/ai-scan` deleted locally and on the remote, `main` pulled.
- Done: merged 2026-12-17 as PR #81 (7b9332e); the owner's device check with a real key on a phone and a tablet is pending. Not to be resumed.
