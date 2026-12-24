---
type: Evaluation
title: "Effect words: what real writers write for light, darkness, weather and changes of light"
description: "Plan effects-round-2's measurements. T1 (2026-12-24, 0 USD, local): the words of 890 kept writer answers (eight models, mostly Muse Ember 1.1 and Haiku 5.5) counted by state words (evening, night, dark, …) and change phrases (night falls, the lights go out, …) and where they stand (an effect before the scene's first line or later, a stage wish, the narration), light and its tint words, indoor darkness, storm, shadow and gloom words, strength, place, colour and speed words. Only counts; the answers stay in the owner's local samples/eval-records/. The structure rounds (T3) and the rounds on the finished writer (T12) follow below."
tags: [evaluation, effects, lights, darkness, weather, transitions, writer, ai, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-24T08:00:00Z }
---

# Effect words: what real writers write for light, darkness, weather and changes of light

Status: T1 measured 2026-12-24 with plan [effects round 2](../plans/m4-single-effects-round-2.md) (0 USD, no
request). The structure rounds (T3) and the rounds on the finished writer (T12) are added below as they run.

## Method (T1)
The harness `test/eval/effect_words_inventory.dart` reads every kept writer answer under
`KRITZEL_EVAL_RECORDS_DIR` (the owner's local, git-ignored `samples/eval-records/`: the story spike, the story
modifiers spike and its round 2; the answers were written on the real drawings and never enter the repository), one
answer per job (the writer's first answer, no repairs), and counts keyword groups (German and English, the tables in the
harness) per model and in total; only the counts are written (`build/effect_words/effect_words.json`) and quoted here.
The dry run on two made-up records runs in every `flutter test`
(`test/eval/effect_words_inventory_test.dart`).

A word is counted where it stands: an `effect` step **before** the scene's first line, an `effect` step **later**, the
scene's **stage wish**, or a narrator line (**narration**). A state word inside a change phrase ("night falls") counts
only with the change. "Night playing" means an earlier effect of the story made it night (a night or dark word, or a
change to night) and no day, morning or change to light came since.

The answers asked for effects from a closed menu (sparkle, night, day, light, rain, wind, clouds, snow, and later thunder
and rainbow), so effect texts hold few words beyond the menu's; the stage wishes and the narration show what the writers
wanted beyond it. Counts of missing things are lower bounds.

## Counts (T1)
**Answers:** 890 (story spike 179, modifiers 522, modifiers round 2 189), 1,773 scenes; Muse Ember 1.1 low 395, Haiku
5.5 low 393, six other models 102.

**States before the first line dominate (Decision 8).**

| Word | Effect before the first line | Effect later | Stage wish | Narration |
| --- | --- | --- | --- | --- |
| night (no change verb) | 135 | 50 | 18 | 41 |
| day | 222 | 22 | 5 | 155 |
| evening | 0 (not in the menu) | 0 | 26 | 36 |
| morning | 0 | 0 | 6 | 30 |
| dark | 1 | 1 | 14 | 26 |
| moonlight | 0 | 0 | 20 | 8 |
| stars | 0 | 0 | 18 | 6 |
| dim | 0 | 0 | 4 | 2 |

**Change phrases are rare and stand later in the scene.**

| Phrase | Effect before the first line | Effect later | Stage wish | Narration |
| --- | --- | --- | --- | --- |
| night falls | 1 | 18 | 3 | 6 |
| gets dark | 0 | 0 | 9 | 8 |
| evening comes | 0 | 0 | 3 | 2 |
| sun sets | 0 | 0 | 3 | 0 |
| gets light | 0 | 0 | 4 | 3 |
| lights out | 0 | 2 | 3 | 0 |
| lights on | 0 | 0 | 19 | 0 |

So a night or day written before the first line is a steady state of the scene (135 and 222), a night later in the
scene is a change (50 plain plus 18 "night falls"), and "evening" is written as a state (62 times without a change
verb, 8 inside one). This confirms the plan's defaults: a state id before the first line sets the scene's look, later
it is a look step; change verbs make a `transition:` effect.

**Light and its tint.** 71 light effects (14 before the first line, 57 later; 21 with a night playing), 71 of them
without a tint word. Tints where writers named one (stage wishes / narration): warm 78 / 13, golden 28 / 3, red 9 / 4,
yellow 9 / 1, colourful 9 / 0, pink 3 / 1, cold 2 / 0, blue 1, orange 1, silver 1. Light is wished far more often than
written (221 stage wishes with light words; 23 of them with a night playing). Writers rarely name a tint unasked, so the
tint rules matter (Decision 7); round 1 measures whether they give one when the menu asks.

**Indoor darkness:** 20 texts with a dark word and a room, cellar, cave or the like (10 stage wishes, 10 narration),
none as an effect (the menu had no word for it).

**Storms:** thunder 16 (2 effects, 2 stage wishes, 12 narration), never with lightning, hail, blizzard, gale or a
downpour word; storm texts with thunder name clouds (5), wind (3) or rain (1). No writer used storm, gale, hail,
blizzard, downpour or cloudburst; the storm aliases stay as planned and are checked by the rounds' storm prompts.

**Shadows:** 21 (10 stage wishes, 11 narration), all with the plain word shadow / Schatten; no silhouette or looming.

**Gloom:** flicker 15 (2 stage wishes, 13 narration), eerie 6, sad 7, gloomy 2; nothing sinister or harsh.

**Strength, place, colour and speed in effect texts:** almost none (strong 1, soft 2, around a figure 1, no speed word):
the menu took words, so values came from the step's fields or were lost. Settings words are a round 1 question.

**Scene changes:** curtain 574, fade 519, cut 378, pan 302. 246 of 883 next scenes open with a state word (day 122+,
night 85+, evening 19, morning 4); the answers had no `day` or `sunset` cover colour (both are new), so the cover-colour
inference (Decision 8) cannot be measured on them: it is measured in round 1.

**Kept defaults (T1):** the alias tables, the steady-vs-change word lists and the light tint rules stay as the plan
lists them; nothing in the counts contradicts them.
