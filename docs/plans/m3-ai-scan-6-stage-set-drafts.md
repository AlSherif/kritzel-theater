---
type: Plan
title: "M3 · AI scan · 6/7 · Stage set drafts from the scan, starting sizes, and analysing a stage set"
description: "After analysing photos, the family can make stage set drafts through the existing 'stage set from an image' flow pre-filled by the AI (one stage set with one scene per photo by default, or one per photo; movable figures and actors taken out where they were drawn; title and setting from the AI). A figure placed from the chooser starts at a size from its size class. A hand-built stage set can be analysed (its scenes rendered as one image plus its figures' names as text): it gets a description and tags, marked, with undo. Stage set format unchanged; the description lives in a new table."
tags: [plan, stories, drawings, ai, stage-sets, migration, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T18:00:00Z }
contract_version: 3
plan_id: stage-set-drafts
milestone: M3
batch: "AI scan"
revision: 2
mode: detailed
baseline: 0ee9a6c
---
# M3 · AI scan · 6/7 · Stage set drafts from the scan, starting sizes, and analysing a stage set

Ticket: none. TASKS.md, M3: "Stage set drafts from the AI scan (owner, 2026-12-13) …" and the owner's decisions of
2026-12-15: a recommended starting scale per figure; a hand-built stage set can be analysed and gets a description and
tags from its whole composition; a description, not a story prompt. Batch plan 6 of 7; builds on plans 3–5. It is the last plan if the owner dropped plan 7 at plan 2's T5 (see plan 7's execution notes).
Mode **detailed**: a second module sends data off the device, a stories schema change, and reuse of the existing
stage-set-from-image flow.

## Outcome and scope
- **Outcome:**
  - after analysing a scan session's photos (and reviewing them), "Make a stage set from these" opens the existing
    `makeStageSetFromImages` flow pre-filled: per image the AI's movable figures and actors taken out (fixed ones stay
    in the plate), placed where drawn with their default roles; the stage set's title and setting from the first
    photo's `stageSetTitle` / `setting`; a switch "one stage set per photo" saves one draft stage set per photo instead;
  - placing a figure from the figure chooser in the stage set editor starts it at a height from its size class;
  - "Let the AI describe this stage set" in a stage set's menu: one request, the result (description, tags by category,
    a title and setting suggestion where the family left them empty) is applied, marked, and checkable with the same
    field rows and undo as plan 5; analysing again asks first.
- **Acceptance:** unit, widget (four sizes, both languages) and integration tests with fake analyzers; migration test
  for `stories.sqlite` 1 → 2; CI green; owner's device check pending.
- **Non-goals:** no change to the stage set format or codec (owner decision 2026-12-13, item 4: until the M4 format
  change); no story generation; no AI call to build drafts (they are built on the device).

## Repository and architecture
- `stories`: `makeStageSetFromImages` (`stage_set_from_images.dart`), `StageSetFromImageScreen` (chooses `takenOut`,
  `takenOutFigures(drawing, cutOuts, takenOut)` places them at their original places with default roles), the stage
  set editor and its figure chooser (`stage_set_editor_screen.dart`, `PlacedFigure.scale` relative to the base figure,
  `scaleRange(isLive)`), `StageSet` (`title`, `setting`, `screens`, `tags`), `stories_database.dart` schema **1**,
  `FlatPainter.paint(FlatRecipe)` (2048 × 1152 JPEG of a base with figures, `library_flat_painter.dart`).
- Allowed: `stories → drawings, ai_access` (`architecture-rules.json`). Drawings' analysis results reach stories only
  through the `drawings` barrel (export what is needed: `DrawingFindings` fields via a read method such as
  `DrawingLibrary.analysis`, `FigureDescription.sizeClass`).
- Plan 5's field rows: if its row widget (label, value, edit, undo) is generic, it moves to `lib/core/widgets/` so
  `stories` can reuse it (no business rule in it); otherwise stories builds its rows from the same core pieces.
- Level-1 diagram: `stories -- "LLM adapter: write script" --> ai_access`.

```mermaid
flowchart LR
  subgraph drawings
    SA["StoredAnalysis (plan 3)"]
  end
  subgraph stories
    D["drafts: makeStageSetFromImages pre-filled (changed)"]
    Z["figure chooser: start size from size class (changed)"]
    P["StageSetAnalyzer port + adapter (new)"]
    T["stage_set_descriptions table, schema 2 (new)"]
  end
  G["ai_access: AiGateway"]
  SA -- "barrel: findings, size class" --> D
  SA --> Z
  P -- "contact sheet + names as text" --> G
  P --> T
```

## Decisions
1. **Drafts reuse the flow:** `makeStageSetFromImages` gets an optional `preselect` per image (the takenOut set and
   the title/setting); the screen shows the preselection and the family can change it as today. Preselection = the
   drawing's figures whose default role is movable or actor. Images without an analysis start as today.
2. **One stage set per photo:** runs the single-image flow per photo and saves each result directly as a stage set
   with the photo's suggested title (no editor per photo); the Stage sets tab then shows them. Default stays one stage
   set with one scene per photo (owner 2026-12-13).
3. **Start size from the size class** (figure chooser and drafts' figures added later, not the drafts' drawn places):
   target height as a share of the stage height — tiny 0.12, small 0.22, medium 0.35, large 0.55, huge 0.8 —
   converted to `scale` relative to the base figure and clamped to `scaleRange`; no size class → today's default.
   Constants in one place in `stories/domain`.
4. **Stage set analysis (`stories/domain/stage_set_analysis.dart`, port `StageSetAnalyzer`; adapter
   `stories/data/ai/openrouter_stage_set_analyzer.dart` on `AiGateway`, slot `vision`):** one request with **one
   image**: the scenes painted by `FlatPainter` and composed into a contact sheet (up to six scenes, 2 or 3 columns,
   long side ≤ 1536 px, JPEG 85); text: the scene count, the ways between scenes and, per placed figure, its name,
   role and description words (text metadata from `drawings`, never image data beyond the sheet). Output (strict JSON
   schema with `maxLength`s, same tag categories as ADR-0017's drawing level): `summary`, `tags`, `title`, `setting`.
   Consent, notice, failures and "analyse again?" as in plan 3.
5. **Storage (`stories.sqlite` 1 → 2, additive):** table `stage_set_descriptions(stage_set_id PK → stage sets,
   cascade, description_json, version, source, family_edited, analysed_at, model, applied_json)`; the stage set
   format and codec stay unchanged; a `.story` export doesn't carry it (M4 decides). Apply: `title` / `setting`
   only when empty (the family's words win); description and tags always into the new table; before/after values for
   undo as in plan 3.
6. **Where:** "Let the AI describe this stage set" in the stage set's menu (Stage sets tab and editor); its result
   shows in the stage set's details (the editor's info sheet) with the shared rows and undo; a mark on the stage set's
   card once analysed.

## Tasks
### T1 — Drafts and the switch
`stage_set_from_images.dart`, `stage_set_from_image_screen.dart`, the scan end step / review done step entry ("Make a
stage set from these", from `drawings` via the app's wiring or the existing cross-module callback pattern used by
"Make a stage set"; executor follows the existing pattern and records it), strings; tests.
### T2 — Start size
`stories/domain` constants and conversion, figure chooser in `stage_set_editor_screen.dart`; unit and widget tests.
### T3 — Stage set analysis
Port, adapter, contact sheet painter (`stories/data`), schema 2 with migration and generated code, apply rules,
menu entries, details rows with undo (core row widget per "Repository"), mark; tests with a fake gateway (request:
one image, text parts without image data; failure mapping), migration test.
### T4 — Integration test
`integration_test/stage_set_drafts_test.dart` with fake analyzers: analyse two photos → make one stage set → two scenes
with taken-out actors at their places and the AI title; switch → two stage sets; place a figure with size class large;
describe a stage set → description shown, undo the title. Screenshots `stage-set-drafts-<locale>`.
### T5 — Docs
ADR-0017 amendment (stage sets), ADR-0015 note (drafts, start sizes), `docs/architecture/architecture.md` (level-1
arrow `stories → ai_access` relabelled "AI: write script, describe stage sets"; boundary check must match),
`docs/modules/stories.md`, glossary, `TASKS.md` (tick the drafts line; new ticked lines for start sizes and stage set
analysis), `FIRST_DRAFT.md` (nothing new unless a decision changed), `docs/log.md`; only if plan 7 was dropped also
`CLAUDE.md` "Batches" (no batch current; the AI scan batch done with its PRs; next: M4 planning — the offline batch
comes after M4's story flow).
### T6 — Delivery
Branch `feat/stage-set-drafts`; batch pipeline; close-out onto `feat/figure-parts` (plan 7). If plan 7 was dropped,
this is the last plan: the close-out on `docs/close-ai-scan`, pushed, opened as a docs-only PR and merged once green
(CLAUDE.md). Local iOS: the affected
integration files on the iPhone and iPad simulators.

## Verification
Local gates (`build_runner` for the stories schema), `flutter test`, boundaries (diagram labels), SPDX, docs validator;
integration files on Android and the iOS simulators; CI `checks`, `platform`. Pending manual acceptance: the owner
makes drafts and describes a stage set on a device with their key.

## Authority
Edits to the paths in T1–T5, adjacent tests, generated drift code, moving the generic row widget to `lib/core/widgets/`.
No new dependency; no change to the stage set codec or `.story` format. Batch pipeline for VCS. Stop if the drafts
need a stage set format change, or if reaching drawings' analysis would need importing drawings internals.

## Review
Revision 1 — self-reviewed by the planning session, after the architecture check of the batch (2026-12-15).
Revision 2 (2026-12-15) — plan 7 (figure parts) follows; the batch close-out moves there unless the owner drops it.
Approved by the owner on 2026-12-15 (the batch of seven, with the evaluation run of up to 2 USD on the owner's key).

## Execution notes (nonbinding)
- Start: baseline 0ee9a6c, now on `feat/stage-set-drafts` from origin/main d1ee571 (plans 1–5 merged as PRs #78, #79, #81, #83, #85; CI PRs #80, #82, #84) with plan 5's close-out commits. Files changed before the first edit: none. Plan 7 (figure parts) follows (owner's go at plan 2's T5), so this plan's close-out goes onto `feat/figure-parts` and `CLAUDE.md` "Batches" stays for plan 7. Adapted to plans 3–5: drafts read the applied descriptions through the drawings barrel (`drawingMetadata`/`figureMetadata`: the family's edits in the pager win over the raw findings), not the scan record; the AI's tags are stored in English (prefixed `category:word`); the stage set analysis uses the `vision` slot and its configured effort like the scan; the shared field rows of plan 5 move to `lib/core/widgets/`.
- T1 done: `makeStageSetFromImages` takes `hints` (`DraftHint`: taken-out set, title, setting per image) and `onePerPhoto`; `StageSetFromImageScreen.preselected` (used when there is no recipe; hint "The AI took out the figures that move or act"); `makeStageSetDrafts` + `draftHints` (stories barrel) read the analysed images through the drawings barrel (`Drawing.analysedAt`, `figures`, `drawingMetadata` → the description's stage set title and setting, so the family's edits in the pager win); one per photo saves each stage set at once with its own title and setting, paints its flat images and says "N stage sets saved" (failed saves tidy their plates). Entry: a last page of the AI results pager ("All checked" → "Make a stage set from these", the switch "One stage set per picture" with two or more pictures), wired as the existing cross-module callbacks are: new typedef `MakeStageSetDrafts` (drawings barrel), passed `app.dart`/`ImagesTab` → `ScanScreen` → `FigureReviewScreen` → `AiResultsPager`, and from the image menu's "AI results" and the analysis result's "Check the results"; `LibraryHomeScreen` and the home's scan wire `makeStageSetDrafts`. Limits (owner: nothing the AI returns is cut; TASKS line of plan 3): `StageSetLimits.maxNameLength` 40 → 1000 (stored titles and placed names, ≥ `FigureLimits.maxNameLength`, test) and `maxSettingLength` 500 → 1000; the family types at most `maxTypedNameLength` 40 and `maxTypedSettingLength` 500, a field showing a longer value allows its length (`typedStageTextLimit`; editor title, setting, placed name, rename dialog). Format and codec unchanged (lengths aren't part of them). Tests: `stage_set_drafts_test.dart` (four sizes × de/en: preselection, hint, title whole; one per photo de/en; hints), pager's last page (four sizes × de/en; one picture; not wired), `stage_set_test` limits. Decisions: the entry is the pager's last page (after the review, where the figures exist; the scan's end step has no figures yet); Images tab's own "Make a stage set" stays as it was (nothing taken out at first, owner 2026-12-14).
- T2 done: `stories/domain/start_size.dart` (`StartSize`, `startHeightShares` tiny 0.12 … huge 0.8, `startScale` over the base height, clamped to the live or painted range; no size → 1), `startScaleOf` in the editor (reads the figure's description through the drawings barrel; `SizeClass` now exported; a failed read or a plate → 1), `_add` places at that scale. Tests: `start_size_test.dart` (rule, order, names match `SizeClass`; chooser at four sizes: large actor 1.57, huge fixed house 2.29, none 1). Decision: the base height share comes from `StageFrame.figureHeightShare` (drawings barrel) passed in by presentation, so the domain stays pure.
- T3 part 1 (domain and data) done: `domain/stage_set_analysis.dart` (port `StageSetAnalyzer`, input with the painted scenes, the ways and the figures as text, `StageSetAnalysis` kept whole with `extras`, `StageSetAnalysisFailure` with a problem per gateway failure plus `imageUnusable`, `StageSetDescription` with family marks for title, setting, summary and tags, `applyStageSetAnalysis`, `undoStageSetField`, `familyEditedDescription`); schema 1 → 2 (`stage_set_descriptions`, additive, steps file, schema dump, generated test helpers, migration test with data); `stage_set_description_codec.dart` (version 1: summary, tags, the whole analysis; family marks column; applied before/after); `StageSetLibrary` gains `description`, `analysedStageSets`, `applyAnalysis`, `editDescription`, `undoAnalysis` (Drift, one transaction each; `deleteAll` and the cascade delete the rows); `data/ai/contact_sheet.dart` (OpenCV, 1/2/3 columns, long side 1536, numbered scenes, JPEG 85, lower in steps over 2 MB), `stage_set_request.dart` (instructions, portable strict schema with the drawing-level categories and fixed lists as enums, text with scene count, ways and figures; parser keeps everything), `openrouter_stage_set_analyzer.dart` (vision slot, failures one to one, the sheet made once per input), `stageSetAnalyzerProvider`. Drawings barrel now also exports `TagCategory`, `TagSet`. Tests: `stage_set_analysis_test` (10), `migration_test` (3), `openrouter_stage_set_analyzer_test` (5). Decisions: (a) the title and setting are filled when empty or still the previous analysis's value and not marked as the family's; summary and tags unless the family set them (family's words win, as ADR-0017); (b) an undo of the title or setting marks it as the family's in the description row (`family_edited`), so a later analysis leaves an emptied title empty; (c) the text part stays under 16,000 characters (instructions included under the gateway's 20,000): figure descriptions go first, then the last figures with a count (a request-size bound on what we send, not a cut of an AI answer); (d) the same `vision` slot and its configured reasoning effort as the scan: the request is the same shape (one image, structured JSON), no reason for another slot.
- T3 part 2 (UI) done: `FieldRow`, `FieldText`, `FieldTextInput` moved to `lib/core/widgets/field_row.dart` (drawings imports updated); drawings barrel exports `AiTagChips`; `data/ai/stage_set_input.dart` (paints each scene with every placed figure through the existing `FlatPainter`, figure texts from `figureMetadata`) behind `stageSetAnalysisInputProvider`; `presentation/stage_set_ai.dart` (`describeStageSetWithAi`: question with the send notice for one picture and "described on", consent, progress, failure messages as the scan's incl. the daily limit with retry and settings, result with summary and "Check the results"); Stage sets tab: menu entry `stageSetDescribe`, mark `stageSetAnalysedMark-<id>` on analysed cards, "Check the results" opens the editor; editor: title and setting in `FieldRow`s with undo, description and the AI's tags rows (stored stage set only) with undo and immediate writes, "Let the AI describe this stage set" (`stageSetDescribeAi`) only without unsaved changes (hint `stageSetDescribeSaveFirst`). ARB de/en: 8 strings. Tests: `stage_set_describe_test` (12: four sizes × de/en flow, describe again / cancel / family title, failure and retry, editor). stories + drawings + app suites: 1110 passed. Decisions: (e) there is no stage set "info sheet": the results are shown and undone in the editor's panel next to the title and setting (the one place that edits them) and the tab's result dialog opens it; (f) the editor sends what is stored, so its AI action waits for unsaved changes (a hint says so); (g) a duplicate or a draft has no description (the description belongs to the stored stage set's id).
- T4 written: `integration_test/stage_set_drafts_test.dart` (en, de: two demo photos analysed by a fake that sees what the segmenter finds, the end page makes one stage set through the existing flow with the AI's hint and actors taken out, two scenes with the actors, the AI's stage set title, screenshot `stage-set-drafts-<locale>`; the family empties the title and saves; "Let the AI describe this stage set" from the Stage sets tab with a fake that lays out the real contact sheet, the description shown, the title's undo; en: "One stage set per picture" saves two, the actor added again starts at 0.55/0.35). Decision (h): the drafts' title comes from the drawing's analysis and is not the stage set analysis's, so describing doesn't replace it; the test empties it first to show the title undo.
- T5 done: ADR-0017 amendment "stage sets", ADR-0015 note, architecture.md (level-1 arrow relabelled, OpenRouter exchange, stories row, schema v2, glossary rows), `docs/modules/stories.md`, `docs/glossary.md`, TASKS.md (drafts, size class, stage set analysis and the name-limit line ticked), `docs/log.md`. FIRST_DRAFT.md unchanged (no product decision changed); CLAUDE.md "Batches" left to plan 7. OKF validator conformant (2 known warnings), boundary check 0.
- Gates: format, analyze, build_runner (no diff), `flutter test` 1564 passed (1 skipped), boundaries 0, SPDX 0, licences ok, OKF validator conformant (2 known warnings). Local iOS, iPhone 18 Pro (iOS 27.2): `stage_set_drafts_test` passed (first run found the one-per-picture test skipping the choices: fixed in the test). `/code-review` medium: 2 findings, both in plan 5's code this branch passes through, fixed: the review's `_close` could push the AI results twice (guard), the figure sheet's early reads could fail unhandled (`ignore()` where they start).
- Local iOS done (simulators shut down afterwards): iPhone 18 Pro and iPad Pro 13-inch (M5), iOS 27.2: `stage_set_drafts_test`, `stage_sets_from_image_test`, `ai_scan_test`, `stage_preview_test` all passed (the iPad runs and the iPhone's later files after the review fixes).
- Intent: push `feat/stage-set-drafts` with `-u origin` and open the PR (title `feat(stories): stage set drafts, start sizes and the stage set description`).
- Pushed `feat/stage-set-drafts` (head 891a11b); PR #86 https://github.com/AlSherif/kritzel-theater/pull/86 opened. Runs: CI 49981061575, Platform 49981061580 (in progress at hand-back), CLA 49981061835 (success). Not merged; the orchestrator watches CI and resumes for the merge and the close-out onto `feat/figure-parts`.
- CI on 891a11b (Platform 49981061580): Android phone 3/3 failed `stage_set_drafts_test` (en and de: the title emptied before saving was saved as before) and phone 2/3 `stage_preview_test` ('Old tree' back to 'Tree', the PR #80 flake). One cause, in the tests: on a device the integration binding uses the real keyboard (`registerTestTextInput` false), `tester.enterText` injects one update, and the Android phone emulator's keyboard syncs the newly focused field's old text after it (reproduced on a local Pixel 7 emulator: the field still held "At the zoo" right after `enterText('')`). Fix: `integration_test/support/typing.dart` `typeInto` (focus, settle, enter, settle, close the keyboard, check, retype, fail after 30 s) in the drafts, stage preview and stage-set-from-image tests (both old `enterField` helpers, which never failed, removed). Fields that are submitted right after typing (tag add, review names) keep `enterText`. Local Pixel 7: `stage_set_drafts_test` and `stage_preview_test` pass; TASKS.md flaky line ticked.
- `/code-review` medium on the branch after the fix: 4 findings. The review `_close` one was already fixed (stale); three are in plan 5's code this branch doesn't change (an edit over a description a newer version wrote, the undo after a second analysis, a failed description write resetting other fields): not fixed here, listed in the PR and as a TASKS.md line. Android Pixel 7 emulator: `stage_sets_from_image_test` passes too.
- iPhone 18 Pro simulator rerun with `typeInto`: `stage_set_drafts_test`, `stage_preview_test`, `stage_sets_from_image_test` pass; simulator and emulator shut down. Gates on the new state: format, analyze, SPDX, boundaries, OKF validator (lib and test unchanged since the full `flutter test`). Intent: push (including the notes commits) and refresh the PR body.
- Pushed head b5b6286 (the notes commits included); PR #86 body refreshed. Runs: CI 49987276724, Platform 49987276656 (in progress at hand-back), CLA 49987274293 (completed).
- Intent: merge PR #86 with a merge commit at head b5b6286 (CI green).
- Merge result: PR #86 merged as 0ec9db5 (merge commit, head b5b6286, CI green).
- Done: merged as PR #86 (0ec9db5) on 2026-12-17; close-out on `feat/figure-parts`; pending: the owner's device checks (drafts from a real scan, one real stage set description). Not to be resumed.
