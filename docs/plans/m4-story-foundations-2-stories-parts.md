---
type: Plan
title: "M4 · Story foundations · 2/5 · Parts of stories and the resources module"
description: "Carries out ADR-0018: stories gets enforced inner parts stage_sets and library (writing and sharing are created when their first file lands), with the part map of review B3 in architecture-rules.json and a level-2 view on the module page; stories reads figures only through drawings' narrow FigureCatalog port (A6, completed with the reads of B5) and deletes a chosen plate through BackgroundPlates; the stage set draft rules and the size mapping become pure functions (A9). With it ADR-0020: the new pure module resources (approved by the owner) takes the family's tag rules and ResourceRef/ResourceKind, replacing the tag copy in stories; level-1 diagram and rules updated; docs drift B11 fixed. Files move without behaviour changes."
tags: [plan, stories, drawings, resources, architecture, boundaries, refactor, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T22:00:00Z }
contract_version: 3
plan_id: stories-parts
milestone: M4
batch: "Story foundations"
revision: 1
mode: detailed
baseline: dc6733f
---
# M4 · Story foundations · 2/5 · Parts of stories and the resources module

Ticket: none. TASKS.md, M4: "Parts of `stories`" ([ADR-0018](../architecture/adr/0018-parts-of-stories.md), accepted
2026-12-18) with review A6 and A9 ([AI scan review](../evaluations/architecture-review-ai-scan.md)) and B3, B5, B11
([Story spike review](../evaluations/architecture-review-story-spike.md)); the resources and audio spike's decision 3
and slicing step "Parts of `stories`" ([report](../evaluations/architecture-spike-resources-audio.md); owner
2026-12-18 "all as recommended", which approves the new top-level module `resources`). Batch plan 2 of 5, after plan 1
(own-neural-voice) is merged. Mode **detailed**: a new top-level module, a new part map, a changed cross-module port;
no runtime behaviour may change.

## Outcome and scope
- **Outcome:** `lib/features/stories/` is organised in enforced parts `stage_sets` and `library` (each with its layers
  and a part barrel `<part>/<part>.dart`, exports with `show`); `parts.stories` in `architecture-rules.json` holds the
  full map of B3 (`stage_sets: []`, `library: [stage_sets]`, `writing: [library, stage_sets]`, `sharing: [library,
  stage_sets]`), the folders `writing/` and `sharing/` don't exist yet (their first file creates them: plan 4 or the
  writer). `stories` no longer sees `DrawingLibrary`; it reads through `FigureCatalog`. A new pure module
  `lib/features/resources/` holds the family's tag rules, `ResourceRef` and `ResourceKind`; `drawings` and `stories` use
  it; the tag copy in `stories` and its agreement test are gone.
- **Acceptance:** boundary check 0 with the parts and the new module enforced (and fails on a planted bad import, then
  reverted); `flutter test` passes with the same count as before plus the new unit tests (A9, resources); no widget or
  integration test changes beyond import paths; the level-1 diagram and the `stories` level-2 diagram match the code.
- **Non-goals:** no behaviour change, no data or format change (`stories.sqlite` schema stays 2, the stage set and
  story formats stay), no `ResourceUsage`/`ResourceInfo`/`ResourceSearch`/`ResourceOrigin` yet (they come with their
  first user: plans 4 and 5), no `audio` module, no moved `TagEditor` widget (ADR-0020's rule for shared widgets applies
  to new ones), no A11 (`DriftDrawingLibrary` split stays its own TASKS line).

## Repository and architecture
- `stories` today: `domain/` (story model, stage set model, tags copy `stage_set_tags.dart`, `StageSetLibrary` port,
  flats, plates, show, start size, analysis, preview), `data/` (database, stage set codecs, `DriftStageSetLibrary`,
  painters, plate store, handover import, `ai/`, `story_storage_codec.dart` + `schema/`), `presentation/` (tab, editor,
  canvas, path, from-image, AI, try on stage, play, providers, `stories_tab.dart`); about 8,440 hand-written lines,
  88 % stage set code (review, Measurements). Exploration-fixes (merged before this batch) touched the editor, tab,
  path, drafts and analysis files: move them as they are then.
- `drawings` has the precedent: parts in `architecture-rules.json` (`parts.drawings`), entries `<part>/<part>.dart`, a
  data entry `library/library_data.dart` (`partDataEntry`), a level-2 diagram compared by the checker (`partDiagrams`).
- `stories` calls on `DrawingLibrary` (grep at the baseline): `drawings`, `drawing`, `figures`, `figure`,
  `spriteBytes`, `drawingBytes`, `maskBytes`, `figureMetadata`, `drawingMetadata`, `allTags`, `changes`, `save`
  (`stage_set_from_images.dart:152`: check what it saves; a write moves to its own port or stays with `drawings`'
  callback), `deleteFigure` (`library_plate_store.dart`, the chosen plate).
- Tag rules: `drawings/library/domain/tags.dart` (`TagLimits`, `normalizeTag(s)`, `tagKey`, `compareTags`, plus
  library-only helpers `countTags`, `TagCount`, `groupByTag`, `groupByDrawing`, `LibrarySection`) and the copy
  `stories/domain/stage_set_tags.dart` with an agreement test.

```mermaid
%% Level 1 after this plan, affected slice only (new: resources and its two arrows; external systems left out)
flowchart LR
  subgraph app_[Kritzel-Theater app]
    shell["app shell (lib/app)"]
    stories[stories]
    drawings[drawings]
    theater[theater]
    story_script[story_script]
    resources["resources (new)"]
    ai_access[ai_access]
  end
  shell -- "routes, wiring, settings" --> stories
  stories -- "script model, validate" --> story_script
  stories -- "figures (FigureCatalog), plates, flat images" --> drawings
  stories -- "play" --> theater
  stories -- "AI: write script, describe stage sets" --> ai_access
  stories -- "refs, tags (new)" --> resources
  drawings -- "refs, tags (new)" --> resources
  drawings -- "AI scan: describe, name, find figures" --> ai_access
  theater -- "read script" --> story_script
```

```mermaid
%% Level 2 of stories (new); dashed = later parts, created by their first file
flowchart LR
  library["library: Story model, storage codec, Stories tab (store in plan 5)"] --> stage_sets["stage_sets: model, editor, tab, drafts, AI, flats, try on stage, database"]
  writing["writing (later)"] -.-> library
  writing -.-> stage_sets
  sharing["sharing (later)"] -.-> library
  sharing -.-> stage_sets
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. File map | `stage_sets`: everything stage set (model, tags use, library port and store, codecs, flats, plates, show, start size, analysis and its AI adapter, preview script, handover import, editor, canvas, path, from-image, AI widgets, tab, play, add-scene dialog, background figures, preview backdrops, `TryOnStageScreen`, `StageTheaterImages`, providers). `library`: `Story`/`StoryContent`/`ScriptedStory`/`StoryId`, `story_storage_codec.dart` with `schema/`, `stories_tab.dart`. The module barrel `stories.dart` keeps exactly its exported names (paths change) | ADR-0018 Decision 1; B3: "the story model and storage codec go to `library`" | ADR, review |
| 2. The one database | `StoriesDatabase` lives in `stage_sets/data/` (the bottom part) and is exported to other parts' `data/` only through `stage_sets/stage_sets_data.dart` (the `partDataEntry`); each table is owned by one part (module page table); plan 5 declares the story tables in that database file and reaches them only through a `library` store (drift `DriftAccessor` per part). The table classes of every part must sit in (or be imported by) the database file, because a `stage_sets` file importing `library` would be a part cycle; a table's owner is therefore recorded on the module page and in ADR-0018 and checked in review (only the owning part's accessor queries it). Rejected in the architecture check: a separate bottom part `store` (a part without a domain that every part would depend on) and the database in `library` (`stage_sets` may not use `library`) | ADR-0018 Decision 2; B3's map has `stage_sets` at the bottom | ADR, isaqb |
| 3. `FigureCatalog` (A6 + B5) | A read port in `drawings/library/domain/figure_catalog.dart`: `drawings()`, `drawing(id)`, `figures(...)` as `stories` calls them, `figure(id)`, `spriteBytes`, `drawingBytes`, `hasMask(id)` (replaces the one `maskBytes` use if that is all it does; otherwise `maskBytes`), `figureMetadata`, `drawingMetadata`, `allTags`, `changes`; `DriftDrawingLibrary` implements it; provider `figureCatalogProvider`. The barrel exports `FigureCatalog` and drops `DrawingLibrary` and `drawingLibraryProvider` (nothing in `lib/app` uses them; tests may import internals). The chosen plate's delete becomes `BackgroundPlates.deletePlate(FigureId)`; any other write `stories` makes (the `save` above) is checked and either moves behind an existing write port or gets a named one, recorded | Review A6, B5; ADR-0018 Decision 3 | review |
| 4. A9 | `draftHints`, the six-scene rule with its exception, "first hinted title and setting win" (`stage_set_from_images.dart`) and `startScaleOf`'s `SizeClass` → `StartSize` mapping (`stage_set_editor_screen.dart`) become pure functions in `stage_sets/domain/` (e.g. `stage_set_drafts.dart`, `start_size.dart`) with unit tests; the presentation only reads inputs and navigates | Review A9 | review |
| 5. `resources` (ADR-0020) | New module `lib/features/resources/` with `domain/` only and barrel `resources.dart`: `ResourceKind {drawing, figure, plate, stageSet, screen, story, recording}`, `ResourceRef(kind, id)` (value type, string id), the tag rules `TagLimits`, `normalizeTag`, `normalizeTags`, `tagKey`, `compareTags` moved from `drawings/library/domain/tags.dart` (library-only helpers stay in `drawings`). Admission rule in the barrel's doc comment: only what is identical for at least two kinds, no storage, no Flutter, no dependencies. `architecture-rules.json`: `"resources": []`, `drawings: [ai_access, resources]`, `stories: [story_script, drawings, theater, ai_access, resources]`. The `drawings` barrel stops exporting `TagLimits`; users import `resources` | Spike decision 3; owner approved the module | spike, owner |
| 6. The `stories` tag copy | `stage_set_tags.dart` keeps only what is stage-set-specific (if anything); its rules come from `resources`; the agreement test is deleted; stored tags are unchanged (the same normalization) | ADR-0020 consequence | spike |
| 7. Docs drift (B11) | §5 `ai_access` row (`ensureAiSend`, `PortableSchema`/`checkPortableSchema`, `AnswerReader`, `AiProblem`; data: cost gate setting and today's spend), ADR-0018 Context and §11 numbers (hand-written lines: about 8,440 in `stories`, about 88 % stage set code; mention that generated drift code was counted before), §12 terms (cost gate, Personal Voice, narrator voice, portable schema; resource, resource reference, part). The theater row was updated by plan 1; check it | Review B11 | review |
| 8. ADR-0018 amendment | Add: the part map (B3), the database placement (Decision 2), the complete `FigureCatalog` (B5), "`stage_sets` learns its story users through `ResourceUsage` (ADR-0020), implemented in `library` and wired by the module, from plan 5" (replaces B3's `StageSetUsage`), and the status "built" | Review B3 | review |

## Tasks
### T1 — `resources` module
- Paths: `lib/features/resources/{resources.dart,domain/…}`, `drawings` tag users (move, re-point imports),
  `architecture-rules.json`, `test/features/resources/` (the tag tests move here).
- Check: `flutter analyze`, `flutter test`, boundary check 0 (the diagram is updated in T5; run the check with
  `--self-test` too).

### T2 — `FigureCatalog` and `deletePlate`
- Paths: `drawings/library/domain/figure_catalog.dart`, `drift_drawing_library.dart`, `library_providers.dart`,
  `background_plates.dart`, `drawings.dart`, every `stories` call site, test fakes.
- Check: tests green; `grep -r "DrawingLibrary" lib/features/stories` empty.
- Stop if: `stories` needs an AI write of `drawings` (report the call).

### T3 — Move `stories` into parts
- Behavior: Decisions 1, 2, 6; `git mv` so history follows; part barrels re-export only; module barrel names unchanged;
  tests move to `test/features/stories/<part>/` where it is a plain move; drift's generated files move with their
  sources (`build_runner` produces no other diff; schema dumps in `drift_schemas/stories/` unchanged).
- Paths: `lib/features/stories/**`, `test/features/stories/**`, `tool/story_player_main.dart` and `test/eval/` imports,
  `integration_test/` imports, `build.yaml` if it names the database path, `architecture-rules.json` (`parts.stories`,
  `partDiagrams.stories`).
- Check: format, analyze, `flutter test` (same count), `dart run build_runner build` clean, boundary check 0 with
  `parts.stories` enforced (if the checker refuses parts listed without a folder, list only `stage_sets` and `library`
  and record the full map in ADR-0018 and the module page; extend the checker only if that is small, with a self-test
  case).
- Stop if: a part cycle remains after moving files to their owners.

### T4 — A9 pure functions
- Decision 4; unit tests for the rules; existing widget tests unchanged.

### T5 — Docs
- ADR-0020 "Resources share a vocabulary, not a store" as **accepted** (from the spike's draft; record that `ResourceInfo`,
  `ResourceOrigin`, `ResourceUsage` and `ResourceSearch` arrive with their first users), ADR-0018 amendment (Decision 8),
  ADR index; `docs/modules/resources.md` (new) and `docs/modules/index.md`; `docs/modules/stories.md` "Structure (level
  2)" with the diagram marked for the checker, the table ownership per part, `FigureCatalog`; `docs/modules/drawings.md`
  (public interface: `FigureCatalog`, tags from `resources`); architecture §5 level-1 diagram (today's diagram plus the
  block `resources` and the arrows `stories → resources`, `drawings → resources` as above; the `stories → drawings`
  label names `FigureCatalog`) and rows, §11, §12 (Decision 7); `CLAUDE.md` "Project specifics" (modules list, allowed
  dependencies, parts of `stories`, commit scope `resources`); `TASKS.md` "Parts of `stories`" ticked; `docs/log.md`.
- Check: OKF validator conformant; boundary check 0 (both diagrams compared).

### T6 — Delivery
- The batch pipeline: branch `feat/stories-parts`, `/code-review` medium, PR, CI green, merge; no local iOS run (no
  native change); next plan's branch `feat/effects-spike` with the `Done` line.

## Verification
All gates of CLAUDE.md "Build & test"; the boundary check with a deliberately bad import (a `stage_sets` file
importing `library`; a `stories` file importing `drawings`' `DrawingLibrary` file) shows the rules fire, then reverted;
Android integration tests in CI unchanged and green. No owner acceptance needed (no behaviour change).

## Authority
Repository edits as listed, including `architecture-rules.json`, `scripts/check_boundaries.py` (only if T3 needs it)
and `CLAUDE.md` "Project specifics"; local checks. No new package dependency. VCS writes as the batch pipeline
describes. Blocking questions: none.

## Review
Revision 1 — self-review; architecture check with `isaqb-software-architect` (planning mode) on the batch, findings
folded in; submitted for approval with the batch.

## Execution notes (nonbinding)
- Approved by the owner 2026-12-18 with the recommendations; plan 1 at revision 2 for role voices on every synthesized voice.
- Started 2026-12-19 on `feat/stories-parts` (from main af87e8c plus plan 1's three notes commits); tree clean before
  the first edit. Plan 1 touched `stories` only in its own files and none of the files this plan moves; nothing to adapt.
- T1 done: module `resources` (`ResourceKind`, `ResourceRef`, the tag rules), `drawings` and `stories` import it, the
  `stories` copy `stage_set_tags.dart` and its agreement test are gone; level-1 diagram and rules gained `resources`
  already here (the boundary check compares the diagram, so it stays 0 per commit). Decision: `countTags` and
  `TagCount` moved to `resources` too (the plan called them library-only, but `stories` had a copy,
  `countStageSetTags`, checked by the same agreement test; identical for two kinds, so admitted by ADR-0020's rule);
  `groupByTag`, `groupByDrawing`, `LibrarySection` stay in `drawings`. The `drawings` barrel no longer exports
  `TagLimits` or `TagCount`.
- T2 done: `FigureCatalog` (`drawings/library/domain/figure_catalog.dart`; `DrawingLibrary implements FigureCatalog`,
  the read members moved there), `DriftDrawingLibrary.hasMask`, `figureCatalogProvider` (watches
  `drawingLibraryProvider`, so tests that override the library still work), `BackgroundPlates.deletePlate` (only a
  `ChosenRemoved` plate; unknown ids ignored, anything else an `ArgumentError`); the barrel exports `FigureCatalog` and
  `figureCatalogProvider` instead of `DrawingLibrary`/`drawingLibraryProvider`; `LibraryPlateStore` takes the catalog
  and `BackgroundPlates`. The `save` at `stage_set_from_images.dart:176` is the stage set library's, not `drawings`'
  (no other write). Tests and integration tests import `DrawingLibrary`/`drawingLibraryProvider` from the internals
  (imports only); new tests for `deletePlate` and `hasMask`. `flutter test test/features/drawings test/features/stories
  test/app`: 1281 passed. Baseline full `flutter test` at the start: 1955 passed, 3 skipped.
- T3 done: `stories` moved with `git mv` into `stage_sets/` (everything stage set, the database with its generated
  files, the providers, renamed `stage_sets_providers.dart`) and `library/` (`story.dart`, the storage codec with
  `schema/`, `stories_tab.dart`); part entries `stage_sets/stage_sets.dart`, `stage_sets/stage_sets_data.dart` (the
  database, Decision 2) and `library/library.dart`; the module barrel keeps exactly its names; `build.yaml` names the
  new database path; `build_runner` gives no other diff, `drift_schemas/stories/` and `test/features/stories/generated/`
  unchanged; tests moved to `test/features/stories/{stage_sets,library}/` (imports only, plus the schema path in
  `story_schema_test.dart`). `parts.stories` holds the full map: the checker ignores a listed part without a folder, so
  no checker change was needed; the level-2 diagram (with `writing` and `sharing` dashed) and the table owners are on
  the module page, committed here because the checker compares it. Bad imports planted and reverted: a `stage_sets`
  file importing `library/library.dart` (part dependency and diagram violations) and a `stories` file importing
  `drawings`' `drawing_library.dart` (internals violation). Full `flutter test`: 1956 passed, 3 skipped (baseline 1955
  plus T2's `deletePlate` test).
- T4 done: `stage_sets/domain/stage_set_drafts.dart` (`DraftHint<F>`, `DraftCutOut<F>`, `draftHintOf`, `draftRun`,
  `draftTitleAndSetting`; generic in the figure id so the domain stays free of `drawings` types) and
  `start_size.dart` (`startSizeOf` by the size class's name, `placedStartScale` with the plate rule);
  `makeStageSetFromImages`, `draftHints` and `startScaleOf` only read inputs, call them and navigate. Decision: the
  `SizeClass` → `StartSize` mapping goes by name (the domain can't see `SizeClass`; the existing test that the five
  names agree guards it, plus a new one). New unit tests: 7 in `stage_set_draft_rules_test.dart`, 2 in
  `start_size_test.dart`; widget tests unchanged and green.
- T5 done: ADR-0020 written as accepted (`ResourceInfo`, `ResourceOrigin`, `ResourceUsage`, `ResourceSearch` arrive
  with their first users), ADR-0018 amended (part map, database placement, complete `FigureCatalog`, `ResourceUsage`
  in place of `StageSetUsage`, built; context numbers corrected), ADR index; `docs/modules/resources.md` and the
  modules index; `stories.md` (internal layout per part, "Structure (level 2)" with the checked diagram and the table
  owners, paths); `drawings.md` (`FigureCatalog`, `deletePlate`, tags from `resources`); architecture §5 (rows of
  `drawings`, `stories`, `ai_access` (B11: `ensureAiSend`, `PortableSchema`/`checkPortableSchema`, `AnswerReader`,
  `AiProblem`, the cost gate's setting and spend) and the new `resources`; the parts sentence; the theater row was
  already current from plan 1), §9, §11 (8,440 lines, 88 %), §12 (resource, resource reference, part of a module,
  cost gate, portable schema, narrator voice, Personal Voice; tag); `CLAUDE.md` "Project specifics"; `TASKS.md` line
  ticked; `docs/log.md`. OKF validator conformant (2 known warnings), boundary check 0, SPDX 0, licences ok.
- Checks on the final state: full `flutter test` 1965 passed, 3 skipped (baseline 1955 + 1 `deletePlate` + 7 draft
  rule + 2 start size tests); format, analyze, boundary check (0, `--self-test` passed), SPDX, licences, `build_runner`
  (no diff), OKF validator (conformant, 2 known warnings) clean. Integration tests of the affected flows
  (`stage_sets_from_image`, `stage_set_drafts`, `stage_preview`, `wide_stage_sets`, `library_views`, `plates`, `app`)
  passed locally on an Android phone emulator (Pixel 7, API 34) and a tablet emulator (Pixel Tablet, API 34,
  2560×1600), no retries; no iOS run (no native change). `/code-review` medium on the branch: no findings.
- Intent: push `feat/stories-parts` with `-u` and open the PR (T6).
- Pushed `feat/stories-parts` (upstream set), head 08c9d2ab1803be98f0fb7d57bbd51fb407866cc7; PR #108
  (https://github.com/AlSherif/kritzel-theater/pull/108); runs: CI 50440547464, Platform 50440547482, CLA
  50440547693. Waiting for CI (the orchestrator watches it); then merge, the cleanup and the `Done` line on
  `feat/effects-spike`.
- Done: PR #108 merged 2026-12-19 with merge commit 2e0662b50d67e3c5f95a21d21bbb5e33a8f66ca6 after CI was green (one
  rerun of `checks`: two `pumpAndSettle` timeouts in settle helpers, both passed on rerun; noted in `TASKS.md`); the
  notes moved to `feat/effects-spike`, `feat/stories-parts` deleted locally (GitHub deleted it remotely). Not to be
  resumed.
