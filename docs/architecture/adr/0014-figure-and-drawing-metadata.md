---
type: Decision
title: "ADR-0014: Figure and drawing metadata in versioned sections, apart from fields and user tags"
description: Accepted - drawings keeps three kinds of figure knowledge apart (fields the app acts on, user tags for organising, metadata that only describes); metadata is one row per figure and per drawing with a measured section (colours, brightness, size, measured locally with OpenCV and recomputable) and a description section (filled by the M3 AI scan or the family), each a versioned JSON document behind a typed codec (drift schema v6); colour words from a fixed list are the only colour text; part descriptions are a later section (hook only).
tags: [adr, drawings, metadata, opencv, migration, privacy, ai, parts, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T21:00:00Z }
---

# ADR-0014: Figure and drawing metadata in versioned sections, apart from fields and user tags
Status: **accepted** by the owner on 2026-12-10 with the approval of the M2.5 batch (plan
[local-metadata](../../plans/m2.5-figure-model-library-8-local-metadata.md)); owner request 2026-12-09 (FIRST_DRAFT.md, "Owner feedback after
the M2 batch", item 5): local metadata (colours, brightness, size per figure and drawing, measured with OpenCV) is
stored next to the descriptive metadata that the AI scan adds in M3, and kept apart from the user tags.

Fields: role and `speaks` became `default_role` and `makes_sounds` (drawings schema v8;
[ADR-0015](0015-role-free-figures-and-stage-sets.md) as amended 2026-12-11, plan
[default-roles](../../plans/m2.6-library-stage-sets-4-default-roles.md)).

## Context
A figure already carries fields that the family and later the AI set and that the app acts on: name, suggested role
and `speaks` ([ADR-0011](0011-figures-with-suggested-roles.md)), orientation ([ADR-0012](0012-figure-orientation.md))
and its box. Since tags-and-library-views it also carries the family's own tags, used only for organising. M3's AI
scan returns per figure what it shows, a category, attributes and colours, and per drawing a title, themes, a style
and a mood, all editable. Later (FIRST_DRAFT.md, "Figure parts and action effects"; TASKS.md, M3 and M6) each figure
gets part descriptions. The owner wants simple local measurements now (main colours, brightness, size), stored where
M3's descriptions will go, so M3 and M4 (search, story use) build on one place without another schema change each.

## Options
1. **Metadata rows with versioned JSON sections** behind a typed codec: one row per figure and per drawing, a
   `measured` and a `description` section.
2. **Columns on `figures` and `drawings`:** every M3 field (and every later one) becomes a schema change and migration.
3. **A generic key-value table:** no schema change per field, but untyped, no per-section versioning, easy to fill
   with values nobody validates.

## Decision
Option 1.
- **Three kinds of figure knowledge, kept apart:**
  - *fields* (name, suggested role, `speaks`, orientation, box): their own columns, set by the family (later also
    suggested by the AI), and the app's rules act on them;
  - *user tags*: the family's words for organising (`figure_tags`, `backdrop_tags`), never sent anywhere;
  - *metadata*: describes, and no app rule acts on it. Its sections are `measured` (local, recomputable at any time)
    and `description` (written by the M3 AI scan or typed by the family).
- **Storage (drift schema v6):** tables `figure_metadata(figure_id PK → figures on delete cascade, measured_json,
  measured_version, description_json, description_source, updated_at)` and `drawing_metadata(drawing_id PK →
  drawings on delete cascade, …)`; every section column is nullable. A row exists once a section is written. Rows are
  written with an upsert; `saveFigures` (which deleted and re-inserted a drawing's figures) re-inserted the kept
  figures' descriptions and writes the new measurement of each cut (since schema 13 it updates kept figures in place,
  so their metadata rows stay; plan [review-fixes-one-tap-story](../../plans/m4-single-review-fixes-one-tap-story.md)). Migration 5 → 6 only creates the tables.
- **Codec (`drawings/data`):** each section is a JSON object mapped to typed domain classes, like the story storage
  format: every key written, unknown keys and missing required keys rejected, a version per section (`measured`:
  the `measured_version` column; `description`: a `version` key), migrations in the codec. A section the codec can't
  read (a newer version, an unknown key) reads as absent and is never overwritten by an older app's measuring.
- **Domain types (`drawings/domain/metadata.dart`):**
  - `MeasuredLook(colours, brightness, areaShare, heightShare)` for a figure and `MeasuredDrawing(colours,
    brightness, paperArgb, inkShare)` for a drawing; `colours` is up to three `ColourShare(argb, share, word)`,
    largest share first; brightness is the mean CIE L* (0..100); shares are 0..1;
  - `FigureDescription(what, category, attributes, colours)` and `DrawingDescription(title, themes, style, mood)`,
    all optional, plus `source: ai | family` and `editedByFamily`; declared now, written by nothing before M3;
  - `FigureMetadata` and `DrawingMetadata` hold both sections; the port reads them with
    `DrawingLibrary.figureMetadata` and `drawingMetadata` (null until something is stored). There is no setter for
    `measured` outside the library, and `setDescription` comes with M3.
- **Measuring (`drawings/data`, OpenCV, off the UI isolate):**
  - a figure: the sprite's opaque pixels (alpha ≥ 128) without near-paper pixels (CIE76 distance < 12 to the
    drawing's paper colour); k-means in Lab with k = 3 (fewer for fewer distinct colours), colours below 8 % share
    dropped; brightness over all opaque pixels; `areaShare` = opaque area / drawing area, `heightShare` = box height /
    drawing height;
  - a drawing: the same colours over its ink pixels (the segmenter's ink map), brightness over the whole sheet, the
    paper colour (the median colour of the pixels outside the ink map) and `inkShare`;
  - when: in the cutter's isolate run at save (no second decode), at `addDrawing`, and by a background backfill when
    the library is first used (missing or older `measured_version`, one drawing at a time, idempotent, safe to stop).
    Saved backdrops' flat images get no metadata: they are made of figures and drawings that have it.
- **Colour words:** a fixed list of eleven keys (red, orange, yellow, green, blue, purple, pink, brown, black, grey,
  white), the nearest of a few reference colours per word in Lab; localized only for display. They are what may later
  become text metadata for the AI. Metadata holds no image data: no pixels, crops or masks.

### Hook: part descriptions (design constraint, built in M3 and M6)
A figure's movable parts (FIRST_DRAFT.md, "Figure parts and action effects") become a metadata kind: per part a
label, a region (a rough box, refined to a local mask), a pivot or anchor, a motion class and the motions it offers
with their ranges, filled by the AI scan (M3 reserves room in its JSON) or by the family. This model takes them
without a redesign:
- **A section, not a schema change:** parts become a list in the figure's `description` section (or a third section
  `parts` with its own version, if they are edited apart from the description); either is a codec version bump with a
  migration, and old rows stay valid.
- **Image data stays out of the JSON:** a part's refined mask is a file in the figure's folder, named by the part's
  label or id, like the figure's own mask; the JSON holds its rough box, pivot and motions in figure pixels.
- **Source and edits per section:** `description_source` and `editedByFamily` already let the family's corrections win
  over a later AI scan; parts can carry the same flags.
- **Addressing:** parts are addressed by figure id and label, as ADR-0013's hook for live backdrop layers expects.

Nothing of this is implemented here.

## Consequences
- M3's AI scan writes `description` through a codec version bump, not a schema change; M4 can search and use
  descriptions and colour words without touching `figures`.
- Measuring adds a short step to saving figures and adding a drawing (one ink map on a 1024 px copy, k-means on at
  most a few ten thousand sampled pixels); existing libraries are measured in the background.
- A new measuring rule raises `measuredVersion`, and the backfill re-measures everything on the next start.
- What may later leave the device as text is the colour words and the description, never image data; sending
  anything still needs `ai_access`'s consent ([ADR-0005](0005-ai-behind-adapters.md)).

## Note: description format 2 (plan ai-scan, 2026-12-16)
The AI scan raised the description section to `version: 2` as planned here (a codec bump, no schema change for the
section): a figure's what, summary, size class, tags by category (English ids and words,
[ADR-0017](0017-ai-scan.md)), colours and parts; a drawing's title, summary, tags, stage set title and setting; and
per field whether the family edited it (`editedByFamily`), so an analysis fills only the family's untouched fields.
Version 1 is read and migrated (category → kind tag, attributes → form tags, themes, style and mood into their
categories; the old flag marks all fields or none). The scan's whole answer and what it changed are kept apart in the
scan record (`drawing_analyses`, schema 9, ADR-0017 amendment).
