---
type: Decision
title: "ADR-0013: A saved backdrop is a recipe plus a flattened image, owned by drawings"
description: Accepted - drawings keeps backdrops as saved items, each a recipe (a paper fill or a drawing with per-figure keep or remove, plus placed figures with stable ids) and a flattened 16:9 JPEG that the stage plays as an image backdrop; made from a drawing or as a copy of another backdrop; scenery layouts migrate into saved backdrops (drift schema v4); hooks so parts can later stay live layers instead of being flattened.
tags: [adr, drawings, stories, backdrops, opencv, migration, parts, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T18:00:00Z }
---

# ADR-0013: A saved backdrop is a recipe plus a flattened image, owned by drawings
Status: **accepted** by the owner on 2026-12-10 with the approval of the M2.5 batch (plan
[saved-backdrops](../../plans/m2.5-figure-model-library-6-saved-backdrops.md)); owner request 2026-12-09 (FIRST_DRAFT.md, "Owner feedback after
the M2 batch", item 3).

**Partly superseded by [ADR-0015](0015-role-free-figures-and-stage-sets.md) (2026-12-10):** its ownership part
(backdrops in `drawings`, flat images as drawings, drawing bases with per-figure choices) moves to stage sets owned by
`stories`. Kept: recipe plus flat image, stable item ids, the live-layer idea.

## Context
Since M2 the library offers three kinds of backdrop: a whole drawing, its actor-free version (all suggested actors and
props painted out) and a *scenery layout* (a fill with up to 24 placed figures), which `stories` turned into a script
`CanvasBackdrop`. The owner wants backdrops to be things the family makes and keeps: from a drawing, choosing per
figure whether it stays or is painted out, then adding figures from any drawing; or from an existing backdrop plus
more figures. A layout could hold 24 items, a script canvas only 12, so the front 12 were played (an M2 follow-up).

The owner also wants movable parts later (FIRST_DRAFT.md, "Figure parts and action effects"; TASKS.md, M6): a part
is figure metadata (label, region, pivot, motion class, the motions it offers), rendered on demand either in place by
mesh deformation or cut out as a sub-figure (`partOf`, the hook of ADR-0011). Saved backdrops must be able to keep such
parts as live layers (the castle's gate wobbles and opens when the knight hits it), so this model must not block it.

## Options
1. **A recipe plus a flattened image, owned by `drawings`.** The recipe is kept for editing, the stage plays a JPEG of
   exactly what it shows as an `ImageBackdrop`.
2. **Keep layouts and add a second backdrop type** for drawing-based backdrops: two editors and two lists for one idea.
3. **Play the recipe as a `CanvasBackdrop`:** keeps the 12-item cap, and a drawing base with removed figures would
   need a script change.

## Decision
Option 1.
- **Model (`drawings/domain`):** `SavedBackdrop(id, name, base, items, flat, createdAt, updatedAt)`. The sealed
  `BackdropBase` is `PaperBase(LayoutFill fill)` or `DrawingBase(DrawingId drawing, Map<FigureId, BaseFigureChoice>
  choices)` with `BaseFigureChoice {keep, remove}`. A figure of the base drawing without an entry takes the default
  rule: suggested actors and props are removed, scenery is kept (as in the actor-free backdrop). `items` are
  `LayoutItem`s (any figure, at most 24, the conventions of the script's `BackdropItem`: x is the centre, y the foot
  line, both 0..1 of the stage, scale × the base figure height, a wanted look), painted back to front, each with a
  stable `BackdropItemId` (random, kept across edits; a copy gets new ids). `flat` is the id of a `Drawing` with the
  origin `BackdropImage(backdropId)`, or null until it is rendered.
- **The flat image** is a 2048 × 1152 JPEG (16:9; the theater decodes drawings at ≤ 2048 px, ADR-0007) of exactly
  what the stage shows: the base (a paper fill, or the drawing with the removed figures painted out by the
  `ActorRemover`, contained and centred on the paper colour like the theater's image backdrop), then the items, each at
  its foot point with its scale and the display rule of ADR-0012 (mirror, then rotate counter-clockwise about its
  centre). A `BackdropRenderer` port in `domain/` with an OpenCV adapter in `data/` paints it off the UI isolate; the
  renderer gets the base image and *the list of items to flatten*. `BackdropFlats` (domain) renders a missing flat
  image, stores it and links it to the backdrop.
- **The stage plays the flat image** (`SavedStageBackdrop(BackdropId)` → `ImageBackdrop(DrawingRef(flat))` in
  `stories`): no script change and no 12-item cap. The recipe is only for editing; saving an edited recipe unlinks
  and deletes the old flat image, and the next use renders a new one.
- **Snapshot and lifetime:** later changes to a used figure don't re-render the flat image; deleting a figure removes
  its items from every recipe without re-rendering. Deleting the source drawing of a `DrawingBase` deletes the
  backdrops built on it ("it goes with its source", like actor-free versions); deleting a backdrop deletes its flat
  image.
- **Building on a backdrop copies its recipe** into a new backdrop with new item ids (no chain, no live link).
- **Storage (drift schema v4):** table `backdrops` (`id`, `name`, `base_json`, `items_json`, `flat_drawing_id` →
  drawings on delete set null, `source_drawing_id` → drawings on delete cascade, `created_at`, `updated_at`); choices
  and item fields are stored as fixed strings through one mapping in `drawings/data`, and an unknown choice is
  rejected rather than read as a default. Drawings get the origin `backdrop_image`. Every `scenery_layouts` row becomes
  a backdrop with `PaperBase(fill)` and the same id, name, items (each given a new item id) and creation time; the
  table is dropped. Flat images of migrated backdrops are rendered on first use. `SceneryLayout`, `LayoutId` and
  `LayoutStageBackdrop` are gone.
- **Library:** the Backdrops tab lists "New backdrop", the saved backdrops (try on stage, edit, duplicate and edit,
  rename, delete behind the parent gate) and the whole scanned drawings. Actor-free drawings stay internal (the
  original setup uses them) and are no longer listed; "Backdrop without actors" opens the editor with the drawing's
  default removal.

### Hook: parts as live layers (design constraint, built in M6)
A saved backdrop will keep some parts as *live layers* instead of flattening them, so a script can move them. Example
(owner, 2026-12-10): a castle is part of the backdrop; when the knight hits its gate, the gate wobbles and opens. The
stage then shows the flat image with live layers on top. The model leaves room for this without building it:
- **The flat image holds only what never moves.** The renderer already takes the list of what to flatten, so a later
  step leaves live items (or the figures that own live parts) out of that list and lists them as layers instead.
- **Addressable layers:** item ids are stable across edits, so a script can later name `(backdrop, item)`; a base
  figure is addressed by its `FigureId`, which the `choices` map is keyed by. Parts are addressed by their label
  within that figure (the part description is figure metadata in `drawings`, M6), so a backdrop needs no part data of
  its own.
- **A third choice `live`:** `BaseFigureChoice` is stored as text, so `live` can be added (painted out of the base like
  `remove`, played as a layer at its original place, computed like the original setup's places); an item can get the
  same flag in its JSON. Older data stays valid, since both are additive.
- **Both renderings fit:** for *mesh deformation in place* the whole owning figure becomes a live layer (the mesh
  bends its pixels); for a *sub-figure* (`partOf` with an anchor, ADR-0011) only the part becomes a live layer while
  the owner may stay flattened with the gap filled (by the `ActorRemover`, as for a removed figure, or with the dark
  inside of an opened gate). Which one is used stays the player's choice (FIRST_DRAFT.md, "Who decides what").
- **Order:** live layers are drawn on top of the flat image. A live layer behind a flattened item would need the flat
  image split into depth bands at its place in the item order; the item order is kept in the recipe, so this stays
  possible.
- **Playing live layers needs a script change** (addressable backdrop items and part steps, with a storage format bump
  and migration) and comes with the M6 parts tasks; until then no live layer exists and everything is flattened.

## Consequences
- One backdrop concept and one editor; the composer's 24 items no longer meet the script's 12-item canvas, because
  the stage plays a single image.
- A saved backdrop costs one JPEG of about 0.2 to 0.6 MB next to its recipe; an edit re-renders it (a few hundred
  milliseconds on a phone, plus the inpainting of removed figures).
- The flat image does not follow later figure edits until the backdrop is edited again (accepted: a backdrop is a
  picture the family made).
- `stories` resolves saved backdrops through `BackdropFlats`; the script model and its formats are unchanged.
- M4's story store refers to saved backdrops by id; M5's backdrop library and the next plan's tags build on the
  `backdrops` table.

## Amendment: a figure that is gone shows again (ADR-0034, built 2026-12-30)
A plate made on request stays a snapshot (it follows no new cut-out and no edited mask), with one exception
([ADR-0034](0034-a-figure-put-back-plates-follow.md), plan
[item-pages-and-links](../../plans/m5-themes-design-7-item-pages-and-links.md)): it never keeps a figure painted
out that no longer exists. When a cut-out is put back into its picture ("Not a figure") or deleted, every plate
whose recipe names it is painted again in place, under the same id, and its recipe loses the figure
(`BackgroundPlates.forgetGone`). Stage sets that show the plate need no change.
