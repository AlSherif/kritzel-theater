---
type: Plan
title: "Backdrops as saved items: from a drawing with keep or remove per figure, from another backdrop, recipe plus flattened image"
description: ADR-0013 and its implementation - a saved backdrop keeps its recipe (a paper fill or a drawing with chosen figures painted out, plus placed figures) and a flattened 16:9 image that the stage plays; made from a drawing with keep or remove per figure, or from an existing backdrop plus more figures; stable item ids and a text-stored keep/remove choice leave room for live, animatable parts later; scenery layouts migrate into saved backdrops (drift schema v4); the composer's 24-item limit no longer meets the script's 12-item canvas.
tags: [plan, drawings, stories, backdrops, opencv, adr, migration, m2.5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T10:00:00Z }
contract_version: 3
plan_id: saved-backdrops
revision: 1
mode: detailed
baseline: df69b84
---
# Backdrops as saved items

Ticket: none. TASKS.md, M2.5: "Backdrops as saved items"; with the M2 follow-up "Composer: a layout may hold 24 items
but a script canvas only 12". Owner request 2026-12-09 (FIRST_DRAFT.md, "Owner feedback after the M2 batch", item 3).
Batch plan 6 of 8 (after [figure-roles](figure-roles.md), so any figure can be kept, removed or placed, and
[figure-orientation](figure-orientation.md), whose display rule the flattening uses). Mode **detailed**: a new
persisted entity replacing scenery layouts (schema v4 with migration), derived images, and a changed `StageBackdrop`
used by `stories`.

## Outcome and scope
- **Outcome:** the family makes backdrops and keeps them: from a drawing, choosing per figure whether it stays or is
  painted out, then adding figures from any drawing; or from an existing backdrop plus more figures, saved as a new
  one. Every saved backdrop is listed as a backdrop, can be edited later (its recipe is kept), and plays on stage from
  its flattened image. Composed layouts from M2 become saved backdrops.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the editor and of a saved backdrop on
  stage.
- **Non-goals:** no story store (M4 uses saved backdrops by id), no AI subsets (M4), no tags (next plan), no
  backdrop library (M5), no live link between a copied backdrop and its source.

## Repository and architecture
- `drawings`: `SceneryLayout` (fill + `LayoutItem`s, ≤ 24, table `scenery_layouts` with `fill_json`/`items_json`),
  `BackdropComposerScreen` (pick, arrange, drag, pinch, flip, order, fill presets), `ActorFreeBackdrops` +
  `ActorRemover.removeActors(jpeg, List<ActorCutout>)` (already takes any list of cut-outs; `OpenCvActorRemover`
  inpaints), `StageBackdrop` (`DrawingStageBackdrop`, `LayoutStageBackdrop`, `OriginalSetupBackdrop`),
  `LibraryScreen` Backdrops tab (compose, layouts, drawings, actor-free versions), `Drawing.origin` (`Scanned`,
  `WithoutActors`).
- `stories/presentation/preview_backdrops.dart`: `resolveBackdrop` turns a layout into a `CanvasBackdrop`, keeping
  only the front 12 items (`ScriptLimits.maxBackdropItems`).
- Theater plays `ImageBackdrop(DrawingRef)` contained and centred on paper (ADR-0007, 1600 × 900).

### Architecture decision (ADR-0013, binding)
- **A saved backdrop is a recipe plus a flattened image, owned by `drawings`:** `SavedBackdrop(id, name, base, items,
  flat, createdAt, updatedAt)`; sealed `BackdropBase` = `PaperBase(LayoutFill fill)` | `DrawingBase(DrawingId
  drawing, Map<FigureId, BaseFigureChoice> choices)` with `BaseFigureChoice {keep, remove}` stored as text (a
  drawing figure without an entry takes the default rule); `items` are `LayoutItem`s (any figure, ≤ 24, conventions
  of `BackdropItem`), each with a stable `BackdropItemId` (random, kept across edits; a copy gets new ids);
  `flat` is a `Drawing` with the new origin `BackdropImage(backdropId)`: a 16:9 JPEG (2048 × 1152) of exactly what the
  stage shows.
- **The stage plays the flat image** as an `ImageBackdrop`, so no script change and no 12-item cap for saved
  backdrops; the recipe is only for editing. An edit re-renders the flat image (new drawing, old one deleted).
- **The flat image is a snapshot:** later changes to a used figure don't re-render it; an item whose figure was
  deleted is dropped at the next edit. Deleting a `DrawingBase` source drawing deletes the backdrops based on it
  (like actor-free versions, "it goes with its source").
- **"From an existing backdrop" copies the recipe** into a new backdrop (no chain, no live link), so deleting or editing
  the original never changes the copy.
- **Hook for movable parts (design constraint, built later; owner, 2026-12-10):** a backdrop will be able to keep
  some parts as *live layers* instead of flattening them, so a script can animate them (the castle's gate wobbles and
  opens when the knight hits it). The flat image therefore holds only what never moves; live layers will be played on
  top of it. This plan prepares it without building it: item ids are stable (later steps address an item by id);
  `BaseFigureChoice` is text-stored so a third value `live` (painted out of the base and played as a layer at its
  original place) can be added; the renderer takes the list of what to flatten, so it can later leave live items out.
  Playing live layers needs a script change (addressable backdrop items) and comes with the M6 parts tasks
  (TASKS.md, next to "Movable parts").
- **Layouts migrate:** every `scenery_layouts` row becomes a saved backdrop with `PaperBase(fill)` and the same items,
  name, id and creation time; `SceneryLayout`, its table and `LayoutStageBackdrop` are removed; flat images for
  migrated rows are rendered on first use.
- **Rejected:** keep layouts and add a second backdrop type (two editors, two lists for one idea); play the recipe as
  a `CanvasBackdrop` (12-item cap, drawing bases with removals would need a script change).

### Behavior (binding)
- **Rendering** (`BackdropRenderer` port in `domain/`, OpenCV adapter in `data/`, off the UI isolate): the base is
  painted on a 2048 × 1152 canvas: a paper base is its fill (solid or vertical gradient); a drawing base is the
  drawing with the figures chosen `remove` painted out (`ActorRemover` with their masks), contained and centred on the paper
  colour `Fill.paper`, like the theater's image backdrop; then the items, back to front, each sprite placed at its foot
  point with its scale (× the base figure height 35 % of the canvas height) and the display rule of
  [figure-orientation](figure-orientation.md) (mirror or rotate), alpha-blended. JPEG q90.
- **Editor** (the composer, generalized; `drawings/presentation`): "New backdrop" offers *Empty paper* (today's
  composer) and *From a drawing*; a drawing base shows the drawing with each of its figures outlined: tap toggles keep
  ↔ remove (removed ones shown as a hatched outline; stored per figure in `choices`); default: suggested actors and props removed, scenery kept (as
  the actor-free backdrop); "Things too"/filters and "Arrange" add figures from any drawing as items; drag, pinch,
  flip, order as today; preview shows the inpainted base (made when the selection changes, debounced 500 ms, with a
  busy indicator). Save asks for an optional name. The library's Backdrops tab: "New backdrop", the saved backdrops
  (flat thumbnails; tap: try on stage, edit, duplicate and edit, rename, delete behind the parent gate), then the
  whole scanned drawings. The drawing action "Backdrop without actors" opens the editor with that drawing's default
  removal. Actor-free `WithoutActors` drawings stay internal (the original setup uses them) and are no longer listed.
- **`StageBackdrop`:** `LayoutStageBackdrop` → `SavedStageBackdrop(BackdropId)`; `resolveBackdrop` gives
  `ImageBackdrop(DrawingRef(flat))`, rendering it first if missing (null if the backdrop is gone).
- **Schema v4:** new table `backdrops` (id, name, base_json, items_json, flat_drawing_id → drawings on delete set null,
  source_drawing_id → drawings on delete cascade, created_at, updated_at); `scenery_layouts` copied into it and
  dropped; drawings origin `backdrop_image`. Library port: `saveBackdrop`, `backdrops()`, `backdrop(id)`,
  `deleteBackdrop(id)` (deletes its flat drawing), `flatImage(id)` (renders if missing); the layout methods go.
  Deleting a figure removes it from backdrop items (as from layouts today) without re-rendering.
- de + en strings; phone portrait: editor panel below the preview; tablet or landscape: side by side.

### Diagram
```mermaid
flowchart LR
  tab["Library: Backdrops tab (changed)"] --> editor["backdrop editor (changed composer: drawing base, keep/remove)"]
  editor --> lib[("backdrops: recipe (new table, replaces scenery_layouts)")]
  editor --> render["BackdropRenderer (new) + ActorRemover"]
  render --> flat[("Drawing: BackdropImage flat 16:9 JPEG (new origin)")]
  tab -- "SavedStageBackdrop (changed)" --> stories["stories: resolveBackdrop → ImageBackdrop(flat)"]
```
No new module dependency; the level-1 diagram is unchanged. The data model on the drawings module page is updated.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Keep recipe + flat image | yes | editable and cheap to play | owner recommendation 2026-12-09 |
| Unify layouts into saved backdrops | migrate, remove `SceneryLayout` | one concept, one editor | planner |
| Copy, not link, when building on a backdrop | copy recipe | no dependency chains on delete or edit | planner |
| 24 vs 12 items | flat image on stage, 24 kept | resolves the M2 follow-up without a script change | planner |
| Flat image size | 2048 × 1152 JPEG | the theater decodes drawings at ≤ 2048 px (ADR-0007) | planner |
| Movable parts | hooks only: stable item ids, text-stored choice, renderer takes what to flatten | live layers come with M6 parts; must not be blocked | owner 2026-12-10 |

## Tasks
### T1 — ADR-0013
- `docs/architecture/adr/0013-saved-backdrops.md` (including the live-layer hook and the castle example), ADR index, architecture §9 and §12 (glossary: Backdrop, Saved
  backdrop).

### T2 — Domain, renderer, schema v4
- `lib/features/drawings/domain/` (new `saved_backdrop.dart`, `drawing.dart` origin, `drawing_library.dart`,
  `stage_layout.dart`, remove `scenery_layout.dart` or keep only `LayoutItem`/`LayoutFill` there), `data/`
  (`drawings_database.dart` + `.g.dart`, `row_codec.dart`, `drift_drawing_library.dart`, new
  `opencv_backdrop_renderer.dart`), `drift_schemas/drawings/` (v4), providers, `drawings.dart` exports.
- Tests: migration 3 → 4 (layouts become paper-based backdrops), library rules (delete source drawing cascades, figure
  delete drops items, delete backdrop deletes flat, item ids stable across edits and new in a copy, unknown choice
  text rejected), renderer on synthetic sheets (paper fill pixels, removed figure
  area close to paper colour, item placed at its foot point, mirrored item).

### T3 — Editor and library
- `presentation/backdrop_composer_screen.dart` (or a renamed editor file), `library_screen.dart`, l10n. Widget tests at
  four sizes: keep/remove toggles and default, add items from another drawing, save, duplicate and edit, delete behind
  the gate, Backdrops tab lists.

### T4 — stories, integration test, docs
- `lib/features/stories/presentation/preview_backdrops.dart`, `try_on_stage_screen.dart`; tests.
- `integration_test/stage_preview_test.dart`: build a backdrop from `girl-in-her-room` keeping the bed and removing
  the girl and the wardrobe, add a figure from the second drawing, save, duplicate and add one more, play both;
  screenshots `backdrop-editor-<locale>`, `saved-backdrop-stage-<locale>`.
- Docs: `docs/modules/drawings.md` (backdrops section, data model, invariants: "layouts hold only props and scenery"
  is gone), `docs/modules/stories.md`, `docs/log.md`, `TASKS.md` (tick the line and the composer follow-up).

### T5 — Delivery
Branch `feat/saved-backdrops`. CLAUDE.md batch pipeline; close-out onto `feat/tags-and-library-views`.

## Verification
- Local gates (generated code current, migration tests, renderer tests with the real OpenCV on the host).
- CI: `checks`; `platform` Android phone + tablet on the PR; iOS nightly (pending in the PR).
- Manual (owner, pending): build two rooms from `girl-in-her-room` on a phone and play them.

## Authority
Edits to the paths in T1–T4, adjacent tests and generated files; the checks above. Agreed extensions (owner batch
approval): **no dependency changes**; **external runs** and **VCS and remote** as in [speaker-cues](speaker-cues.md)
for branch `feat/saved-backdrops`; **judgement** as in the CLAUDE.md batch pipeline. No force push, no push to
`main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-10, as part of the M2.5 batch (ADR-0011 to ADR-0014 included).

## Execution notes (nonbinding)
- Start 2026-12-10: branch `feat/saved-backdrops` at 75aab3b (origin/main 855877f + 4 figure-orientation close-out commits), clean tree; no open "Nightly platform run failed" issue; drift schema v3 → v4.
- T1 done: ADR-0013 (accepted, with the live-layer hook aligned to the M6 part tasks), ADR index, architecture §9 and §12.
- T2/T3/T4 lib code committed (domain, renderer, schema v4, editor, library tab, stories); tests not yet updated (next).
- T2 tests done: library rules, migration v3→v4, renderer (real OpenCV), BackdropFlats, codec; all pass.
- T3 widget tests (editor keep/remove, duplicate and edit, rename, gate delete, four sizes) and stories tests pass; next: integration test + docs.
- T4 integration test adapted (paper backdrop, room-based backdrop with a tapped removal plus the sheet's tree, duplicate with the element added back; all three played); running local gates next.
- T4 docs done (drawings and stories module pages, architecture §8 gate wording, log, TASKS.md ticked); local gates: format, analyze, build_runner current, flutter test 738 passed, boundaries 0, SPDX 0, docs validator conformant (2 known warnings); check_licenses not run (no dependency change).
- Decisions (batch judgement): (1) rendering and "render if missing" live in a domain service `BackdropFlats` (like `ActorFreeBackdrops`), not on the `DrawingLibrary` port: the library stays storage and gets `storeFlatImage(id, jpeg, recipeOf)` (stores only for the current recipe) and `renameBackdrop` (keeps the flat image); (2) `SavedBackdrop.flat` is a nullable `DrawingId` (null until rendered, e.g. migrated layouts); (3) a flat image's origin `BackdropImage(backdropId)` is derived from `backdrops.flat_drawing_id`, so the drawings table needs no new column; (4) `LayoutItem`/`LayoutFill`/`LayoutLimits` stay in `scenery_layout.dart`, the editor keeps the class name `BackdropComposerScreen`; (5) the optional name stays a field in the editor panel instead of a dialog on save (same optional name, one tap less); (6) actor-free drawings are no longer listed in try on stage either (internal, like in the library); (7) base-figure outlines are stacked larger below smaller so a small figure stays tappable; (8) the library tile shows the flat image, before it exists a paper recipe's live preview or the base drawing; (9) unused strings `actorsRemoving`, `actorsNone`, `backdropWithoutActors` removed.
- Deviation: the integration test can't tell the bed and the wardrobe apart in the real photo (roles come from area order), so it paints out Mia (default) and the room's smallest element (by tap), keeps the rest, adds the sheet's tree, then duplicates and adds the removed element back as an item; all three saved backdrops are played.
- Intent: push `feat/saved-backdrops` to origin (`git push -u origin feat/saved-backdrops`) and open one PR to `main`.
- Pushed `feat/saved-backdrops` at a2061b0; PR #39 https://github.com/AlSherif/kritzel-theater/pull/39; runs: CI 48584258483, Platform 48584258553 (CLA 48584258555 done); /code-review medium launched next.
- /code-review medium on PR #39: 4 findings, all confirmed and fixed: (important) a deleted base figure's choice blocked every later save, so it is now pruned on figure delete and dropped in `saveBackdrop`, with a test; (nit) Arrange gave items new ids, so they now keep them, with the widget test extended; (nit) a running preview paint could show stale choices, so a tap now invalidates it; (nit) try on stage hid base figures added after the flat image, so it now counts only figures created up to the flat image. Targeted tests (129) pass, analyze clean.
- Intent: push the review fixes to `feat/saved-backdrops`.
- Pushed review fixes at e1d3045; runs on e1d3045: CI 48585370532, Platform 48585370372, CLA 48585362476 (a2061b0: CI 48584258483 success, Platform 48584258553 cancelled by the new push).
- CI green on e1d3045 (checks incl. full flutter test; platform: Android phone, tablet, android-build); PR #39 CLEAN. Intent: merge PR #39 with a merge commit (--match-head-commit e1d3045).
- Merged PR #39 as cddbe59 (merge commit, head e1d3045); remote branch deleted, fetched and pruned; close-out on local `feat/tags-and-library-views` from origin/main.
- Done: ready-for-review, merged 2026-12-10 (PR #39, cddbe59); pending: iOS nightly run, owner's manual phone acceptance. Not to be resumed.
