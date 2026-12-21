---
type: Plan
title: "M4 · Single plan · Review fixes of \"One-tap story\" (E3–E7)"
description: "The first of two single plans for the findings of the architecture review of the batch 'One-tap story' (owner, 2026-12-21: 'E1–E8 -> fix everything as recommended, but rather sooner than later'): a review save updates kept figures in place (drawings.sqlite schema 13 with an explicit save order), so no figure-linked record is lost, with a guard test over every table linked to figures (E3); D3's bullets move to the easy AI access batch (E4); one integration-test helper applies appOverrides() with a guard test (E5); the library trip's rules move from lib/app into stories/writing (E6); one docs pass (E7); E8's rules and the owner's decisions recorded. E1 + E2 follow as the next plan."
tags: [plan, review-fixes, drawings, stories, app, integration-tests, docs, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: review-fixes-one-tap-story
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: e2b967d4d00e7c2b2eec60293d37ca60060f8d81
---
# M4 · Single plan · Review fixes of "One-tap story" (E3–E7)

Ticket: none. Source: [architecture review "One-tap story"](../evaluations/architecture-review-one-tap-story.md)
(PR #162), findings E3–E8. **Approval:** the owner, 2026-12-21, on the review: "E1–E8 -> fix everything as
recommended, but rather sooner than later, if it can be done with minimal drawbacks. let's try to no carry around old
baggage for too long anymore." That approves this scope as the review recommended it, with two items pulled forward
under "sooner": E3's in-place save (the review placed it in "Lighting & looks" plan 2) and E6's move (placed "when the
trip next changes"). E1 + E2 (one `WriteStory` use case, then the enforced part `one_tap` above `writing`) are the next
single plan, planned after this one merges.

Mode **detailed**: a persisted schema change of `drawings.sqlite` (13, with migration), a guard over every
figure-linked table, a move of product rules from the composition root into a module behind its barrel, and changes
to 25 integration test files. No new module, no new module or part dependency, no data ownership change, no story
format change, no change to a public interface's behaviour. Runs in the worktree `../kritzel-theater-next`, branch
`feat/review-fixes-one-tap-story` from `origin/main` (baseline above; only docs since the review's 4f1e190).

## Outcome and scope
1. **E3 · A review save keeps every record of a kept figure.** `DrawingLibrary.saveFigures` updates a kept figure's
   row in place, inserts the new ones and deletes only the removed ones, so the `onDelete: cascade` of the
   figure-linked tables (`figure_tags`, `figure_metadata`, `figure_part_analyses`, `figure_assessments`, and any table
   a later version adds) reaches only removed figures. The lists read exactly as before (same order rule). The hand
   restore code goes. A guard test fails when a figure-linked table loses a kept figure's row on a review save.
2. **E4 · D3 placed where it runs.** In `TASKS.md` D3's five bullets move from the postponed free-models line to the
   easy AI access implementation line, naming both send/retry/repair loops the gateway's check-and-repair replaces.
3. **E5 · Every integration test starts the wired app.** One helper in `integration_test/support` that always applies
   `appOverrides()`; the 16 files that bypass it and the 9 that apply it by hand use it; a guard test fails when an
   integration test pumps `KritzelTheaterApp` any other way.
4. **E6 · The trip's rules live in `stories/writing`.** What the trip collects (each id once, in order), which doors
   it replaces or hides, the "added" snack bar and the trip bar move out of `lib/app/library_home_screen.dart`;
   `lib/app` keeps the composition of the tabs and the `visitLibrary` wiring. No behaviour change.
5. **E7 · One docs pass** over every point the review lists.
6. **E8 and the decisions recorded:** E8's four rules as lines for revising "Lighting & looks"; the owner's decisions
   in the review report and `TASKS.md`; the next plan's task line.

**Out of scope:** E1 and E2 (next plan); D3's merge itself (easy AI access batch); any change to the scan record, the
parts record's or assessment record's format; the M5 design work on the library home.

## Repository and architecture
- **E3, data:** `lib/features/drawings/library/data/` — `drawings_database.dart` (`Figures`, schema 12, migrations),
  `library_access.dart` (`saveCutOuts`, `replaceCutOuts`, `addCutOuts`, `writePlate`, `upsertFigure`, `writeFigure`,
  `readFigures` ordered by `rowId`), `row_codec.dart` (`figureToRow`), `drift_drawing_library.dart` (`saveFigures`
  reads `_metadata.figureRows` and `_assessments.rowsOf` before the replace and writes them back), `metadata_access.dart`
  (`insertFigureMetadata(… previous …)`, `setMeasuredLook`), `figure_assessment_access.dart` (`rowsOf`, `restore`,
  used only by `saveFigures`). Every figure row write goes through `LibraryAccess` (the A11 guard
  `test/architecture/drawings_tables_test.dart` checks accessor ownership and forbids raw SQL outside migrations).
  Contract: `FigureCatalog.figures` and `figureEntries` list "in the order they were saved"
  (`library/domain/figure_catalog.dart`).
- **E5:** `integration_test/*.dart` (25 files pump `KritzelTheaterApp`; `support/library_story.dart` too),
  `lib/app/app_overrides.dart` (`appOverrides({StoryStage stage})`).
- **E6:** `lib/app/library_home_screen.dart` (`LibraryTripCollector`, the trip's door choice in `build`, `_added`,
  `_tripBar`, the home doors `_makeStory`, `_makeStoryOn`, `_makeStoryWith`, `visitLibrary`),
  `lib/app/library_trip_wiring.dart`, `lib/features/stories/writing/presentation/library_trip.dart` (`LibraryTrip`,
  `VisitLibrary`), `writing/writing.dart` and `stories/stories.dart` (barrels). Tests: `test/app/library_home_screen_test.dart`
  ("the trip form …", phone and tablet sizes), `integration_test/story_trip_test.dart`, `test/app/app_overrides_test.dart`.
- **Boundaries:** `writing → script, library, stage_sets` and `stories → drawings` exist (`architecture-rules.json`);
  `writing/presentation` may use `drawings`' `MakeStory`, `library`'s `OpenStory`, `stage_sets`' `MakeStoryOnStageSet`.

```mermaid
flowchart LR
  subgraph app["lib/app (wiring)"]
    LH["LibraryHomeScreen (changed: composes tabs with the doors it is given)"]
    VL["visitLibrary (changed: pushes LibraryHomeScreen with LibraryStoryDoors.trip)"]
  end
  subgraph writing["stories/writing"]
    LD["library_doors.dart (new): LibraryStoryDoors home/trip, LibraryTripCollector, LibraryTripBar"]
    LT["library_trip.dart: LibraryTrip, VisitLibrary"]
  end
  subgraph drawingsLib["drawings/library/data"]
    SF["saveFigures (changed): update kept, insert new, delete removed"]
    FG[("figures (changed): + save_order, schema 13")]
    LINKS[("figure_tags, figure_metadata, figure_part_analyses, figure_assessments: untouched for kept figures")]
  end
  LH -- "doors.*" --> LD
  VL -- "collected" --> LT
  SF -- "UPDATE / INSERT / DELETE removed" --> FG
  FG -- "cascade only for removed" --> LINKS
```

## Decisions
Settled with `isaqb-software-architect` in planning mode (it wrote nothing; its work is in the tasks).

| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | How a review save writes figures (E3) | In place, in one transaction: kept figures are `UPDATE`d (every column but `id`; `created_at`, tags and marks as today), new ones `INSERT`ed, removed ones `DELETE`d (their linked rows go by cascade, their files after the transaction as today). Plates untouched. | The cascade can then reach only removed figures, so no restore list exists that a new table could miss (review E3's structural cause). Rejected: the restore of the parts record plus a guard (the review's "now" option): it keeps the hand list, and the owner asked for no baggage. |
| 2 | The order (E3, schema 13) | A column `figures.save_order` (INTEGER NOT NULL, no default) replaces `rowid` as the save order. Same rule as the rowid had: each write takes `max(save_order) + 1` onwards: `saveCutOuts` gives every saved cut-out (kept and new) a new value in draft order (so a review save moves the drawing's cut-outs to the end of the whole list, as the delete-and-insert did), `addCutOuts` and a new plate append, a replaced plate keeps its value (the upsert kept its rowid). `readFigures` orders by `save_order`, then `rowid`. | One global key keeps both readers (one drawing, the whole library) exactly as today. Rejected: a per-drawing position (a second rule for the whole-library list); moving rowids (`UPDATE … SET rowid`), because `VACUUM` may renumber the rowids of a table without an INTEGER PRIMARY KEY, so rowid order was fragile anyway. |
| 3 | Migration 12 → 13 | Rebuild `figures` with `TableMigration` (as v7 → v8, foreign keys off in `onUpgrade`), `save_order` filled from `rowid`; rows, ids, tags, metadata and every linked record kept. Then `dart run drift_dev make-migrations` (schema dump `drift_schemas/drawings/drift_schema_v13.json`, `test/features/drawings/generated/schema_v13.dart`) and a migration test group "v12 → v13". | No default: every insert must name the order (a compile error, not a silent 0). Additive and compatible; ADR-0004 ownership unchanged. |
| 4 | Linked records of a kept figure | All stay as they are, whatever changed in the cut: tags (the save writes none for a kept figure), the parts record, the assessment record, any newer version's row. Metadata: the description and its source stay; the measured look becomes the new cut's (`setMeasuredLook`), or is cleared to be measured again in the background; a kept figure with neither a row nor a new look gets no row (as today). New figures get their metadata as `addFigures` does. | Matches what the assessments and descriptions already did, ADR-0026 rule 2 ("never rewritten") and the owner's rule that AI output is never dropped. Rejected: dropping the parts record when the cut changed: its parts and mouth live on in the description anyway, and the undo stays useful. |
| 5 | Removed code (E3) | `replaceCutOuts`, `FigureAssessmentAccess.rowsOf`/`restore`, `insertFigureMetadata`'s `previous` parameter (callers pass none) and `saveFigures`' reads before the save. `MetadataAccess.figureRows` stays only if another caller uses it (line ~284 does). | The hand restore becomes dead code. |
| 6 | E3's guard test | `test/architecture/figure_links_guard_test.dart`: on an in-memory `DrawingsDatabase`, find every table with a foreign key to `figures` from SQLite itself (`sqlite_master` + `PRAGMA foreign_key_list`), insert one row per such table for a kept figure and one for a removed figure (values by declared column type from `PRAGMA table_info`; the key column gets the figure id), run `DriftDrawingLibrary.saveFigures` with the kept figure changed (box, name), a new figure first and the other figure removed; expect every linked table to hold the kept figure's row unchanged and none of the removed one's, and the discovered set to include the four known tables (so discovery works). Raw SQL in a test is fine (the A11 guard checks `lib/` only). | It fails for any figure-linked table a later plan adds without anyone remembering this rule. |
| 7 | Where the trip's rules go (E6) | New `lib/features/stories/writing/presentation/library_doors.dart`: `LibraryTripCollector` (moved unchanged), `LibraryStoryDoors` with `LibraryStoryDoors.home()` (today's home doors: `openCreateStory`, `openStoryDraft`, `makeNewStoryFrom`, `translateStoryFrom`, `openStoryMaker` for figures, pictures and a stage set) and `LibraryStoryDoors.trip(LibraryTripCollector)` (the Stories tab's four doors null, the Images tab's "Make a story" null, Figures and Stage sets collect into the trip and show the `tripAdded` snack bar, `addToStory` true), and `LibraryTripBar` (the bar with `tripBar`/`tripBack`, popping the route). Exported through `writing/writing.dart` and `stories/stories.dart` with `show`. | `writing` owns the trip (ADR-0018 amendment "library candidates": it defines `VisitLibrary`); the library tabs still don't know the writer. Rejected: the whole library home into a module (it composes four modules' tabs, so no module owns it; the review's rule keeps it a composition); the rules into `stories/library` (that part must not know the writer). |
| 8 | What `lib/app` keeps (E6) | `LibraryHomeScreen({…, LibraryStoryDoors doors = const LibraryStoryDoors.home()})` (replaces `trip`): tab order, tab controller, hints, the labels' fit, and handing `doors`' callbacks to the tabs; it shows `LibraryTripBar` when `doors.onTrip`. `visitLibrary` stays in `lib/app` (it is the wiring of `VisitLibrary` to the shell's screen): it makes a collector, pushes the screen with `LibraryStoryDoors.trip(collector)` and returns `collector.collected`. | The composition root keeps only wiring and composition (ADR-0002). |
| 9 | E5's helper | `integration_test/support/start_app.dart`: `Widget kritzelApp({List<Override> overrides = const [], StoryStage? stage, Key? key})` (a `ProviderScope` with `[...appOverrides(stage: stage ?? const TheaterStoryStage()), ...overrides]` around `KritzelTheaterApp`), `Future<void> pumpKritzelApp(WidgetTester tester, {…same…})` (pumps it, no settle: callers keep their own waits), and `ProviderContainer kritzelAppContainer({List<Override> overrides = const []})` for the one test that needs an uncontrolled scope (`sample_stories_test.dart`), pumped through the helper too. A test's own override of a provider in `appOverrides()` is a conflict the executor resolves in favour of the test (e.g. a `stage:` argument), never by dropping `appOverrides()`. | One place applies the wiring; the guard can name one file. |
| 10 | E5's guard | `test/architecture/integration_app_guard_test.dart`: every `*.dart` under `integration_test/` except `support/start_app.dart` (and the generated `suite_entry.dart`) must not contain `KritzelTheaterApp(`; `support/start_app.dart` must contain `appOverrides(`. | Static and cheap, like the other guards. |
| 11 | Docs and decisions | ADR-0026 rule 6 gets a "Built" note (review saves keep kept figures' rows; schema 13), ADR-0018 gets a note (the trip's rules in `writing`), no new ADR. CLAUDE.md "Batches" names this plan and the next before "Lighting & looks". | Neither change is a new architecture decision; both refine decided ones. |

Nonblocking assumption: the 16 integration tests that start applying `appOverrides()` keep passing (they don't reach
an unwired port today, review E5). If one fails because the wired port now does something real, that is the drift E5
predicted: fix the test's setup (an override, a seeded library), never drop the wiring; note it.

## Tasks
Commit after each task (Conventional Commits, scopes `drawings`, `stories`, `app`, `docs`, …; no Co-Authored-By or
session lines) and append a line to the execution notes.

### T1 — E3: schema 13 and the in-place review save
- Behavior: Decisions 1–5. `Figures` gets `IntColumn get saveOrder => integer()()` with its doc comment (and the
  table comment's "Row order (rowid)" sentence replaced); `schemaVersion` 13; `from12To13` rebuilds `figures` with
  `save_order` from `rowid`. `LibraryAccess`: an order helper (drift `selectOnly` with `max`, no raw SQL), `readFigures`
  orders by `saveOrder` then `rowId`, `saveCutOuts` updates kept / inserts new / deletes removed, `addCutOuts` and
  `writePlate` set the order as Decision 2, `writeFigure` never changes it; `figureToRow` takes the order or leaves it
  absent for updates. `DriftDrawingLibrary.saveFigures` and `MetadataAccess`/`FigureAssessmentAccess` as Decisions 4–5.
  Update the doc comments that describe the delete-and-insert (`deleteFigure`, `deleteDrawings`, `saveFigures`, the
  `FigureAssessmentAccess` class comment).
- Paths: `lib/features/drawings/library/data/{drawings_database,library_access,row_codec,drift_drawing_library,metadata_access,figure_assessment_access}.dart`,
  generated `*.g.dart`, `drawings_database.steps.dart`, `drift_schemas/drawings/drift_schema_v13.json`,
  `test/features/drawings/generated/` (from `dart run build_runner build` and `dart run drift_dev make-migrations`),
  `test/features/drawings/migration_test.dart` (group "v12 → v13": every figure, tag, metadata row, parts record and
  assessment kept, `save_order` follows the old rowid order; the upgraded library lists in the same order and saves),
  adjacent tests in `test/features/drawings/library/` (e.g. `drift_drawing_library_test.dart`, `parts_library_test.dart`,
  `assessment_library_test.dart`: a review save keeps the parts record, keeps a newer version's assessment and parts
  rows, and the order of `figures()` and `figures(drawing:)` after save, add, plate replace and a reorder is as before).
- Check: `flutter test test/features/drawings` in the worktree → all pass; `dart run build_runner build` leaves no diff
  after commit.
- Stop if: the rebuild can't keep a linked table's rows (then report; never fall back to the hand restore silently).

### T2 — E3: the guard test and the follow-up line
- Behavior: Decision 6. `TASKS.md`: tick "Keep a figure's parts record across a review save" with "done by plan
  review-fixes-one-tap-story (linked): a review save updates kept figures in
  place (schema 13), guard test".
- Paths: `test/architecture/figure_links_guard_test.dart` (new), `TASKS.md`.
- Check: `flutter test test/architecture` → pass. Also once by hand: with `saveCutOuts` temporarily reverted to the
  delete-and-insert the guard fails (note it; don't commit the revert).

### T3 — E6: the trip's rules into `stories/writing`
- Behavior: Decisions 7–8, no behaviour change (same keys, texts, snack bar, doors).
- Paths: `lib/features/stories/writing/presentation/library_doors.dart` (new), `writing/writing.dart`,
  `lib/features/stories/stories.dart`, `lib/app/library_home_screen.dart`, `lib/app/library_trip_wiring.dart` if
  needed, `test/app/library_home_screen_test.dart` (only constructor changes), new
  `test/features/stories/writing/library_doors_test.dart` (the collector keeps each id once in order; trip doors: the
  Stories tab's four and the Images tab's door null, `addToStory` true; home doors non-null).
- Check: `flutter test test/app test/features/stories/writing` → pass; `python3 scripts/check_boundaries.py` → 0
  violations; `wc -l lib/app/library_home_screen.dart` smaller than 335.

### T4 — E5: one start helper, every integration test, the guard
- Behavior: Decisions 9–10. All 25 files (and `support/library_story.dart`) start the app through the helper with their
  existing overrides; `plates_test.dart`'s rebuilt app uses `kritzelApp(key: UniqueKey(), …)`; `sample_stories_test.dart`
  uses `kritzelAppContainer`. Update `appOverrides()`'s doc comment to name the helper.
- Paths: `integration_test/support/start_app.dart` (new), `integration_test/*.dart`, `integration_test/support/library_story.dart`,
  `lib/app/app_overrides.dart` (comment), `test/architecture/integration_app_guard_test.dart` (new).
- Check: `flutter analyze` clean; `flutter test test/architecture` → pass; the device run in T7.

### T5 — E4, E7, E8 and the decisions (docs)
- E4: in `TASKS.md` move the five D3 bullets from "Postponed until a free model passes" to the easy AI access
  implementation line, with one added sentence: the gateway's check-and-repair replaces both copies of the
  send/retry/repair loop, the writer's (`stories/writing/data/openrouter_script_author.dart`) and the translation's
  (`stories/writing/data/openrouter_story_translator.dart`); the postponed line keeps a pointer ("D3 moved to the easy
  AI access batch").
- E7: architecture §11: `writing` about 9,270 lines and `stories` about 23,580 (2026-12-21), `drawings` about 29,010
  with `ai_scan` 5,790, `audio` about 7,390 in five enforced parts (`hints` 580 new), from the review's measurements;
  §5 `drawings` row: "… AI scan records, parts records and assessment records"; the `Stories` table comment in
  `lib/features/stories/stage_sets/data/stories_database.dart`: `format_version` is the version of the app that wrote
  the row (the document keeps its own version; ADR-0026 rule 2), as `drift_story_library.dart` says; `CLAUDE.md`
  "Platform tests": one sentence on the runner's `DEVICE_SETTLE` hook (`android_settle.sh` waits until the cold-booted
  emulator's start-up work settles, at most 240 s, bounded by `SETTLE_TIMEOUT`, its failure fails nothing); `TASKS.md`
  "Lighting & looks": "Script format v4 with migration" → "Script format v5 with migration" (link unchanged).
- E8: under "Lighting & looks"' "Before it runs" in `TASKS.md`, lines from the review: plan 3 splits
  `story_storage_codec.dart` into a reader and a writer file (the v5 steps in the reader's step table) when it adds v5;
  plan 2 adds the `light` and `glow` categories as their own widget file, not to `figure_fields.dart`; `ai_scan` is
  reconsidered as a part with its own data when it gets a fourth kind of record; plan 4 adds `LookVocabulary` to
  `appOverrides()` and `app_overrides_test.dart` (merge with the existing `LookVocabulary` bullet) and starts any new
  integration test through E5's helper. Plan 2's line no longer needs E3 (done here).
- Decisions: the review report gets "## The owner's decisions (2026-12-21)" with the owner's words and where each
  finding is fixed (E3–E8 here, E1 + E2 in the next plan, E4's merge in the easy AI access batch); its Status line says
  so. `TASKS.md`: the review line ticked "decided 2026-12-21, fixes in [review-fixes-one-tap-story](…) and the next
  plan", and under it the task line "E1 + E2: one `WriteStory` use case, then the part `one_tap` (no behaviour change;
  before "Lighting & looks" plan 6) — planned after review-fixes-one-tap-story merges", which absorbs the "Revisit
  `stories` (D9)" line. This plan's line in `TASKS.md` links here. `CLAUDE.md` "Batches": after the review, this plan
  and the next run before "Lighting & looks".
- Paths: `TASKS.md`, `CLAUDE.md`, `docs/architecture/architecture.md`, `docs/evaluations/architecture-review-one-tap-story.md`,
  `lib/features/stories/stage_sets/data/stories_database.dart` (comment; regenerate if drift copies it).
- Check: the docs validator (2 known warnings); `git diff` reviewed.

### T6 — Documentation impact (document-with-okf)
- Behavior: `docs/modules/drawings.md`: the data section and the save rule (line ~215 "Kept across saves", ~328 the
  cascade sentence, ~330 "Figures list in save order", the migration list with v12 → v13, "schema v12" → v13 in
  "Owns data"); ADR-0026 rule 6 "Built" note; ADR-0018 note on the trip's rules (`library_doors.dart`);
  `docs/modules/stories.md` (writing's files, the trip); architecture §8 testing if it describes integration test setup
  (the helper and the guard); `docs/log.md` entry for 2026-12-21; `docs/index.md` link to this plan if plans are
  listed there. Run `document-with-okf` as an impact check on the branch diff and apply its targeted updates.
- Check: docs validator → conformant, 2 known warnings; `python3 scripts/check_boundaries.py` (also compares the
  diagrams) → 0 violations.

### T7 — Gates, review, device run, delivery
- Local gates (worktree, PATH from CLAUDE.local.md): `flutter pub get`; `python3 scripts/fetch_assets.py --check`;
  `dart run build_runner build` (no diff); `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`;
  `flutter analyze`; `flutter test`; `python3 scripts/check_boundaries.py`; `python3 scripts/check_spdx.py`;
  `scripts/check_licenses.sh`; the docs validator.
- `/code-review` at medium effort on the branch; fix confirmed findings (list unfixed ones in the PR).
- Device run: an own clone of the `Pixel_7` AVD (copied, never the owner's AVDs or devices), cold boot, animations
  off (`adb shell settings put global window_animation_scale 0`, `transition_animation_scale 0`,
  `animator_duration_scale 0`), `DEVICE_SETTLE=".github/scripts/android_settle.sh <serial>"`; build once
  (`.github/scripts/write_test_entry.sh`, `flutter build apk --debug --target integration_test/suite_entry.dart`) and
  run with `APP_BINARY=… .github/scripts/run_integration_tests.sh <serial> build/screenshots/local`: the whole suite
  (every file changes in T4; `review_test`, `story_trip_test` and the drawings tests cover T1 and T3). Stop only
  processes this session started; delete the clone afterwards.
- Delivery: note the intent, push `feat/review-fixes-one-tap-story`, open the PR (title
  `fix: keep kept figures' records on a review save and the review's E4–E7 fixes` or similar Conventional title;
  body from `pr-summary`, links in head-commit form, no "Generated with" line), note the PR URL in the execution notes
  as a local, unpushed commit. Don't merge; CI is watched by the coordinator.

## Verification
| Acceptance | Check |
| --- | --- |
| E3: no figure-linked row of a kept figure is lost | T2 guard; T1 library tests (parts record, newer rows); `review_test` on the device |
| E3: order unchanged, migration safe | T1 order tests; migration group "v12 → v13" with data integrity |
| E5: wired app everywhere | T4 guard; the device run of the whole suite |
| E6: no behaviour change | `test/app/library_home_screen_test.dart` trip test (phone and tablet sizes) unchanged but for the constructor; `story_trip_test` on the device; boundary check |
| E4, E7, E8, decisions | diff review; docs validator |
| All | CLAUDE.md gates; `/code-review`; CI `checks` and `platform` (Android) green on the PR (pending at hand-back) |

iOS: no native change, so the nightly run covers iOS (CLAUDE.md "Targets").

## Authority
Repository edits to the paths above plus adjacent tests and generated files; the local checks above; the Android
emulator clone (created and deleted by this session). VCS: branch `feat/review-fixes-one-tap-story`, commits, push,
one PR (approved by the coordinator's launch). No dependency change, no money, no accounts, no repo settings. Stop
and hand back if a step needs an owner decision CLAUDE.md reserves (a new top-level module, moved data ownership, an
incompatible public interface change, money, accounts). Blocking questions: none.

## Review
Revision 1 — self-review done (stranger test); approved by the owner's message of 2026-12-21 quoted above.

## Execution notes (nonbinding)
- Start 2026-12-21: worktree `../kritzel-theater-next`, branch `feat/review-fixes-one-tap-story` from `origin/main`
  e2b967d (= baseline); no pre-existing changes. Plan committed as 4b82d00.
- T1 done (9c0e9ff): `figures.save_order` (schema 13, rebuild from `rowid`), in-place review save in
  `LibraryAccess._writeCutOuts`, `MetadataAccess.writeSavedLooks` for the looks (kept rows keep their description),
  `replaceCutOuts`, `upsertFigure`, `insertFigures`, `FigureAssessmentAccess.rowsOf`/`restore` and
  `insertFigureMetadata`'s `previous` removed. Decision: a replaced plate is written with `writeFigure` (in place,
  keeps its order) instead of the upsert. `make-migrations` also wrote an empty `test/features/stories/migration_test.dart`
  (no stories change; deleted). Tests: migration group "v12 → v13", the save order test, the parts record across a
  review save (a newer record byte for byte).
- T2 done (5aa498d): `test/architecture/figure_links_guard_test.dart`; checked once that it fails against the old
  delete-and-insert (it does: `figure_tags` first), not committed. Text columns are filled with an ISO time (the date
  columns are text). The TASKS.md tick goes with T5.
- T3 done (83feb7c): `writing/presentation/library_doors.dart`; `library_home_screen.dart` 335 → 254 lines. The door
  fields use plain function types instead of `OpenStory`/`MakeStoryOnStageSet` (neither is exported by its part's
  entry; no barrel change needed). The trip widget test passes unchanged (it starts through `visitLibrary`).
- T4 done (2ed265c): `integration_test/support/start_app.dart` (`kritzelApp`, `pumpKritzelApp`, `kritzelAppContainer`,
  `pumpKritzelAppIn`), 25 test files and `support/library_story.dart` switched, guard
  `test/architecture/integration_app_guard_test.dart`.
- T5 done (fab4365): E4 (D3's bullets under the easy-AI-access line, both loops named), E7 (§5/§11 of the
  architecture, the stories database comment, CLAUDE.md's `DEVICE_SETTLE`, TASKS.md "Script format v5"), E8's rules
  under "Lighting & looks", the review report's "The owner's decisions (2026-12-21)" and the TASKS.md review line with
  this plan and the next (E1 + E2).
- T6 done (941e601): document-with-okf impact check; updated `docs/modules/drawings.md` (schema 13, save order,
  in-place save), `docs/modules/stories.md` (library doors), ADR-0014/0018/0026 notes, §6 and §8 of the architecture,
  `docs/log.md`. Docs validator: conformant, the 2 known warnings.
- T7 gates: `fetch_assets.py --check` (20 verified), `build_runner build` (no diff), `dart format` (0 changed),
  `flutter analyze` (no issues), `flutter test` (3357 passed, 17 skipped), `check_boundaries.py` (0 violations),
  `check_spdx.py`, `check_licenses.sh` (permissive only). `/code-review` medium: no important findings. A format fix
  of the doors test (def0636).
- T7 device run: own AVD `Review_Fixes_Phone` (clone of `Pixel_7`), cold boot, animations off, settled after 127 s;
  whole suite built once: 30 of 32 files passed on the first run; `ai_settings_test` and `dictation_test` failed with
  Riverpod's "Tried to change the number of overrides": their harness `ProviderScope` replaces the app's scope at the
  same place in the tree, and the app's scope now carries `appOverrides()`. Fix (99b86f1): the harness scopes get a
  `UniqueKey()`. Rebuilt and reran both files: passed (7 and 3 tests). Emulator stopped, AVD deleted.
- Before push: intent to push `feat/review-fixes-one-tap-story` and open the PR.
- Pushed 395a898 to `feat/review-fixes-one-tap-story`; PR https://github.com/AlSherif/kritzel-theater/pull/164 opened;
  CI run 50848744763, Platform run 50848744622 (CLA 50848744787 passed). Merge and the `Done` line follow once CI is green.
- Done: merged as PR #164 (af769ad), CI and Platform green on 395a898. Not to be resumed.
