---
type: Evaluation
title: "Effect words: what real writers write for light, darkness, weather and changes of light"
description: "Plan effects-round-2's measurements. T1 (2026-12-24, 0 USD, local): the words of 890 kept writer answers (eight models, mostly Muse Ember 1.1 and Haiku 5.5) counted by state words (evening, night, dark, …) and change phrases (night falls, the lights go out, …) and where they stand (an effect before the scene's first line or later, a stage wish, the narration), light and its tint words, indoor darkness, storm, shadow and gloom words, strength, place, colour and speed words. Only counts; the answers stay in the owner's local samples/eval-records/. T3 (2026-12-24, 0.29 USD): four effect-menu structures tested with both story models on the real drawings and three made-up ones (128 stories), then the chosen one adjusted and retested (32 stories); counts only. T12 (2026-12-24, 0.24 USD): rounds 3 and 4 on the finished writer, 30 jobs × both models each; both write the full menu ids (no unknown category in 220 effects), one adjustment between them; counts only. Plan shadows (2026-12-24): T6 counts how the default cast shadows show on the sample pack, the test stories and rounds 3 and 4 (0 USD); T9 three shadow rounds on job set JS16 with both models (0.150 USD), one miss left (Muse 2 shadow stage wishes); counts only. Plan writer-lights (2026-12-28, 0.14 USD): the words of the lights check, two rounds of 16 stories on three models with the new times, light sources, shapes and settings offered; counts only."
tags: [evaluation, effects, lights, darkness, weather, transitions, writer, ai, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-24T08:00:00Z }
---

# Effect words: what real writers write for light, darkness, weather and changes of light

Status: T1 measured 2026-12-24 with plan [effects round 2](../plans/m4-single-effects-round-2.md) (0 USD, no
request); the structure rounds (T3) on 2026-12-24 (0.29 USD with the pilot). The rounds on the finished writer (T12)
on 2026-12-24 (0.24 USD): [Rounds 3 and 4](#rounds-3-and-4-t12). Plan [shadows](../plans/m4-single-shadows.md) on 2026-12-24: [Shadows](#shadows-plan-shadows-t6) (0 USD) and [Shadow rounds](#shadow-rounds-plan-shadows-t9) (0.150 USD).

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

## Structure rounds (T3)
**Method.** The harness `test/eval/effect_structure_eval.dart` runs the app's writer (the `story` models Muse Ember 1.1
low and Haiku 5.5 low, text-only requests with `provider.data_collection: "deny"`) with its effect lines rewritten to
one arm's menu, on 16 jobs (J16): four without a prompt and nine prompts on the owner's real drawings (local,
`samples/real-set/`), three weather prompts on made-up drawings. Each prompt carries labels of what it asks (steady or
change, tint, darkness, storm kind, a mood that is not cuddly). The answers are read with the draft vocabulary
(`test/eval/fixtures/effect_structure/vocabulary.json`, T7's input) through the app's own `resolveEffect`. Raw answers
stay in the local `../kritzel-theater-evaldata/effects-round-2/`; only counts are here.

**Round 1** (2026-12-24, 128 stories, 0.229 USD; pilot 8 stories, 0.013 USD). Arms: *S1* flat ids (`weather:rainstorm`)
with settings as words, *S2* hierarchical ids (`weather:storm:rain`) with settings as words, *S3* hierarchical ids with
settings as `name:value`, *S2u* S2 without the request's marked light sources.

| Arm | Effects | Well-formed | Exact or trimmed | Unknown category | Steady/change right | Tint right | Not-cuddly mood present |
| --- | --- | --- | --- | --- | --- | --- | --- |
| S1 | 62 | 100 % | 83.9 % | 0 | 75 % | 83 % | 100 % |
| S2 | 62 | 98.4 % | 98.4 % | 0 | 67 % | 100 % | 92 % |
| S3 | 55 | 100 % | 100 % | 0 | 75 % | 83 % | 100 % |
| S2u | 68 | 100 % | 100 % | 0 | 67 % | 83 % | 92 % |

(Both models pooled; steady/change and tint are asked in 6 and 3 jobs per model; tint counted by family as in round 2,
by the exact word every arm had 67 %. Valid after repair 100 % and light used
where darkness was asked 0 % in every arm; every storm prompt got its storm kind.)

**Choice: S2**, hierarchical ids with settings as plain words. S3 is only 1.6 points ahead (the rule asked for more than
5), S1 is 14.5 points behind. **Marked light sources stay in the request:** S2u resolves as well, but where the drawing
had a marked lamp S2 named it as the request does (`lightsource:lamp 1`) while S2u named figures that are no marked
light (a screen, a girl): the source is less often right without the marks.

**What round 1 missed and what changed for round 2:** "night falls" written as `transition:sunset` and an evening
scene as a night look (the states and changes wording now says which id each phrase takes and where it stands); a
moonlight tint written "silver" for an asked "cold" (counted by tint family from round 2: silver, blue and white count
for cold, golden, orange and yellow for warm; the menu asks for the tint the story names); tail words `1`
(`lightsource:lamp 1`: the resolver now reads a number after a source as its place), `pink` (magic effects now all
take a tint) and `forked` (thunder takes the lightning variants as details).

**Round 2** (2026-12-24, S2 adjusted, 32 stories, 0.060 USD):

| Model | Effects | Well-formed | Exact or trimmed | Unknown category | Steady/change right | Tint right | Light for darkness | Not-cuddly present | Valid after repair |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Muse Ember 1.1 | 43 | 100 % | 100 % | 0 | 83 % | 100 % | 0 % | 100 % | 100 % |
| Haiku 5.5 | 19 | 100 % | 100 % | 0 | 83 % | 100 % | 0 % | 100 % | 100 % |

Every threshold of the plan is met (well-formed ≥ 95 %, exact or trimmed ≥ 85 %, unknown category ≤ 2 %, steady/change
≥ 80 %, tint ≥ 80 %, light for darkness ≤ 5 %, not-cuddly ≥ 80 %, valid ≥ 98 %); the reserve run is not needed. The
adjusted draft vocabulary is T7's input for `effects.json`.

**Cover colours.** The arms rewrote only the effect lines, so no answer could use the new `day` and `sunset` cover
colours: the cover-colour inference (Decision 8) is measured in round 3 on the finished writer, whose menu offers them.

## Rounds 3 and 4 (T12)
**Method.** The finished app writer (LLM format 3, the compact effect menu from the shipped `effects.json`, arm `app`
of the harness: no rewrites) on 30 jobs (J30 = J16 plus two real photos without a prompt and twelve prompts: a
campfire, a cold lamp, a party, a sunrise, a cave, a sunset with noises, a gale, hail, fog and leaves, a red sky, a
ghost's shadow and a shadow play; 24 on the local real set, 6 on made-up drawings; 6 not cuddly), both story models,
text only with `provider.data_collection: "deny"`. Scored by the answers (as in T3, now with the shipped vocabulary)
and by what the app's mapper stored (`scoreWrittenStories`: the decoded v6 script). Raw answers and scripts stay in the
local evaldata folder.

**Round 3** (60 stories, 0.117 USD) and **round 4** (60 stories, 0.119 USD), per model (Haiku 5.5 low / Muse Ember 1.1
low):

| Round | Effects | Well-formed | Exact or trimmed | Unknown category | Steady/change right | Tint right | Light for darkness | Not-cuddly present | Storm right | Valid after repair | Unread tails |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3 | 49 / 52 | 98.0 / 98.1 % | 93.9 / 96.2 % | 0 / 0 | 70 / 60 % | 85.7 / 100 % | 0 / 0 % | 91.7 / 100 % | 66.7 / 83.3 % | 100 / 100 % | 4 / 10 |
| 4 | 48 / 52 | 97.9 / 100 % | 95.8 / 100 % | 0 / 0 | 70 / 90 % | 85.7 / 85.7 % | 0 / 0 % | 83.3 / 91.7 % | 83.3 / 66.7 % | 100 / 100 % | 3 / 1 |

(Steady/change asked in 10 jobs per model, tint in 7, storms in 6, not cuddly in 12. Pooled steady/change: 65 % in
round 3, 80 % in round 4.)

**The full ids from the compact menu: yes.** Both models write the menu's hierarchical ids as they stand (depth 2 or 3;
round 4: 46 of 48 and 49 of 52 exact, the rest one alias, one category default and three trimmed details), no unknown
category in 220 effects; one repaired category in round 3 (`storm:snow`). The mapper stored 2.6 / 0 % of the effect
steps by their category's default; every light kept a tint (given or derived) and Muse named a source for every light.
The request's input stayed at 7,299 characters on average (at most 8,965 of the writer's 12,000).

**Round 4's one adjustment** (from round 3's two misses, both on our side): the "States and changes" rule says a change
of light while the story goes on is one transition inside the scene at its line, not a new scene with the other time,
and candlelight is evening; and the resolver reads a setting's name written before its value (`tint orange`,
`source moon`) as `name:value`. Result: Muse's steady/change 60 → 90 % and its unread tails 10 → 1; Haiku's stayed at
70 % (it lights a red cellar as a night and puts it out with `transition:lights-out`, and starts a sunrise scene already
in the sunrise look), its unread tails 4 → 3.

**Below the plan's lines after round 4:** Haiku's steady/change (70 %, pooled 80 %) and the storms (Haiku 83.3, Muse
66.7 %: the labels are strict; a thunderstorm written as `weather:storm:rain` plus `weather:thunder` and a gale as
`weather:wind strong` count as misses though they play sensibly). The four rounds are used up; both go to the next
assessment round (`TASKS.md`).

**Cover colours** (Decision 8, round 3): of 63 scene changes 16 cover with `day` and 15 with `sunset`; Muse once wrote
`lights-out` as a scene change kind (played as the default change).

**For plan "Shadows":** a shadow was asked in 4 jobs per model and written as `shadow:area` in 3 to 4 of them (rounds 3
and 4); the ghost's shadow and the shadow play also asked, in the stage wish and the looks, for a figure's own shadow
against a light (3 to 4 stories a round): the cast shadow is what the writers reach for.
**For plan B:** the AI wishes of rounds 3 and 4 asked for unread effect words (`effectTail`, 3 to 8 a round), one
particle kind and a few changes; no piece or prop was asked for by id, as the menu offers none yet: plan B's
assessment round measures them against these rounds.


## Shadows (plan shadows, T6)
Measured 2026-12-24 with plan [shadows](../plans/m4-single-shadows.md) (0 USD, no request). The harness
`test/eval/shadow_casting_inventory.dart` reads three sets in the storage format and, per scene, puts the lights the
scene's look and steps give (the time light, a `LightStep`, a light effect from a placed source or as a beam, a
`light:sun` effect, sunny weather, the corner sun of a day whose weather keeps at least 0.75 of the sun) through the
stage's rule (`castShadowOf`, T1) for a figure in the middle of the stage. The drawings' own lights are not in a script:
dark scenes, where a drawn lamp would cast, and day scenes without a real shadow, where a drawn sun would give mild
ones, are counted apart. Sets: the sample pack 2 stories and the test stories (committed, made-up drawings), and plan
effects-round-2's round-3 and round-4 scripts (written on the real drawings; local, only counted). Counts only
(`build/shadow_inventory/shadow_inventory.json`).

| Set | Stories | Scenes | Real | Mild | None | Mild by the corner sun alone | Dark scenes | Day scenes without a real shadow |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Sample pack 2 | 22 | 68 | 22 | 34 | 12 | 16 | 18 | 43 |
| Test stories | 17 | 49 | 13 | 26 | 10 | 11 | 10 | 32 |
| Round 3 | 60 | 118 | 57 | 31 | 30 | 19 | 45 | 43 |
| Round 4 | 60 | 114 | 61 | 29 | 24 | 17 | 45 | 38 |

Signals (a scene may have several):

| Set | Low sun | Moon | Beam | Placed light | Sun effect | Sunny weather | Corner sun |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Sample pack 2 | 10 | 11 | 5 | 0 | 0 | 19 | 36 |
| Test stories | 7 | 6 | 0 | 0 | 0 | 15 | 26 |
| Round 3 | 34 | 9 | 2 | 17 | 1 | 12 | 33 |
| Round 4 | 35 | 12 | 3 | 15 | 0 | 14 | 34 |

Shadow ids and wishes written before this plan: rounds 3 and 4 wrote `shadow:area` 8 and 7 times and a shadow stage
wish 7 times each (the sample pack and the test stories none).

What this says:
- **Real shadows come with the writer's lights.** In the rounds about half the scenes get real shadows (48 % and
  54 %), mostly from an evening or a morning (the low sun) and from light effects with a placed source; the sample
  pack, written before the light effects, has a third.
- **Mild shadows are the day's default**, about half of them by the corner sun alone (a clear day without a drawn
  sun or sunny weather). Whether the corner sun alone should give them is the question for the owner's device check
  (not changed here, as the plan says).
- **No shadow** stays for cloudy and rainy days and for nights without a moon or a placed light: 10 to 26 % of the
  scenes; a drawn lamp in a dark scene still casts there.

## Shadow rounds (plan shadows, T9)
Measured 2026-12-24 with plan [shadows](../plans/m4-single-shadows.md): job set JS16 in
`test/eval/effect_structure_eval.dart` (16 jobs: a monster's shadow before it comes in, a thief's shadow at the window,
a ghost's shadow, a vampire without a shadow, a candle in a cellar, a dark corner, a shadow play with hands, a bird's
shadow over a picnic, a sunset walk, a moonlit dance, a cloud's shadow and one control without any shadow wish; a sunny
beach, a hot desert noon, a torch in a cave and a flashlight after the lights go out; 10 on the local real set, 6 on
made-up photos, 8 not cuddly) through the app's own writer (arm `app`), Muse Ember 1.1 low and Haiku 5.5 low, text
only with `provider.data_collection: "deny"`. Raw answers only in the local `../kritzel-theater-evaldata/shadows/`;
counts only. **0.150 USD** by the key's usage (S1 0.060, S2 0.059, S3 0.031) of the plan's 0.20.

Scores (`scoreShadowStories`): the shadow kind right (a cast shadow also counts when the scene has a light that casts
one by default), the looming role off stage where asked, the passing shape, a light for the cast shadows where asked
(a placed one for the candle, the hand play, the torch and the flashlight), a sunny scene where asked, shadow stage
wishes, shadow ids where none was asked, valid after repair; well-formed and exact or trimmed over every effect
(`scoreRecords`). Haiku 5.5 / Muse Ember 1.1:

| Score | Threshold (S2) | S1 (32 stories) | S2 (32) | S2 with S3's reruns (7 jobs) |
| --- | --- | --- | --- | --- |
| well-formed | ≥ 95 % | 100 / 100 | 100 / 90 | 100 / 100 |
| exact or trimmed | ≥ 85 % | 100 / 100 | 100 / 90 | 100 / 100 |
| shadow kind right | ≥ 75 % | 81.8 / 90.9 | 63.6 / 90.9 | 81.8 / 90.9 |
| looming role off stage | – | 1/1 / 1/1 | 1/1 / 0/1 | 1/1 / 1/1 |
| passing shape | – | 2/2 / 1/2 | 1/2 / 2/2 | 1/2 / 1/2 |
| a light for cast shadows | ≥ 75 % | 50 / 100 | 66.7 / 100 | 83.3 / 100 |
| sunny where asked | ≥ 75 % | 100 / 100 | 100 / 100 | 100 / 100 |
| shadow stage wishes | ≤ 1 | 8 / 9 | 2 / 2 | 1 / 2 |
| shadow ids where none was asked | ≤ 1 | 0 / 0 | 0 / 0 | 0 / 0 |
| valid after repair | ≥ 98 % | 100 / 93.8 | 100 / 100 | 100 / 100 |
| effects with an unread tail | – | 6 of 23 / 14 of 28 | 4 of 20 / 14 of 30 | 8 of 20 / 17 of 37 |

The request's input: 7,441 characters on average, 8,690 at most.

What changed between the rounds (instructions only, within the gateway's 22,000 for the longest instructions with the
largest input):
- **After S1:** both models repeated the shadow effects in the stage wish (8 and 9 of 16 stories), and Haiku gave cast
  shadows no light that casts them (a hand play without a lamp, a moon from the scene, a flashlight without a source).
  The shadow sentence now says figures cast shadows by themselves from a placed light (not scene or sky) and "No
  shadows in the stageWish."
- **After S2:** Muse copied the sentence's `shadow:looming:` colon into three ids (not well formed) and wrote the
  monster's looming shadow on the stage instead of the monster; Haiku still missed a candle's source and the
  vampire's `shadow:none`. The sentence now names the ids without a colon ("shadow:looming is …"), says `who` is the
  role and that the light needs a lightsource or a role; S3 reran the seven jobs behind the misses.

**After the last round** every threshold holds but one: Muse writes 2 shadow stage wishes (the hand play's animal
shapes, which the stage can't draw, and a dark corner's wobbling shadow); listed in `TASKS.md`. Muse also writes
setting names the shadow ids don't declare (`source:`, `edge:`, `region:` on looming and passing shadows): kept and
reported as AI wishes, a follow-up in `TASKS.md`. A cloud's shadow is written as `shadow:area` or with the shape
`cloud` about half the time.

## Lights round (plan writer-lights, T3)
Measured 2026-12-28 with plan [writer-lights](../plans/m5-lights-stage-8-writer-lights.md): the method, the
thresholds and the story counts are in [story generation](story-generation.md#lights--stage) (16 prompts on made-up
drawings, Muse Ember 1.1, Haiku 5.5 and GPT-6 Luna at `low`, two rounds, 0.1401 USD). Here the words. The writer was
offered, for the first time, the times `dawn`, `morning`, `noon`, `afternoon`, `goldenHour`, `blueHour`, `dusk` and
`pitchBlack` with their states, `light:torch`, `light:cool` and `light:lightning`, the shapes `side` and `patch` and
the settings `kelvin`, `from`, `radius` and `beam`.

Muse Ember 1.1 / Haiku 5.5 / GPT-6 Luna, 16 stories each:

| Words | Round 1 | Round 2 |
| --- | --- | --- |
| Scenes at `day` | 14 / 11 / 12 | 10 / 10 / 13 |
| `morning` | 7 / 2 / 2 | 9 / 2 / 4 |
| `dawn`, `sunrise` | 0 / 0 / 0 | 1 / 1 / 0 |
| `noon` (the word) | 0 / 1 / 0 | 0 / 0 / 0 |
| `afternoon` | 2 / 0 / 1 | 4 / 0 / 2 |
| `goldenHour` | 0 / 1 / 0 | 0 / 1 / 0 |
| `sunset` | 2 / 1 / 2 | 0 / 1 / 1 |
| `dusk` | 0 / 0 / 0 | 2 / 0 / 0 |
| `night` | 6 / 1 / 3 | 6 / 1 / 4 |
| `darkRoom` | 1 / 1 / 0 | 1 / 3 / 0 |
| `pitchBlack` (scenes) | 2 / 0 / 1 | 2 / 2 / 1 |
| Changes of time within a scene (a look step or a state) | 2 / 2 / 2 | 2 / 2 / 2 |
| Light effects (`light:fire`, `lamp`, `candle`, `torch`) | 6 / 3 / 2 | 5 / 3 / 3 |
| … with a tint | 3 / 3 / 2 | 3 / 3 / 3 |
| … with `lightsource:` or a role as the source | 5 / 2 / 0 | 5 / 3 / 3 |
| … with `from left`, `right` or `above` | 2 / 1 / 2 | 3 / 3 / 3 |
| The older `light` step (from a role to a role) | 3 / 0 / 0 | 2 / 0 / 0 |
| A look's `lightOn:<role>` | 2 / 1 / 0 | 1 / 1 / 0 |
| `light:torch` | 0 / 1 / 1 | 1 / 1 / 2 |
| `blueHour`, `light:cool`, `light:lightning`, `side`, `patch`, `kelvin`, `radius`, `beam` | 0 | 0 |

- **The new times are used where a story names an hour** (a morning, an evening, a fire at dusk), and by the default
  model also where none is named. `blueHour` was never chosen: no prompt asked for the minutes after sunset.
- **The new shapes and the numbers stay unused.** No model wrote `side`, `patch`, a Kelvin, a radius or a beam's
  width, and nobody asked for a cool or a lightning light: these stay the editor's and the stage's vocabulary for now.
- **Sources and sides are written as the request shows them** ("light:lamp warm from left lightsource:lamp" is its
  example): `from above` for a lamp and a fire, `from left` or `from right` for a torch held by a role. Luna writes
  them as settings ("source robot; tint warm; shape pool; flicker soft; from right"), which the reader takes too.
- **Unread words:** the table "What the AI asked for" in [story generation](story-generation.md#lights--stage).
