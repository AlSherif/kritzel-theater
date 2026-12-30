---
type: Decision
title: "ADR-0035: 'Everyone plays' and figures left out are part of what the family asked"
description: "Accepted with story storage format v7 - a story's brief records whether every chosen figure must be on stage (everyonePlays) and which figures of the picture or stage set the family left out (leftOut), so 'Write again', a change round and a translation's source work from the same wish; the writer's request carries the rule, and the writing part checks the answer and repairs once. The owner chose story storage format v7 with the two optional keys and a v6 → v7 migration that adds nothing (2026-12-26); v7 is taken by this decision, so any later bump is v8. Built 2026-12-30 without the migration, by the owner's rule of that day: no migrations until the public release."
tags: [adr, stories, writing, brief, format, one-tap, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
---

# ADR-0035: "Everyone plays" and figures left out are part of what the family asked
Status: **accepted** 2026-12-26 by the owner with revision 2 of the batch "Themes & design" ("7. till 8. as
recommended" to the question "format: (a) story format v7, recommended; (b) no bump; (c) don't save"): **option (a),
story storage format v7**. Proposed 2026-12-25 (usability round 5, question A5; the owner's answers 2 and 8 of the
same day settle the behaviour). The format question was the owner's (`CLAUDE.md`, "Stop and ask": a persisted
schema). Checked with `isaqb-software-architect` in planning mode. Built by
plan [one-tap-from-anywhere](../../plans/m5-themes-design-8-one-tap-from-anywhere.md). Under
[ADR-0003](0003-story-model-first.md), [ADR-0022](0022-story-script-format-v2.md) and
[ADR-0026](0026-robustness-and-extensibility.md).

**Format number:** v7 is taken by this decision (plan one-tap-from-anywhere). No other open or merged work has
claimed it (checked 2026-12-26: `main` is at v6; the batch "Lights & stage", PR #216, keeps v6 and names a
scene-level field for the key light's side only as a possible later bump). Any later bump of the story storage format
is **v8**.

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
3. **The format (owner decision, 2026-12-26: v7).**
   - **Chosen: storage format v7.** The brief gains the optional keys `everyonePlays` and `leftOut`; JSON
     Schema `story.v7.schema.json`, fixtures, and a v6 → v7 migration that changes nothing else (an old story reads
     as "not asked", empty). It follows the hard rule as written ("any change to the persisted storage format: bump
     its version"); the cost is one schema file, fixtures and a migration test.
   - **Rejected alternative: no bump.** v6 readers already keep unknown brief keys (`extras`, ADR-0026), so an older app
     loses nothing. Cheaper, but a typed field would exist without a version that names it, which the hard rule
     does not allow without the owner's word.
   - **Rejected: not stored.** The switch is not stored; "Write again" uses the switch's current position. Then a story
     cannot say what was asked.
4. The LLM format is the writer's own serializer and changes with the request text; no version of its own.

## Consequences
- Every reader and writer of the story format, the schema folder and the fixtures change in one plan
  (one-tap-from-anywhere); `.story` files of v6 and older load through the migration; the fixture that stands for a
  newer, unknown version moves to v8.
- The one-tap screens and the builder share one rule and one check; the switch is remembered per way like the
  library switch.
- A story written before shows no claim about who had to play.

## Amendment: built, without a migration (2026-12-30, plan [one-tap-from-anywhere](../../plans/m5-themes-design-8-one-tap-from-anywhere.md))
Built as decided, with one change the owner made on 2026-12-30 for every persisted format (`CLAUDE.md`, hard rules:
"Dont waste work on migration etc. Outdated stories can also just be thrown away."): until the public release a
format bump carries **no migration and no reader for older versions**.
1. Story storage format **v7** has its version, the schema `story.v7.schema.json` and the fixtures
   `test/fixtures/stories/v7/` (the "newer version" fixtures are v8). The v6 → v7 migration of Decision 3 was not
   written; the migrations v1 → v6, the schemas v1 to v6 and their fixtures went with it.
2. A document of an older version is not read: the codec reports `olderVersion`, the library lists the story as
   outdated ("From an older app version. It can't be opened any more."), never opens or plays it, and lets the
   family delete it. The sample stories, the test stories and the recorded answers were rebuilt in v7 (sample pack
   4, so installed samples are replaced).
3. The rule's functions are `requiredCast`, `beyondRequiredCast`, `castMissing`, `missingCast` and
   `everyonePlaysRepair` in `stories/writing/domain/required_cast.dart`; the one repair is `WriteStory`'s, which
   keeps the repaired story only when fewer figures are missing in it. A figure still missing is named in the review
   with "Write again". The switch is remembered per way (`stories.createStory.everyonePlays.<way>`).
4. From the public release on the consequence "`.story` files of older versions load through the migration" holds
   again for every later bump.
