---
type: Plan
title: "M4 · Story spike · 1/4 · drawings gets enforced inner parts"
description: "The drawings module (about 21,600 hand-written lines after the AI scan) keeps one module, one database and one barrel, but its six parts (scanning, finding and reviewing figures, library and metadata, image rendering, AI scan, legacy handover) become folders with their own entry file, and the boundary check enforces which part may use which. No behaviour change, no data moves; a later split can follow these seams."
tags: [plan, drawings, architecture, boundaries, refactor, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T20:00:00Z }
contract_version: 3
plan_id: drawings-inner-parts
milestone: M4
batch: "Story spike"
revision: 1
mode: detailed
baseline: 9e7fde4
---
# M4 · Story spike · 1/4 · drawings gets enforced inner parts

Ticket: none. TASKS.md, M3: "**After the batch "AI scan"** (architecture check, 2026-12-15): `drawings` grows again …
at M4 planning, check whether it should split". Owner's decision (2026-12-17, M4 planning): **enforce inner parts**
(one module, one database; the parts get folders and an entry each, enforced by the boundary check; no data moves; a
real split can follow later along those seams). Batch plan 1 of 4. Mode **detailed**: touches import paths across the
whole module and the boundary checker; no runtime behaviour may change.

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
  import paths of the barrel (which do not change).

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
| 5. Barrel | `drawings.dart` keeps exactly its current exported names (diff of the `show` lists must be empty apart from paths) | No change for `stories` or `lib/app` | repo |
| 6. Tests | Test files move to mirror the new folders (`test/features/drawings/<part>/…`) only where that is a plain move; import paths change, nothing else | Keeps the diff reviewable | repo |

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

### T3 — Docs
- Behavior: `docs/modules/drawings.md` "Structure (level 2)": the parts are now enforced folders (paths, entry files,
  allowed dependencies; the diagram and table updated); `docs/architecture/architecture.md` §5 row for `drawings` and
  §11 (the "drawings grows" note: what was done, when a real split would be due); `CLAUDE.md` "Project specifics":
  one line that `drawings` has enforced parts (`lib/features/drawings/<part>/<part>.dart`); TASKS.md: the M3 line
  ticked with a link to this plan; `docs/log.md`.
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

Approved by the owner on 2026-12-17 (the batch of four; plan 4 in parallel; the paid story requests on the rest of the test key and public downloads for the voice research).
