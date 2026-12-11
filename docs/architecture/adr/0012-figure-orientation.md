---
type: Decision
title: "ADR-0012: A figure's orientation is a view and a heading; the theater turns it by view"
description: Accepted - drawings stores how a figure is drawn as a view (side, top, front, none) and a heading in degrees, replacing left/right facing; the theater learns it through its image port, not through the script, and turns a figure towards its motion by view (mirror, rotate or not at all); the script's Facing now means the look on stage.
tags: [adr, drawings, theater, story-script, figure-model, orientation, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T15:00:00Z }
---

# ADR-0012: A figure's orientation is a view and a heading; the theater turns it by view
Status: **accepted** by the owner on 2026-12-10 with the approval of the M2.5 batch (plan
[figure-orientation](../../plans/m2.5-figure-model-library-5-figure-orientation.md)); owner request 2026-12-09 (FIRST_DRAFT.md, "Owner feedback
after the M2 batch", item 1).

## Context
Until M2.5 a figure stored `FigureFacing {left, right}`: the side it looks to, as drawn. The theater assumed every
sprite looks right, so `stories` translated each figure's facing into the script's `Facing` (`stageFacing`), and a
walk mirrored the sprite to look along x. That only works for figures drawn from the side. The owner wants
orientation in every direction: a boat or a spaceship drawn from above should point where it moves, and a figure
drawn from the front should not be mirrored at all. Left/right facing must keep working, with a migration.

The script model (`story_script`) has `Facing {left, right}` on placements and backdrop items, stored in the storage
format v1 and the LLM format. No stored stories exist yet (the story store is M4), and every script so far was built
for sprites drawn looking right.

## Options
1. **Orientation as figure data in `drawings`, delivered through the theater's image port.** The theater's
   `TheaterImages.figure` returns the sprite with its orientation; the script stays as it is.
2. **Orientation in the script's cast and backdrop items.** A storage format v2 and an LLM format change for a property
   of the drawing, duplicated in every story that uses the figure.
3. **Keep left/right and add a "top view" flag.** Can't express a boat drawn pointing up.

## Decision
Option 1.
- **Model:** `FigureOrientation(view, headingDeg)` in `drawings`, with `FigureView {side, top, front, none}`. The
  heading is in whole degrees, counter-clockwise, 0° = pointing right, 90° = up, as drawn. Side view: 0 (looks right)
  or 180 (looks left) only; top view: 0..359 (the review offers 45° steps); front and none: no heading.
- **Storage:** drift schema v3 replaces `figures.facing` with `view` (`side|top|front|none`) and `heading_deg`
  (nullable int), through one mapping in `drawings/data`; the migration maps `right` to side/0 and `left` to side/180.
  Layout items keep `"facing": "left"|"right"`: it already meant the look wanted on stage.
- **Path to the stage:** `TheaterImages.figure(FigureRef)` returns `FigureImage?` (bytes plus `SpriteOrientation`, the
  theater's own pure type that mirrors `FigureOrientation`); `stories` and the demo map to it. A swapped figure brings
  its own orientation; the script and its formats stay unchanged.
- **Meaning of the script's `Facing`:** the look on stage ("looks right/left"), independent of how the sprite is
  drawn; the theater compensates. `story_script`'s documentation changes, its code doesn't. Safe because no stored
  stories exist and, for sprites drawn looking right, both meanings agree.
- **Display rule** (pure; once in `theater/domain` for the stage and once in `drawings/domain` for the composer and
  review previews, tested against one case table) for a wanted look `left|right`:
  - side: mirrored iff the drawn look (heading 180 → left) differs from the wanted look;
  - top: rotated by (wanted angle − heading), wanted angle 0° for right and 180° for left;
  - front, none: mirrored iff the wanted look is left.
- **Motion rule** on stage: a side figure turns to look along x as before; a top-view figure rotates to point along
  the move (start to target, y up), the shortest way over min(250 ms, a quarter of the move), and keeps that
  rotation; front and none never turn. The heading rotation has its own layer, so wiggle and spin keep it; `flip`
  stays a mirror for every view. Top-view figures glide without the walk bob.

## Consequences
- `FigureFacing` is gone from the `drawings` barrel: figures and drafts carry `FigureOrientation`, layout items and the
  original setup `StageFacing {left, right}` (the wanted look). `stageFacing` in `stories` is removed.
- Figures drawn looking left now walk the right way; existing libraries keep every figure as a side figure.
- A top-view figure placed without a move (a placement, an original setup, a backdrop item) points right or left
  (the script's `Facing` has no "as drawn"); it turns to its motion as soon as it moves.
- M3's AI scan can fill the same two fields; a per-story override stays out until a story needs it.
