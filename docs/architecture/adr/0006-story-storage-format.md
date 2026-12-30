---
type: Decision
title: "ADR-0006: Story storage format: explicit fields, structural decoding, rules at save and play"
description: The versioned storage format of a story writes and requires every key, rejects unknown keys and fills in no defaults; decoding checks shape and types only, a ScriptedStory holds the raw script, and script rules are checked at save and at play.
tags: [adr, contract, storage-format, story-model, stories]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T15:00:00Z }
---

# ADR-0006: Story storage format: explicit fields, structural decoding, rules at save and play
Status: accepted (approved by the owner with the plan [story-storage-format](../../plans/m1-single-story-storage-format.md),
2026-12-08). Refines [ADR-0003](0003-story-model-first.md).

## Context
ADR-0003 makes the storage format a versioned serializer in `stories/data`, with a JSON Schema per version and a
migration from every older version, and left the details open. Saved stories and `.story` files must keep loading
for years, while the script rules (`ScriptLimits`, `TimingDefaults`) are still being tuned. Files may also be written
or edited by hand, or come from another device.

Forces: a stored story must not change meaning when code changes; a broken or foreign file must fail loudly and
debuggably, never crash the app; a story saved under looser limits must stay repairable after the limits tighten;
the schema must stay simple enough to keep in step with the codec.

## Options
1. **Explicit vs defaulted fields.** Omitting keys that hold a default (e.g. a step's duration) makes files shorter,
   but a stored story then changes when the default in code is tuned, and a mistyped key silently falls back to the
   default. Writing and requiring every key keeps the stored story fixed and makes typos fail.
2. **Structural vs validating decode.** A decoder that also runs `validateScript` rejects any stored story that breaks
   a rule, including rules tightened after it was saved. A structural decoder checks only JSON shape and types and
   round-trips everything the model can hold.
3. **`StoryScript` vs `ValidScript` in `ScriptedStory`.** Holding `ValidScript` makes "a story always has a valid
   script" a type guarantee, but tightening a limit would make saved stories unloadable. Holding the raw `StoryScript`
   lets them load and be repaired; the `ValidScript` gate stays in front of the theater.

## Decision
- **Explicit fields, no defaults:** every key is written and required on read, nullable ones as `null`; the decoder
  never fills in a model default; unknown keys are rejected. Durations are integer milliseconds (`durationMs`), colors
  `#AARRGGBB`, dates ISO 8601 UTC ending in `Z`, sealed types objects with a `"type"` discriminator.
- **Envelope:** `{"format": "kritzel-theater.story", "version": <int>, "story": …}`. A foreign document, a newer
  version and a malformed story are three distinct errors (`StoryFormatException` with problem kind and JSON path,
  first error only; messages never contain story text).
- **Structural decoding:** the codec checks shape and types only; `validateScript` owns every script rule.
- **Raw script in the story:** `ScriptedStory` holds a `StoryScript`. Rules are checked **at save** (the story store
  validates before it writes) and **at play** (the theater takes only a `ValidScript`). Where ADR-0003 says input is
  validated "before the editor sees it", the editor receives the story together with its validation result.
- **Schema:** a hand-written JSON Schema per version (`stories/data/schema/story.v<n>.schema.json`, draft 2020-12),
  checked in tests with a schema validator (dev dependency) against good and bad fixtures and against the codec's
  output.

## Consequences
- Files are verbose, but readable and stable: a stored story looks the same after code defaults change.
- Any format change, even adding an optional field, is a version bump with a new schema, fixtures and a migration step.
- Loading never rejects a story for rule reasons; such a story can be opened and repaired, but not played until it
  validates.
- The validation result travels with the story to the editor, which shows the issues instead of hiding the story.
- Schema and codec are kept in step by the fixture tests, not by generation.

## Amendment: format v2 (2026-12-19, plan script-format-change)
The storage format is at version 2 ([ADR-0022](0022-story-script-format-v2.md)): `story.v2.schema.json` next to v1's
(now in `stories/library/data/schema/`), fixtures for both versions (`test/fixtures/stories/v1/`, `v2/`) and the first
migration step, v1 → v2, which fills every new key with the value that plays as v1 did. The rules above are unchanged:
every key written and required, structural decoding only, rules at save and play. A v1 document that holds something
only v2 knows is rejected at its path.

## Note: format v3 (2026-12-19, plan [script-format-v3](../../plans/m4-story-writing-4-script-format-v3.md))
Format v3 ([ADR-0022](0022-story-script-format-v2.md), amendment "v3") adds the entering size and ways in and out up
and down, the story's brief, its system marks and "based on". The rules above hold unchanged: a second migration step
v2 → v3 runs after v1 → v2 on a copy, every key is written and required (`brief` and `basedOn` as `null`), a v2
document with something only v3 knows is rejected at its path; schema `story.v3.schema.json` and fixtures
`test/fixtures/stories/v3/`. The owner's standing rule (2026-12-19): any new kind of effect, mark or tag value is its
own format bump with schema, fixtures and migration.

## Amendment: the story store (2026-12-19, plan story-store)
The store is built ([story-store](../../plans/m4-story-foundations-5-story-store.md)): `stories.sqlite` schema v3 keeps
each story as one document in the storage format (`stories.document_json` with its `format_version`) plus copies of
title, language and dates for the list, and an index of what it uses (`story_uses`, for "where used"). `save` runs
`validateScript` on the stored script and writes nothing when it fails, so the rule "checked at save" holds; a row of
a newer format is listed, never decoded into a lesser model and never overwritten. Loading still checks the format
only.

## Note: format v4 keeps unknown fields (2026-12-20, plan [chain-use-cases](../../plans/m4-one-tap-story-1-chain-use-cases.md))
From version 4 on, "unknown keys are rejected" holds only for documents of versions 1 to 3: a version 4 document keeps
an unknown key in its object's extras and writes it back ([ADR-0026](0026-robustness-and-extensibility.md),
[ADR-0022](0022-story-script-format-v2.md) amendment "v4"). The other rules stand: explicit fields, structural decoding,
the raw script in `ScriptedStory`, rules checked at save and play. The store reads a newer row as far as it understands
it and never rewrites it; an edit of it is stored as a new story based on it.

## Note: format v5, open look ids and audiences (2026-12-22, plan [script-format-v5](../../plans/m4-lighting-looks-3-script-format-v5.md))
A new look (weather, season, time of day, mood look, effect variant, wash, particle preset, light colour) or a new
audience is a value, not a format change: both are open ids, kept and stored as read ([ADR-0028](0028-looks-are-data.md),
[ADR-0026](0026-robustness-and-extensibility.md)). A new step kind, a new key or a new closed value still is a version
bump with schema, fixtures and migration ([ADR-0022](0022-story-script-format-v2.md) amendment "v5").

## Note: no migrations until the public release (2026-12-30, owner; plan [one-tap-from-anywhere](../../plans/m5-themes-design-8-one-tap-from-anywhere.md))
"Any format change is a version bump with a new schema, fixtures and a migration step" holds from the public release
on. Until then a bump still has its version, schema and fixtures, but no migration and no reader for older versions:
a reader meets an older document cleanly (it is reported as outdated and skipped, never misread, never a crash).
Format v7 is the first such bump ([ADR-0022](0022-story-script-format-v2.md), amendment "v7"); the older migrations,
schemas and fixtures are removed.
