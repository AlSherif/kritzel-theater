---
type: Plan
title: "M4 · Story spike · 1/4 · drawings gets enforced inner parts"
description: "The drawings module (about 21,500 hand-written lines after the AI scan) keeps one module, one database and one barrel, but its six parts (scanning, finding and reviewing figures, library and metadata, image rendering, AI scan, legacy handover) become folders with their own entry file, and the boundary check enforces which part may use which. Revision 2 adds the architecture review's fixes that are refactors: the library ↔ AI scan cycle (A1), the apply rules moved into the domain (A2), the stage set overview picture's OpenCV code moved from stories into drawings' rendering (A4) and the docs drift (A12). No behaviour change, no data moves."
tags: [plan, drawings, architecture, boundaries, refactor, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T20:00:00Z }
contract_version: 3
plan_id: drawings-inner-parts
milestone: M4
batch: "Story spike"
revision: 2
mode: detailed
baseline: 2f1355f
---
# M4 · Story spike · 1/4 · drawings gets enforced inner parts

Ticket: none. TASKS.md, M3: "**After the batch "AI scan"** (architecture check, 2026-12-15): `drawings` grows again …
at M4 planning, check whether it should split". Owner's decision (2026-12-17, M4 planning): **enforce inner parts**
(one module, one database; the parts get folders and an entry each, enforced by the boundary check; no data moves; a
real split can follow later along those seams). Batch plan 1 of 4. Mode **detailed**: touches import paths across the
whole module and the boundary checker; no runtime behaviour may change.

Revision 2 (owner, 2026-12-17: "plan fixes for all findings as proposed"): the findings A1, A2, A4 and A12 of the
[architecture review of the batch "AI scan"](../evaluations/architecture-review-ai-scan.md) join this plan (T2a–T2c,
T3); they are refactors without behaviour change, which is this plan's nature. A1 must be fixed here, or the part map
has a cycle.

## Outcome and scope
- **Outcome:** `lib/features/drawings/` is organised by its parts from the module page's "Structure (level 2)":
  `scanning`, `review`, `library`, `rendering`, `ai_scan`, `handover` (folder names final; the executor may merge
  `handover` into `library` if it is too small to stand alone, and records it). Each part has `domain/`, `data/`,
  `presentation/` as it needs, and one entry file `<part>/<part>.dart` (exports with `show`) that the other parts use.
  The module's public barrel `drawings.dart` stays the only entry for other modules and keeps its exported names.
- **Acceptance:** `python3 scripts/check_boundaries.py` enforces the parts: a part imports another part only through
  its entry file and only along the allowed part dependencies; a violation fails CI. All existing tests pass unchanged
  except import paths; `flutter analyze` clean; the level-2 diagram on `docs/modules/drawings.md` matches the code and
  is compared by the checker if it can be (see Decision 3).
- **Non-goals:** no new top-level module, no moved data ownership (`drawings.sqlite` and its files stay one store owned
  by the library part), no renamed public types, no behaviour change, no change to `stories` or other modules beyond
  the contact sheet move (Decision 9).

## Repository and architecture
- Today: `lib/features/drawings/{domain,data,presentation}/` with 87 files; `data/imaging/` holds all OpenCV code;
  `data/ai/` the AI request code. The level-2 view and its file table are in `docs/modules/drawings.md`
  ("Structure (level 2)"); it calls the parts "folders of thought … no boundary check between them".
- Boundary checker: `scripts/check_boundaries.py` with `architecture-rules.json`. It has a `nested` mode
  (`lib/features/<group>/<module>`), which treats every top-level folder as a group; that does not fit here, because
  only `drawings` has parts. Its self-test lives next to it (read the script's header for how it is tested).
- Shared building blocks inside `drawings`: `ids.dart`, `figure.dart`, `drawing.dart`, `mask.dart`, `tags.dart`,
  `metadata.dart`, `drawing_library.dart` (the port) are used by almost every part.

```mermaid
flowchart LR
  subgraph drawings["drawings (one module, one barrel: drawings.dart)"]
    library["library (changed: folder + entry)<br/>DrawingLibrary port and store, figure, drawing, tags, metadata"]
    scanning["scanning (changed)"]
    review["review (changed)"]
    rendering["rendering (changed)"]
    aiscan["ai_scan (changed)"]
    handover["handover (changed)"]
  end
  scanning -- "store, analyse" --> library
  scanning -- "open the review" --> review
  scanning -- "analyse at the end" --> aiscan
  review -- "save figures" --> library
  review -- "refresh plate" --> rendering
  review -- "findings, cut assist" --> aiscan
  aiscan -- "record, apply" --> library
  rendering -- "sprites, plates" --> library
  handover -- "legacy tables" --> library
  aiscan --> ai[["ai_access"]]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Granularity | Six parts as on the module page; shared types (ids, figure, drawing, mask, tags, metadata, the `DrawingLibrary` port) live in `library` and every part may use `library`'s entry | The module page already names these parts; a separate `common` part would become a dumping ground | owner, repo |
| 2. Allowed part dependencies | Start from the arrows in the diagram above (and the module page's level-2 view); the executor adjusts them to what the code actually needs, with no cycles, and records every arrow it adds or drops. A cycle it can't remove by moving a file to its owning part is a stop | Enforces what the module page already claims | repo |
| 3. Checker | Extend `scripts/check_boundaries.py` with sub-parts inside one module, configured in `architecture-rules.json` (e.g. `"parts": {"drawings": {"library": [], "review": ["library", "rendering", "ai_scan"], …}}`), entry file `<part>/<part>.dart`; files directly in `lib/features/drawings/` other than the barrel are an error. Add self-test cases (allowed import, import past an entry, disallowed part, cycle). If the checker can compare a module page's level-2 diagram the way it does level 1 at small cost, do it (marker `%% arch:level-2 drawings`); otherwise record why not | The existing `nested` mode needs every top-level block to be a group; a small extension is clearer than restructuring all modules | repo |
| 4. Layers inside a part | Each part keeps `domain/` (pure), `data/` (private to the part), `presentation/`; `data/imaging/` files move to the part that owns them (paper → scanning, segmenter and cutter → review, actor remover and fills → rendering, AI image → ai_scan, metadata and thumbnail → library); the OpenCV memory helpers (`opencv_memory.dart`) go to the part most of them use or stay shared under `library` — executor decides, keeps `test/architecture/opencv_memory_guard_test.dart` working with the new paths | Domain purity and the data-is-private rule apply per part as they did per module | repo |
| 5. Barrel | `drawings.dart` keeps exactly its current exported names (diff of the `show` lists must be empty apart from paths), plus the contact sheet function of Decision 9 | No change for `stories` or `lib/app` | repo |
| 6. Tests | Test files move to mirror the new folders (`test/features/drawings/<part>/…`) only where that is a plain move; import paths change, nothing else | Keeps the diff reviewable | repo |
| 7. A1: break the library ↔ AI scan cycle | Move into `library`: the shared tag and size types (`TagSet`, `TagCategory`, `SizeClass`, `NormRect` and what `metadata.dart` needs from `drawing_analysis.dart`), the scan record and its apply rules (`stored_analysis.dart` and the record codecs that `metadata_codec` needs), `PartFinding` as stored in `FigureDescription`, and the shared field widgets (`figure_fields.dart`, `drawing_fields.dart`, `ai_labels.dart` if the library tabs use them). `ai_scan` keeps the `DrawingAnalyzer` port, the request and response code, the runs, matching and the cut assist, and depends on `library`, never the reverse. The executor follows the review's evidence (file:line in the report) and records the final split | Review A1: the parts must form a DAG | review |
| 8. A2: apply rules in the domain | The "whose value wins" rule (AI value vs the family's, `familyEdited`, the scan record's before values) leaves `drift_drawing_library.dart` (about lines 1163–1235 at 2f1355f) and `ReviewController._draft` and becomes pure domain functions in `library/domain` (the way `stories/domain/stage_set_analysis.dart` does it); the store and the controller call them. Existing tests stay green unchanged; new unit tests on the pure functions | Review A2; rules belong in the domain (CLAUDE.md) | review |
| 9. A4: OpenCV only in drawings | `stories/data/ai/contact_sheet.dart`'s image work moves into `drawings`' `rendering` part behind a pure-input function exported from the `drawings` barrel (e.g. `composeContactSheet(List<ContactSheetTile>) → Future<Uint8List>`, executor names it), using the OpenCV memory rules; `stories` keeps only what it sends. The OpenCV memory guard test then covers it; the guard also fails if any file outside `drawings/**/data/` imports `opencv_dart` | Review A4, ADR-0008 | review |

## Tasks
### T1 — Checker support for parts
- Behavior: Decision 3; config for `drawings` added but not yet enforced (or enforced in a report-only mode) until T2.
- Paths: `scripts/check_boundaries.py`, its self-test, `architecture-rules.json`.
- Check: the checker's self-test passes; `python3 scripts/check_boundaries.py` still reports 0 violations.
- Stop if: the extension would need changes to how other modules are checked.

### T2 — Move the files
- Behavior: Decisions 1, 2, 4, 5; `git mv` so history follows; fix imports; no code changes besides imports and the
  new entry files (an entry file only re-exports with `show`).
- Paths: everything under `lib/features/drawings/`, `test/features/drawings/`, `integration_test/` imports if any,
  `test/architecture/opencv_memory_guard_test.dart`.
- Check: `dart format …`, `flutter analyze` clean; `dart run build_runner build` produces no diff beyond moved
  generated files (drift `*.g.dart` and `drawings_database.steps.dart` move with their sources); `flutter test` passes
  with the same count as on main; boundary check 0 violations with the parts enforced.
- Stop if: a cycle between parts remains after moving files to their owners (report the files and the proposal).

### T2a — A1: shared types and the scan record into `library`
- Behavior: Decision 7, done as part of or right before T2's moves; no behaviour change.
- Check: as T2; boundary check with the parts enforced shows no cycle.

### T2b — A2: apply rules into the domain
- Behavior: Decision 8. Paths: `library/domain/…` (new pure functions and tests), `drift_drawing_library.dart`,
  `review_controller.dart`.
- Check: `flutter test` unchanged count plus the new unit tests; the AI results and review widget tests green.

### T2c — A4: the contact sheet's OpenCV code into `drawings`
- Behavior: Decision 9. Paths: `stories/data/ai/contact_sheet.dart`, the new `drawings` rendering function and its
  export, `test/architecture/opencv_memory_guard_test.dart` (wider scope), the stage set analysis tests.
- Check: the stage set analysis tests produce byte-identical request images before and after (compare in a test or
  record a hash); boundary check 0.

### T3 — Docs
- Behavior: `docs/modules/drawings.md` "Structure (level 2)": the parts are now enforced folders (paths, entry files,
  allowed dependencies; the diagram and table updated); `docs/architecture/architecture.md` §5 row for `drawings` and
  §11 (the "drawings grows" note: what was done, when a real split would be due); `CLAUDE.md` "Project specifics":
  one line that `drawings` has enforced parts (`lib/features/drawings/<part>/<part>.dart`); TASKS.md: the M3 line
  ticked with a link to this plan; `docs/log.md`.
- **A12 (docs drift, from the review):** architecture.md §9 lists ADR-0017; `FigureNamer` replaced by what exists
  (`DrawingAnalyzer`) in §4 and ADR-0005 (an amendment note); the §1 privacy goal names what goes out now (the cropped
  paper, a cut-out figure on white, a stage set overview picture, and text metadata), each still only after consent
  with `data_collection: deny`; the §5 `drawings` row, §11 risks and §12 glossary brought up to date; ADR-0016 amended
  for what the batch "AI scan" added (estimated cost, daily limit message); CLAUDE.md "Allowed module dependencies"
  writes `ai_access` instead of `ai`. Fix whatever else the review lists under A12.
- Check: OKF validator conformant; boundary check 0.

### T4 — Delivery
- Behavior: the batch pipeline in CLAUDE.md (branch `feat/drawings-inner-parts`, `/code-review` medium, PR, CI green).
  No local iOS run needed (no native change); the integration tests run on Android in CI.

## Verification
All gates from CLAUDE.md "Build & test"; the boundary check with a deliberately bad import in a scratch copy shows the
new rule fires (then reverted); CI green. No owner acceptance needed (no behaviour change).

## Authority
Repository edits and local checks as listed; VCS writes as the batch pipeline describes. No installs, no network
besides git and `gh`. Blocking questions: none.

## Review
Revision 1 — the owner chose "enforce inner parts" on 2026-12-17; submitted for approval with the batch.

Revision 2 (2026-12-17) — adds the architecture review's A1, A2, A4 and A12 (owner: "plan fixes for all findings as
proposed").

Revision 1 approved by the owner on 2026-12-17 (the batch of four; plan 4 in parallel; the paid story requests on the rest of the test key and public downloads for the voice research).

## Execution notes (nonbinding)
- Start 2026-12-17 in the worktree `kritzel-theater-next`, branch `feat/drawings-inner-parts` from `main` 326a5f6 (revision 2 merged); files changed before the first edit: none. Baseline `flutter test`: 1615 passed, 1 skipped.
- T1 done: `scripts/check_boundaries.py` gets parts (`"parts": {"<module>": {"<part>": [deps]}}`, entry `<part>/<part>.dart`, data entry `<part>/<part>_data.dart` for `data/` only, stray files, entry rules, part cycles, config cycles, `partDiagrams` with marker `%% arch:level-2 <module>`) and `--self-test` (14 cases, new CI step in `checks`). Decisions: a second, optional **data entry** per part, because the parts' OpenCV adapters share helpers (`opencv_memory`, `outline_relief`, the ink map, the measured look) and the main entry must keep data private like a module barrel; the module barrel may export part files directly (its existing "no data export" rule then still sees the layer). The `drawings` config lands with the moves (T2), so every commit stays green: no report-only mode needed.
- T2a done (7dcb0cf, before the moves, no behaviour change): `drawing_analysis.dart` split into `description_vocabulary.dart` (SizeClass, TagCategory, TagSet, NormRect, NormPoint), `drawing_analysis.dart` (the scan's results and `AnalysisLimits`, the library's) and `drawing_analyzer.dart` (port, inputs, cost, failures, `canFindParts`; the AI scan's); providers split per part; `inkMap` to `ink_map.dart` (the library's measuring needs it); `OrientationChoice` to its own file (the AI's figure fields need it, the review's panel too); the image menu's analyze flow and `cutAiFound` to `analyze_drawing.dart` (they open the review). Tests 1615 passed, 1 skipped.
- T2 done (6e710f2): six parts `library`, `rendering`, `ai_scan`, `review`, `scanning`, `library_tabs` with entries (`library`, `ai_scan`, `review`, `scanning`; plus `library/library_data.dart`); allowed: rendering, ai_scan → library; review → library, ai_scan; scanning → library, ai_scan, review; library_tabs → library, ai_scan, review, scanning (exactly the code's graph). Decisions and deviations: **`handover` merged into `library`** (two domain files, implemented by the store, which also uses `stage_layout`/`scenery_layout`); **background plates in `library`, not `rendering`** (`Figure` stores the `PlateRecipe`, and `drawingLibraryProvider` runs the plate backfill at start: in `rendering` that is a cycle no file move removes); **a seventh folder is avoided, but the tabs are their own part `library_tabs`** (the Images tab starts scan, review, AI and parts: in `library` that is a cycle); `cut_assist` to `review` (it builds on the review's types) and `figure_fields`/`drawing_fields`/`ai_labels` stay in `ai_scan` (they need the parts widgets; the sheet that uses them is in `library_tabs`), which refines A1's proposal; `find_parts_screen` to `library_tabs` (needs the review's chooser and the AI); no entries for `rendering` and `library_tabs` (no other part uses them; the barrel exports their files directly); the drift migration test and `test/features/drawings/generated/` stay where `drift_dev make-migrations` writes them, as do the cross-part tests (`opencv_memory_stress_test`, `real_truth_copy_test`, `synthetic_sheets_test`). Barrel names diffed: identical. `build_runner`: no diff besides the moves. Tests 1615 passed, 1 skipped; analyze clean; boundaries 0 with parts.
- T2b done: `library/domain/apply_rules.dart` (`applyFinding`, `applyDrawingFindings`, `reopenDeletedFindings`, `figureDescriptionByFamily`, `drawingDescriptionByFamily`) and `draftOf` in `review/domain/review.dart`; `DriftDrawingLibrary` (`_applyFinding`, `applyAnalysis`, `analysis`, `set…Description`) and `ReviewController.save` call them. Decision: the "description unreadable" read now happens before the rule instead of only when the finding has description fields (one more row read, same result). New tests `library/apply_rules_test.dart` (10) and `review/draft_test.dart` (4); existing tests unchanged: 1629 passed, 1 skipped.
- T2c done (2fa70f9): `rendering/domain/contact_sheets.dart` (`ContactSheets` port, `ContactSheetLimits`, `contactSheetColumns`), `rendering/data/imaging/opencv_contact_sheet.dart` (`OpenCvContactSheets`, `contactSheetSync` on `withMats`), `contactSheetsProvider`; barrel adds `ContactSheets` and `contactSheetsProvider` (Decision 9's one allowed addition); `stories` passes `ref.watch(contactSheetsProvider).compose` to `OpenRouterStageSetAnalyzer` (its `sheet` is now required) and its `contact_sheet.dart` is gone. Decision: a small port plus provider instead of a barrel function, because the barrel must not export `data/`. Byte-identity: a throwaway test compared old and new `contactSheetSync` on 1–6 scenes of different sizes before the old file was removed: identical. Guard: new test "only data/ folders of drawings import OpenCV". Tests 1631 passed, 1 skipped (contact sheet tests moved to `test/features/drawings/rendering/contact_sheets_test.dart`, +1 compose test, +1 guard test).
- T3 done (3dddfa4): module page (internal layout per part, level-2 section with the checked diagram, paths), `partDiagrams` on in `architecture-rules.json`, architecture §1/§4/§5/§8/§9/§11/§12, ADR-0005 (amendment), ADR-0008 (note), ADR-0016 (amendment), ADR-0017 (status fix, note), `stories.md`, CLAUDE.md (parts line, `ai_access`), TASKS.md, `docs/log.md`. OKF validator conformant (2 old warnings), boundary check 0. Verification: in a scratch copy, an `ai_scan` → `review` internal import plus the diagram edge removed gave 5 violations (entry bypass, disallowed part dependency, part cycle, two diagram mismatches); the worktree was not touched.
- Review: `/code-review` medium on 326a5f6..HEAD: no important findings. Intent: push `feat/drawings-inner-parts` and open the PR (title `refactor(drawings): enforced inner parts and the review's refactors`).
- Delivery: pushed `feat/drawings-inner-parts` (51424f7), then merged `origin/main` (#93, docs only; TASKS.md conflict resolved by keeping main's lines plus this plan's "done" mark) as ffc962e instead of a rebase, because the branch was already pushed. PR https://github.com/AlSherif/kritzel-theater/pull/94. Runs at ffc962e: CI 50054724780, Platform 50054724951, CLA 50054724941. Waiting for CI; merge not done yet.
- Merge intent: CI green at ffc962e (checks, android-build, six shards, platform, cla); merging PR #94 with a merge commit (match head ffc962e).
- Merged: PR #94 as 71a0a314498656c136ce0281fa4be9e6fb22c9d6 (merge commit). Done: ready-for-review work delivered and merged 2026-12-17; notes carried to `feat/scan-follow-ups`. Not to be resumed.
