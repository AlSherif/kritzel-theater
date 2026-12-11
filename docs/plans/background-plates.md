---
type: Plan
title: "The background plate as a figure filled from its surroundings, and cut more from an image (with ADR-0015)"
description: ADR-0015 for the M2.6 batch (role-free figures, background plates, stage sets owned by stories, rendering as a drawings capability, handover of saved backdrops) and its first part - every scanned drawing keeps an automatic background plate (the image with all cut figures painted out, the holes filled from the surrounding area, inpainting for thin holes, a patch-based exemplar fill for larger ones) as a figure of its own, an evaluation of the fill on the real photos and synthetic cases, plates on request with chosen figures removed, drift schema v7, a backfill for existing drawings, and an explicit "Cut more from this image" round that adds or combines figures without touching the existing ones.
tags: [plan, drawings, figures, background-plate, opencv, inpainting, adr, migration, evaluation, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:00:00Z }
contract_version: 3
plan_id: background-plates
revision: 1
mode: detailed
baseline: 303046d
---
# The background plate as a figure filled from its surroundings, and cut more from an image

Ticket: none. TASKS.md, M2.6: "Background plate as a figure" and "Cut more from this image". Owner decisions
2026-12-10 (FIRST_DRAFT.md, "Library and stage sets", items 1, 2, 6, and "Hole filling"). Batch plan 1 of 6 (M2.6 "Library & stage
sets"). Mode **detailed**: a new kind of figure (persisted, drift schema v7 with migration), a new port surface used
by later plans, and the batch's architecture decision (ADR-0015).

## Outcome and scope
- **Outcome:** every scanned drawing has a *background plate*: a figure showing the whole image with all its cut
  figures painted out and the holes filled believably *from the surrounding area*: colours and patterns that run into
  a hole (sky, grass, a coloured wall, hatching) continue through it, and paper only appears where the surroundings
  are paper. It is made or refreshed whenever the drawing's figures are
  saved, made by a backfill for drawings that have none, listed in the Figures tab with a "Background" badge, and can
  be used like any figure (try on stage, placed in a backdrop). `drawings` can also make a plate with *chosen*
  figures removed (used by [stage-set-from-image](stage-set-from-image.md)) and preview one without storing it. The
  drawing actions get **"Cut more from this image"**: a review round that finds and cuts further figures, may copy
  existing ones in to combine them, and on save *adds* the new figures; existing figures stay untouched.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the Figures tab with a plate and of a
  "Cut more" round; `docs/evaluations/background-fill.md` with the fill's results per real photo and synthetic case;
  the owner's visual review of the before/after artefacts is pending acceptance.
- **Non-goals:** no stage sets (plans 3, 5, 6), no removal of suggested roles (plan 4; a plate is stored with the
  role `scenery` until then), no learned or AI fill (the spike "Hole filling: research and test" in TASKS.md, Evaluations,
  after M4, compares them and decides on AI filling), no change to "Edit cut-outs" (today's re-review that
  replaces the drawing's figures).

## Repository and architecture
- `drawings/domain/figure.dart` (`Figure`, `FigureDraft`), `drawing_library.dart` (port), `actor_free.dart`
  (`ActorRemover.removeActors(jpeg, List<ActorCutout>)`, constants `actorMaskDilation`, `inpaintRadius`,
  `bigHoleShare`), `review.dart` (`ReviewSession`, `figuresFromCandidates`, `carryOver`), `metadata.dart`.
- `drawings/data/`: `drawings_database.dart` (schema v6, `stepByStep`), `drift_drawing_library.dart`,
  `drawing_files.dart` (`sprites/<id>.png`, `masks/<id>.png`), `row_codec.dart`, `opencv_actor_remover.dart`
  (`cv.inpaint` with `INPAINT_TELEA`, big holes blended toward the median paper colour, the behaviour this plan
  replaces), `metadata_backfill.dart` (pattern for a background job), `opencv_metadata.dart`.
- `drawings/presentation/`: `review_controller.dart` (`load()` edits saved figures or finds new ones; `findAgain`),
  `review_screen.dart`, `library_screen.dart` (drawing action sheet `_drawingActions`, Figures tab), `figure_sheet.dart`,
  `drawings_providers.dart` (`drawingLibraryProvider` starts `MetadataBackfill`).
- Callers of `DrawingLibrary.figures(...)` that must not see plates: the review, `ActorFreeBackdrops`,
  `BackdropFlats.paintedBase`, the composer's drawing-base outlines, `originalSetup`, try on stage
  (`stories/presentation/try_on_stage_screen.dart`, `preview_backdrops.dart`).

### ADR-0015 (binding content; T1 writes it)
`docs/architecture/adr/0015-role-free-figures-and-stage-sets.md`, title "ADR-0015: Figures are role-free library
items; stage sets in stories hold roles and composition", status **accepted** by the owner with the approval of the
M2.6 batch (FIRST_DRAFT.md, "Library and stage sets"). Context: ADR-0011 (suggested role on figures), ADR-0013 (saved
backdrops in `drawings`), the owner's ten decisions. Options: (1) the decision below; (2) keep roles on figures and
let stage sets override them (two sources of truth for one fact); (3) stage sets inside `drawings` (`drawings` would
own story-setup knowledge such as roles and settings, and `stories` would only read it); (4) a new top-level module
for stage sets (a new module and two new dependencies for a concept that is the start of a story; kept as a seam,
see consequences). Decision (1):
1. **Figures are role-free** (`drawings`): a figure has its sprite, mask, box, name, orientation (ADR-0012), tags and
   metadata (ADR-0014), plus an optional plate recipe (item 2). No suggested role, no `speaks`; the review has no
   role choice. Plan [role-free-figures](role-free-figures.md) drops both (schema v8) after the handover (item 7) has
   taken them over.
2. **A background plate is a figure:** `Figure.plate` is a `PlateRecipe?`: `AllCutOutsRemoved` (the drawing's
   *automatic* plate; exactly one per scanned drawing, re-rendered under the same id whenever the drawing's cut-outs
   are saved, deleted only with its drawing) or `ChosenRemoved(Set<FigureId>)` (made on request, a snapshot, deletable).
   Its box is the whole drawing, its sprite an opaque JPEG (no mask file), its view `none`. It is painted by the
   `ActorRemover`, which fills every hole from its surroundings (inpainting for thin holes, a patch-based exemplar
   fill for larger ones; never an assumed paper colour). Plates are listed only where asked for
   (`figures(withPlates: true)`). Other fills (classical, learned on-device, AI image models through `ai_access`) are
   compared by the spike "Hole filling: research and test" (TASKS.md, Evaluations, after M4).
3. **Stage sets are owned by `stories`:** `StageSet(id, title, setting, screens, tags, createdAt, updatedAt)`; a
   `StageScreen` has a base (paper fill or a plate figure, shown contained and centred on paper like an image
   backdrop), placed figures (any figure, ≤ 24, conventions of the script's `BackdropItem`) and, from the second
   screen on, the *way* in from the previous screen: a direction (the screens form a path) and an optional looping
   segment. A stage set has up to six screens (owner, 2026-12-10). The format holds directions left, right, up and
   down and loops of up to three tiles; until the M4 script format change gives `Pan` and `Travel` up, down and
   several tiles, only left, right and one tile are allowed (trimmed batch, owner 2026-12-10). Stored in `stories.sqlite` (the module's first drift
   database, schema v1; the M4 story store adds its tables there) and `<documents>/stories/` (flat images). The model
   uses `story_script` types (`FigureRef`, `Facing`, `Fill`), so `stories/domain` stays free of the `drawings` barrel.
4. **Roles exist only on placed figures:** `StageRole {fixed, movable, actor}` plus `makesSounds` (on by default for
   actors, off for the others), and a name, a description and tags scoped to the stage set; the stage set has a title
   and a setting description. All of it is AI input from M3/M4 (text only, through `ai_access` as before).
5. **Flat image and live layers:** each screen has a flat 2048 × 1152 JPEG of its base plus its *fixed, silent*
   figures. Actors, movable figures and fixed figures that make sounds are *live layers*: on stage they are cast
   members placed by the scene's `onStage`; a fixed one gets no motion steps, so speaker cues can highlight it while it
   stays put. This realises ADR-0013's live-layer hook for whole figures without a script change. Limits that follow
   from the script rules: at most 6 scenes per show (Q8 changed by the owner on 2026-12-10; `ScriptLimits.maxScenes`
   3 → 6 in plan [wide-stage-sets](wide-stage-sets.md), a limit, not a format change) and 4 cast members until M4 raises the cap; a live
   figure's starting size is reached by a scale step within 0.5–2.0 (`Placement` gets a scale with the M4 script
   format change).
6. **Rendering stays in `drawings`:** it needs OpenCV and the figures' sprites. `drawings` exports `FlatImages`
   (renders a flat image from a recipe of library figure ids, fill or plate, positions and looks, with ADR-0012's
   display rule) and `BackgroundPlates` (plates, plate previews). `stories` calls them and stores the results itself.
   `stories → drawings` already exists: no new module dependency, the level-1 diagram only gets a new arrow label.
7. **Handover of saved backdrops:** `drawings` exports `BackdropHandover` (pending legacy backdrops with each
   figure's starting role; `finish(id)` deletes the legacy row, its tags and its flat image). `stories` imports them on
   first use, idempotently and under the same ids: a paper base stays a paper fill, a drawing base becomes the
   drawing's automatic plate with its kept figures placed at their original places, items stay items; starting roles
   are actor → actor, prop → movable, scenery → fixed, `speaks` → `makesSounds`. The legacy tables stay declared (empty)
   until before the beta.
8. **Supersedes** ADR-0011's role part (suggested role, `speaks`, the review's role tiles and role check, roles as
   figure data for the AI) and ADR-0013's ownership part (backdrops in `drawings`, flat images as drawings, drawing
   bases with per-figure choices). Kept: every cut-out is a figure and the script decides who acts (ADR-0011), the
   `partOf` hook, recipe plus flat image, stable item ids and the live-layer idea (ADR-0013).
Consequences: `stories` grows (stage sets next to stories; §11 risk names the seam: a `stage_sets` module if it
outgrows `stories`); two databases change in one release, so the handover is idempotent and crash-safe; M3's AI scan
writes descriptions only, and the AI suggests roles when a figure is placed in a stage set.

### Behavior (binding, this plan)
- **Model:** `Figure.plate: PlateRecipe?` (null = a cut-out) in new `domain/background_plates.dart`:
  `sealed class PlateRecipe`, `final class AllCutOutsRemoved`, `final class ChosenRemoved(Set<FigureId> removed)`.
  Exported through the barrel with `BackgroundPlates`.
- **Schema v7 (`drawings.sqlite`):** `figures.plate TEXT NULL` (`all` | `chosen`, one mapping in `row_codec.dart`,
  unknown text rejected) and `figures.plate_removed_json TEXT NULL` (JSON list of figure id strings, only for
  `chosen`). Step 6 → 7 adds both columns (null for existing rows). A plate row has `suggested_role = 'scenery'`,
  `speaks = false`, `view = 'none'`, `heading_deg = NULL`, box = the whole drawing, name null.
- **Files:** a plate's sprite is `sprites/<id>.jpg` (JPEG q92, the drawing's size); no mask file; `spriteBytes`
  returns it, `maskBytes` returns null. Port docs say: "an RGBA PNG, or an opaque JPEG for a background plate".
- **Port (`DrawingLibrary`):** `figures({DrawingId? drawing, SuggestedRole? role, bool withPlates = false})`
  (plates only when asked); `addFigures(DrawingId drawing, List<FigureDraft> drafts)` appends new figures (drafts
  without id; measured like `saveFigures`; existing figures, tags, metadata and backdrops untouched; deletes the
  drawing's `WithoutActors` versions like `saveFigures`); `storePlate(DrawingId drawing, Uint8List jpeg, PlateRecipe
  recipe, {FigureId? replace})` stores a plate (new id, or replaces the sprite of plate `replace`, keeping its id, name
  and tags) and measures it; `saveFigures` replaces cut-outs only and keeps plates; `deleteFigure` throws an
  `ArgumentError` for an automatic plate; `deleteDrawing` deletes its plates. At most one `AllCutOutsRemoved` plate
  per drawing (library rule, tested).
- **`BackgroundPlates` (domain service, `drawings`):** `refresh(DrawingId)` → the automatic plate, created or
  re-rendered: the drawing with every cut-out that has a mask painted out (`ActorRemover`); a drawing without
  cut-outs gets a plate equal to its image. `preview(DrawingId, Set<FigureId> removed)` → JPEG bytes, nothing stored.
  `makePlate(DrawingId, Set<FigureId> removed)` → a new `ChosenRemoved` plate (or the automatic one, refreshed, if
  `removed` is every cut-out). Concurrent calls per drawing share one run (pattern of `ActorFreeBackdrops`); figures
  that change while painting are re-read (at most 3 attempts).
- **Hole filling from the surroundings** (`OpenCvActorRemover`, replacing today's blend toward the median paper
  colour; the `ActorRemover` contract changes to "filled from the surrounding pixels; no colour is assumed"):
  - *Available locally (checked at the baseline):* dartcv4 2.3.3 exposes `cv.inpaint` with `INPAINT_TELEA` and
    `INPAINT_NS` (module `photo`). It has **no** `xphoto` bindings (its `contrib` folder holds aruco, freetype,
    img_hash, quality, wechat_qrcode, ximgproc, xobjdetect), so FSR and shift-map inpainting are not reachable without
    our own native bindings (out of scope; the spike measures them in Python). `cv.matchTemplate` (module `imgproc`,
    with a mask for `TM_SQDIFF`) is available and fast.
  - *Chosen:* per connected hole (after the 4 px dilation): a **thin hole** (distance-transform maximum ≤ 6 px, e.g. a
    stroke or a narrow figure) is filled by `cv.inpaint` (Telea, radius 5), which continues lines and colours across
    short gaps; a **larger hole** gets a **patch-based exemplar fill** (Criminisi-style): on a working copy (long side
    ≤ 768 px) the hole is filled from its rim inward, patch by patch (9 × 9), in the order of the classic priority
    (confidence × strength of the edges running into the hole, so boundaries such as a horizon continue first), each
    patch copied from the best-matching known patch found with masked `cv.matchTemplate` within a search window
    around the hole (about 3× the hole's box, inside the drawing, never from another hole); the source offsets are
    then applied at full resolution (each filled patch copied from the matching full-resolution source area), and the
    seam is smoothed by a 2 px Telea pass along the hole's rim. This continues colours and patterns (sky, grass, a
    coloured wall, hatching) and copies paper texture only where the rim is paper.
  - *Why:* Telea and NS smear large areas into blur; the paper blend invents a colour; FSR and shift-map are not in
    the build; an exemplar fill reuses the drawing's own crayon pixels, which is what makes a fill believable on kids'
    drawings, and needs only existing OpenCV primitives (no new dependency, no new OpenCV module).
  - *Limits:* runs in the remover's background isolate; a hole whose fill would exceed a time budget (set from the
    host measurements in T4, recorded in the plan's execution notes) falls back to Telea for that hole; results are
    deterministic (fixed tie-breaking).
  - *Stop if:* the exemplar fill can't beat Telea on the T4 rubric on most cases within the budget: keep Telea/NS per
    hole by the rubric, record the measurements, and leave the exemplar fill to the hole-filling spike (after M4).
- **When plates are made:** after every successful review save (both modes) the review controller calls
  `refresh(drawing)` without blocking the UI (a failure is swallowed; the backfill retries); `PlateBackfill`
  (`data/`, like `MetadataBackfill`, started by `drawingLibraryProvider`) makes the automatic plate of every scanned
  drawing that lacks one, one at a time, idempotent, stoppable. Plates are measured (ADR-0014) like a figure whose
  pixels are all opaque; the metadata backfill includes them.
- **"Cut more from this image"** (`FigureReviewScreen(drawings: [d], mode: ReviewMode.more)`; `ReviewMode {edit,
  more}`, default `edit`): the drawing's existing cut-outs are shown as dimmed, numbered outlines that are not part
  of the session (never saved, deleted or changed); the session starts with fresh candidates from the segmenter,
  minus those whose mask overlaps an existing figure with IoU ≥ 0.8; all tools work as in `edit`; a new tool **"Copy
  in"** turns a tapped dimmed outline into a new figure with the same mask, so it can be merged with other parts into
  a combined figure; save calls `addFigures` with the session's figures (empty → nothing saved), then `refresh`. Title
  and save button say "Cut more" / "Add figures". The unsaved-changes prompt applies.
- **Library:** the drawing action sheet gets "Cut more from this image" (`drawingCutMore`) above "Edit cut-outs"
  (today's `drawingReview`, label renamed); the Figures tab lists plates (with `withPlates: true`) with a "Background"
  badge, first within their drawing's group; a plate's sheet edits name and tags, hides "delete" for the automatic
  plate. Try on stage and the composer keep listing cut-outs only (stage sets add plates in plan 3).
- de + en strings; phone portrait and tablet/landscape layouts as today's review and library.

### Diagram
```mermaid
flowchart LR
  review["review (changed): edit / more, Copy in"] -- "saveFigures / addFigures (new)" --> lib[("figures + plate, plate_removed_json (schema v7)")]
  review -- "refresh (new)" --> plates["BackgroundPlates (new)"]
  backfill["PlateBackfill (new)"] -- "refresh" --> plates
  plates -- "removeActors: fill from surroundings (changed)" --> remover["OpenCvActorRemover"]
  plates -- "storePlate (new)" --> lib
  tab["Figures tab (changed): plates with badge"] --> lib
```
No new module dependency; level-1 diagram unchanged in this plan.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Batch order | plates → tabs → stage sets → role-free → from image → wide (closes the batch) | the handover needs the roles and the plates; dropping roles first would need role-free stand-ins for the composer, actor-free backdrops and original setup, which plan 3 deletes anyway | planner; accepted by the owner 2026-12-10; trimmed by the owner the same day: the script plan moved into the M4 script format change, the hole-filling spike to after M4) |
| ADR-0015 in this plan | one ADR for the whole batch, written first | every later plan cites it; the M2.5 pattern (ADR written by the plan that starts it) | owner item 6, planner |
| Plate representation | figure with `plate` recipe, opaque JPEG sprite, no mask | a plate is a photo-sized opaque image; a PNG would be several MB | owner item 2, planner |
| Automatic plate lifetime | one per scanned drawing, refreshed on save, not deletable alone | "each extraction also saves the background"; refreshing keeps stage sets pointing at one id | owner item 2, planner |
| Hole filling v1 | Telea for thin holes, patch-based exemplar fill for larger ones, no assumed paper colour | the owner: "we can not just use paper style … blend colors and patterns from the surrounding area"; dartcv4 has Telea/NS but no `xphoto`; an exemplar fill needs only `matchTemplate` and reuses the drawing's own pixels | owner 2026-12-10, repo, planner |
| Fill evaluation | host test with before/after artefacts uploaded by CI, `docs/evaluations/background-fill.md` with a rubric | the owner asked for an evaluation of this plan's results; the spike reuses the same set and rubric | owner 2026-12-10 |
| Combined figures | "Copy in" existing outlines in a "Cut more" round | combining without destroying figures used elsewhere | owner item 1, planner |
| Drawing without cut-outs | plate = the image | a stage set can still use the drawing as its base | planner |

## Tasks
### T1 — ADR-0015 and architecture docs
- Write `docs/architecture/adr/0015-role-free-figures-and-stage-sets.md` from the binding content above (frontmatter
  as ADR-0014's, tags `[adr, drawings, stories, figures, stage-sets, background-plate, migration, accepted]`); ADR
  index entry; ADR-0011 and ADR-0013: a status line "partly superseded by ADR-0015 (2026-12-10)" naming the part, and
  their index descriptions; `docs/architecture/architecture.md` §9 (ADR-0015 line, ADR-0011/0013 lines say "partly
  superseded"), §12 glossary (new "Background plate"; "Figure" mentions plates). Check: docs validator conformant.

### T2 — Model, schema v7, library
- Paths: `lib/features/drawings/domain/{background_plates.dart (new), figure.dart, drawing_library.dart}`,
  `data/{drawings_database.dart, drawings_database.g.dart, drawings_database.steps.dart, row_codec.dart,
  drift_drawing_library.dart, drawing_files.dart}`, `drift_schemas/drawings/drift_schema_v7.json`,
  `test/features/drawings/generated/` (via `dart run drift_dev make-migrations`), `drawings.dart` exports.
- Tests (`test/features/drawings/`): migration 6 → 7 and from every older version; plate store/replace keeps id, name,
  tags; one automatic plate per drawing; `figures()` hides plates, `withPlates` shows them; `saveFigures` keeps plates;
  `addFigures` appends and keeps the others' ids, tags and metadata; `deleteFigure` refuses the automatic plate;
  `deleteDrawing` removes plates and their files; unknown `plate` text rejected.

### T3 — Painting, hole filling, backfill
- Paths: `domain/background_plates.dart` (`BackgroundPlates`), `domain/actor_free.dart` (`ActorRemover` contract
  text, constants), `data/opencv_actor_remover.dart` (thin/large split, exemplar fill), new `data/exemplar_fill.dart`
  if the fill is large enough for its own file,
  `data/plate_backfill.dart` (new), `data/opencv_metadata.dart` and `metadata_backfill.dart` (plates measured),
  `presentation/drawings_providers.dart` (`backgroundPlatesProvider`, backfill started with the library).
- Tests: `BackgroundPlates` with a fake remover (all cut-outs removed, chosen set, no cut-outs → image, concurrent
  calls share a run, figure change mid-run re-reads); OpenCV on synthetic sheets (a hole across a colour boundary keeps
  the boundary within a few pixels of its line, a hole inside hatching keeps the stripe period, a hole on plain paper
  matches the paper's colour and noise, pixels outside the dilated mask unchanged, deterministic output, the budget
  fallback); backfill makes missing plates once and stops cleanly.

### T4 — Evaluate the fill
- Paths: `test/features/drawings/background_fill_eval_test.dart` (new host test), `test/fixtures/drawings/synthetic.dart`
  (three synthetic cases if not there: colour boundary, hatching, plain paper), `.github/workflows/ci.yml` (upload
  step `background-fill` from `build/background-fill/`, like `segmentation-outlines`), `docs/evaluations/
  background-fill.md` (new, `type: Evaluation`), `docs/evaluations/index.md`.
- Behavior: for each of the six real photos (`test/fixtures/drawings/real/`, holes from the actors in `expected.json`
  cut by the app's segmenter and seeds) and each synthetic case, write `<case>-before.png` (the drawing with the hole
  marked), `<case>-mask.png`, `<case>-telea.png` (Telea only, the old baseline without the paper blend) and
  `<case>-fill.png` (this plan's fill) to `build/background-fill/`, plus the time per case; the synthetic cases also
  assert the T3 thresholds. The masks are the spike's input too.
- The page: method, the rubric (per case: seam visible? colour continued? pattern continued? each yes / partly / no,
  judged from the artefacts), the results table per photo and case, times, known failures, and "Owner's visual
  review: pending".
- Note: the workflow change makes this PR run the iOS jobs (CLAUDE.md: workflows count as native changes).

### T5 — "Cut more" round and library
- Paths: `domain/review.dart` (references, copy-in), `presentation/{review_controller.dart, review_screen.dart,
  review_canvas.dart, library_screen.dart, figure_sheet.dart}`, `lib/core/l10n/app_{en,de}.arb`.
- Tests: `review_session_test.dart` (copy-in, references untouched); `review_screen_test.dart` and
  `library_screen_test.dart` at phone and tablet sizes, portrait and landscape: "Cut more" adds figures and keeps the
  others, IoU filter drops duplicates, plate badge, no delete for the automatic plate.
- Integration: `integration_test/review_test.dart` (or a new `integration_test/plates_test.dart`): scan a real photo,
  save, see the plate in the Figures tab, run "Cut more", add a figure; screenshots `plate-figures-<locale>`,
  `cut-more-<locale>`.

### T6 — Docs and TASKS
- `docs/modules/drawings.md` (plates, hole filling, data model v7, "Cut more", backfill), `docs/log.md`, `TASKS.md` (tick the two
  M2.6 lines). `document-with-okf` impact check on the change.

### T7 — Delivery
Branch `feat/background-plates`. CLAUDE.md batch pipeline (PR, `/code-review` medium, CI green, merge commit,
close-out onto the next plan's branch `feat/library-tabs`).

## Verification
- Local gates from CLAUDE.md "Build & test" (generated code current, format, analyze, `flutter test`, boundaries,
  SPDX, docs validator); `scripts/check_licenses.sh` only if a dependency changed (none planned).
- CI: `checks`; `platform` Android phone + tablet on the PR; iOS in the nightly run (pending in the PR).
- Manual (owner, pending): the before/after artefacts of the six real photos (CI artefact `background-fill`) and the
  plates on a phone look believable; recorded in `docs/evaluations/background-fill.md`.

## Authority
Edits to the paths in T1–T6, adjacent tests, generated files and l10n; the checks above. Agreed extensions (owner
batch approval, CLAUDE.md "Batch pipeline"): **no dependency changes**; **external runs:** GitHub Actions runs on this
branch and PR, `gh run download` of its artifacts; **VCS and remote:** branch `feat/background-plates`, commits, push,
one PR to `main`, CI status reads, merge with a merge commit after green `checks` and `platform`, local branch
deletion, `main` pull, prune, creating the next plan's local branch for the close-out; **judgement** as in the batch
pipeline. No force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
