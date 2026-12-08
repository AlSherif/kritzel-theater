---
type: Module
title: stories
description: Writes, edits, keeps, shares and plays the family's stories; owns the Story model with its metadata and the persisted story formats.
tags: [module, supporting, story-model]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T15:00:00Z }
---

# stories
**Responsibility:** writes, edits, keeps, shares and plays the family's stories. Owns `Story`: metadata for every kind (title, dates, language, cast figures, tags for search) plus a sealed `StoryContent`, in v1 only `ScriptedStory` ([ADR-0003](../architecture/adr/0003-story-model-first.md)).
**Owns data:** `stories.sqlite` (stories and their metadata, scripts in the storage format) and `<app documents>/stories/` for attachments such as recorded lines ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/stories/stories.dart`: the Story model `Story`, `StoryId`, `StoryContent`, `ScriptedStory` (now); story list and story screens (new story, edit, play) from M4. The storage codec in `data/` is private.
**Depends on:** `story_script` (script model, validation), `drawings` (cast figures, sprites, `.story` import/export), `theater` (play), `ai_access` (only from the LLM adapter of its `ScriptAuthor` port); on-device speech-to-text and the share sheet.
**Invariants:** loading checks the format only; script rules are checked at save (the store validates before it writes) and at play (`ValidScript`), so a story saved under older limits still loads and can be repaired ([ADR-0006](../architecture/adr/0006-story-storage-format.md)); the storage format is versioned and every older version has a migration; the family's own lines are kept word for word and the LLM only adds staging (Q10); a failed generation gets one repair round-trip, then a clear error.
**Internal layout:** `domain/` `Story`, `StoryContent`, prompt and script-mode rules, repair loop, port `ScriptAuthor`; `data/` storage codec with migrations and JSON Schema per version, `.story` zip, LLM author (own LLM format, on top of `ai_access`), drift, speech-to-text; `presentation/` prompt screen with mic, editor, story list.

## Story model
`Story` (`domain/story.dart`) holds id, title, language (BCP 47), `createdAt`/`updatedAt` (UTC once stored), tags and a
sealed `StoryContent`. v1 has one kind, `ScriptedStory`, holding a raw `StoryScript` (not a `ValidScript`, see
ADR-0006). `Story.figures` is derived from the content: cast figures in cast order, then per scene the canvas items of
its backdrop and of its travel tile, each figure once.

## Storage format v1
Codec: `data/story_storage_codec.dart` (`encodeStory`, `decodeStory`, `StoryFormatException`). Schema:
[`story.v1.schema.json`](../../lib/features/stories/data/schema/story.v1.schema.json); fixtures in
`test/fixtures/stories/v1/` (good and bad). Rules ([ADR-0006](../architecture/adr/0006-story-storage-format.md)):
- Envelope `{"format": "kritzel-theater.story", "version": 1, "story": {…}}`; the story has `id`, `title`,
  `language`, `createdAt`, `updatedAt`, `tags`, `content` (`{"type": "scripted", "script": {"cast", "scenes"}}`).
- Every key is written and required, nullable ones as `null` (`scene.travel`, `say.recording`); unknown keys are
  rejected; no defaults are filled in on read.
- Durations are integer milliseconds (`durationMs`), counts integers, colors `#AARRGGBB`, dates ISO 8601 UTC ending in
  `Z`, facing and sides `"left" | "right"`; sealed types carry a `"type"` discriminator (speaker: `{"type":
  "narrator"}` or `{"type": "role", "role"}`).
- Decoding is structural: shape and types only. Errors are `StoryFormatException` with a problem kind (`notAStory`,
  `newerVersion`, `invalid`) and the JSON path of the first offending value; messages never contain story text.
- Older versions are upgraded by a migration step before the current mapping (none yet for v1).

```mermaid
flowchart LR
  json[("storage JSON v1")] -->|decodeStory| codec["stories/data story_storage_codec"]
  codec -->|encodeStory| json
  schema["story.v1.schema.json"] -. documents, checked in tests .- json
  codec --> story["Story + ScriptedStory (stories/domain)"]
  story --> script["StoryScript (story_script)"]
  script -->|"validateScript, at save and play"| valid["ValidScript"]
  valid --> theater["theater (later task)"]
```

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
