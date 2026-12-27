---
type: Decision
title: "ADR-0039: Four story audiences, one per look, with their own ids"
description: "Accepted - the story audiences become four, matching the four look presets: a new open id `little` beside `child` (the default and the fallback), `teen` and `adult`. The existing ids stay, so no setting, story or storage format changes and nothing is migrated; the looks keep their own ids and the app shell holds the one table between the two. `teen` keeps three limits (no sexual content, no gore, no slurs or hateful words; swear words are allowed) and `adult` none of its own; the word check runs for `little` and `child` only, and the soft stage is for `little` only (the owner, 2026-12-27). `ai_access/safety` owns the limits, the plain language and the play's size; `stories/playwright` owns the craft per audience. Every reader of an audience id has a defined answer for an id it does not know."
tags: [adr, ai_access, safety, audience, stories, theater, themes, robustness, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T21:00:00Z }
---

# ADR-0039: Four story audiences, one per look, with their own ids
Status: **accepted** 2026-12-27 (the owner approved revision 3 of plan story-audiences: "yes" to the slurs line "and then merge the audiences plan"); proposed the same day with plan [story-audiences](../../plans/m5-single-story-audiences.md) (the owner on the proposal, 2026-12-27: "yes, write the audiences plan as
proposed"; on its first revision the same day: "no limits for adults. tiny ones okay as proposed. für große: only
limits are no sexuality and no gore. Romance/ love / limited violence etc. is okay.", on the soft stage "only
for the youngest", and "yes" to keeping slurs and hateful words out for teens while allowing swear words). Designed with `isaqb-software-architect` in planning mode; findings A1 to A7 in the plan. Under
[ADR-0016](0016-ai-access-gate.md) (the gateway puts the audience's preamble first),
[ADR-0026](0026-robustness-and-extensibility.md) (open ids) and [ADR-0031](0031-themes-module.md) (the look and
the story audience are two settings; amended with this decision).

## Context
The AI writes under one of three audiences (`child`, `teen`, `adult`; plan audience-setting): the parent's setting
`ai_access.audience`, and since storage format v5 the field `audience` of every story. Four readers interpret the
id: the gateway (which preamble), the word check (which words), the stage (which limits) and the story chip. The
app's look has four presets (`little`, `kids`, `teens`, `grown`; design system §2).

The owner, 2026-12-27: the stories should match the four looks. The little ones need simpler language, less
complex content and shorter stories, and laugh about movement and sounds. Teens get everything but sexual
content, gore and slurs; grown-ups have no limits of their own.

Drivers: no family's stories or settings may break or change their meaning; an older app version must treat a new
id safely; the look must never widen what the AI may write (ADR-0031, T3); a story's rules must have one owner.

## Options
1. **Rename the audiences to the looks' ids** (`little`, `kids`, `teens`, `grown`), with aliases for the old ones.
   One vocabulary. But the field is persisted: a storage format bump with a migration, aliases kept for good, and
   an older app version reads a renamed `teens` story as unknown and plays it within the young children's limits.
   It also makes `ai_access` and `stories` follow a vocabulary `themes` owns. Rejected.
2. **Add `little`, keep the three ids, join the two vocabularies in the app shell** (chosen).
3. **Three audiences, with "little ones" as a writing style inside `child`.** No new id. But then the gateway
   cannot apply stricter limits or plainer language to a scan's names and descriptions, a story does not say whom
   it was written for, and the setting does not match the looks. Rejected.
4. **Merge `adult` into `teen`.** Three audiences again, against the four looks; a family on the grown-ups' look
   would find no matching choice, and the owner wants no limits for grown-ups. Rejected.

## Decision
- **Four known audiences**, in this order: `little`, `child`, `teen`, `adult`. `AiAudience` (`ai_access/safety`)
  and `StoryAudience` (`stories/library`) stay two open ids with the same values; `stories/writing` maps one to
  the other as before.
- **`child` stays the default and the fallback.** An unset, unreadable or unknown setting writes under `child`.
- **Nothing is migrated.** The ids `child`, `teen` and `adult` keep their spelling; a new known value of an open
  id is not a format change. No storage format version, no schema pattern and no stored setting changes.
- **What each audience means:**

  | Id | Preamble | Word check blocks | Stage |
  | --- | --- | --- | --- |
  | `little` | its own: words a three-year-old knows, no danger, no villain, nothing frightening, under a minute | mild and strong | soft (the young children's limits) |
  | `child` | the child preamble | mild and strong | as written |
  | `teen` | three limits: no sexual content, no gore, no slurs or hateful words against groups of people; romance, love, limited violence and everyday swear words are fine | nothing (the lists' `strong` level holds swear words and slurs together, so slurs are kept out by the preamble) | as written |
  | `adult` | free in tone and theme within the provider's policies, as before | nothing | as written |

  The rules on pictures, personal data and real people are in all four. The word lists keep their two levels;
  no known audience uses the difference any more.
- **An id a reader does not know** (a newer version's, or `little` on an older version): the gateway writes under
  `child`; the word check blocks mild and strong words; the stage plays within the young children's limits (the
  soft stage, although `child` itself plays as written: an unknown id fails closed); the chip says "Unknown
  audience"; the id is kept and stored.
- **Two vocabularies, one table.** The looks keep their ids. Neither `themes` nor `ai_access` knows the other; the
  app shell holds the table (`little` ↔ `little`, `kids` ↔ `child`, `teens` ↔ `teen`, `grown` ↔ `adult`) and
  offers in both directions: the matching look after the audience was changed, and the matching audience after a
  look was picked. It offers and never switches by itself; accepting an audience asks the parent gate unless the
  family is already behind it.
- **Ownership.** `ai_access/safety` owns what may be written for an audience, how plain the language is and, for
  `little`, the play's size: rules that hold for every answer and every writer. `stories/playwright` owns how a
  story for an audience is built (the audience cards of ADR-0038). A length is asked for, never enforced: a longer
  story is kept.

## Consequences
- Stored stories and settings load as before. What changes in behaviour: a `teen` request is no longer word-checked
  and has three limits; a `child` story plays on the normal stage. Nothing was released before this decision, so no
  behaviour is kept for existing stories.
- The shell's table is the only place that names both vocabularies; it is built by plan
  [look-setting](../../plans/m5-themes-design-5-look-setting.md).
- A fifth audience later is a constant, a preamble and four `switch` cases; the tests of each reader list every
  known id, so a forgotten one fails.
- The store texts, the website and the legal pages name four audiences (plan story-audiences).
- The story-quality rounds measure all four audiences; the safety reading of a grown-ups' story covers only the
  rules on personal data and real people.
