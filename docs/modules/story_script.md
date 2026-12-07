---
type: Module
title: story_script
description: Defines, validates and migrates the versioned story script format, the contract between story writing, editing and the theater.
tags: [module, core, contract]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
---

# story_script
**Responsibility:** Defines, validates and migrates the versioned story script format, the contract between story writing, editing and the theater.
**Owns data:** the JSON Schema per format version and the test fixtures; no runtime data.
**Public interface:** `lib/features/story_script/story_script.dart`: script model (`StoryScript`, `CastMember`, `Scene`, `FigureRef`) and `checkLimits` today; parse, serialize, validate and migrate from M1.
**Depends on:** nothing.
**Invariants:** only valid, current-version scripts leave the module; caps from Q8 (1–3 scenes, up to 4 characters plus narrator, 30–90 s); every format change bumps the version and adds a migration ([ADR-0003](../architecture/adr/0003-story-script-contract.md)).
**Internal layout:** `domain/` only (pure Dart, runs under plain tests). The schema file joins it in M1.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
