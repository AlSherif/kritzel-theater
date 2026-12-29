---
type: Decision
title: "ADR-0038: A story is written as a play first, then staged"
description: "Accepted - the writer becomes a pipeline: the app deals craft cards (definition files with open ids), a playwright plans the story and writes it as a play in plain text, an editor pass revises it, and only then the stager turns the finished play into the script format without changing a spoken word. A new part `stories/playwright` owns the cards, the plan and the play; `stories/writing` keeps the one write path and the staging; `ai_access` gets plain-text answers and a second story slot `writer`. Built only as far as round 1 of the story-quality evaluation confirms it."
tags: [adr, stories, writing, playwright, ai_access, llm, format, definitions, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
---

# ADR-0038: A story is written as a play first, then staged
Status: **accepted** 2026-12-26 with the owner's approval of the batch "Story quality" ("yes. with those changes i approve the batch as recommended";
proposed the same day; decision 2's part `stories/playwright` with the craft cards as data built 2026-12-26 by plan
craft-cards (the tones, genres and ideas, word for word), decision 5 built 2026-12-27 by plan writer-slot (plain-text
answers and the slot `writer`, its default Gemini 3.8 Flash by the owner's answer to round 1; ADR-0016's amendment of
that day), the rest not built yet; plans
[craft-cards](../../plans/m5-story-quality-3-craft-cards.md),
[writer-slot](../../plans/m5-story-quality-5-writer-slot.md),
[writer-pipeline](../../plans/m5-story-quality-6-writer-pipeline.md),
[new-cards](../../plans/m5-story-quality-7-new-cards.md),
[story-keeps-its-making](../../plans/m5-story-quality-10-story-keeps-its-making.md)).
Checked with `isaqb-software-architect` in planning mode (findings P1–P7 below). Under
[ADR-0026](0026-robustness-and-extensibility.md) (open ids, unknown values kept) and
[ADR-0028](0028-looks-are-data.md) (definitions are data); amends [ADR-0003](0003-story-model-first.md) (the LLM
format gains a staging-only version), [ADR-0016](0016-ai-access-gate.md) (plain-text answers, a second story slot) and
[ADR-0018](0018-parts-of-stories.md) (a new part of `stories`).

## Context
The owner found the app's stories "very boring" (2026-12-26). The story-quality research of the same day (a local
report; its diagnosis and proposal are summarised in FIRST_DRAFT.md, "Story quality (owner, 2026-12-26)") names as
the heaviest cause that nobody designs the story: one request writes plot, dialogue and stage directions at once.
Of about 9,800 characters of instructions one sentence is about writing; the rest is the stage grammar. Research on
story generation agrees: planning before writing improves plot (Yao et al. 2019; Huot et al. 2024), and a strict
output format lowers the quality of the thinking behind it (Tam et al. 2024).

The second cause is where the craft lives. Tones, genres and ideas are Dart constants in
`stories/writing/domain/story_modifiers.dart`, each a plot template with its twist written in; a new tone is a code
change. The owner asked for a new tone ("sarcastic") and said everything in the story creation structure may change.

`stories/writing` has 8,116 hand-written lines, past its mark of about 8,000. The gateway (`ai_access/gateway`) only
knows structured answers (`AiRequest` needs a JSON Schema) and one text slot (`AiModelSlot.story`).

The owner's answer to the question whether to rebuild (Q1, 2026-12-26): "ok", if round 1 of the evaluation confirms it.

## Options
1. **Keep one call, add a `plan` field first in the JSON** (variant B of the evaluation). Smallest change. The model
   still thinks inside the schema and next to the stage grammar; the craft text competes with 9,800 characters.
2. **Two calls: plan and play as one text, then stage** (variant C). About 14–18 s.
3. **Four steps: plan → play → edit → stage** (variant D). About 20–28 s; the best-supported remedy; the edit step
   is the first to drop.
4. **A new top-level module for story craft.** Rejected: the cards and the play have no user or data of their own
   outside `stories`; a part is enough.

## Decision
1. **The pipeline.** A story is made in steps; which of them run is configuration that round 1 decides
   (variant B, C or D; this ADR is built for D and degrades to C by leaving the edit step out, and to today's single
   call by a switch that stays as the fallback):
   - *deal* (the app, no AI): the cards for this story;
   - *plan* and *play* and *edit* (plain text, the slot `writer`): the story as a play, with none of the stage grammar;
   - *stage* (JSON, the slot `story`): the finished play becomes the script; the stager may not change a spoken word;
   - *check*: today's validation and one repair, which may not touch spoken lines either.
2. **A new part `stories/playwright`** (bottom part beside `script` and `ai_wishes`; `playwright → script`). It owns:
   - the **craft cards**: tones, genres, ideas, spices, language cards, the craft core, exemplars and fact cards, as
     versioned definition files in `assets/stories/playwright/` (format `kritzel-theater.story-craft`, version 1),
     with open ids: an id the app doesn't know is kept in the brief and left out of the request, as today;
   - the **deal** (pure, with an injected random source): which cards a brief gets;
   - the **`StoryPlan`** and the **`Play`** (domain types parsed leniently from labelled plain text; a label the app
     doesn't know is kept, ADR-0026) and the checks on them (own lines kept, length band, speaking roles);
   - the port **`Playwright`** (`plan`, `write`, `edit`, `revise`) and its adapter on the gateway.
   It knows no stage set, library id, place or coordinate: `writing` hands it a `PlayCommission` (the figures as
   names, kinds and tags, the places in plain words, the family's wish and own lines, the dealt cards, the audience
   id and the language).
3. **`stories/writing` keeps the one write path and the staging.** `WriteStory` orchestrates the steps and reports
   progress per step (`Stream<WriteProgress>`: dealt, planned with the title, played with the first line, staged);
   `writing → playwright`. `maker` and `one_tap` read the cards' labels through `playwright`'s entry
   (`maker → playwright`, `one_tap → playwright`); `story_modifiers.dart` leaves `writing`.
4. **The stager takes the lines by reference** (LLM format 4, not persisted): the request lists the play's lines as
   `L1`, `L2` …, and the answer's narration and dialogue steps name a line instead of typing its text; the mapper
   fills the text in. A spoken word cannot change, and the answer is shorter. Fallback, decided by the pipeline
   plan's live check: the stager types the lines and `spokenLinesKept` checks them with one repair, if models get
   references wrong in more than 5 % of stories after the repair.
5. **`ai_access` gets plain-text answers and the slot `writer`.** `AiRequest` gains an answer kind (structured, as
   today, or text with a character cap); the gateway's consent, cost gate, word check, cut-off resend and
   `data_collection: deny` apply to both. `AiModelSlot.writer` (text in, text out; no structured-output requirement)
   stands beside `story`, which stays the stager's. `models.json` gains `writer` with its recommended list and
   efforts; a family's earlier story model choice is their writer choice until they pick one. The estimate shown
   before writing covers every step (as it already covers one tap's three sends, ADR-0016 amendment, review B7).
6. **What is stored.** The play is not stored: the script holds every spoken line, the editor may change them, and
   `playOf(script)` derives the play for a change round. Story storage format **v8** (after v7 of "Themes & design",
   [ADR-0035](0035-what-the-family-asked-everyone-plays.md)) adds, all optional: the brief's `length`, `spice` and
   `facts` (ids) and the story's `plan` (the plan's text). The migration only raises the version. It is its own
   small plan after v7 is on `main`; until then a change round on a reopened story runs without the plan.
7. **Safety is unchanged in mechanism.** The audience preamble goes before every step's instructions, as for every
   request; its wording for young children changes only by the owner's decision (Q3, plan new-cards), with the
   safety verdict of the old and new wording side by side first.

```mermaid
flowchart LR
  maker["maker, one_tap (screens)"] -->|"labels of the cards"| playwright
  maker -->|"write, change, progress"| writing
  subgraph stories
    playwright["playwright (new): cards, deal, StoryPlan, Play, Playwright port"]
    writing["writing: WriteStory, StoryRequest, the stager, LLM format 4"]
    script["script: the script model and its validation"]
    writing -->|"PlayCommission, play"| playwright
    writing --> script
    playwright --> script
  end
  playwright -->|"text requests, slot writer"| gateway["ai_access/gateway"]
  writing -->|"JSON request, slot story"| gateway
```

## Findings of the architecture check
| # | Finding | Resolution |
| --- | --- | --- |
| P1 | `writing` is past its size mark; the pipeline would add about 2,500 lines | The creative steps and the cards go into the new part; `story_modifiers.dart` (554 lines) leaves `writing`; `writing` gains the orchestration and format 4, about 600 lines. Its next mark stays about 8,000; the batch's architecture review measures it |
| P2 | `stories` would have nine parts, ten with `sharing` | At the edge of what one level holds. The batch's architecture review checks whether `maker` and `one_tap` or `script` and `ai_wishes` should be grouped; nothing is grouped now |
| P3 | `AiModelSlot` is a closed enum in `ai_access`'s public interface; a new value is an incompatible change | Accepted with the batch's approval; every exhaustive `switch` on it is in `ai_access` (`SlotRequirements`, the typical request); plan writer-slot lists them |
| P4 | Plain-text answers bypass the JSON Schema that bounded an answer | The text kind carries a character cap and the consumer's check; the word check reads the whole text; nothing is cut (owner, 2026-12-15): a text over the cap is refused, and the cap is well above what is asked for |
| P5 | The audience is `ai_access/safety`'s concept; cards have text per audience ("sarcastic") | The cards key such text by the audience's id as a plain string; `playwright`'s domain imports nothing of `ai_access`; an audience id without its own text gets the card's common text |
| P6 | The plan is AI output about the family's story | It is kept on the device only, like the brief; whether a `.story` export carries it is the sharing plan's decision; it is never logged |
| P7 | Exemplars are third-party texts in the repository | Only public-domain texts, each with author, year of death, source edition and where it was taken from, checked letter by letter; a guard test reads the list. Protected authors (Adams, Pratchett) appear only as our own notes on their devices. Decided by the owner 2026-12-26 (Q7: "okay great … but alright") |

## Consequences
- A new tone, genre, idea or spice is a file change; "sarcastic" is the first.
- A story takes 20–30 s instead of 8–10 s to write; the wait shows the title and the first line (plan
  [playbill](../../plans/m5-story-quality-9-playbill.md); owner, Q2).
- A story costs two to four requests. On the default model every variant fits Kritzel AI's budget per story
  (0.0072 USD); a dearer writer does not (the owner's question, with numbers, in plan writer-slot).
- `ai_access` can serve plain text to other consumers later (the translator stays structured).
- The single call stays in the code as the fallback until the final round confirms the pipeline; then it goes.
- The pipeline may not stage worse than today's writer: the evaluation measures stage use from round 0 on, and a
  variant whose staging signals drop by more than about 10 % is not kept without a note (plan round-1-variants,
  Decision 2a; the owner's change of 2026-12-26).
- If round 1 does not confirm a pipeline (the stop rule: the panel prefers it in at least 60 % of pairs, validity and
  safety no worse), decisions 1, 3 and 4 are withdrawn and this ADR keeps decisions 2 (the cards as data) and 5
  only as far as a text slot is still needed; the ADR is updated then.

## As built (plan writer-pipeline, 2026-12-28)
Plan [writer-pipeline](../../plans/m5-story-quality-6-writer-pipeline.md) built decisions 1 to 4 as round 1 confirmed
them ([story-quality](../../evaluations/story-quality.md), "Round 1" and "The pipeline in the app: the live check"):

- **The steps** are variant C: the plan and the play as one text answer on the slot `writer`, no edit step, then the
  stager on the slot `story`. `WriterSteps` is the configuration (`pipeline`, `planPlayEdit`, `singleCall`); the port
  `Playwright` also has `plan`, `write`, `edit` and `revise`.
- **Lines by reference (LLM format 4):** the stager's request shows the play with numbered lines, and a `say` step's
  `text` is the line's number (`L4`), not a new `line` field: the answer's schema stays the writer's, and the single
  call and the stager share the parser and the mapping. A wrong reference never blocks (the app sets it right and
  says so in the one repair); a script that does not say the play's lines in order does. The live check found no
  changed word and no reference wrong after the repair in 42 stories.
- **The play's own lines** (the family's) are checked on the play; the script is checked against the play.
- **The request is split:** the wish and the cards go to the playwright only, the stage's grammar and vocabularies
  to the stager only, each section of the stager's request with a size budget and a worst-case test.
- **The length:** `short` (the default), `full` (a choice; `ScriptLimits.maxLength` is 200 s for it) and `little`
  (every play for the little ones, [ADR-0039](0039-four-story-audiences.md)).
- **Not yet built:** nothing offers the full length (the progress is shown since plan playbill: the title and the
  first line on the wait, [stories](../../modules/stories.md#the-playbill)); the plan is not stored
  with the story (plan story-keeps-its-making, format v8), so a change round revises the play without it; a play
  the language check flags can't be shown "anyway" (the stager's request would carry its words; a follow-up in
  `TASKS.md`).
- **A story costs** about 0.0065 USD (short, no repair) on the shipped models, 0.0083 USD on average in the live
  check with its four full-length stories; a full-length story or one with a repair is above Kritzel AI's
  0.0072 USD. The wait is about 19 s for a short story and 31 to 36 s at full length.

## As built: fact cards (plan fact-cards, 2026-12-29)
Plan [fact-cards](../../plans/m5-story-quality-8-fact-cards.md) built decision 2's fact cards
([stories](../../modules/stories.md#fact-cards-plan-fact-cards), the record
[fact-cards](../../evaluations/fact-cards.md)):

- **Their own file and format,** not `cards.json`: `assets/stories/playwright/facts.json`
  (`kritzel-theater.story-facts`, version 1), 180 facts with a synonym table of subjects. Another shape, many
  entries, and a check of its own (two sources each, a record).
- **The match is pure and in `playwright`** (`matchFacts`, a seeded random source); **the deal happens in `writing`**
  when the commission is built, because the story's audience and figures meet there. One request deals the same
  facts every time; a change round gets none.
- **Only the playwright reads them:** up to two, in the wish sheet; the step card `play` forbids facts from memory.
  The stager and the single-call writer get none.
- **Not yet built:** the story does not store its facts' ids (plan story-keeps-its-making, format v8), and nothing
  shows a fact to the family (plan playbill may).
