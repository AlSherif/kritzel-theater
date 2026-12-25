---
type: Decision
title: "ADR-0035: 'Everyone plays' and figures left out are part of what the family asked"
description: "Proposed, needs the owner's decision on the format - a story's brief records whether every chosen figure must be on stage (everyonePlays) and which figures of the picture or stage set the family left out (leftOut), so 'Write again', a change round and a translation's source work from the same wish; the writer's request carries the rule, and the writing part checks the answer and repairs once. Recommended: story storage format v7 with the two optional keys and a v6 → v7 migration that adds nothing; alternative: no bump, the keys travel as optional additions."
tags: [adr, stories, writing, brief, format, one-tap, proposed, owner-decision]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
---

# ADR-0035: "Everyone plays" and figures left out are part of what the family asked
Status: **proposed** 2026-12-25 with revision 2 of the batch "Themes & design" (usability round 5, question A5; the
owner's answers 2 and 8 of the same day settle the behaviour). **The format question below is the owner's**
(`CLAUDE.md`, "Stop and ask": a persisted schema). Checked with `isaqb-software-architect` in planning mode. Built by
plan [one-tap-from-anywhere](../../plans/m5-themes-design-8-one-tap-from-anywhere.md). Under
[ADR-0003](0003-story-model-first.md), [ADR-0022](0022-story-script-format-v2.md) and
[ADR-0026](0026-robustness-and-extensibility.md).

## Context
The writer decides which figures play; the family cannot ask for all of them, and above six figures nothing says
that not all can have a role (round 5, R5-06, R5-14). The owner decided: a switch "Everyone plays", on by default
from a picture or a stage set and off in the builder; "plays" means on stage at least once, not necessarily
speaking; above six figures the screen says so before sending; a single figure can be left out by tapping it.
`StoryBrief` (format v3, extras since v4) keeps what the family asked so that "Write again" and a change round work
from it. Stored format: v6.

## Decision
1. **Both are part of the brief.** `StoryBrief.everyonePlays` (bool, default false) and `StoryBrief.leftOut`
   (figure refs, default empty). `figures` keeps its meaning (the figures the family chose).
2. **Where the rule is applied.**
   - `stories/writing` builds the request: with `everyonePlays`, the figures that must appear are the chosen figures
     that can act or move, minus `leftOut`, at most the cast limit (`ScriptLimits`, six). Above the limit the first
     six in the family's order are required and the others are offered as scenery; the screen says so before.
   - `stories/writing` checks the answer (`castMissing(script, required)`: a required figure is cast when a role
     shows it and that role is on stage in at least one scene) and uses its one domain repair for a miss; a second
     miss is kept and shown ("… is not in the story"), never dropped (the owner's rule: never drop AI output).
   - `stories/script` is not changed: a script is valid whoever plays in it. The rule is about the request.
3. **The format (owner decision).**
   - **Recommended: storage format v7.** The brief gains the optional keys `everyonePlays` and `leftOut`; JSON
     Schema `story.v7.schema.json`, fixtures, and a v6 → v7 migration that changes nothing else (an old story reads
     as "not asked", empty). It follows the hard rule as written ("any change to the persisted storage format: bump
     its version"); the cost is one schema file, fixtures and a migration test.
   - **Alternative: no bump.** v6 readers already keep unknown brief keys (`extras`, ADR-0026), so an older app
     loses nothing. Cheaper, but a typed field would exist without a version that names it, which the hard rule
     does not allow without the owner's word.
   - **If neither:** the switch is not stored; "Write again" uses the switch's current position. Then a story
     cannot say what was asked.
4. The LLM format is the writer's own serializer and changes with the request text; no version of its own.

## Consequences
- With v7: every reader and writer of the story format, the schema folder and the fixtures change in one plan;
  `.story` files of v6 and older load through the migration.
- The one-tap screens and the builder share one rule and one check; the switch is remembered per way like the
  library switch.
- A story written before shows no claim about who had to play.
