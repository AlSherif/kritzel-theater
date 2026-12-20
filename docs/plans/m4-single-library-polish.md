---
type: Plan
title: "M4 · Single plan · Library polish: the drawings store, the figure delete, one word for a drawing, plates told apart, clearing a search"
description: "A small plan alongside the batch 'Story writing' (owner, 2026-12-19), in its own worktree after the batch's plan 2 is merged: review B9 (FigureDeleter moves to drawings/library/domain; a failed plate refresh is retried by the plate backfill), review A11 (DriftDrawingLibrary split into drift accessors per part over the one drawings.sqlite, no data moves), exploration U29 (one English word for a drawing everywhere, German 'Bild') and U30 (two background plates of one picture told apart; the automatic plate says why it has no delete button; the badge doesn't repeat the name). Revision 2 (owner, 2026-12-19): an X that clears the text of every search and filter field in the app, one shared search field in lib/core/widgets with widget tests at phone and tablet sizes and a guard test. No data or format change."
tags: [plan, drawings, refactor, ux, l10n, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:50:00Z }
contract_version: 3
plan_id: library-polish
milestone: M4
batch: "Single plan"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Single plan · Library polish: the drawings store, the figure delete, one word for a drawing, plates told apart, clearing a search

Ticket: none. TASKS.md, M4: "Review A11", the B9 note of the "Story spike" review, "Exploration U29", "Exploration U30",
"Clear a search" (revision 2)
(owner, 2026-12-19: a small side plan alongside the batch "Story writing";
[AI scan review](../evaluations/architecture-review-ai-scan.md) A11,
[Story spike review](../evaluations/architecture-review-story-spike.md) B9,
[exploration](../evaluations/ui-exploration-story-spike.md) U29, U30). Mode **detailed**: a store class used by every part
of `drawings` is restructured, and many user-facing strings change.

**When and where:** in its own worktree `../kritzel-theater-polish` from `origin/main` after the batch's plan 2
(theater-performance) is merged; it touches `drawings` and the l10n files, so it is merged **before plan 7
(prompt-screen) starts** (plan 7 changes the picture's action sheet and the tabs), and it is rebased on `main` before its
PR if a batch plan merged meanwhile. Shared docs (`TASKS.md`, `docs/log.md`) are chained with the batch's PRs, never
merged in parallel (CLAUDE.local.md).

## Outcome and scope
- **Outcome:** `DriftDrawingLibrary` delegates to drift accessors per part over the one `drawings.sqlite` (library:
  drawings, figures, plates, tags, metadata; ai_scan: the scan record; parts record; the backdrop handover), each in its
  part's `data/`, the class itself under about 500 lines; `FigureDeleter` is a domain class in `library/domain` (its
  provider stays in `presentation`); a plate refresh that fails is marked and redone by the plate backfill. In English the
  UI names a drawing with one word everywhere (Decision 3), in German "Bild"; the glossary says which. Plates of one
  picture read "Background of <picture>" (or "Background 2 of <picture>"), the automatic plate's tile explains in one
  line why it can't be deleted on its own, and the badge doesn't repeat the name. Every search and text filter field
  in the app is the one shared `SearchField` (`lib/core/widgets/search_field.dart`) with an "X" that clears its text.
- **Acceptance:** boundary check 0; `flutter test` count unchanged plus the new tests; the drawings migration tests
  unchanged (no schema change); no English string in `app_en.arb` uses the two rejected words for a drawing (a test reads
  the file); widget tests of the Figures tab show the two plates told apart (phone and tablet); `SearchField`'s widget
  tests (phone and tablet, portrait and landscape): the X appears only with text, one tap clears the text, tells the
  screen (the list shows everything again) and keeps the focus; a guard test finds no search field built outside it.
- **Non-goals:** no data or schema change, no new part, no change to how plates are painted.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. A11 | `DatabaseAccessor`s per part (as `stories`' `StoryStoreAccess`); every table keeps its owner; `DriftDrawingLibrary` keeps its public ports (`DrawingLibrary`, `FigureCatalog`, `BackdropHandover`, `BackgroundPlates`) and delegates; a table-ownership test like plan script-author's C8 test (each part's tables only in its `data/`) | Review A11; no data moves | review |
| 2. B9 | `FigureDeleter` uses only the `DrawingLibrary` and `BackgroundPlates` ports, so it moves to `library/domain`; the `unawaited` refresh becomes a recorded refresh: on failure the drawing is marked (an existing field or the backfill's own record; no schema change) and `plate_backfill.dart` repaints it at the next start | Review B9 | review |
| 3. U29 | English: **"picture"** everywhere a drawing is meant (tab "Pictures", "Scan a picture", "By picture", "Picture 1 of 2"), German "Bild" as today; code and docs keep the domain term "drawing" (glossary: "Drawing — shown as 'picture' in the English UI, 'Bild' in German"). Alternative: "drawing" everywhere (the glossary's word, today the most used: 92 against 49 "picture" and 67 "image" in `app_en.arb`) | The owner's own word in the decisions ("a story from pictures") and the German "Bild"; the exploration asked for one word, either; confirmed by the owner on 2026-12-19 ("picture is okay") | owner |
| 4. U30 | Plate names "Background of <picture title or date>", numbered when a picture has several; the automatic plate's tile: "Goes with its picture" with an info button; the badge shows only the kind (no name) | Exploration U30 | exploration |
| 5. Clear a search (revision 2) | One shared widget `SearchField` in `lib/core/widgets/search_field.dart` (next to `field_row.dart`, `removable_chip.dart`: the app's shared widgets live there; no business rule): a text field with the search icon and, while it holds text, an "X" button (at least 48 dp, tooltip and semantics label "Clear search" / "Suche löschen" from the l10n files) that clears the text, calls `onChanged('')` and keeps the focus; it keeps the caller's `key`. Today the app has one text search, the model picker's (`aiModelSearch` in `ai_settings_screen.dart`): it uses `SearchField`; every later search or text filter (the Stories tab's in plan 7, the pickers) uses it too, written down in architecture §8 and guarded by `test/architecture/search_field_guard_test.dart` (no `Icons.search` in an `InputDecoration` outside `search_field.dart`). The chip filters ("All", by picture, by tag, by role) hold no text and keep their "All" chip as the reset | Owner, 2026-12-19: "there should be an "X" to delete all text in any search or filter in the app, to reset the current search"; one widget instead of a fix per screen (reuse rule); the guard keeps later screens in line | owner |

## Tasks
### T1 — A11 accessors
- Paths: `lib/features/drawings/*/data/**` (accessors), `drift_drawing_library.dart`, `build_runner` output,
  `test/architecture/drawings_tables_test.dart` (new), existing data tests.
- Check: `dart run build_runner build` clean (no schema change: `drift_schemas/drawings/` unchanged); `flutter test`.

### T2 — B9
- Paths: `drawings/library/domain/figure_deleter.dart`, `library_providers.dart`, `plate_backfill.dart`, tests (a
  failing refresh is redone).

### T3 — U29 and U30
- Paths: `lib/core/l10n/app_en.arb` (and `app_de.arb` where a German string names the plate), the Figures tab and
  plate tiles in `drawings/library_tabs`, widget tests at phone and tablet sizes (portrait and landscape), integration
  tests that find texts (update their finders), `test/core/l10n_words_test.dart` (new: the rejected words).

### T3b — Clear a search (Decision 5, revision 2)
- Paths: `lib/core/widgets/search_field.dart` (new), `lib/features/ai_access/presentation/ai_settings_screen.dart` (the
  model picker's search), `lib/core/l10n/app_en.arb` and `app_de.arb`, `test/core/widgets/search_field_test.dart`
  (phone and tablet, portrait and landscape, de and en), `test/architecture/search_field_guard_test.dart`, the AI
  settings widget and integration tests if a finder changes (the key `aiModelSearch` stays).
- Check: the new tests; `flutter test test/features/ai_access test/core test/architecture`.

### T4 — Docs and delivery
- `drawings.md` (accessors, `FigureDeleter`), architecture §8 (one `SearchField` for every search and text filter),
  §11 ("`drawings` grows": A11 done), §12 glossary; `TASKS.md` lines ticked (A11, B9 note, U29, U30, clear a search);
  `docs/log.md`.
- Branch `refactor/library-polish` in the worktree; `/code-review` medium; PR; CI green; merge; remove the worktree; the
  `Done` line on this plan in the PR branch before merging (single plan, no next branch).

## Verification
All gates of CLAUDE.md "Build & test"; the new architecture and l10n tests; Android integration suite in CI; no native
change (no local iOS run). Owner acceptance (optional): the Pictures tab and the plates on the phone.

## Authority
Repository edits as listed (with revision 2: `lib/core/widgets`, the model picker in `ai_access/presentation`); no new dependency; no schema or format change. VCS writes: its own branch and PR. AI budget:
none. Blocking questions: none (Decision 3 confirmed by the owner on 2026-12-19).

## Review
Revision 1 — self-review; submitted for approval with the batch "Story writing".

Revision 2 — the owner's idea of 2026-12-19 (FIRST_DRAFT.md, "Effects, lighting and cut-outs"): an "X" clears every search and filter field (Decision 5, T3b). Reason for `lib/core/widgets`: a technical widget without business rules, used by several modules, is the stack idiom there (`field_row.dart`, `removable_chip.dart`). Reason for leaving the chip filters as they are: they hold no text and their "All" chip already resets them.

Approved by the owner 2026-12-19 (revision 1): "1. ok 2.picture is okay. I approve as proposed".
Approved by the owner 2026-12-19 (revision 2; coordinator's proposal, owner: "2.yes" / "Either way it should suffice").

## Execution notes (nonbinding)
- Start 2026-12-20: worktree `../kritzel-theater-polish` from `origin/main` 51ab696 (baseline c6e61ec; the commits since
  are plans 1–4 of the batch and the cut-out fix, none touches `drawings/library/data` or the plate tiles); branch
  `feat/library-polish` (the coordinator's setup; the plan's T4 said `refactor/library-polish`, CLAUDE.md names
  `feat/<plan_id>`). No pre-existing changes in the worktree.
- T1 done (d7dcd9e): five accessors in `library/data` — `LibraryAccess` (drawings, figures, figure tags),
  `MetadataAccess`, `ScanRecordAccess`, `PartsRecordAccess`, `BackdropHandoverAccess`; `DriftDrawingLibrary` 1,426 →
  about 650 lines (ports, files, transactions, change stream; no query of its own). Adjustment: all accessors stay in
  `library/data`, not in `ai_scan/data`: the scan and parts records' types and the `DrawingLibrary` port that serves
  them are `library`'s, and `library` may use no other part (`parts.drawings`), so an accessor in `ai_scan` would make
  a cycle; "every table keeps its owner" holds. The class ends at about 650, not 500, lines: what is left is the port
  surface, files and transactions; splitting it further would split the class itself, which the plan doesn't ask.
  `drawings_tables_test.dart` written here (plan script-author's C8 test is not on `main` yet). Checks:
  `build_runner` clean (no change to `drawings_database.g.dart` or `drift_schemas/`), `flutter analyze` clean,
  `flutter test test/features/drawings/library test/features/drawings/migration_test.dart
  test/features/drawings/ai_scan` 500 passed.
- T2 done (f4c53d3): `FigureDeleter` in `library/domain/figure_deleter.dart` with the port `PlateRefreshMarks`;
  `FilePlateRefreshMarks` (`plates_to_repaint.txt` in the library's folder, one id per line; no schema change) marks
  the drawing before a cut-out's delete and clears it once the plate is painted; `PlateBackfill` repaints marked
  drawings (and clears marks of deleted ones). Decision: mark before the delete, not only on failure, so a refresh lost
  to the app's end is redone too. `figure_deleter_test.dart` 10 tests pass.
- T3b done (a2e2498): `SearchField` in `lib/core/widgets/search_field.dart` (search icon; while it holds text a 48 px
  "X", tooltip "Clear search" / "Suche löschen", that clears, calls `onChanged('')` and keeps the focus); the caller's
  key stays on the widget (finders and `enterText` reach the field inside), the X is keyed `<key>-clear`. The model
  picker uses it (key `aiModelSearch` unchanged, no finder changed). Tests: `test/core/widgets/search_field_test.dart`
  (4 sizes × en/de + a caller's controller), `test/architecture/search_field_guard_test.dart` (an `InputDecoration`
  with `Icons.search`, `SearchBar` or `SearchAnchor` outside the shared file fails; positive controls included);
  `flutter test test/features/ai_access test/core test/architecture` 266 passed.
- T3 done (ea982d8): U29 — 32 English strings say "picture" (tab "Pictures", "Scan a picture", "By picture",
  "Picture 1 of 2", …), three German strings "Bild" instead of "Zeichnung"; `test/core/l10n_words_test.dart` (the key
  `tagWordLineDrawing`, a drawing style the AI tags, is the one exception). U30 — `plateNamesOf` (Figures tab): a
  plate without a name of its own reads "Background of <title or short date>", numbered from 2 among its picture's
  plates with the automatic one first; the badge is an icon with "Background" as its tooltip (the kind only); the
  automatic plate has `plateInfo-<id>` ("Goes with its picture", a tap shows why) where the others have their delete.
  Decision: the short date ("Dec 18", same-day pictures numbered as the chips do: `drawingDateLabels`, split out of
  `drawingChipLabels`), not "Picture from Dec 18", to keep the tile label short; a plate's label may take two lines.
  Test finders updated in 10 files (one integration test: `stage_sets_from_image_test.dart`, "Picture 1/2 of 2").
- T4 docs: `drawings.md` (structure, "Data access", plates and `FigureDeleter`, the tabs' words and plate names),
  `ai_access.md` (the picker's search), architecture §8 (`SearchField`, the two new guards), §11 (A11 done), §12
  (Drawing shown as "picture" / "Bild"); `TASKS.md` U29, U30, A11 (with B9), clear a search ticked; `docs/log.md`.
- Gates before the review (832efea): format, `flutter analyze`, boundary check (0 violations), SPDX, OKF validator
  (conformant, 2 old warnings), `flutter test` 2403 passed, 5 skipped (main at 51ab696: 2373 passed, 5 skipped, CI run
  50550797267; +30 new tests).
- `/code-review` medium: 3 findings, all confirmed and fixed (ba21900): (1) a marks file that can't be read or written
  blocked every delete → the mark is best-effort, the file is read with `allowMalformed`; (2) a marks read error stopped
  the whole plate backfill → marks read in their own try, missing plates are made anyway; (3) a refresh joined after a
  run's last check could clear a newer delete's mark with a stale plate → `BackgroundPlates` counts calls per run and
  checks once more when one came during a check, and closes the run synchronously after its last check (a later call
  starts a new run); the deleter clears a mark only after its last refresh of the drawing and marks again on failure.
  New tests in `figure_deleter_test.dart` (the race test fails without the fix: checked by a mutation). After the
  fixes: format, analyze clean; `flutter test test/features/drawings test/features/stories/stage_sets` 1201 passed.
- Intent: rebase on `origin/main`, push `feat/library-polish`, open the PR (no merge: the coordinator watches CI).
- Pushed 9124f3b; PR #126 (https://github.com/AlSherif/kritzel-theater/pull/126); runs: CI 50554905708, Platform 50554905709, CLA 50554905760. This note is committed locally only (no notes-only push while CI runs).
- Rebased on `origin/main` 40798f2 (PRs #124, #125, #127) at the coordinator's request. Conflicts kept both sides:
  `app_de.arb` (main's new `aiSlotStory*` strings, our "Bilder" in `aiSlotVisionHint`), `TASKS.md` (main ticked "The
  look per story", we ticked "Clear a search"), `docs/log.md` (both 2026-12-20 entries). Plan 5's C8 test
  (`stories_tables_test.dart`, table ownership across `stories`' parts in `stories.sqlite`) and our
  `drawings_tables_test.dart` (one accessor per table in `drawings.sqlite`) check different databases: both kept as they
  are. Gates after the rebase: format, analyze clean; boundaries 0 violations; SPDX 0 missing; OKF validator conformant
  (2 old warnings); drift code current; `flutter test test/features/drawings test/features/stories test/core
  test/architecture` 1615 passed. Intent: force-push with lease, refresh the PR body's links.
- Force-pushed 619ee61 (rebased on 40798f2); PR body links refreshed; runs: CI 50562165291, Platform 50562165251,
  CLA 50562161874, all green (iOS jobs skipped on PRs, as configured).
- Merged PR #126 (https://github.com/AlSherif/kritzel-theater/pull/126) with a merge commit 190043f at the
  coordinator's request after all checks passed at 619ee61; branch `feat/library-polish` deleted locally and on the
  remote, worktree `../kritzel-theater-polish` removed.
- Done: library polish (A11 drift accessors, B9 plate refresh marks, the shared SearchField with a clear X, U29/U30
  "picture" wording and plate names) merged as PR #126; the owner's device checks are open. Not to be resumed.
