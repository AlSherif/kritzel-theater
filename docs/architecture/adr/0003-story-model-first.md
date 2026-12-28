---
type: Decision
title: "ADR-0003: Story model first, serializers as adapters"
description: The story is a Dart domain model (Story with metadata and a sealed StoryContent; the script model in story_script), and every JSON format is a serializer at the edge, with a versioned storage format owned by stories.
tags: [adr, contract, story-script, story-model]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T19:30:00Z }
---

# ADR-0003: Story model first, serializers as adapters
Status: accepted (approved by the owner, 2026-12-07; rewritten after discussion, replacing the first "schema-first" draft)

## Context
A story script is written by an LLM, written or edited by the family, performed by the theater, saved by `stories` and
shared between devices as `.story` files (FIRST_DRAFT.md, decision 3). More kinds of story are likely: a recorded
narrator instead of TTS, video rendered per scene, audio only, an uploaded video without any script. All of them need
metadata for the library and search. v1 has one kind: the puppet show (Q1); video is parked.

Forces: the theater must never crash on bad input; saved stories and shared files must keep working after format
changes; the LLM needs a JSON Schema for structured output; a new kind of story must not force a redesign.

## Options
1. **Schema-first** (first draft): a hand-written JSON Schema is the source of truth. Ties the domain to one wire
   format and to what JSON Schema can express; the LLM format and the storage format become the same thing.
2. **Polymorphic story interface:** an abstract `Story` with one implementation per kind, each with its own
   serializers. Open for new kinds, but the common interface is thin (title, cast, "play"), playing pulls rendering into
   the domain, and editor, library, sharing and repair would each have to handle kinds they don't understand.
3. **Model first, sealed content, serializers at the edges:** Dart domain types are the source of truth; what varies
   between kinds is a closed (sealed) set extended deliberately; recorded audio and rendered video are attachments, not
   new story types; JSON formats are adapters.

## Decision
Option 3.
- **`story_script` (pure Dart, domain only)** owns the script model: cast (roles referring to figures by `FigureRef`),
  scenes, timeline steps as a sealed class hierarchy (`say`, `move`, `enter`, ...), and media references for attachments.
  It also owns the validation rules (caps from Q8, references to existing roles). It knows no JSON and no versions.
- **`stories` owns `Story`:** metadata for every kind (id, title, dates, language, cast figures, tags for search) plus
  `content`, a sealed `StoryContent`. v1 has one case, `ScriptedStory` (holding a script). Further cases such as
  `UploadedVideo` are added when they become real, each as an explicit decision; `switch` over `StoryContent` is
  exhaustive, so the compiler shows every place that must handle a new kind.
- **Attachments, not kinds:** a recorded line (audio) or a rendered scene (video) is a media reference on the step or
  scene; files are owned by `stories`. The theater gets extension points instead: voice sources (TTS, recorded audio)
  and, later, renderers (stage, video, audio only).
- **Serializers are adapters in `stories/data`:**
  - the *storage format* (stories database and `.story` bundles): versioned JSON with a migration from every older
    version; a JSON Schema per version documents it and is the reference for fixture tests;
  - the *LLM format*: its own, simpler schema inside the LLM `ScriptAuthor` adapter (no file paths, ids filled in after),
    mapped into the model.
- **One gate for every source:** whatever the source (LLM, editor, import, old version), input is decoded into the
  model and validated by `story_script` before the theater or the editor sees it.

## Consequences
- The domain doesn't depend on a wire format; the LLM format can change (or differ per model) without touching storage.
- New ways to perform a story (recorded narrator, video per scene, audio only) extend the theater, not the model.
- A story kind without a script (an uploaded video) is a new `StoryContent` case with the same metadata, so the library
  and search keep working.
- Two formats to maintain (storage, LLM) plus migrations for the storage format; the storage schema is checked by
  fixtures, not generated.
- Sealed classes make adding a kind a compile-time checklist: deliberate, but it touches every `switch`.
- Implementation details (ids for steps and scenes, how attachments are referenced, where the caps apply) are settled
  and adjusted during development; this ADR fixes only the direction.

## Amendment (2026-12-19, [ADR-0023](0023-theater-performs-stories-keep-formats.md))
The script model and its validation moved from the module `story_script` into the part `script` of `stories`
(`lib/features/stories/script/`, domain only, re-exported whole by `stories.dart`), built by plan [theater-performance](../../plans/m4-story-writing-2-theater-performance.md). `stories` owns
every story format: the script model, `Story` with `StoryContent`, the storage and the LLM formats. The theater reads
the script through `stories.dart` and still plays only a `ValidScript`; editors validate through the same part. The
types, the rules and the stored format are unchanged.

## Note (2026-12-28, [ADR-0038](0038-a-story-is-a-play-first.md))
The LLM format is version 4 since plan [writer-pipeline](../../plans/m5-story-quality-6-writer-pipeline.md): the
answer's schema is version 3's, and a `say` step's `text` may name a line of the play the request shows by its
number (`L4`); the adapter fills in the words before the answer is mapped into the model. The storage format is
untouched (v6), and a script still holds every spoken word. The play itself is a second, plain-text format of the
part `playwright` (a title, lines under their speakers, stage business in brackets); it is never stored.
