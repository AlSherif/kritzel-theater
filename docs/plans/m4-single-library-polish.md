---
type: Plan
title: "M4 · Single plan · Library polish: the drawings store, the figure delete, one word for a drawing, plates told apart"
description: "A small plan alongside the batch 'Story writing' (owner, 2026-12-19), in its own worktree after the batch's plan 2 is merged: review B9 (FigureDeleter moves to drawings/library/domain; a failed plate refresh is retried by the plate backfill), review A11 (DriftDrawingLibrary split into drift accessors per part over the one drawings.sqlite, no data moves), exploration U29 (one English word for a drawing everywhere, German 'Bild') and U30 (two background plates of one picture told apart; the automatic plate says why it has no delete button; the badge doesn't repeat the name). No data or format change."
tags: [plan, drawings, refactor, ux, l10n, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:30:00Z }
contract_version: 3
plan_id: library-polish
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: c6e61ec
---
# M4 · Single plan · Library polish: the drawings store, the figure delete, one word for a drawing, plates told apart

Ticket: none. TASKS.md, M4: "Review A11", the B9 note of the "Story spike" review, "Exploration U29", "Exploration U30"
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
  line why it can't be deleted on its own, and the badge doesn't repeat the name.
- **Acceptance:** boundary check 0; `flutter test` count unchanged plus the new tests; the drawings migration tests
  unchanged (no schema change); no English string in `app_en.arb` uses the two rejected words for a drawing (a test reads
  the file); widget tests of the Figures tab show the two plates told apart (phone and tablet).
- **Non-goals:** no data or schema change, no new part, no change to how plates are painted.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. A11 | `DatabaseAccessor`s per part (as `stories`' `StoryStoreAccess`); every table keeps its owner; `DriftDrawingLibrary` keeps its public ports (`DrawingLibrary`, `FigureCatalog`, `BackdropHandover`, `BackgroundPlates`) and delegates; a table-ownership test like plan script-author's C8 test (each part's tables only in its `data/`) | Review A11; no data moves | review |
| 2. B9 | `FigureDeleter` uses only the `DrawingLibrary` and `BackgroundPlates` ports, so it moves to `library/domain`; the `unawaited` refresh becomes a recorded refresh: on failure the drawing is marked (an existing field or the backfill's own record; no schema change) and `plate_backfill.dart` repaints it at the next start | Review B9 | review |
| 3. U29 | English: **"picture"** everywhere a drawing is meant (tab "Pictures", "Scan a picture", "By picture", "Picture 1 of 2"), German "Bild" as today; code and docs keep the domain term "drawing" (glossary: "Drawing — shown as 'picture' in the English UI, 'Bild' in German"). Alternative: "drawing" everywhere (the glossary's word, today the most used: 92 against 49 "picture" and 67 "image" in `app_en.arb`) | The owner's own word in the decisions ("a story from pictures") and the German "Bild"; the exploration asked for one word, either; confirmed by the owner on 2026-12-19 ("picture is okay") | owner |
| 4. U30 | Plate names "Background of <picture title or date>", numbered when a picture has several; the automatic plate's tile: "Goes with its picture" with an info button; the badge shows only the kind (no name) | Exploration U30 | exploration |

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

### T4 — Docs and delivery
- `drawings.md` (accessors, `FigureDeleter`), architecture §11 ("`drawings` grows": A11 done), §12 glossary;
  `TASKS.md` lines ticked (A11, B9 note, U29, U30); `docs/log.md`.
- Branch `refactor/library-polish` in the worktree; `/code-review` medium; PR; CI green; merge; remove the worktree; the
  `Done` line on this plan in the PR branch before merging (single plan, no next branch).

## Verification
All gates of CLAUDE.md "Build & test"; the new architecture and l10n tests; Android integration suite in CI; no native
change (no local iOS run). Owner acceptance (optional): the Pictures tab and the plates on the phone.

## Authority
Repository edits as listed; no new dependency; no schema or format change. VCS writes: its own branch and PR. AI budget:
none. Blocking questions: none (Decision 3 confirmed by the owner on 2026-12-19).

## Review
Revision 1 — self-review; submitted for approval with the batch "Story writing".

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
