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
  hard compile-time boundaries are worth the extra setup.

## Note (2026-12-19, [ADR-0023](0023-theater-performs-stories-keep-formats.md))
The module list and the arrows above are history. Since plan [theater-performance](../../plans/m4-story-writing-2-theater-performance.md) the modules are `ai_access`, `audio`, `drawings`,
`resources`, `stories`, `theater` and the planned `editor`; `story_script` became the part `stories/script` and the
theater depends on `stories` (not the other way round). `scripts/check_boundaries.py` checks domain purity over a
`domain/` file's import closure, following `show` lists. The layout rules of this ADR (feature folders, barrels,
layers) stand.
