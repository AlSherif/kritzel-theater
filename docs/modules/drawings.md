---
type: Module
title: drawings
description: Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
tags: [module, core, extraction]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T12:00:00Z }
---

# drawings
**Responsibility:** Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
**Owns data:** `drawings.sqlite` (drawings, figures: kind, name, facing, bounding box) and `<app documents>/drawings/` (cropped drawings, sprite PNGs, masks) ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/drawings/drawings.dart`: scan and review screens, figure lookup by `FigureRef`, sprite bytes, cropped drawing bytes by `DrawingRef` (for image backdrops), figure import for `.story` bundles, delete all, from M2.
**Depends on:** `ai_access` (naming figures, through its own `FigureNamer` port); device camera and photo picker.
**Invariants:** masks always come from on-device CV, never from the LLM; only the cropped paper area is sent for naming, never the raw photo (Q7); the family can edit every name and kind.
**Internal layout:** `domain/` candidates, merge/split and mask rules, ports `Segmenter` and `FigureNamer`; `data/` opencv_dart segmenter, AI namer on top of `ai_access`, drift and files; `presentation/` camera, paper crop, review and mask editor.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
