---
type: Module
title: stories
description: Writes, edits, keeps, shares and plays the family's stories; owns the Story model with its metadata and the persisted story formats.
tags: [module, supporting, story-model]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T19:30:00Z }
---

# stories
**Responsibility:** writes, edits, keeps, shares and plays the family's stories. Owns `Story`: metadata for every kind (title, dates, language, cast figures, tags for search) plus a sealed `StoryContent`, in v1 only `ScriptedStory` ([ADR-0003](../architecture/adr/0003-story-model-first.md)).
**Owns data:** `stories.sqlite` (stories and their metadata, scripts in the storage format) and `<app documents>/stories/` for attachments such as recorded lines ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/stories/stories.dart`: story list and story screens (new story, edit, play), from M1/M4.
**Depends on:** `story_script` (script model, validation), `drawings` (cast figures, sprites, `.story` import/export), `theater` (play), `ai_access` (only from the LLM adapter of its `ScriptAuthor` port); on-device speech-to-text and the share sheet.
**Invariants:** a saved story always holds a validated script; the storage format is versioned and every older version has a migration; the family's own lines are kept word for word and the LLM only adds staging (Q10); a failed generation gets one repair round-trip, then a clear error.
**Internal layout:** `domain/` `Story`, `StoryContent`, prompt and script-mode rules, repair loop, port `ScriptAuthor`; `data/` storage codec with migrations and JSON Schema per version, `.story` zip, LLM author (own LLM format, on top of `ai_access`), drift, speech-to-text; `presentation/` prompt screen with mic, editor, story list.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
