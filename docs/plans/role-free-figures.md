---
type: Plan
title: "Role-free figures: drop the suggested role and speech suggestion, review without roles"
description: Completes ADR-0015 for figures - drawings schema v8 drops figures.suggested_role and speaks after snapshotting them for not yet imported saved backdrops, the handover reads starting roles from that snapshot, the review loses its role tiles and the "Check the roles" dialog (name and orientation stay), the offline role pre-sort, role filters, actor-free backdrops and the role-based original setup go.
tags: [plan, drawings, stories, figures, roles, drift, migration, review, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:00:00Z }
contract_version: 3
plan_id: role-free-figures
revision: 1
mode: detailed
baseline: 303046d
---
# Role-free figures

Ticket: none. TASKS.md, M2.6: "Role-free figures". Owner decisions 2026-12-10 (FIRST_DRAFT.md, "Library and stage
sets", items 1 and 6). Architecture: ADR-0015 (`docs/architecture/adr/0015-role-free-figures-and-stage-sets.md`) item 1,
superseding ADR-0011's role part. Batch plan 4 of 8, after [stage-sets](stage-sets.md) (roles now live on placed
figures, and the saved backdrops' roles are taken over by the import). Mode **detailed**: persisted schema change
with migration, a removed public type (`SuggestedRole`), the review flow changes.

## Outcome and scope
- **Outcome:** a figure has no role and no "can speak". The review shows, for the selected figure, only its name and
  how it is drawn; saving never asks "Check the roles". Existing libraries keep every figure; saved backdrops that the
  stage-set import has not taken over yet still get their starting roles (from a snapshot). "Open as scene" (the
  role-based original setup) goes; [stage-set-from-image](stage-set-from-image.md) replaces it in the next plan.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the review on phone and tablet.
- **Non-goals:** no stage set changes beyond what the removal needs; no AI (M3 suggests roles at placement).

## Repository and architecture
- `drawings/domain/figure.dart` (`SuggestedRole`, `normalizeSpeaks`, `Figure.role`/`speaks`, `withChanges`,
  `FigureDraft.role`/`speaks`), `drawing_library.dart` (`figures({role})`, `updateFigure({role, speaks})`),
  `review.dart` (`suggestRole`, `ReviewFigure.role`/`roleGuessed`/`speaksChoice`, `hasGuessedRoles`, role carry-over
  in merge/cut/separate and `carryOver`), `actor_free.dart` (`ActorFreeBackdrops`, `ActorRemover` stays),
  `stage_layout.dart` (`originalSetup`, `SetupFigure.role`), `drawing.dart` (`WithoutActors`).
- `drawings/data/`: `drawings_database.dart` (v7), `row_codec.dart` (role mapping), `drift_drawing_library.dart`,
  the handover (plan 3) reading `suggested_role`/`speaks`.
- `drawings/presentation/`: `roles_panel.dart` (role tiles + speaks + name + orientation), `role_tiles.dart`,
  `review_screen.dart` (`_RoleCheckDialog`, `_rolesChecked`, phone role row), `review_controller.dart`,
  `figure_sheet.dart`, `figures_tab.dart`/`images_tab.dart` (role uses after plan 2), `drawings_providers.dart`
  (`actorFreeBackdropsProvider`).
- `stories/presentation/{preview_backdrops.dart, try_on_stage_screen.dart}` (`OriginalSetupShow`, `figure.speaks`).

### Behavior (binding)
- **Schema v8 (`drawings.sqlite`):** new table `legacy_figure_roles(figure_id PK → figures ON DELETE CASCADE,
  suggested_role TEXT, speaks BOOL)`. Step 7 → 8: create it; copy `id, suggested_role, speaks` of every figure **only
  if** `backdrops` still has a row (`INSERT … SELECT … WHERE EXISTS (SELECT 1 FROM backdrops)`); then rebuild
  `figures` without `suggested_role` and `speaks` (`TableMigration`, foreign keys off as in earlier steps).
- **Handover:** `BackdropHandover.pending()` reads starting roles and the old default choice from
  `legacy_figure_roles`; a figure without a row counts as `scenery`, silent (kept in a drawing base, fixed on the
  stage set). When the last pending backdrop is finished, `legacy_figure_roles` is emptied. The table stays declared
  until before the beta (with the TASKS.md follow-up from plan 3, extended by this table).
- **Removed from `drawings`:** `SuggestedRole`, `normalizeSpeaks`, the role and speech fields and parameters above,
  `suggestRole` and everything "guessed", `RolesPanel`'s role part, `role_tiles.dart`, `_RoleCheckDialog`,
  `ActorFreeBackdrops` and `actorFreeBackdropsProvider`, `originalSetup` and `SetupFigure.role`. `WithoutActors`
  stays readable only for cleanup: on open, the library deletes `without_actors` drawings and their files
  (idempotent). `originalSetup` becomes `originalPlaces(Drawing, Iterable<Figure>, {available})`: the same geometry
  for *every* given figure (used by the handover and by stage-set-from-image), exported.
- **Review:** the selected figure's panel (renamed `FigurePanel`, file `figure_panel.dart`) holds name and "How is it
  drawn?"; on tablets and in landscape it stays a side panel; on phones in portrait the role row above the tools
  becomes a compact row with the figure's name and an orientation button that opens the panel as a bottom sheet (as
  today's sheet). Save goes straight to saving. Merges, cuts and separations no longer carry roles.
- **Figures tab and sheet:** no role tiles or role filter; plates keep their badge.
- **stories:** `OriginalSetupShow`, the "Open as scene" drawing action and `TryOnStage`'s `originalSetup` flag go; extra library figures in try on stage
  always say hello (with their name, or the unnamed line).
- **Strings:** role strings (`roleActor`, "Check the roles", guessed marker, can speak) removed from both ARB files.
- **Docs of record:** ADR-0011 stays as history (already marked partly superseded by plan 1); ADR-0014's list of
  fields is no longer true for role and `speaks`: add one line under its status ("Fields: role and `speaks` dropped by
  ADR-0015, plan role-free-figures").

### Diagram
```mermaid
flowchart LR
  v7[("figures v7: suggested_role, speaks")] -- "step 7→8 (new): snapshot if backdrops pending" --> snap[("legacy_figure_roles (new)")]
  v7 -- "rebuild without role columns (changed)" --> v8[("figures v8")]
  snap -- "starting roles (changed source)" --> handover["BackdropHandover"]
  handover --> import["stories: BackdropImport"]
  review["review (changed): name + orientation only"] --> v8
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Keep roles for the import | snapshot table, filled only while legacy backdrops exist | an install updating straight from M2.5 opens `drawings` (v8) before `stories` imports; a plain column drop would lose the roles | planner |
| Unknown role in the snapshot | scenery, silent | keeps the old look of a drawing base (kept) and makes the figure fixed | planner |
| Original setup | removed here, replaced by stage-set-from-image | it is defined by roles; one plan without it | planner |
| Actor-free drawings | deleted on open | nothing uses them after this plan; plates replace them | ADR-0015 |
| Phone review layout | compact name row + orientation sheet | keeps the canvas large without the role row | planner |

## Tasks
### T1 — Schema v8 and handover source
- Paths: `lib/features/drawings/data/{drawings_database.dart, drawings_database.g.dart, drawings_database.steps.dart,
  row_codec.dart, drift_drawing_library.dart}`, `drift_schemas/drawings/drift_schema_v8.json`,
  `test/features/drawings/generated/`.
- Tests: migration 7 → 8 with and without pending backdrops; from every older version to v8; handover reads the
  snapshot (unknown → scenery), empties it after the last `finish`; `without_actors` cleanup removes rows and files.

### T2 — Domain and port without roles
- Paths: `drawings/domain/{figure.dart, drawing_library.dart, review.dart, actor_free.dart, stage_layout.dart,
  drawing.dart, background_plates.dart}`, `drawings.dart`, `presentation/drawings_providers.dart`; all `drawings`
  tests that construct figures or drafts with roles.
- Check: `flutter analyze` clean; `test/features/drawings/` green.

### T3 — Review, library, stories
- Paths: `drawings/presentation/{roles_panel.dart → figure_panel.dart, role_tiles.dart (deleted), review_screen.dart,
  review_controller.dart, figure_sheet.dart, figures_tab.dart, images_tab.dart}`, `stories/presentation/
  {preview_backdrops.dart, try_on_stage_screen.dart}`, `lib/app/app.dart` (wiring), `lib/core/l10n/app_{en,de}.arb`.
- Tests: review screen at phone and tablet sizes, portrait and landscape (no role tiles, no check dialog, name and
  orientation reachable, save); figures tab; try on stage (extras say hello).
- Integration: `integration_test/review_test.dart`, `scan_test.dart`, `segmentation_test.dart` (no role steps);
  screenshots `review-<locale>`.

### T4 — Docs
- `docs/modules/drawings.md` (figure model, review, data model v8), `docs/modules/stories.md` (try on stage),
  `docs/architecture/architecture.md` §5 table (drawings interface) and §12 (remove "Suggested role"; "Figure",
  "Candidate" wording), ADR-0014 status line, `docs/log.md`, `TASKS.md` (tick; extend the legacy-tables follow-up).
  `document-with-okf` impact check.

### T5 — Delivery
Branch `feat/role-free-figures`. CLAUDE.md batch pipeline; close-out onto `feat/stage-set-from-image`.

## Verification
- Local gates from CLAUDE.md "Build & test", including the drift migration tests from every version.
- CI: `checks`; `platform` Android phone + tablet; iOS nightly (pending in the PR).
- Manual (owner, pending): review a new scan on a phone; no role questions.

## Authority
Edits to the paths in T1–T4, adjacent tests, generated files and l10n; the checks above. Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/role-free-figures`. No dependency changes, no force push,
no push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
