---
type: Plan
title: "User tags on figures and backdrops, and library views by drawing and by tag"
description: The family adds its own tags to figures and saved backdrops (for organising, kept apart from descriptive metadata); the library's Figures and Backdrops tabs group by drawing or by tag instead of only a flat list; drift schema v5; the view by story waits for the M4 story store.
tags: [plan, drawings, library, tags, migration, m2.5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T10:00:00Z }
contract_version: 3
plan_id: tags-and-library-views
revision: 1
mode: detailed
baseline: df69b84
---
# User tags on figures and backdrops, and library views

Ticket: none. TASKS.md, M2.5: "User tags on figures and backdrops; library views by drawing, by story and by tag".
Owner request 2026-12-09 (FIRST_DRAFT.md, "Owner feedback after the M2 batch", item 4). Batch plan 7 of 8 (after
[saved-backdrops](saved-backdrops.md), whose saved backdrops get tags). Mode **detailed**: a persisted schema change
(v5) and a reorganised library screen at four sizes; small otherwise.

## Outcome and scope
- **Outcome:** a parent or kid tags figures and backdrops ("knights", "Oma's visit") and switches the library between
  a flat list, grouped by source drawing, and grouped by tag.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of both groupings.
- **Non-goals:** no view by story yet (owner, 2026-12-10: there are no saved stories before the M4 story store; the view comes with
  it, through a port implemented by `stories` and wired in `lib/app`, because `drawings` must not depend on
  `stories`), no tags on drawings, no descriptive metadata (M3, plan [local-metadata](local-metadata.md) prepares its
  storage), no search box.

## Repository and architecture
- `drawings`: `Figure` (`id`, `drawing`, name, suggested role, orientation, box), `SavedBackdrop` (from
  saved-backdrops), `DrawingLibrary` port with `changes` stream, `LibraryScreen` tabs Drawings / Figures / Backdrops
  (`library_screen.dart`), parent gate for deleting; drift schema v4 with the migration tooling from figure-roles.

### Behavior (binding)
- **Tags (domain rules):** a tag is trimmed, inner whitespace collapsed, cut to 30 code points, empty dropped; tags of
  one item are unique case-insensitively (the first spelling wins); at most 20 per item. Tags are the family's words
  for organising, never sent anywhere and kept apart from descriptive metadata.
- **Library port:** `setFigureTags(FigureId, List<String>)`, `setBackdropTags(BackdropId, List<String>)`,
  `Figure.tags` / `SavedBackdrop.tags` (sorted case-insensitively), `allTags()` (with counts, for suggestions); a
  write emits on `changes`; deleting an item deletes its tags.
- **Schema v5:** tables `figure_tags(figure_id → figures on delete cascade, tag, primary key (figure_id, tag))` and
  `backdrop_tags(backdrop_id → backdrops on delete cascade, tag, …)`; migration 4 → 5 creates them.
- **Editing tags:** tapping a figure in the Figures tab opens a figure sheet (sprite, name field, suggested role
  icon, tag chips with ✕, "Add tag" field with suggestions from `allTags()` as chips); backdrops get the same tag
  editor in their action sheet. Editing tags needs no parent gate (it's organising, not settings or deleting). Big
  chips (48 dp height). de + en strings.
- **Views:** the Figures and Backdrops tabs get a segmented control "All | By drawing | By tag" (remembered per tab
  while the app runs):
  - *By drawing:* one section per scanned drawing (thumbnail + date as header), newest first; backdrops on a drawing
    base under their source drawing, paper-based backdrops under "Empty paper".
  - *By tag:* one section per tag (alphabetical, case-insensitive), an item under every tag it has, "No tag" last.
  - Phone portrait: sections as headed grids, two columns; tablet or landscape: more columns by width.

### Diagram
```mermaid
erDiagram
  FIGURES ||--o{ FIGURE_TAGS : "tagged (new)"
  BACKDROPS ||--o{ BACKDROP_TAGS : "tagged (new)"
  DRAWINGS ||--o{ FIGURES : "cut out of"
  DRAWINGS ||--o{ BACKDROPS : "base of"
  FIGURE_TAGS {
    string figure_id FK
    string tag
  }
  BACKDROP_TAGS {
    string backdrop_id FK
    string tag
  }
```
No new module dependency; the level-1 diagram is unchanged.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Hierarchy | a view, not storage | owner: grouping is a view | owner 2026-12-09 |
| View by story | with the M4 story store | no stories are saved before M4; a port and an empty view now would be dead code | owner 2026-12-10 |
| Storage | join tables per item type | simple queries, cascade on delete, no JSON parsing for grouping | planner |
| Gate | none for tags | organising is not one of the gated actions (CLAUDE.md) | CLAUDE.md |

## Tasks
### T1 — Domain, schema v5, port
- `lib/features/drawings/domain/` (tag rules, `Figure.tags`, `SavedBackdrop.tags`, port), `data/` (tables, `.g.dart`,
  codec, library), `drift_schemas/drawings/` (v5). Tests: tag normalization and limits, migration 4 → 5, set/read/
  delete cascade, `allTags` counts, `changes` emits.

### T2 — Library UI
- `presentation/library_screen.dart` (segmented control, sections), new figure sheet and tag editor widgets, l10n.
  Widget tests at four sizes in both languages: add/remove tags, suggestions, grouping by drawing and by tag, "No
  tag" section, empty states.

### T3 — Integration test and docs
- `integration_test/stage_preview_test.dart` or a new `library_views_test.dart`: tag two figures and one backdrop,
  switch groupings; screenshots `library-by-drawing-<locale>`, `library-by-tag-<locale>`.
- Docs: `docs/modules/drawings.md` (library: tags, views, data model), `docs/log.md`, `TASKS.md` (tick the line; add
  "Library view by story" under M4 next to the story store).

### T4 — Delivery
Branch `feat/tags-and-library-views`. CLAUDE.md batch pipeline; close-out onto `feat/local-metadata`.

## Verification
- Local gates (generated code current, migration test).
- CI: `checks`; `platform` Android phone + tablet on the PR; iOS nightly (pending in the PR).

## Authority
Edits to the paths in T1–T3, adjacent tests and generated files; the checks above. Agreed extensions (owner batch
approval): **no dependency changes**; **external runs** and **VCS and remote** as in [speaker-cues](speaker-cues.md)
for branch `feat/tags-and-library-views`; **judgement** as in the CLAUDE.md batch pipeline. No force push, no push to
`main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-10, as part of the M2.5 batch (ADR-0011 to ADR-0014 included).

## Execution notes (nonbinding)
- Start 2026-12-10 in worktree `kritzel-theater-next` on `feat/tags-and-library-views` at c6d5cfc (origin/main cddbe59 + 3 saved-backdrops close-out notes commits); clean tree, no pre-existing changes; no open "Nightly platform run failed" issue. Adapted to the merged plans: schema v4 → v5 (`from4To5`), backdrops are `SavedBackdrop` in table `backdrops` (saved-backdrops).
- T1 done: `domain/tags.dart` (normalization, limits, `countTags`, `groupByTag`, `groupByDrawing`), `Figure.tags`, `SavedBackdrop.tags` + `withChanges`, port `setFigureTags`/`setBackdropTags`/`allTags`, tables `figure_tags`/`backdrop_tags` (schema v5, dump + migration tests). Decisions: tags differing only by case are one tag across items too (sections and `allTags` merge them, named by the spelling that sorts first); a duplicated backdrop starts without tags (the port's `saveBackdrop` has no tags; a copy is a new item); `saveFigures` re-inserts kept figures' tags (its delete-and-reinsert cascades them away).
- T2 in progress: UI committed (view chooser, sections, `FigureSheet`, `TagEditor`, l10n); new widget tests next. Decisions: by tag lists only saved backdrops (whole drawings carry no tags); in by drawing a drawing's whole-drawing tile comes first in its section.
- T2 done: widget tests `library_views_test.dart` (4 sizes, en + de: tag add/remove/suggestions/limit, name, by drawing, by tag, no tag, empty states); full `flutter test` 769 passed, analyze/format/boundaries/SPDX clean. Section grids are keyed `<section>-items`.
- T3 done: `integration_test/library_views_test.dart` (en + de; seeds two synthetic drawings with demo sprites, tags via sheets and suggestions, screenshots `library-by-drawing-<locale>`, `library-by-tag-<locale>`; not run locally, runs in CI), docs `modules/drawings.md`, `log.md`, TASKS.md ticked ("Library view by story" already sat under M4). Docs validator conformant (2 known warnings).
- Intent: push `feat/tags-and-library-views` to origin (first push, with -u) and open a PR to `main`.
- Pushed c48032d (first push, -u); PR #42 https://github.com/AlSherif/kritzel-theater/pull/42; runs: CI 48632117523, Platform 48632117407 (CLA 48632117367 done). Next: /code-review medium.
- Review (/code-review medium, 5 findings, all confirmed and fixed): newest tag write wins (write counter), a failed write (ArgumentError) shows the stored tags again, German sort order (diacritics folded for sorting), the tag field limits code points like the domain (formatter instead of maxLength), a typed tag is kept when the sheet closes. New `tag_editor_test.dart`; full `flutter test` 774 passed, analyze/format/SPDX/boundaries clean. Intent: push to supersede runs 48632117523/48632117407.
- Pushed f836fea (review fixes); runs: CI 48633469300, Platform 48633470214 (CLA 48633463129); the runs on c48032d are superseded.
- CI on f836fea green: `checks` passed, `platform` passed (Android phone, tablet, android-build); PR #42 clean (main moved to ae081cf, docs-only #41). Intent: merge PR #42 with a merge commit (--match-head-commit f836fea).
- Merged PR #42 as 8069772 (merge commit, on main after ae081cf); fetched and pruned; close-out onto `feat/local-metadata` from origin/main.
- Done: merged 2026-12-10 as 8069772 (PR #42); iOS pending for the nightly run. Not to be resumed.
