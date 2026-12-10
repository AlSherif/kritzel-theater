---
type: Plan
title: "Everything cut out is a figure: the kind becomes a suggested role, the script decides who acts"
description: ADR-0011 and its implementation - FigureKind and can-speak in drawings become a suggested role and a speech suggestion that no longer limit where a figure may be used; layouts, the composer and try on stage accept any figure; the role marking becomes a prominent input in the review (with a role check before saving), which the AI later writes from; the story's script alone decides who acts; hooks so a figure can later be a movable part of another figure or a backdrop; drift schema v2 with the first migration and migration tests; no story format change.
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
(CLAUDE.md lists moving data ownership as a stop; settled by the owner on 2026-12-10: no data moves, see Decisions).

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

### Architecture decision (ADR-0011, binding; owner decision 2026-12-10)
- **Who decides a figure's use in a story:** the story's script, alone: being in the cast makes a figure act (and
  every role may speak); being a backdrop item or part of a backdrop drawing makes it scenery. `drawings` no longer
  restricts where a figure may be used.
- **What `drawings` keeps:** the *suggestion*, as descriptive figure data next to the name: `SuggestedRole {actor,
  prop, scenery}` and `speaks` (a suggestion that an actor talks; false for the others, by the old rule). It is input
  for pre-sorting, pre-selection, the actor-free backdrop default, and later for the AI (M3 fills it, M4's LLM format
  receives it as figure metadata). No persisted data moves to `stories`; there is no story store yet, and a per-story
  role table would duplicate the cast.
- **The role marking is input (owner, 2026-12-10):** what the family marks (actor, prop, background element) is what
  the AI uses when writing (M3 pre-fills it, M4's LLM format reads it), so the review makes it a prominent, quick
  choice, not a detail behind a panel.
- **Hook for movable parts (design constraint, built later):** a figure will be able to be *part of* another figure
  or of a saved backdrop, e.g. a castle's gate that belongs to the castle and so to the backdrop and opens when a
  knight hits it (FIRST_DRAFT.md, owner decision 2026-12-10). The later model: `PartOf(parent: FigureId | BackdropId,
  anchor: x/y in 0..1 of the parent's box, label: e.g. "gate")` in its own table added by a later migration, deleted
  with either side (the part figure stays a figure). This plan must not block it: `SuggestedRole` is stored as text
  and decoded through one mapping, so a fourth value ("movable part of the background") can be added; the review's
  role choice is a row of tiles that can take a fourth; no rule assumes a figure is always standalone. Marking parts,
  script steps for parts and the AI using part labels are TASKS.md lines in M6 next to "Movable parts".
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
- **UI, the role as a prominent input:** while one figure is selected, its three role tiles (actor, prop, background
  element) are always visible without opening anything: in the side panel on tablets and in landscape (kept open), and
  as a compact row of three big tiles above the tool row on phones in portrait; name, "speaks" and facing stay in the
  panel or sheet. The heading reads "What is it in a story?" with a one-line hint ("Stories may still use it
  differently"); the offline guess is marked "guessed" until touched. "Save" (or "Next") with figures whose role is
  still only guessed first opens "Check the roles": every figure of the drawing as a thumbnail with its three tiles,
  guessed ones marked; "All fine" saves, any tap changes the role. The overview is skipped when every role was chosen.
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
| Where "role" lives | script decides use; `drawings` keeps only a suggestion | no duplicate of the cast; nothing moves between modules | isaqb-software-architect (planning), owner 2026-12-10 |
| Role marking | a prominent input in the review, with a role check before saving | the AI writes from it (owner: "mainly input") | owner 2026-12-10 |
| Movable parts | hook only (text-stored role, extensible tiles, no standalone assumption); feature later in M6 | lower priority, must not be blocked | owner 2026-12-10 |
| Names | `SuggestedRole.actor/prop/scenery`, `speaks` | matches the UI words; "character" was never shown | planner |
| Migration tooling | drift schema dumps + generated test helpers | first migration of the app; later plans reuse it | planner |
| Try-on-stage cast | any figure, suggested actors first | the suggestion sorts, it doesn't limit | owner 2026-12-09 |

## Tasks
### T1 — ADR-0011
- `docs/architecture/adr/0011-figures-with-suggested-roles.md` (status: accepted with the owner's batch approval;
  includes the role-as-input rule and the movable-parts hook with the castle example), `docs/architecture/adr/index.md`, architecture §9 and §12 (glossary: Figure, Cast member / role).

### T2 — Domain, schema v2 and migration
- `lib/features/drawings/domain/figure.dart`, `drawing_library.dart` (doc comments, `figures({SuggestedRole? role})`),
  `review.dart` (`suggestRole`), `data/drawings_database.dart` (+ regenerated `drawings_database.g.dart`),
  `row_codec.dart`, `drift_drawing_library.dart`, `build.yaml`, `drift_schemas/drawings/` (new), generated test
  helpers under `test/` as drift places them. Tests: `drift_drawing_library_test.dart` (layouts accept any figure,
  role change keeps layouts), `drawings_domain_test.dart` (speaks rule), new `test/features/drawings/
  drawings_migration_test.dart` (v1 → v2 data).

### T3 — UI and stories
- `presentation/roles_panel.dart`, `review_screen.dart` (role row, "Check the roles" overview), `library_screen.dart`,
  `backdrop_composer_screen.dart`, review files as needed;
  `lib/features/stories/presentation/try_on_stage_screen.dart`, `preview_backdrops.dart`,
  `stories/domain/stage_preview.dart` if needed; l10n. Widget tests at four sizes: composer filter chips and placing
  a suggested actor in a layout; try on stage with a background element as cast; roles panel hint; role tiles visible
  for a selected figure without opening the panel; "Check the roles" appears with guessed roles, is skipped when all
  were chosen, and saves on "All fine".
- `integration_test/stage_preview_test.dart` and `review_test.dart`: adapt keys and labels and pass the role check;
  the stage preview test casts one background element; screenshot `role-check-<locale>`.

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
questions: none.

## Review
Approved by the owner: revision 1, 2026-12-10, as part of the M2.5 batch (ADR-0011 to ADR-0014 included).

## Execution notes (nonbinding)
- Start 2026-12-10 in worktree `kritzel-theater-next`, branch `feat/figure-roles` at 475653a (origin/main 3877797 + 3
  segmentation-refinement close-out notes commits); clean tree, no pre-existing changes; no open nightly issue.
  Baseline df69b84 → main adds speaker-cues, review-removed-parts, segmentation-refinement (review tool
  `tapFigures`, `FigureCutter.separate`); nothing the plan relies on changed shape.
- T1 done: ADR-0011 (accepted), ADR index, architecture §9 (also added the missing ADR-0010 line) and §12 glossary.
- T2 done (548d431, together with the T3 production code): SuggestedRole/speaks, schema v2 + first migration, build.yaml make-migrations config (test_dir `test/features/`, so the migration test is `test/features/drawings/migration_test.dart`, not `drawings_migration_test.dart`: make-migrations recreates a missing `migration_test.dart` there and never overwrites it), `scripts/check_spdx.py` excludes the generated `*.steps.dart` and `test/**/generated/schema*.dart`. Widget tests for the UI still to fix (T3).
- T3 done (0b36ef7): widget tests at four sizes (role tiles in view, panel hint, "Check the roles" shown/skipped/saves, composer role chips placing a suggested actor, try on stage casting a background element) and integration tests adapted (`role-check-<locale>` screenshot, stage preview casts the sheet's tree). Decision: the leave dialog's "Save" skips the role check (quick exit; roles stay as guessed). Local gates green: analyze, format, flutter test 654, boundaries, SPDX, licences, build_runner and make-migrations without diff. Integration tests not run locally (no device), CI.
- T4 done (c95ffed): drawings and stories module pages, architecture §8 (database migrations), log, TASKS (ticked; M4 `ScriptAuthor` line notes the suggested roles); validator conformant (2 known warnings).
- Intent: push `feat/figure-roles` to origin (first push, `-u`; carries the 3 segmentation-refinement close-out commits) and open one PR to `main`.
- Pushed `feat/figure-roles` at 671147e (upstream origin/feat/figure-roles); PR #35 https://github.com/AlSherif/kritzel-theater/pull/35. Runs: CI 48528716512, Platform 48528716462 (CLA 48528716487 done). Next: /code-review medium, then merge after green checks.
- /code-review medium (5 findings, all confirmed) fixed in 2005e5f: the leave dialog's "Save" now also shows "Check the roles" (reverses my earlier decision); try on stage leaves out figures painted into the chosen composed backdrop; compact tiles are icon over a one-line label (role row and role check; the check stacks tiles under the thumbnail below 420 dp; phone-landscape panel 300 dp); the hint moved to the phone role row (not the sheet); a "marked suggested" doc comment. Tests: leave-save passes the check, tile widths ≥ 80 dp, layout figures not offered. Gates green again (flutter test 655). Intent: push to origin/feat/figure-roles.
- Pushed e98d131; PR #35 body updated. Runs: CI 48530246609, Platform 48530246805 (CLA 48530241758 done). The earlier runs 48528716512 (checks passed) and 48528716462 are for 671147e and are superseded.
- Platform 48530246805 red: `stage_preview_test.dart` tapped the tree's cast tile on the layout that holds the tree (review fix 2 hides it). Fixed in bdf8e5c: the test asserts the tree isn't offered on that layout, casts it on the actor-free room and checks it wiggles in the played script. Format, analyze, SPDX and boundaries clean (no lib change since the 655-test run). Intent: push to origin/feat/figure-roles (carries d7f9bc2).
- Pushed 11e064f; runs green: CI 48534147783, Platform 48534147586 (Android phone, tablet, APK build), CLA 48534141401; iOS pending for the nightly run. Intent: merge PR #35 with a merge commit (--match-head-commit 11e064f).
- Merged PR #35 as 3e0a230 (merge commit on main after docs-only #36); remote branch deleted, fetched and pruned. Close-out on `feat/figure-orientation` from origin/main. Pending: iOS in the nightly run; owner acceptance on the iPhone (an existing library keeps its figures after the update).
- Done: merged as 3e0a230 on 2026-12-10, ready for figure-orientation (drawings schema v2; next step `from2To3`). Not to be resumed.
