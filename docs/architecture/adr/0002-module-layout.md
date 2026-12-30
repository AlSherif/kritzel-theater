---
type: Decision
title: "ADR-0002: Feature modules by domain, Flutter layers inside"
description: The code is split into five domain modules under lib/features, each with domain, data and presentation layers and one barrel file, enforced by a boundary check.
tags: [adr, structure, modules]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
---

# ADR-0002: Feature modules by domain, Flutter layers inside
Status: accepted (approved by the owner, 2026-12-07)
Amended 2026-12-07: module `ai` renamed to `ai_access` (see ADR-0005); names below are updated, nothing else changed.
Amended 2026-12-20 (owner): processes run as use cases in the owning module, and `drawings → audio` is allowed; see the amendment at the end.

## Context
FIRST_DRAFT.md sketched a layout by technical step (`core/ capture/ extract/ library/ story/ player/ ui/`), not as a
deliberate choice. With agents writing much of the code, every change needs one obvious home, and boundaries must be
checked by a tool, not by memory. Data ownership (ADR-0004) and the AI gate (ADR-0005) need modules to attach to.

## Options
1. **By technical step** (the sketch): `ui/` holds every screen, `library/` every table; one feature (e.g. figures)
   is spread over `capture/`, `extract/`, `library/` and `ui/`.
2. **By domain, few deep modules:** `drawings`, `story_script`, `stories`, `theater`, `ai_access`, plus an app shell and
   technical `core`.
3. **By domain, fine-grained** (scan, segment, classify, library, write, edit, share, play, ...): ten or more
   modules with chatty dependencies, each step changed together with its neighbours.

## Decision
Option 2, in Flutter's idiom:
- `lib/features/<module>/` for `ai_access`, `drawings`, `stories`, `story_script`, `theater`. Each has `domain/` (pure
  Dart: models, rules, ports), `data/` (repositories, drift, plugins, HTTP; never exported) and `presentation/`
  (widgets, Riverpod providers). `story_script` has only `domain/`.
- The barrel file `lib/features/<module>/<module>.dart` (exports with `show`) is the only file other modules import.
- Allowed module dependencies: `drawings → ai`, `theater → story_script`,
  `stories → story_script, drawings, theater, ai`; `ai_access` and `story_script` depend on nothing. No cycles.
- `lib/app/` + `lib/main.dart` are the composition root (router, home, settings hub, wiring) and may use every module.
  `lib/core/` holds technical code without business rules and imports no module.
- Cross-module references use ids, not shared entities: a script refers to a figure by `FigureRef`, not by `drawings`' `Figure`.
- `scripts/check_boundaries.py` with `architecture-rules.json` enforces all of this and compares the level-1 diagram with the code.

## Consequences
- Each module can be read and tested on its own; the theater runs with a hand-written script and no AI (M1, Q12).
- Commit scopes follow the modules (`feat(theater): ...`), plus `app`, `core`, `docs`, `ci`, `deps`.
- Adding a module or a dependency is a visible change to `architecture-rules.json` and the diagram, which needs the owner's OK.
- `stories` is the busiest module; split `.story` sharing out if it grows. Move modules to pub workspace packages when
  hard compile-time boundaries are worth the extra setup. *Note (2026-12-30): not for now,
  [ADR-0041](0041-three-kinds-of-module-entry.md): the boundary check's compile-closure rule and the closure guards
  give the safety at a fraction of the cost; revisit if a second app grows beyond the stage.*

## Note (2026-12-19, [ADR-0023](0023-theater-performs-stories-keep-formats.md))
The module list and the arrows above are history. Since plan [theater-performance](../../plans/m4-story-writing-2-theater-performance.md) the modules are `ai_access`, `audio`, `drawings`,
`resources`, `stories`, `theater` and the planned `editor`; `story_script` became the part `stories/script` and the
theater depends on `stories` (not the other way round). `scripts/check_boundaries.py` checks domain purity over a
`domain/` file's import closure, following `show` lists (since [ADR-0041](0041-three-kinds-of-module-entry.md): the
compile closure, whatever `show` names). The layout rules of this ADR (feature folders, barrels,
layers) stand.

## Amendment (2026-12-20): use cases per module, and `drawings → audio`
Approved by the owner on 2026-12-20, verbatim: "yes to the use case rule and D1–D9 as proposed. and make sure all
findings have a planned fix somewhere in the roadmap". This follows the [architecture review of "Story
writing"](../../evaluations/architecture-review-story-writing.md), findings D1 and D2.

**Context.** Each process the app runs (scan a photo, cut the figures, make a stage set from pictures, write a story)
sits today in `presentation/` controllers and in functions that take a `BuildContext`. The one-tap story must run the
same chain without screens, and the reuse rule forbids building it a second time (D1). The owner asked whether the
app should have an application or use case layer.

**Decision: use cases.**
- **What a use case is.** A user task that runs a process is a **use case**: a plain Dart class or function in the
  owning module's `domain/` (or in a part's `domain/`), named `…_use_case.dart`.
  - It takes the ports it needs (the module's own ports and other modules' public ports) as constructor arguments.
  - It returns results or a progress stream, can be cancelled where the task is long, and reports failures as typed
    results.
  - It never takes a `BuildContext`, a `Navigator`, a widget or a `Ref`.
- **What calls it.** Screens and Riverpod controllers in `presentation/` call use cases and keep only UI state:
  - what is shown;
  - the order of screens;
  - dialogs and the parent gate.
  
  The provider that builds a use case and passes its ports lives in `presentation/`, or in `lib/app` for ports that
  the shell wires.
- **Where it lives.** A use case lives in the module (and part) that owns the user task. There is no central
  application layer.
  - A task that spans modules has its orchestrator in the module that owns the task, along the allowed arrows. Example:
    the one-tap story lives in `stories/writing` (since plan write-story-one-tap-part in the part `stories/one_tap`,
    writing through `writing`'s `WriteStory`) and calls `drawings`' "find the figures in a photo" use case and
    `stories/stage_sets`' "stage set from pictures" core.
  - A use case other modules may call is exported through the module's barrel with `show`.
- **How it is enforced.** The existing domain purity check (no Flutter, plugins, drift, HTTP or `lib/core` in a
  `domain/` file's import closure) enforces most of the rule. Plan 1 of "One-tap story" adds `material_ui` and the other
  missing packages to `domainForbidden` (review D8).
- **How it is applied.** Step by step, starting with the first plan of the batch "One-tap story" (D1's chain). After
  that, any plan that changes a process moves that process into a use case. There is no refactor of the whole app at
  once.
- **Why use cases inside the modules.** Two reasons:
  - Modules that own their screens (feature-first) are Flutter's documented layout. One app-wide application layer
    would split every feature in two and grow into a module that knows everything.
  - Use cases inside the modules keep that layout, give every process one place to call, and test without widgets.

**Decision: the arrow `drawings → audio` is allowed** (D2). It is for the spoken screen hints of the batch "One-tap
story":
- `audio` provides one hint mechanism (a `ScreenHint` widget with the speaker button, the "heard once" memory and the
  setting), and each module passes its own ARB text.
- `audio` depends only on `resources`, so no cycle is possible.
- The hints plan adds the arrow to `architecture-rules.json`, the level-1 diagram and `CLAUDE.md`'s allowed
  dependencies when the first `drawings` file imports `audio`. Until then the rules stay as they are.

**Consequences.**
- Controllers get thinner, and processes become testable as plain Dart.
- Some use cases will wrap a single port call. A one-line use case is acceptable where it keeps the screen free of the
  process. Where there is no process, the screen may call the port's provider directly.

## Amendment (2026-12-30, [ADR-0040](0040-the-stage-is-wired-through-ports.md)): model entries
Beside its public entry a module may have a model entry `<module>_model.dart` (so far `stories` and `audio`), pure by
its compile closure and checked by `scripts/check_boundaries.py`; other modules may import it instead of the barrel.
The theater has a stage entry `theater_stage.dart` that only code outside the modules imports. Generalized by
[ADR-0041](0041-three-kinds-of-module-entry.md) (2026-12-30): three kinds of module entry (model, barrel, wiring),
model entries where needed in every module, domain purity on the compile closure.
