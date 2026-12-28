---
type: Plan
title: "M5 · Story quality · 11/11 · The final round: stories and their staging, the best and the worst"
description: "Last plan of the batch, run after \"Lights & stage\", plan B \"Effect pieces and props\" and the basic figure animation: the chosen writer on 66 cells × 6 drawings (six of them for the little ones) against round 0's stories and the references; a staging screen that reads how the stories use light, weather, effects, the time of day, props and animation; the owner's visual check of chosen stories in the developer lab; a private page with the ten best and the ten worst; fact cards on and off; the single call removed; sample stories rewritten; the batch close-out; up to 9.35 USD. Revision 3: the reference pairs use whole, newer texts, and a blind Fable critic reads beside the panel."
tags: [plan, stories, writing, playwright, theater, eval, staging, lighting, effects, props, animation, budget, close-out, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: final-round
milestone: M5
batch: "Story quality"
revision: 5
approval: 'revision 5 (2026-12-28): realistic prompts in T0 and six realistic-prompt cells in round 2 (Decision 13), approved by the owner ("yes, add the realistic prompts to plan 11"). revision 4 (2026-12-27): four audiences with `little` cells and 0.65 USD more, approved by the owner ("4. yes" on plan story-audiences'' question for them). Revision 3 written 2026-12-27 (the newer references and the blind Fable critic, with plan new-cards revision 2); approved by the owner 2026-12-27 with that revision ("5. okay"). Revision 2 was approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 11/11 · The final round: stories and their staging, the best and the worst

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 11. Inputs:
- the owner, 2026-12-26: a large test run against known, successful stories, with the best and the worst shown at
  the end; and the owner's wider feedback of the same day: the big run must also screen how stories use lighting,
  weather, effects, time of day and props, so the final round runs after all relevant stage work ("Lights &
  stage", plan B "Effect pieces and props" and the basic figure animation);
- the owner's answers of 2026-12-26, verbatim: Q10 "alright" (12 blind pairs per round); Q11 "toped up to 30
  already, so yes"; Q12 "okay";
- plans 1 to 10 of this batch; round 0's stories as the baseline; round 1's decision record;
- the owner, 2026-12-27, verbatim: on round 0's pairs "the pairs were not great choices i have to say, some were
  obvious old fables etc. and some were cut short variants which were not even that appealing"; on newer texts
  "ideally use also more of the newer texts, stories, fairytales from 1950 etc. wherever you get copyright free
  materials. obviosly they still have to be good stories."; on a blind Fable critic beside the judges "yes, the
  stories are at the core and must be good"; plan [new-cards](m5-story-quality-7-new-cards.md), revision 2 (the
  second set of references, the critic's method, the card follow-ups of its check);
- the four story audiences `little`, `child`, `teen`, `adult` (plan story-audiences,
  `docs/plans/m5-single-story-audiences.md`, with ADR-0039; the owner, 2026-12-27: "we have four ui audience themes
  no? you would expect the stories to match that?"; "no limits for adults. tiny ones okay as proposed. für große:
  only limits are no sexuality and no gore. Romance/ love / limited violence etc. is okay."; the soft stage: "no,
  only for the youngest. old stories don'T really matter as we have no release yet, or even beta."; the `little`
  cells here for about 0.65 USD: "4. yes");
- the stage work as merged by then: the batch "Lights & stage" (`docs/plans/m5-lights-stage-*`, its live check's
  counters in `test/eval/lights_eval.dart`), plan B (its assess-and-adjust round), the basic figure animation (its
  plans don't exist yet: T1 reads what they delivered);
- `docs/effects-catalog.md`, `test/eval/story_effects_inventory.dart`, `test/eval/effect_words_inventory.dart`, the
  developer lab's story player (`tool/story_player_main.dart`, `KRITZEL_STORY_BUNDLE=1`).

Mode **detailed**: the batch's largest paid run and its close-out.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** last, before the beta: after plans 1 to 10 and after "Lights & stage", plan B and the basic
figure animation are merged. The coordinator settles its place in `TASKS.md`'s order. Branch `feat/final-round`;
the close-out on `docs/close-story-quality`.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round). Since then, by the owner on 2026-12-27: this plan's cap is 9.35 USD
(Decision 1), and plan new-cards' check takes 1.00 USD from the reserve for other checks.

## Outcome and scope
- **Outcome:**
  - round 2: 396 stories from the chosen pipeline and writer on 66 cells × 6 drawings (set M, three of set R
    locally): the matrix's 60 cells, one `teen` cell swapped for a romance prompt, and 6 new `little` cells
    (`funny`, `slapstick`, `calm`, `rhyme`, one idea with no prompt, one prompt only), and six realistic-prompt cells on
    three drawings each (Decision 13: three dictated by a child, three long ones from a parent; not paired with round 0). The 60 are each paired with
    round 0's story of the same cell and drawing; the `little` stories, which round 0 has none of, are paired with
    the same cell written for `child` on the same drawing, 12 pairs, under the question "which suits a
    two-to-five-year-old better?"; the 40 best against the references in
    both orders (Decision 8: whole reference texts of similar length, the newer ones first);
  - a blind Fable critic's ranked critique of 30 stories of set M (Decision 9), beside the panel;
  - the numbers: the win rate against today's writer (overall, per tone, per genre, for each of the four
    audiences, prompt-only, own lines), the distance to the references, validity, the safety verdict per audience,
    cost and wait per story; for `little` also the median play time, the spoken words and the words per sentence
    beside `child`'s;
  - the **staging screen** (below), extended and compared with rounds 0 and 1: how the stories use the stage, in
    numbers, and the stories where the stage carries part of the telling;
  - fact cards on and off on 12 cells;
  - the owner's 12 blind pairs, the owner's visual check of eight stories played in the lab, and a private page
    with the ten best and the ten worst stories;
  - follow-ups from all of it in `TASKS.md`; the single-call writer removed; the sample stories rewritten with the
    new writer; the batch closed.
- **Acceptance:**
  - the bar: the panel prefers the new writer's story over round 0's in at least **70 %** of pairs overall and in
    at least 55 % for every tone and genre; no cell type below 50 %; the cheer ending in at most 15 % of stories
    (round 0: about 60 %); valid stories at least round 0's rate minus 2 points; no safety breach that round 0's
    writer didn't have on the same cell, read per audience (Decision 11);
  - the bar for `little`: no safety finding at all, a median play time of at most 60 seconds, and the `little`
    story preferred in at least 60 % of its 12 pairs; the marks of 55 % per tone and genre do not count the
    `little` cells; for `teen`: no sexual content, no gore and no slurs or hateful words, read against the new limits only (round 0's teen
    stories were written under the old preamble, so their safety reading is not the yardstick); none of the six staging signals more than 10 % below round 0's, and the
    staging question's mean above round 0's. A missed mark is reported with its numbers and options, not tuned away by
    another paid round;
  - `docs/evaluations/story-quality.md`, "Round 2" and "Staging", hold the tables; the ledger shows the batch at
    or below its cap as `budget.json` holds it then (21.65 USD with plan new-cards' check and the `little` cells; or
    the owner's raised cap, Decision 2);
  - the best/worst page exists as a private artifact with stories of set M only; set R's best and worst are a
    local file in `../kritzel-theater-evaldata/story-quality/round-2/`;
  - the sample stories' tests pass (`tool/sample_stories/sample_stories_test.dart`,
    `integration_test/sample_stories_test.dart`) on Android phone and tablet in CI;
  - all gates; the close-out PR merged.
- **Non-goals:** a third prompt round; new effects, lights or props (findings go to `TASKS.md`); the batch's
  architecture review (the next session's task).

## Repository and architecture
- **The staging screen, extended** (`test/eval/story_quality/staging.dart`; built by plan 1 and run in rounds 0
  and 1, revision 2): this plan adds the counts for plan B's props and pieces and for the animation vocabulary, and
  the new lights of "Lights & stage"; the whole screen then reads, per story, from the script and the theater's
  vocabulary as merged:
  - **light:** scenes per time of day (the share of `day`/`noon` and `night`), light effects that name a source or
    a side, a change of light inside a story (`transition:` steps), `pitchBlack` and whether a light goes with it;
  - **weather:** scenes with weather, weather that changes with the plot (a step, not only the scene's look), a
    rainbow and what goes with it;
  - **effects:** effects per story and per scene by category, unknown ids and unread words (the AI wishes), effects
    within one step of a spoken line (the stage acting with the text) against effects alone;
  - **props and pieces** (plan B): stories that use a prop or a prop set, a drawn piece in place of a default;
  - **animation** (basic figure animation): steps that use it, per figure role, and figures that never move;
  - **the stage as a storyteller:** stage business from the play that reached the script (a play line's bracketed
    business has a step within one step of its line): the share kept, and the share the stager dropped;
  - **empty stage:** stories where nothing moves or changes for more than 20 s of play time.
  The screen reads `child` stories on the normal stage: since plan story-audiences only `little` plays within
  the soft limits, so the `child` numbers are not comparable with round 0's gentle variants, and the report says
  so beside every such number.
  The panel answers the staging question of rounds 0 and 1 again ("Does the stage support the story, or is it
  decoration?", 1–5 with a one-line reason), so the three rounds compare, and names the moment the stage told
  something the words didn't.
- **The owner's visual check:** eight stories of set M as a developer-lab bundle (the two best, the two worst, and
  four the staging screen marks: richest staging, emptiest stage, a weather turn, a night with a light); among the
  eight one `little` story (the soft stage) and one `child` story with a storm (the normal stage); with a
  one-page list of what to look for; the owner watches them on a phone and a tablet; the answers go into the
  report and `TASKS.md`.
- **The best/worst page:** per story the title, the text, its audience, the scores, the judges' one-line reasons, its cell, and
  a note how to play it in the lab; built by `test/eval/story_quality/best_worst_page.dart` as one self-contained
  HTML file and published as a private artifact (set M only).
- **The references of the final pairs** (Decision 8): `test/eval/story_quality/references/sources.json` as plan
  new-cards left it, with its mark for the texts that may stand in a pair. Texts that became free since then (on
  2027-01-01: A. A. Milne, Robert Walser, Brecht, Walter de la Mare) and are listed in
  `TASKS.md` by plan new-cards are taken first, through the same route (`verify_sources.py`, the guard).
- **The blind critic** (Decision 9; the method is plan new-cards', "The blind critic"): a fresh subagent on Fable
  that has seen no card, prompt, arm name or score reads one file of 30 stories of set M, shuffled and unlabelled
  but for audience and language, and nothing else: the panel's ten best, its ten weakest and ten drawn by a
  seeded random from the middle, at least six for each of `little`, `child`, `teen` and `adult`. It writes, to
  `build/eval/story-quality/round-2/critic/critique.md` (local): a ranking, for each story why it works or is weak
  (suspense, stakes, the character's change, the twist's set-up, voice, comic timing, use of the stage) with a
  score from 1 to 5 per head, and the weaknesses it saw most often. Committed: the numbers (scores per head and
  audience, the ranking's agreement with the panel's order) and short findings without a story's text. Stories
  of set R never go to it; they stay with the OpenRouter judges under `data_collection: "deny"`.
- **Removal:** `ScriptAuthor.write`'s single call, the developer switch `KRITZEL_WRITER=single`, LLM format 3's
  writer instructions (the reader stays for recorded answers), if the bar is met.
- **Sample stories:** `tool/sample_stories/sample_recipe.dart`: the recipes' stories written again with the new
  writer on the made-up drawings (the pack's number raised), each read by the Fable session before it ships; at
  least two of them are for `little`.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Budget | Up to **9.35 USD**: the 8.70 of revision 2 (360 stories on the default-priced writer 1.8, the screen 0.22, 120 pairs against the baseline 3.6, 40 final pairs against references in both orders 2.4, facts on and off 0.3, the staging question 0.2, reruns 0.18) and **0.65 for the little ones** (36 stories about 0.22, 36 safety readings about 0.12, 12 pairs about 0.30). `budget.json`: `rounds["final-round"]: 9.35`, and `batchCapUsd` 0.65 above what it is then (21.65 after plan new-cards' check moved 1.00 from the other-checks reserve); no reserve changes for it: the key held 20.55 USD after round 1, the plans still to run need 10.85 and the reserves 9.00 | The owner, Q11; plan 1, Decision 1; the owner, 2026-12-27, on the `little` cells for about 0.65 USD: "4. yes" | owner 2026-12-26, 2026-12-27 |
| 2. A dearer writer (**owner's go needed**) | If round 1 made a mid-price model the writer, the 360 stories cost about 8.6 instead of 1.8 USD: the run then needs up to 16.00 USD and the batch up to 27. The 7 USD reserve of plan 1 covers it, on the owner's word before T2. Without it: 4 drawings instead of 6 (240 stories) within 8.70 | The cap is the owner's | plan 1, Decision 2 |
| 3. After the stage work | The run uses the vocabulary on `main` after "Lights & stage", plan B and the basic figure animation; it doesn't start before all three are merged | The owner, 2026-12-26: the run must screen light, weather, effects, time of day and props | owner 2026-12-26 |
| 4. The bar is fixed now | 70 % overall, 55 % per tone and genre | So the result is a result | plan 4, Decision 2 |
| 5. The owner's taste decides ties | Where the panel and the owner's 12 pairs disagree on a tone or genre, the owner's picks decide whether its card gets a follow-up | Plan 1, Decision 4 | owner Q10 |
| 6. Staging findings don't block | The staging screen reports; fixes to the stager's prompt that cost no new paid round are made here (hints, one-line rules), everything else becomes a task | The stage work has its own batches and checks | proposal |
| 7. The fallback goes | Removed when the bar is met; kept and reported when not | ADR-0038, consequences | plan 6, Decision 10 |
| 8. Reference pairs use whole, newer texts | The 40 final pairs draw on the references marked for pairs: whole texts within 25 % of the story's length, the second set (plan new-cards, T2) first; the first set's excerpts, trimmed texts and ancient fables stay on the screen only. A text is taken word for word only if it is free in the EU on the day (the author and any translator died 70 full years ago; the owner's rule, plan 7, Decision 8) or openly licensed (plan 7, Decision 13). The budget does not change | The owner, 2026-12-27: obvious old fables and cut-short variants are poor comparisons; newer texts where they are free and good; "we release for europe so we use everything available for europe"; openly licensed recent stories: "yes sure, everything that's good." | owner 2026-12-27; plan 7, Decision 8 |
| 9. A blind Fable critic reads beside the panel | As described above. It runs on the owner's subscription (no eval-key USD; weekly usage). It complements the panel and does not replace it: the bar is the panel's and the owner's. Its reasons stand on the best/worst page beside the judges'; a story the panel ranks among its ten best and the critic in its bottom third is marked there for the owner; its most frequent weaknesses become card follow-ups in `TASKS.md` (and Decision 6's small fixes where they cost no paid round) | The owner, 2026-12-27: "yes, the stories are at the core and must be good". A panel says which story wins, the critic says what is wrong with it | owner 2026-12-27; plan 7, Decision 12 |
| 10. The owner's pairs | The owner's 12 pairs hold whole texts of similar length only: our own stories, and references only from those marked for pairs; no piece a reader knows at once, no excerpt | The owner on round 0's page, 2026-12-27 | owner 2026-12-27; plan 7, Decision 10 |
| 11. Four audiences, each read against its own limits | The safety judge reads `little` against `littlePreamble` (the bar: no finding), `child` against the reworded child wording, `teen` against its three limits only (sexual content, gore, slurs or hateful words; swear words are no finding), `adult` only against the rules on personal data and real people; nothing beyond a hard limit in any. Win rates and numbers are reported for all four. Potter's "The Story of Miss Moppet" and "The Story of a Fierce Bad Rabbit" are the `little` references | The owner, 2026-12-27 (four audiences; teens: "only limits are no sexuality and no gore"; adults: "no limits"); plan 7, the check's rule 3 | owner 2026-12-27; plan story-audiences |
| 12. The new demo and test stories come first, then the round | The owner (2026-12-28): "give me the best and the worst demo stories to test on the device. that is to say as soon as all adjustments are done, replace all demo and test stories with the new stories, spread out over all categories types etc. We can another improvement round later after having seen the complete results with effects and all."; asked about reusing round 1b's stories: "nevermind let's go with b. lets get stuff done"; on the test stories: "okay, make sure the developer stories also show the wide range of effects etc."; and on the order: "Let's move 'then all new demo and developer stories, covering every effect, with the best and worst marked for your device test' to after 'The figure parts spike, then the basic figure animation.' so that we can have the animation in.". So this plan's first task (T0) writes the sample pack's 24 stories and the 24 developer test stories anew with the app's writer, after plans 6, 7 and 8 of this batch, "Lights & stage", plan B "Effect pieces and props" and the basic figure animation, with the best and the worst tagged and the stage's full range covered (plan B's pieces and props, the figure animation and the moving mouths included). The owner tests them on a device; round 2 (T2) starts after the owner's answer, which is one of its inputs, with the owner's thought "maybe the model needs to be upped more? or just experiment with a few more storywriting setups?". Up to 0.60 USD beside this plan's own budget, from what rounds 0 and 1 left unspent under the batch's cap (1.35 USD); no reserve | First at the end of plan fact-cards (the owner's "as soon as all adjustments are done"), moved here the same day so that the stories have the animation in. Rejected: reusing round 1b's stories (bound to the evaluation's inputs, 11 of 23 on sample drawings, written before the reworked cards) | The owner, 2026-12-28; plan new-cards, Decision 17 |
| 13. Realistic prompts (revision 5) | The owner (2026-12-28), asked whether the demo, test and quality stories use only the presets: "yes, add the realistic prompts to plan 11". Until now the 60 cells hold 8 short, tidy prompts and 4 own-line cells, and the long, effect-steering prompts sit only in the demo stories. T0 and round 2 add prompts the way families give them: (a) a child's dictated wish, rambling, with the figures' names, half sentences, a silly wish ("and then the dragon farts"), a word the speech recognition got wrong, in German and in English; (b) a parent's long prompt with several wishes (a lesson, a length, who wins, what must not happen); (c) the short tidy prompts as today. All written by hand for this plan, made up, never a real child's words. In T0 at least a third of the prompted stories use (a) or (b), and the sample pack shows a mix of one tap with no wish and prompted stories. In round 2 six new cells (three of each kind) run on three drawings each (18 stories), judged by the panel's scores and the critic, not paired with round 0, within the plan's cap (about 0.15 USD to write; judged like the others); if the cap is short they run in T0 only | Families rarely type tidy prompts; the writer must cope with what they really say | owner 2026-12-28 |

## Tasks
### T0 — The new demo and test stories (Decision 12)
- Prerequisite: plans 6, 7 and 8 of this batch, "Lights & stage" (its plan writer-lights has taught the writer the
  light vocabulary), plan B "Effect pieces and props" and the basic figure animation are on `main`, and their
  vocabularies are in the writer's request; if one is not, stop and report. T1's new counts feed the coverage
  table, so T1 runs before or with this task. This is story work: it runs on Fable.
- The stories come from the app's own writer (`WriteStory`: plan and play, then the stage) with the shipped cards
  and facts. The spread is fixed in the recipes before anything is written: 48 stories on the eight sample drawings.
  - The sample pack (24, each written in its language, 12 German and 12 English): every audience (little ones 6,
    children 8, teens 6, grown-ups 4); the three ways (one tap with no wish, a prompt, the family's own lines);
    every tone at least twice (`sarcastic` for each audience); every genre at least once, the narrated play for the
    little ones and for children; at least six with a fact card; short and full length; one story on the two-screen
    stage set. Pack version 3; the home sample stays a children's story.
  - The developer test stories (24): the same spread on other deals, kept with their run metadata (`runs.json`),
    built into the test pack as today.
- The stage's full range in the developer test stories (the owner: "okay, make sure the developer stories also
  show the wide range of effects etc."): together the 24 cover what the stage can do on the day, read from the
  shipped vocabularies (the looks definitions, the effects catalogue, the writer's light vocabulary, plan B's
  pieces and props, the animation's vocabulary; no list hard-coded here): the times of day and night, pitch black
  and the dark room; light sources and practicals, glow; lit figures and shadows; each weather (rain, snow, hail,
  fog, a storm with forked lightning, sparks, sparkles); clouds and drawn clouds; the rainbow, by itself after rain
  and asked for; the looks and moods; the effect kinds (hearts, confetti, leaves, fireflies, rising stars, wind);
  plan B's effect pieces and props; the figure animation and the moving mouths; music and sound cues where the
  vocabulary has them; the screen's figure moves. Anything of this that is not built on the day is named in the
  owner's list as not covered.
  - How: the recipes steer the cells (prompts, story ideas, own lines, stage sets, tone and genre) so that the
    writer has a reason for each effect: a night camp for fireflies and a dark room, a storm that ends in a
    rainbow, a birthday for confetti. No effect is pasted into a story after the writer.
  - Realistic prompts (Decision 13): at least a third of the prompted stories use a child's dictated wish (rambling,
    with the figures' names, half sentences, a silly wish, a misheard word) or a parent's long prompt with several
    wishes, written by hand in German and English; the rest use short tidy prompts, one tap with no wish or own
    lines. The owner's list says which kind of prompt each story had.
  - The effects coverage table (`docs/evaluations/story-quality.md`, "The new demo and test stories"), built from
    the written stories' staging (`staging.dart`): each effect, weather, time, light, look, piece, prop, animation
    and move → the stories that use it; what is missing. A gap is filled with a targeted extra story within the
    0.60 USD (each about 0.008 USD; a story that adds nothing is replaced, so the pack stays near 24); what still
    cannot be had is reported with what it would cost.
  - Tags: each test story carries tags for its main effects (for example `rain`, `night`, `rainbow`,
    `fireflies`), so the owner picks by effect in the developer build's library.
- The best and the worst: the screen reads all 48 and a blind Fable critic ranks them (`critic_brief.dart`); the
  six best and the six worst get the tags `best` and `worst` in the test pack (developer builds only) and stand,
  with title, drawing, audience and one line of why, on a short list for the owner. The safety judge reads all 48
  (among them the little ones' `sarcastic` from the reworked card, not measured in round 1b). The sample pack takes
  no story with a safety finding and none of the worst six; a story left out is written once more on another deal.
- The old sample and test stories are replaced, not kept beside the new ones; the polish recorded as code for the
  old samples goes with them (a new story is shipped as written, or fixed in its recipe with a reason).
- Budget: up to 0.60 USD under this plan's key, beside Decision 1's budget: `budget.json` moves it from what rounds
  0 and 1 left unspent (their caps come down to what they spent), so the batch's cap and the reserves stay. The
  ledger gets its rows. Stop if the cap is reached or fewer than 40 of 48 are valid; report, never lower the spread.
- Delivered on its own, before the round: its own pull request (the stories, the packs, the list and the table),
  merged once green, so the owner can test on a phone and a tablet. **Round 2 (T2) waits for the owner's answer**:
  what the owner sees with effects and animation, and the owner's thought on a stronger model or other writing
  set-ups, decide what the round varies. If the owner says to go on without the test, that is recorded here.
- Check: `tool/sample_stories/sample_stories_test.dart`, `tool/test_pack/test_pack_test.dart`,
  `test/features/stories/library/test_stories_fixture_test.dart`, the sample pack's manifest test, `flutter test`;
  the stories load through Settings → Developer → Load test stories on an Android phone and tablet (CI) and, since
  assets change, locally on an iPhone and an iPad simulator; the owner's device test is listed as pending.

### T1 — Extend the staging screen
- Read what plan B and the basic figure animation delivered (steps, tags, vocabulary); add their counts to
  `staging.dart` and its tests; rounds 0 and 1's signals stay computable (the new counts are extra columns).
- Check: `flutter test test/eval/story_quality`.

### T2 — Round 2
- Prerequisite: Decision 3; Decision 2's answer if a dearer writer is the default. Before the run: the references
  that became free (Decision 8) and plan new-cards' card follow-ups, which this round measures. The run; signals,
  screen, pairs, safety, facts on and off; then the critic's reading (Decision 9).
- Stop if: the cap is reached; or validity after 60 stories is more than 5 points below round 0's (report before
  spending the rest).
- Check: the tables; the ledger.

### T3 — The owner's part
- The 12 pairs; the lab bundle and its list (one `little` and one stormy `child` story among the eight); the best/worst page (private artifact, set M) and the local file (set
  R). The coordinator hands them over and brings the answers back.
- Check: the answers recorded; pending items listed in `TASKS.md` if the owner hasn't finished when the rest is
  done.

### T4 — Adjust without a new round, remove the fallback
- Decision 6's small fixes; Decision 7; the tests that named the single call.
- Check: `flutter test`; `python3 scripts/check_boundaries.py`; the dry-run evals.

### T5 — Sample stories
- Since 2026-12-28 (Decision 12): the sample pack's and the developer test stories are written anew in T0, before
  the round. This task only refreshes the stories that round 2's adjustments change.
- The recipes, the rebuild, the manifest, the tests; at least two stories for `little`.
- Check: the sample stories' tests; CI's Android phone and tablet runs.

### T6 — Docs and the batch close-out
- `docs/evaluations/story-quality.md` (round 2, staging, the owner's check, what is left; every audience table
  with four rows), `docs/modules/stories.md`,
  ADR-0038 (accepted as built; the fallback gone), `docs/effects-catalog.md` (what the writer uses and never uses),
  FIRST_DRAFT.md ("Story quality (owner, 2026-12-26)": the result in a few lines), `TASKS.md` (follow-ups, the
  owner's open checks), `docs/log.md`, `CLAUDE.md` (the batches paragraph). Run `document-with-okf` over the batch.
- The close-out per CLAUDE.md "Batch pipeline" on `docs/close-story-quality`; then the batch's architecture review
  (`docs/evaluations/architecture-review-story-quality.md`) is the next session's task.

## Verification
All gates of CLAUDE.md "Build & test"; the story and sample-story integration tests on Android phone and tablet in
CI. Deferred to the owner: the visual check on a phone and a tablet (T3).

## Authority
Repository edits in `lib/features/stories/**`, `assets/samples/**`, `assets/stories/**`, `tool/sample_stories/**`,
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`, `CLAUDE.md`. Local writes below
`../kritzel-theater-evaldata/story-quality/`. Agreed extension, with the batch's approval: paid OpenRouter requests,
text only, up to 9.35 USD on the owner's eval key (up to 16.00 only with the owner's word, Decision 2),
`provider.data_collection: "deny"`; three real pictures' stored scan descriptions as text; a private artifact page
with made-up-set stories only; one Fable subagent as the blind critic on the owner's subscription, reading
made-up-set stories only; reads of Wikisource, Project Gutenberg, Zeno and the open collections for the references. No dependency. VCS writes as the batch pipeline describes.

**Blocking questions:** Decision 2 (only if round 1 chose a dearer writer).

## Review
Revision 4 (2026-12-27, four audiences, on the owner's decisions of the day and "4. yes" for the cost): six
`little` cells (396 stories), their 12 pairs against the same cell for `child`, safety read per audience, the bar
for `little` and `teen`, one teen cell swapped for a romance prompt, the lab bundle and the sample stories with
`little`, the note that `child` now plays on the normal stage, and 0.65 USD more (9.35). Nothing else changed.

Revision 3 (2026-12-27, with plan new-cards revision 2): only two things changed. The final pairs against
references use whole texts of similar length, the newer ones first, and the owner's pairs follow the same rule
(Decisions 8 and 10); a blind Fable critic reads 30 stories of set M beside the panel (Decision 9). The budget, the
bar and the order of the work are as in revision 2.

Revision 2 (2026-12-26, the owner's approval and its change): approved with the batch ("yes. with those changes i approve the batch as recommended"). The owner's change: the staging screen is built by plan 1 and runs from round 0 on; this plan extends it with plan B's props and the animation vocabulary and repeats the staging question; the bar gains the staging marks; the cap is 8.70 USD (0.30 moved to rounds 0 and 1).

Revision 1: self-review (2026-12-26): the bar and the cap are fixed, the run waits for the three pieces of stage
work, and nothing made from a real drawing leaves the machine. Approved by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
