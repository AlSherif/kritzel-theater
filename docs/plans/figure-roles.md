---
type: Plan
title: "Everything cut out is a figure: the kind becomes a suggested role, the script decides who acts"
description: ADR-0011 and its implementation - FigureKind and can-speak in drawings become a suggested role and a speech suggestion that no longer limit where a figure may be used; layouts, the composer and try on stage accept any figure; the story's script alone decides who acts; drift schema v2 with the first migration and migration tests; no story format change.
tags: [plan, drawings, stories, figure-model, adr, migration, m2.5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T10:00:00Z }
contract_version: 3
plan_id: figure-roles
revision: 1
mode: detailed
baseline: df69b84
---
# Everything cut out is a figure: the kind becomes a suggested role

Ticket: none. TASKS.md, M2.5: "ADR + plan: everything cut out is a figure". Owner request 2026-12-09 (FIRST_DRAFT.md,
"Owner feedback after the M2 batch", item 2). Batch plan 4 of 8. Mode **detailed**: a persisted schema change with
the first drift migration, a changed public interface of `drawings`, and a decision on where "role" lives
(CLAUDE.md lists moving data ownership as a stop; settled by the owner, see Decisions).

## Outcome and scope
- **Outcome:** every cut-out is a figure with a name, a suggested role (actor, prop, background element) and a speech
  suggestion; any figure can be placed in a backdrop layout or cast in a show; the suggestion only sorts and
  pre-selects. Existing libraries keep all figures and their choices.
- **Acceptance:** tests below, including an upgrade test from a schema-v1 database; `checks` and `platform` green.
- **Non-goals:** no per-story role store (M4 story store; the script already holds the cast), no AI suggestions (M3),
  no change to the `.story` storage format (v1 never stored a kind), no orientation change (next plan), no per-figure
  keep/remove for backdrops (plan [saved-backdrops](saved-backdrops.md)).

## Repository and architecture
- `lib/features/drawings/domain/figure.dart`: `FigureKind {character, prop, scenery}` with `canBeScenery` and
  `isActor`, `normalizeCanSpeak` (only characters speak), `Figure.kind/canSpeak`, `FigureDraft.kind/canSpeak`;
  exported by `drawings.dart`. Uses: `drift_drawing_library.dart` (layouts reject characters; making a figure a
  character removes it from layouts; actor/non-actor change deletes actor-free versions), `row_codec.dart` (stored
  `character|prop|scenery`), `review.dart` (`suggestKind` pre-sort, `ReviewFigure.kind/kindSuggested`),
  `roles_panel.dart`, `library_screen.dart` (kind icons), `backdrop_composer_screen.dart` (picks scenery, optionally
  props), `stories/presentation/try_on_stage_screen.dart` (cast only from characters) and `preview_backdrops.dart`
  (`acts`, `speaks`).
- `drawings_database.dart`: schema v1, no migration and no schema dumps yet; `drift_dev ^2.35.3` is a dev dependency.
- `story_script`: `CastMember` (role in a story, refers to a figure by `FigureRef`) and `BackdropItem` already let a
  script use any figure in any part; the storage format v1 holds no kind.

### Architecture decision (ADR-0011, binding once the owner confirms Q2)
- **Who decides a figure's use in a story:** the story's script, alone: being in the cast makes a figure act (and
  every role may speak); being a backdrop item or part of a backdrop drawing makes it scenery. `drawings` no longer
  restricts where a figure may be used.
- **What `drawings` keeps:** the *suggestion*, as descriptive figure data next to the name: `SuggestedRole {actor,
  prop, scenery}` and `speaks` (a suggestion that an actor talks; false for the others, by the old rule). It is input
  for pre-sorting, pre-selection, the actor-free backdrop default, and later for the AI (M3 fills it, M4's LLM format
  receives it as figure metadata). No persisted data moves to `stories`; there is no story store yet, and a per-story
  role table would duplicate the cast.
- **Formats:** storage format v1 and `.story`: unchanged (no kind in them). The M4 LLM format sends suggested role and
  `speaks` per figure as metadata and gets the cast back (recorded in the ADR as a constraint for M4). The M4 export
  bundle carries the figure's suggestion with its sprite.
- **Rejected:** (B) a role table per story in `stories.sqlite`: needs the M4 store, duplicates the script's cast and
  splits figure knowledge across two owners; (C) keep the kind as a hard property: the status quo the owner wants to
  end.

### Behavior (binding)
- **Domain (`figure.dart`):** `FigureKind` → `SuggestedRole {actor, prop, scenery}` (`isActor` kept: actor or prop,
  the figures painted out of the default actor-free backdrop); `canSpeak` → `speaks` with the same normalization
  (only a suggested actor speaks; a new actor speaks unless told otherwise); `canBeScenery` is removed. The barrel
  exports the new names; no alias for the old ones (all callers are in this repo).
- **Library rules:** layouts accept every figure; changing a figure's suggested role never touches layouts; deleting
  a figure still removes it from layouts; the actor-free invalidation keeps its rule (`isActor` changed → delete the
  drawing's actor-free versions).
- **Schema v2 (drift):** `figures.kind` → `suggested_role` (`character` → `actor`, `prop`, `scenery`),
  `figures.can_speak` → `speaks`; `schemaVersion` 2 with a `MigrationStrategy.onUpgrade` step 1 → 2 (table rebuild via
  `TableMigration` with column transformers). Set up drift's schema tooling: the v1 schema dumped from the baseline
  commit's database class and v2 from the new one into `drift_schemas/drawings/`, generated schema helpers for tests
  (`dart run drift_dev make-migrations`, configured in `build.yaml`), and a migration test that opens a v1 database
  with rows of every kind and checks the upgraded rows. Later plans add their steps the same way.
- **UI:** the roles panel heading reads "Role suggestion" with a one-line hint ("A story can still use it in any
  part"); the three toggles and the "speaks" switch stay; the offline guess is still marked "guessed" until touched.
  The composer's picker shows every figure with filter chips: background elements (default on), things, actors.
  Try on stage offers every figure as cast (suggested actors first, then the rest), up to 4; the preview script makes
  a figure with `speaks` say hello and lets every other cast figure wiggle; an original setup's figures stay as today
  (suggested actors and props in place).
- **Strings:** de + en for the new labels; "actor/prop/background element" labels stay.

### Diagram
```mermaid
erDiagram
  FIGURES {
    string id PK
    string drawing_id FK
    string suggested_role "changed: was kind (character to actor)"
    string name
    bool speaks "changed: was can_speak"
    string facing
    int box_x
    int box_y
    int box_w
    int box_h
    datetime created_at
  }
  SCENERY_LAYOUTS }o--o{ FIGURES : "items refer to any figure (changed)"
  DRAWINGS ||--o{ FIGURES : "cut out of"
```
No new module dependency; the level-1 diagram is unchanged. The data model on the drawings module page is updated
(without the change marks).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Where "role" lives | script decides use; `drawings` keeps only a suggestion | no duplicate of the cast; nothing moves between modules | isaqb-software-architect (planning), owner Q2 |
| Names | `SuggestedRole.actor/prop/scenery`, `speaks` | matches the UI words; "character" was never shown | planner |
| Migration tooling | drift schema dumps + generated test helpers | first migration of the app; later plans reuse it | planner |
| Try-on-stage cast | any figure, suggested actors first | the suggestion sorts, it doesn't limit | owner 2026-12-09 |

## Tasks
### T1 — ADR-0011
- `docs/architecture/adr/0011-figures-with-suggested-roles.md` (status: accepted with the owner's batch approval and
  answer to Q2), `docs/architecture/adr/index.md`, architecture §9 and §12 (glossary: Figure, Cast member / role).

### T2 — Domain, schema v2 and migration
- `lib/features/drawings/domain/figure.dart`, `drawing_library.dart` (doc comments, `figures({SuggestedRole? role})`),
  `review.dart` (`suggestRole`), `data/drawings_database.dart` (+ regenerated `drawings_database.g.dart`),
  `row_codec.dart`, `drift_drawing_library.dart`, `build.yaml`, `drift_schemas/drawings/` (new), generated test
  helpers under `test/` as drift places them. Tests: `drift_drawing_library_test.dart` (layouts accept any figure,
  role change keeps layouts), `drawings_domain_test.dart` (speaks rule), new `test/features/drawings/
  drawings_migration_test.dart` (v1 → v2 data).

### T3 — UI and stories
- `presentation/roles_panel.dart`, `library_screen.dart`, `backdrop_composer_screen.dart`, review files as needed;
  `lib/features/stories/presentation/try_on_stage_screen.dart`, `preview_backdrops.dart`,
  `stories/domain/stage_preview.dart` if needed; l10n. Widget tests at four sizes: composer filter chips and placing
  a suggested actor in a layout; try on stage with a background element as cast; roles panel hint.
- `integration_test/stage_preview_test.dart` and `review_test.dart`: adapt keys and labels; the stage preview test
  casts one background element.

### T4 — Docs
- `docs/modules/drawings.md` (library rules, data model, roles panel, composer), `docs/modules/stories.md` (try on
  stage), `docs/log.md`, `TASKS.md` (tick the line; add "LLM format sends suggested roles" to the M4 `ScriptAuthor`
  line if not covered).

### T5 — Delivery
Branch `feat/figure-roles`. CLAUDE.md batch pipeline; close-out onto `feat/figure-orientation`.

## Verification
- Local gates, including `dart run build_runner build` with no diff after commit and the migration test.
- CI: `checks` (generated code current), `platform` Android phone + tablet on the PR; iOS nightly (pending in the PR).
- Manual (owner, pending): an existing library on the owner's iPhone keeps its figures after the update (the app
  installed from the previous build, then this one).

## Authority
Edits to the paths in T1–T4, adjacent tests and generated files (`*.g.dart`, schema dumps and helpers); the checks
above. Agreed extensions (owner batch approval): **no dependency changes** (drift_dev is already a dev dependency);
**external runs** and **VCS and remote** as in [speaker-cues](speaker-cues.md) for branch `feat/figure-roles`;
**judgement** as in the CLAUDE.md batch pipeline. No force push, no push to `main`, no repo settings. Blocking
questions: Q2 in the batch report (owner); the plan is written for its recommended answer and must be revised if the
owner picks another.
