---
type: Module
title: story_script
description: Defines the story script model (cast, scenes, timeline steps, media references) and validates scripts, as pure Dart without any wire format.
tags: [module, core, story-model]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T19:30:00Z }
---

# story_script
**Responsibility:** defines the story script model (cast, scenes, timeline steps, media references) and validates scripts. Pure Dart; knows no JSON and no format versions ([ADR-0003](../architecture/adr/0003-story-model-first.md)).
**Owns data:** none (the persisted format belongs to `stories`).
**Public interface:** `lib/features/story_script/story_script.dart`: script model (`StoryScript`, `CastMember`, `Scene`, `FigureRef`) and `checkLimits` today; sealed timeline steps, media references and full validation from M1.
**Depends on:** nothing.
**Invariants:** caps from Q8 (1–3 scenes, up to 4 characters plus narrator, 30–90 s); every role a step mentions exists in the cast; every script from any source is validated here before the theater or the editor uses it.
**Internal layout:** `domain/` only, runs under plain tests.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
