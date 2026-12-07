---
type: Module
title: stories
description: Writes, edits, keeps, shares and plays the family's stories.
tags: [module, supporting]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
---

# stories
**Responsibility:** Writes, edits, keeps, shares and plays the family's stories.
**Owns data:** `stories.sqlite` (script JSON, title, dates).
**Public interface:** `lib/features/stories/stories.dart`: story list and story screens (new story, edit, play), from M1/M4.
**Depends on:** `story_script` (validate, migrate), `drawings` (cast figures, sprites, `.story` import/export), `theater` (play), `ai` (writing, through its own `ScriptAuthor` port); on-device speech-to-text and the share sheet.
**Invariants:** a saved story always holds a valid, current-version script; the family's own lines are kept word for word and the LLM only adds staging (Q10); a failed generation gets one repair round-trip, then a clear error.
**Internal layout:** `domain/` prompt and script-mode rules, repair loop, port `ScriptAuthor`; `data/` LLM author on top of `ai`, drift, `.story` zip, speech-to-text; `presentation/` prompt screen with mic, editor, story list.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
