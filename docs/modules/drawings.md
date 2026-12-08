---
type: Module
title: drawings
description: Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
tags: [module, core, extraction]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T16:00:00Z }
---

# drawings
**Responsibility:** Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
**Owns data:** `drawings.sqlite` (drift, schema v1: drawings, figures with kind, name, can-speak, facing and box, scenery layouts) and `<app documents>/drawings/` (cropped drawings, thumbnails, sprite PNGs, masks) ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/drawings/drawings.dart`: the `DrawingLibrary` port (drawings, figures, scenery layouts, bytes, deletes, a `changes` stream) reached through `drawingLibraryProvider` (Riverpod); the domain types `Drawing` (`DrawingOrigin`: `Scanned`, `WithoutActors`), `Figure`, `FigureDraft`, `FigureKind` (character, prop, scenery), `FigureFacing`, `PixelBox`, `SceneryLayout`, `LayoutItem`, `LayoutFill`; the ids `DrawingId`, `FigureId`, `LayoutId` (`stories` maps them to `DrawingRef`/`FigureRef` with the same string, as `drawings` must not import `story_script`). Scan and review screens and the `.story` figure import come with later M2/M5 plans.
**Depends on:** `ai_access` (naming figures, through its own `FigureNamer` port); device camera and photo picker.
**Invariants:** masks always come from on-device CV, never from the LLM; only the cropped paper area is sent for naming, never the raw photo (Q7); the family can edit every name and kind; a scanned drawing is never overwritten, and each figure keeps its box in the drawing's pixels plus its mask, so the original setup can always be rebuilt; only characters can speak; layouts hold only props and scenery.
**Internal layout:** `domain/` ids, `Drawing`, `Figure` with the name and can-speak rules, `SceneryLayout` with its limits, the `DrawingLibrary` port (later: candidates, merge/split and mask rules, ports `Segmenter` and `FigureNamer`); `data/` `DrawingsDatabase` (drift tables, generated `drawings_database.g.dart`, committed), `DrawingFiles`, `inspectDrawing` (size and thumbnail with the engine's codecs), `row_codec.dart` (rows ↔ domain, layout JSON), `DriftDrawingLibrary` (later: opencv_dart segmenter, AI namer on top of `ai_access`); `presentation/` `drawingLibraryProvider` (later: camera, paper crop, review and mask editor).

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).

## The library
`DrawingLibrary` keeps any number of drawings, the figures cut out of them and scenery layouts, and survives app
restarts. Rules (domain): a figure name is trimmed, empty becomes null, and it is cut to 40 code points; only a
`character` can speak, a new character can speak unless told otherwise, and making a figure a prop or scenery clears
the flag (making one a character lets it speak again, like a new one); a layout has at most 24 items, each with x
(centre) and y (foot line) in 0..1 and a scale of 0.1–3.0, the conventions of `story_script`'s `BackdropItem`; ids are
128-bit random hex strings from `Random.secure()`.

`saveFigures(drawing, drafts)` replaces that drawing's figures in draft order; a draft with an id keeps that figure
(and its creation time), the others are deleted with their files. Deleting a figure, or making it a character, removes
it from every layout. Deleting a drawing deletes its figures and every `WithoutActors` drawing derived from it (with
their figures). `deleteAll()` empties the database and the folder. Every write emits on `changes`. Invalid input (an
unknown id, a box outside its drawing, a character in a layout, bytes that are not a readable JPEG) throws an `ArgumentError`.

### Data model
```mermaid
erDiagram
  DRAWINGS ||--o{ FIGURES : "cut out of"
  DRAWINGS ||--o| DRAWINGS : "WithoutActors source"
  SCENERY_LAYOUTS }o--o{ FIGURES : "items (JSON) refer to"
  DRAWINGS {
    string id PK
    int width_px
    int height_px
    string origin
    string source_id
    datetime created_at
  }
  FIGURES {
    string id PK
    string drawing_id FK
    string kind
    string name
    bool can_speak
    string facing
    int box_x
    int box_y
    int box_w
    int box_h
    datetime created_at
  }
  SCENERY_LAYOUTS {
    string id PK
    string name
    string fill_json
    string items_json
    datetime created_at
  }
```
`figures.drawing_id` and `drawings.source_id` cascade on delete (foreign keys are switched on when the database
opens). Stored strings are fixed names, not Dart identifiers: origin `scanned`/`without_actors`, kind
`character`/`prop`/`scenery`, facing `left`/`right`; times are ISO-8601 text in UTC. Figures list in save order,
drawings and layouts newest first.

Files under `<app documents>/drawings/`: `drawings/<id>.jpg` (the cropped drawing as captured, JPEG q90),
`thumbs/<id>.png` (long side 512 px, PNG because `dart:ui` has no JPEG encoder), `sprites/<id>.png` (RGBA, box size)
and `masks/<id>.png` (8-bit alpha, box size). Files are written to a unique temporary name and renamed: a new
drawing's files before its row is written, a figure save's sprites and masks only after its rows are committed (a
failed save changes no file), and files are deleted after their row is gone; so a crash leaves at most an unreferenced
or stale file, never a half one, and a row whose file is missing reads as null bytes (placeholder), never as an error. The database is opened lazily by drift's
`NativeDatabase` in a background isolate, with `PRAGMA temp_store = MEMORY` (the system temp folder may be out of reach
in the app sandbox). Schema changes bump `schemaVersion` with a drift migration; the generated code is regenerated with
`dart run build_runner build` and CI fails when it is stale.

