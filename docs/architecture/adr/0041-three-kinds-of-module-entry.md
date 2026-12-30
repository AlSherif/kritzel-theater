---
type: Decision
title: "ADR-0041: Three kinds of module entry, and purity is a compile closure"
description: "Accepted 2026-12-30 with the owner's approval of the review's follow-up 2 (plan module-model-entries). A module has up to three kinds of entry: `<module>_model.dart` (model and ports, pure by its compile closure; for other modules' domain code and any composition root), `<module>.dart` (the module's interface for the app, unchanged) and `<module>_wiring.dart` (the adapter bindings for composition roots; named here, not built: the owner decides follow-up 3 after Themes & design). Parts keep `<part>.dart`, `<part>_model.dart`, `<part>_data.dart`. Domain purity is the compile closure: for every `domain/` file and every model entry the boundary check follows every import, export and part whatever `show` says and fails on a Flutter, plugin, database or HTTP library, a `presentation/` file or a `data/` file other than a named pure reader. Generalizes ADR-0040, supersedes ADR-0023's purity by `show` lists. No pub workspace packages for now."
tags: [adr, architecture, entries, barrels, model-entries, wiring, domain-purity, check-boundaries, ports, riverpod, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-30T23:00:00Z }
---

# ADR-0041: Three kinds of module entry, and purity is a compile closure
Status: **accepted** 2026-12-30 with the owner's approval of the
[architecture review of the module entry points](../../evaluations/architecture-review-module-entry-points.md)'s
follow-up 2 ("2. Yes"), **built** by plan [module-model-entries](../../plans/m5-single-module-model-entries.md)
(revision 1; its PR A moved the import lines and added the model entries, its PR B made the rule). The wiring entry is
named but not built: follow-up 3 (`wiring-entries`) is the owner's decision after "Themes & design". Generalizes
[ADR-0040](0040-the-stage-is-wired-through-ports.md) (model entries for `stories` and `audio`) to every module and
supersedes [ADR-0023](0023-theater-performs-stories-keep-formats.md)'s paragraph "Domain purity covers the import
closure" (purity by `show` lists) and its rejected alternative; answers [ADR-0002](0002-module-layout.md)'s open note
on pub workspace packages for now.

## Context
- **M1:** a Dart import loads the imported library and everything it imports, whatever its `show` list names. A
  module's barrel exports its widgets and the providers that bind its adapters, so importing any name from it compiles
  the module's adapters (OpenCV, drift, plugins).
- **M2:** the boundary check followed `show` lists (ADR-0023), so it passed 59 of 235 `domain/` files that were impure
  as the compiler sees them, and two part model entries. "Domain code is pure Dart" was true only by names.
- **M3:** the adapter bindings live in the providers the barrels export; a second composition root (the web stage,
  ADR-0040) must override them instead of leaving them out.
- **M6, M8, M9:** the barrels' providers fit Riverpod's idiom but nothing pinned that they are ports; the checker could
  not express the entry kinds; the docs said "one barrel file" and "the whole import closure".
- ADR-0023 rejected a second, pure entry per module ("revisit if domain code must run under plain `dart test`");
  ADR-0040 took it up for `stories` and `audio` because the web compile of the stage was the trigger.

## Decision
Three kinds of entry per module, each with one audience; a module has the model entry and the wiring entry only where
needed:

```
lib/features/<module>/
  <module>_model.dart     model and ports: pure by its compile closure; for other modules' domain code and for any
                          composition root. Only where the barrel is not pure (resources.dart is its own model entry).
  <module>.dart           the module's interface for the app: the widgets and screens other modules show, the
                          port-typed providers, the model; imported by other modules' presentation/ code and the shell.
  <module>_wiring.dart    binds the module's data/ adapters to its providers (List<Override>); imported only by
                          composition roots. Named, not built (follow-up 3).
  <module>_store.dart     ai_access only, unchanged (store builds, ADR-0027).
  <part>/<part>.dart, <part>_model.dart, <part>_data.dart   unchanged; model entries pure by compile closure.
lib/features/theater/theater_stage.dart   the stage for composition roots (ADR-0040).
```

```mermaid
flowchart LR
  roots["composition roots: lib/app, webplayer/webstage"]
  pres["another module's presentation code"]
  dom["another module's domain code"]
  subgraph mod ["one module"]
    wiring["module_wiring.dart: binds data/ adapters (not built)"]
    barrel["module.dart: widgets and port providers"]
    model["module_model.dart: model and ports, pure"]
    data["data/ adapters, private"]
  end
  roots -->|"applies overrides"| wiring
  roots -->|"may use"| barrel
  roots -->|"may use"| model
  pres -->|"shows widgets, reads port providers"| barrel
  dom -->|"names types and ports"| model
  wiring -->|"binds"| data
  wiring -->|"overrides"| barrel
  data -->|"implements"| model
```

The five rules of the review's target, and what enforces each now:
1. **Purity is a compile closure** (enforced): for every `domain/` file, every part model entry and every module model
   entry, `scripts/check_boundaries.py` follows every import, export and part inside `lib/` of every file it reaches,
   whatever `show` or `hide` says, and every URI of a conditional import; the closure holds no `domainForbidden`
   library, no `presentation/` file and no `data/` file of any module but a reader named in `modelEntryReaders` with
   the `data/` files beside it. The violation names the shortest chain and ends "import a model entry".
2. **Domain code reaches another part or module only through a model entry or an entry pure as a whole**
   (`script/script.dart`, `resources.dart`): enforced for `domain/` code by rule 1 (any other entry fails the
   closure). For `data/` code it is open: 26 `data/` files still import another module's barrel; decided with
   follow-up 3 (plan module-model-entries, question 1, default "not here").
3. **A wiring entry is imported only by composition roots, and a wired module's barrel holds no adapter**: not
   built (follow-up 3); the checker already knows a `wiringEntry` for composition roots.
4. **A root entry is imported only from outside `lib/features`** (enforced since ADR-0040, `rootEntries`).
5. **A barrel exports providers typed by its module's ports** (enforced by
   `test/architecture/port_providers_test.dart`): a provider a barrel shows is typed by a type declared in a
   `domain/` file, never by a `data/` class; flags, time marks and the ports declared in `presentation/` because they
   open screens or make sound are named exceptions with their reasons. `test/architecture/model_entries_test.dart`
   keeps a module model entry's names a subset of its barrel's (the storage format's reader of `stories` excepted)
   and its exports on `show` lists.

Model entries are additive: a model entry shows only names its main entry shows, the main entries keep their export
lines, and no importer has to change. An entry exists only when something imports it.

A module that must run under more than one composition root declares what it needs as its own port (as the stage's
`StageSound`, ADR-0040) instead of reading another module's adapter. Providers stay Riverpod's injection points,
declared by type in the barrel and bound to adapters by the composition root (later by the wiring entry). No pub
workspace packages for now; revisit if a second app grows beyond the stage.

## Alternatives
- *Split every barrel at once, every importer chooses:* the same end, but an incompatible change for every module at
  once. The model entry is additive, so each module moves when something needs it and `main` stays green.
- *Conditional imports with web stubs at the adapters:* hides the coupling instead of removing it and leaves twins to
  maintain (the web stage plan's revision 1, rejected by the owner).
- *Pub workspace packages per module:* the compiler would enforce the boundaries, but each module would need its own
  asset keys, its own l10n and drift code generation, and CI, the F-Droid preparation and the licence check would
  change. The checker and the closure guards give the same safety for a fraction of the cost.
- *Constructor injection everywhere:* a transplant from other ecosystems; Riverpod's overrides are the stack's
  mechanism (architecture §4).
- *Keep the `show` walk and add one closure guard per root:* cheapest, but "domain code is pure" would stay untrue
  and the model entries unreliable (M2); two definitions of pure.

## Consequences
- Domain code is pure in fact; it could run under plain `dart test`. A `domain/` file that imports a barrel fails the
  boundary check with the chain to the widget or adapter it would compile.
- The barrels stay the modules' interface for the app; no presentation import changed. Seven model entries were
  added (`drawings_model.dart`; the part model entries of `ai_access/safety`, `audio/recordings`,
  `drawings/rendering`, `drawings/scanning`, `stories/writing`, `theater/stage`) and four extended (`audio_model.dart`,
  the library model entries of `drawings` and `stories`, `stories/stage_sets/stage_sets_model.dart`), and 40 import
  lines in 29 `domain/` files moved to them.
- A model entry's compile closure grows with what its parts' model entries export: `stories_model.dart` holds the
  pure model of `drawings` since `stage_sets_model.dart` shows the stage set domain that reads pictures (104 files;
  all pure, no adapter).
- A new provider in a barrel that is not port-typed is a visible line in `port_providers_test.dart`'s exceptions.
- ADR-0002's "one barrel file per module" and ADR-0023's purity paragraph carry notes pointing here.
