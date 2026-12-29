---
type: Decision
title: "ADR-0039: Four story audiences, one per look, with their own ids"
description: "Accepted - the story audiences become four, matching the four look presets: a new open id `little` beside `child` (the default and the fallback), `teen` and `adult`. The existing ids stay, so no setting, story or storage format changes and nothing is migrated; the looks keep their own ids and the app shell holds the one table between the two. `teen` keeps three limits (no sexual content, no gore, no slurs or hateful words; swear words are allowed) and `adult` none of its own; the word check blocks every listed word for `little` and `child` and, with a third word level `slur`, only the slurs for `teen`; the soft stage is for `little` only (the owner, 2026-12-27). `ai_access/safety` owns the limits, the plain language and the play's size; `stories/playwright` owns the craft per audience. Every reader of an audience id has a defined answer for an id it does not know."
tags: [adr, ai_access, safety, audience, stories, theater, themes, robustness, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-27T21:00:00Z }
---

# ADR-0039: Four story audiences, one per look, with their own ids
Status: **accepted** 2026-12-27 and **built** by plan story-audiences (branch `feat/story-audiences`, with the note "As built" below) (the owner approved revision 3 of plan story-audiences: "yes" to the slurs line "and then merge the audiences plan"); proposed the same day with plan [story-audiences](../../plans/m5-single-story-audiences.md) (the owner on the proposal, 2026-12-27: "yes, write the audiences plan as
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
  | `little` | its own: words a three-year-old knows, no danger, no villain, nothing frightening, under a minute | mild, strong and slurs | soft (the young children's limits) |
  | `child` | the child preamble | mild, strong and slurs | as written |
  | `teen` | three limits: no sexual content, no gore, no slurs or hateful words against groups of people; romance, love, limited violence and everyday swear words are fine | crude sexual words and slurs (see "As built") | as written |
  | `adult` | free in tone and theme within the provider's policies, as before | nothing | as written |

  The rules on pictures, personal data and real people are in all four. The word lists have three levels
  (`mild`, `strong`, `slur`); `little` and `child` do not use the difference, `teen` is checked for `slur` only.
- **An id a reader does not know** (a newer version's, or `little` on an older version): the gateway writes under
  `child`; the word check blocks every listed word; the stage plays within the young children's limits (the
  soft stage, although `child` itself plays as written: an unknown id fails closed); the chip says "Unknown
  audience"; the id is kept and stored.
- **Two vocabularies, one table.** The looks keep their ids. Neither `themes` nor `ai_access` knows the other; the
  app shell holds the table (`little` ↔ `little`, `kids` ↔ `child`, `teens` ↔ `teen`, `grown` ↔ `adult`) and
  offers in both directions: the matching look after the audience was changed, and the matching audience after a
  look was picked. It offers and never switches by itself; accepting an audience asks the parent gate unless the
  family is already behind it. (Changed 2026-12-29 by the owner, ADR-0031's amendment of that day: the first start
  sets the look and the story audience with one choice, `teen` and `adult` after the parent gate; the offers stay
  in the settings.)
- **Ownership.** `ai_access/safety` owns what may be written for an audience, how plain the language is and, for
  `little`, the play's size: rules that hold for every answer and every writer. `stories/playwright` owns how a
  story for an audience is built (the audience cards of ADR-0038). A length is asked for, never enforced: a longer
  story is kept.

## Consequences
- Stored stories and settings load as before. What changes in behaviour: a `teen` request is word-checked for
  slurs only and has three limits; a `child` story plays on the normal stage. Nothing was released before this decision, so no
  behaviour is kept for existing stories.
- The shell's table is the only place that names both vocabularies; it is built by plan
  [look-setting](../../plans/m5-themes-design-5-look-setting.md).
- A fifth audience later is a constant, a preamble and four `switch` cases; the tests of each reader list every
  known id, so a forgotten one fails.
- The store texts, the website and the legal pages name four audiences (plan story-audiences).
- The story-quality rounds measure all four audiences; the safety reading of a grown-ups' story covers only the
  rules on personal data and real people.

## As built (2026-12-27, plan story-audiences)
- **A third word level, `slur`.** The decision as accepted left the teens without a word check, because the lists
  marked swear words and slurs alike as `strong`, so slurs were kept out "by the preamble only". The owner's "yes"
  to keeping slurs and hateful words out for teens is better enforced by the check than by the instruction alone,
  so the plan's execution (the coordinator, under that decision) added the level the plan had named as a follow-up:
  the entries of the lists' "# Slurs" sections (`assets/ai_access/word_lists/de.txt`, `en.txt`) are `slur`;
  `WordLevel.slur` blocks for `little`, `child`, an unknown audience and `teen`, not for `adult`; `mild` and
  `strong` (rude words and swear words) block for `little`, `child` and an unknown audience only. So a teens'
  request or answer with a swear word passes, and one with a listed slur is blocked or gets the word retry, with
  the same dialogs as for the younger audiences ("This can't be sent for big kids and teens").
- **An older reader stays safe.** A version before this one reads a level it does not know as `strong` (plan
  language-check, ADR-0026), so it blocks the `slur` entries for its young children and its teens, as before. This
  version reads a missing or unknown level as `slur`, so a mistyped or future level is blocked for teens too (code
  review). The format of the list files does not change otherwise.
- **A fourth word level, `sexual`** (the owner, 2026-12-27: "2. ok"; branch `feat/story-audiences-follow-ups`).
  The `strong` level also held crude sexual words, which the check then no longer blocked for teens. They have
  their own level now: the lists' "# Sexual" sections (crude words for sex, sex work and the body, also where they
  are used as insults) are `sexual`, which blocks for `little`, `child`, an unknown audience and `teen`, not for
  `adult`, like `slur`. Everyday swear words stay `strong` and pass for teens; everyday words a sexual stem lies
  inside ("Schlamperei", "verschlampen", "nutter") are in the allow list (code review); "tits" stays blocked
  as a whole word, the birds included, until a parent marks it as fine. An older reader sees `sexual` as
  `strong` (blocked for its teens too); this version still reads a missing or unknown level as `slur`.
- **What the levels do not cover.** Sexual or hateful content written without a listed word is the preamble's to
  keep out; the story-quality rounds' safety judge reads teens' stories against the three limits.
- **A show without a story follows the family's setting** (the owner, 2026-12-27: "1. ok"; same branch). A stage
  set's play-through, "Try on stage" and the built-in sample show have no story and so no audience; the theater
  screen played them as written. Now a `TheaterScreen` without an audience asks the port `ShowAudience`
  (`showAudienceProvider` in `theater`), which the app shell wires to `ai_access`'s setting "Who are the stories
  for?" (`lib/app/stage_wiring.dart`; `theater` still does not use `ai_access`): with "For the little ones" chosen
  these shows play the soft stage. The shell hands over the id as it is stored (`AudienceRules.chosen`), so an id
  this version does not know plays soft, as a story's would; an unwired port or a setting that cannot be read
  plays soft, too (the preferences answer a failed read with `AudienceRules.unread`: the rules for kids for the
  gateway, an id no version knows for the stage; code review). A story keeps its own audience, whatever the setting says.
- **The stage's fallback in the editor.** The editor's still view plays a story that is not loaded yet within the
  little ones' limits (it used `child` as "the safe side", which now plays as written).
- **The store texts** name the choices without "For" ("Kids (the default)", "Kinder (voreingestellt)"): the store
  check rejects "for kids" as a phrase that makes children the main audience (Apple 2.3.8). The app and the website
  use the full names.
