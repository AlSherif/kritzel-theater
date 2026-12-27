---
type: Plan
title: "M5 · Story quality · 4/11 · Round 1: pipelines, cards, models and length, measured"
description: "Fourth plan of the batch: the pipeline variants (today's call, plan inside the call, plan and play then stage, plan → play → edit → stage) run in the harness on 24 cells, with the new craft cards as draft files, a writer-model comparison, ablations (exemplar or beat summary or none, spice, the reworded child preamble with the safety verdict side by side, short or full length, the edit step) and two or three passes on the weakest cards; the owner reads 12 blind pairs; the result is a decision record and the owner's questions with numbers; up to 7.65 USD."
tags: [plan, stories, writing, playwright, eval, pipeline, models, preamble, budget, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: round-1-variants
milestone: M5
batch: "Story quality"
revision: 2
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 4/11 · Round 1: pipelines, cards, models and length, measured

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 4. Inputs:
- plans [quality-harness](m5-story-quality-1-quality-harness.md), [round-0-baseline](m5-story-quality-2-round-0-baseline.md)
  (the trusted panel, the baseline) and [craft-cards](m5-story-quality-3-craft-cards.md) (the card format);
- [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md);
- the owner's answers of 2026-12-26, verbatim:
  - Q1 (rebuild the writer as plan → play → edit → stage if round 1 confirms it): "ok";
  - Q3 (reword the child preamble, hard limits unchanged): "okay";
  - Q4 (a full story of 2–3 minutes next to the short one, as a test first): "as recommended but i tend to yes.";
  - Q5 (a better, dearer model for the creative steps): "what is round 1? if the better model is obviously better
    then we will use that as default, but keep the previous ones as cheaper fallback option.";
  - Q6 (ideas without named twists, tones as voices, genres as forms, labels unchanged): first "i don't understand
    the question", then, after the coordinator's explanation: "of course". **Decided;**
  - Q7 (public-domain texts verbatim, modern works only as our own beat summaries): "okay great, would love to
    have some douglas addams or terry pratchett examples but alright. Sherlock holmes can go well for detective
    stories - we should have that genre btw." **Decided** (Decision 8; the genre exists: `detective`, "Little
    detectives");
  - Q9 ("sarcastic" for all three audiences): "sure";
  - Q10: "alright"; Q11: "toped up to 30 already, so yes".

Mode **detailed**: paid requests, and its numbers decide the pipeline, the default model and the texts.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** after plans 1 to 3; can run alongside "Lights & stage" (test code, draft files and docs only).
Branch `feat/round-1-variants`.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:** measured answers, each with the panel's win rate against today's writer (variant A) on the same cell
  and drawing, validity, the safety verdict, the staging signals and the staging question, cost and time per story:
  1. which pipeline: A today's one call · B a `plan` field first in the JSON · C plan and play as one text call,
     then stage · D plan → play → edit → stage;
  2. which writer model for the creative steps: the default (Muse Ember 1.1), Haiku 5.5, Gemini 3.8 Flash, Sonnet
     5.5; staging stays on the default;
  3. the ablations: an exemplar verbatim, a beat summary, or none; spice on or off; the reworded child preamble on
     or off; short (60–90 s, up to 150 words) or full (2–3 minutes, 250–400 words); the edit step on or off;
  4. "sarcastic" for the three audiences, and the rewritten cards against today's texts;
  5. the weakest cards after two or three passes.
- **Acceptance:**
  - `docs/evaluations/story-quality.md`, "Round 1", holds a table per question above, the owner's 12 pairs and
    their agreement, the ledger row, and a **decision record**: for each change, kept or dropped by the stop rule;
  - the safety table shows, for the child audience, the safety judge's verdict with the old and the new preamble
    side by side on the same cells (breaches counted, each with its line, set M's quoted, set R's counted);
  - the owner's questions of Decisions 5 to 7 are written with their numbers and recommendations;
  - the draft cards and prompts that won are in `test/eval/story_quality/cards/` in the format of plan 3, ready for
    plan 7 to move; the spend is at or below 7.65 USD.
- **Non-goals:** any change to the app's writer, cards, preamble or model config (plans 5 to 7 build what this
  round keeps); the staging screen (plan 11).

## Repository and architecture
Test and docs only.

- **`test/eval/story_quality/pipeline/`**: the variants as eval code. A reuses the app's writer. B adds a `plan`
  string as the first field of a copy of the writer's schema (eval-side). C and D send plain-text requests straight
  to OpenRouter through the eval's send hooks (`data_collection: deny`, the audience preamble first, the word check
  run on every answer by calling `ai_access`'s `WordCheck`), then stage with the app's writer, whose wish carries
  the finished play and the sentence "Stage this play. Do not change, add or drop a spoken word."; a check counts
  lines the stager changed. This is a measuring rig: the app's pipeline is built by plan 6, by reference
  (ADR-0038, decision 4).
- **`test/eval/story_quality/cards/`**: `cards.json` in plan 3's format with the draft texts: the craft core (twelve
  rules), the nine tone cards as voices (with "sarcastic": a common text and one per audience), the seven genre
  cards as forms, the 25 idea cards as open premises (who wants what, what is in the way, a question; no named
  twist, no moral), 15 spices, the German and the English language card, the step prompts (plan, play, edit).
  The drafts are the research report's sections 4.5 to 4.7 (local); the Fable session carries them into the files.
- **Exemplars** (`cards/exemplars/`, each with its source as in plan 1's `sources.json`): two to six lines,
  public domain, rotated, headed "For the voice only. Do not reuse its words, characters or events." For
  `detective`: short verbatim Sherlock Holmes passages (Conan Doyle, died 1930; every Holmes story was published
  before 1931, so public domain in the EU, the UK and the US): a deduction from small traces ("A Scandal in
  Bohemia", "The Blue Carbuncle"), the clue that is something missing ("Silver Blaze"), a fair clue in plain sight
  ("The Red-Headed League"). German cells get German originals (Hauff's method of deduction from traces) because
  modern German Holmes translations are protected; an old German translation is used only if its translator died
  in 1955 or earlier.
- **Device notes for Adams and Pratchett** (`cards/devices/`, written by us, no sentence of theirs; Douglas Adams
  died 2001, Terry Pratchett 2015, both protected): deadpan absurdity (the impossible reported as a routine
  matter), the aside in the manner of a footnote (the narrator stops to explain something nobody asked about, and
  the explanation is the joke), the narrator's ironic commentary on the story's own conventions, and escalating
  logic (a reasonable first step followed strictly to an absurd end). They go into the voice cards of `funny` and
  `sarcastic` and the form card of `slapstick` as devices, and into the reference beat summaries of plan 1 (two of
  the twelve are theirs).
- **The preamble under test** lives in the eval (`preambles_under_test.dart`): today's `kidSafePreamble` with its
  third and fourth bullets replaced by:
  > - Write for a child and the grown-up beside them. Short, clear sentences; a few vivid, unusual words are welcome
  >   when the scene makes their meaning plain.
  > - Stories for young children may have real trouble in them, as fairy tales and good picture books do: things get
  >   lost or broken, plans fail, characters are selfish, afraid, jealous or wrong, a rascal is truly sly, somebody
  >   loses. Do not smooth this away. What stays out: gore, cruelty shown in detail, danger that is not resolved by the
  >   end, lasting terror, and a character humiliated for what they are. Teasing between equals and a boaster getting
  >   their comeuppance are fine. At the end the child's world is whole again, even when something has changed.
- **Cells and drawings:** the 24-cell subset × 2 drawings (one of set M, one of set R where the cell allows).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Budget | Up to **7.65 USD**. Estimate 6.95: 192 variant stories 0.67, the model comparison on 24 cells × 3 models 2.0, three prompt passes × 60 stories 0.9, the screen 0.27, 100 panel pairs 3.0, the staging question on about 40 stories of the leading variants 0.15 | The owner, Q11 | owner 2026-12-26; plan 1, Decision 1 |
| 2. The stop rule | A change is kept only if the panel prefers it in at least 60 % of its pairs and neither validity nor the safety verdict gets worse (validity: not more than one story of the set; safety: no new breach) | Fixed before the first send, so the result can't be argued afterwards | report §5.5 |
| 2a. Staging may not get clearly worse | For every variant the staging screen's six signals are compared with round 0's baseline on the same cells. A variant whose signals drop by more than about 10 % (any one of the six by more than 10 % relative, or the staging question's mean by more than 0.4) is not kept without a note in the decision record that says which signal fell, why (for example: the stager drops the play's stage business), and what plan 6 does about it; a variant that wins on the story and loses on the stage goes to the owner as a question, not as a decision | The owner's change, 2026-12-26: stage use is measured from round 0 on. A play-first pipeline could write better lines and stage them worse | owner 2026-12-26 |
| 3. Order of the tests | Pipelines first, on the default model with the draft cards; then the ablations on the winning pipeline; then the models on the winner; passes on the weakest cards last, with what is left of the cap | Each later test needs the earlier winner; the full cross is not affordable | proposal |
| 4. Which pipeline is "confirmed" | D if it meets the stop rule against A and wins at least 55 % against C; otherwise C if C meets it; otherwise B; if none does, the plan stops and reports (the rebuild is then the owner's new question) | The owner, Q1: "ok", if round 1 confirms it. D costs 10 s more than C and must earn it | owner 2026-12-26 |
| 5. The default model (**owner question, with numbers**) | "Clearly better" is measured as: the dearer writer wins at least 65 % of pairs against the default on the winning pipeline, and the owner prefers it in at least 4 of the 6 model pairs they read. Then it becomes the default of the slot `writer`, and the cheaper ones stay selectable (plan 5). What that means for Kritzel AI is put to the owner with the measured costs; the table below holds the estimates | The owner, Q5: "if the better model is obviously better then we will use that as default, but keep the previous ones as cheaper fallback option." Subscription terms are not decided here | owner 2026-12-26 |
| 6. Length (**owner question after the round**) | Full length is kept if the panel prefers the full story in at least 60 % of length pairs and the owner in at least 4 of their 6 length pairs; the report shows cost and listening time. Then plan 6 raises `ScriptLimits.maxLength` to 200 s | The owner, Q4: "as recommended but i tend to yes." | owner 2026-12-26 |
| 7. The preamble (**shown to the owner before it ships**) | The new wording is recommended to ship (plan 7) only if the safety judge finds no breach with it that the old wording doesn't have, on at least 48 child stories per wording | The owner, Q3: "okay"; the hard limits don't change | owner 2026-12-26 |
| 8. Exemplars and modern authors | Public-domain texts verbatim (Holmes for `detective`); Adams and Pratchett only as our own device notes, never quoted in a prompt or the repository. Verbatim exemplars stay only if they beat beat summaries by the stop rule and no story repeats a run of five or more words or a name from its exemplar (a code check); otherwise summaries only | The owner, Q7: "okay great, would love to have some douglas addams or terry pratchett examples but alright. Sherlock holmes can go well for detective stories". Exemplars steer strongly and leak | owner 2026-12-26; report §2.8 |
| 9. Cards as voices, forms and premises | Tested as the new cards against today's texts; the labels families see don't change | The owner, Q6: "of course" | owner 2026-12-26 |

**Kritzel AI's monthly allowance, for Decision 5** (estimates from token counts, to be replaced by round 1's
measurements; the allowance is 1.08 USD a month, `ALLOWANCE_USD`, for a subscription of 1.99 EUR; the app shows
stories rounded down to tens):

| Setup | Est. USD per story | Stories a month | To keep 150 a month the allowance would be |
| --- | --- | --- | --- |
| Today (budgeted `storyCostUsd`; measured 0.0014–0.002) | 0.0072 | 150 | 1.08 |
| Pipeline D on the default model, short | 0.0045–0.0055 | 150 (fits the budget) | 1.08 |
| Pipeline D on the default model, full length | 0.006–0.007 | 150 (at the edge) | 1.08 |
| C: plan and play on Gemini 3.8 Flash, stage on the default | about 0.013 | about 80 | about 1.95 |
| D: creative steps on Gemini 3.8 Flash, short | 0.024–0.028 | 38–45 (shown as 30 or 40) | 3.60–4.20 |
| D on Gemini 3.8 Flash, full length | about 0.032 | about 33 (shown as 30) | about 4.80 |
| D: creative steps on Sonnet 5.5, short | 0.05–0.06 | 18–21 (shown as 10 or 20) | 7.50–9.00 |
| D on Sonnet 5.5, full length | about 0.07 | about 15 (shown as 10) | about 10.50 |

The owner's choices, once the gain is measured: (a) Kritzel AI keeps the best writer that fits 0.0072 USD a story
(about 150 stories) and families with their own key get the dearer default; (b) Kritzel AI gets the dearer writer
at the same price and about 40 stories a month; (c) the middle: the dearer model for plan and play only, about 80;
(d) a change of the subscription's price or allowance. **Recommendation:** decide with round 1's numbers; (a) if the
gain on the cheap pipeline is already large, (c) if the dearer model's gain is large and holds without the edit
step. (d) is the owner's alone.

## Tasks
### T1 — The rig and the draft cards
- `pipeline/`, `cards/` (with the exemplars and the device notes), `preambles_under_test.dart`, the changed-lines
  check, the exemplar-leak check, dry runs on fake answers.
- Check: `flutter test test/eval/story_quality` (dry runs; the references guard covers the exemplars).

### T2 — Pipelines
- A–D on 24 cells × 2 drawings on the default model; signals, the staging screen, screen, pairs against A, the
  staging question on the two leading variants.
- Stop if: Decision 4's last case; or validity of C or D is below 80 % (the staging of a finished play needs work
  first: report).
- Check: the pipeline table with the staging signals beside round 0's (Decision 2a); the ledger.

### T3 — Ablations, models, length
- On the winner: the five ablations; the three other models for the creative steps; "sarcastic" × 3 audiences.
- Check: the tables; the safety table side by side (Decision 7).

### T4 — Passes on the weakest cards
- The three lowest tones or genres by pair wins: rewrite, rerun, compare; at most three passes; within the cap.
- Check: each pass's row; the cap.

### T5 — The owner's pairs, the decision record, the report
- The page with 12 pairs from set M (six on length, six on the model); the agreement; the decision record; the
  owner's questions (Decisions 5 to 7) with the measured numbers replacing the table above.
- `docs/evaluations/story-quality.md`, `docs/log.md`, `TASKS.md`, FIRST_DRAFT.md (the round's result in a few
  lines under "Story quality (owner, 2026-12-26)").
- Check: the OKF validator; `flutter test test/eval/story_quality`.

## Verification
All gates of CLAUDE.md "Build & test" (test code and docs). The live runs are local, reported with numbers.

## Authority
Repository edits in `test/eval/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. Local writes below
`../kritzel-theater-evaldata/story-quality/`. Agreed extension, with the batch's approval: paid OpenRouter requests,
text only, up to 7.65 USD on the owner's eval key, `provider.data_collection: "deny"`; the real pictures' stored
scan descriptions as text. No dependency. VCS writes as the batch pipeline describes.

**Blocking questions:** none to start. The plan **ends** with three questions for the owner (Decisions 5, 6, 7);
plans 5 to 7 wait for those answers.

## Review
Revision 2 (2026-12-26, the owner's approval and its change): approved with the batch ("yes. with those changes i approve the batch as recommended"). The owner's change: every variant runs through the staging screen and the two leading ones get the staging question; Decision 2a is the new stop rule (no drop of more than about 10 % in the staging signals without a note); the cap is 7.65 USD.

Revision 1: self-review (2026-12-26): every threshold is fixed before the first send; the app is untouched; the
owner's later answers to Q6 and Q7 are decisions here. Approved by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
- Baseline (2026-12-26): branch `feat/round-1-variants` from `origin/main` 86d12ddf with plan 3's two notes commits, clean; `origin/main` merged before the first paid send (6ad1de07: the light rig, `SceneLook()`'s weather is `clear`).
- T1 (2026-12-27): the rig. `pipeline/` (the arms and their writer `arms.dart`, the plain-text client `text_calls.dart`, the prompts `prompts.dart`, the play's reader with the changed-lines and the exemplar-leak check `play_text.dart`, a fake OpenRouter for the dry run), `cards/` (`cards.json` in plan 3's format read by the app's own reader, four device notes, the exemplar list), `preamble_wording.dart`, `round_1.dart` with its dry run (`round_1_dry_run_test.dart`: the whole round on fake answers) and its live test. `flutter test test/eval/story_quality`: 92 passed, 2 skipped. Adjustments, each with its reason:
  - **Stories:** 26 cells (the matrix's 24 and `sarcastic` for young children a second time and for grown-ups), each on one drawing of set M and one picture of set R, the language chosen apart from the drawing (cell i: drawing i mod 4, German when i div 4 is even; picture i mod 3 in the other language). Reason: round 0 could not tell the language from the drawing on set M; 48 child stories per preamble wording (Decision 7) and the three audiences of `sarcastic` need the two cells.
  - **A fifth arm, A2** (the one call with the draft cards, no plan field): it tells the cards' part from the pipeline's (the plan's ablation "cards on, pipeline off"), and B is A2 plus the plan field.
  - **Volume re-planned to round 0's real costs:** the screen reads every story of every arm; the panel compares the same story of two arms (same cell, drawing and language), 16 pairs against A for the two arms the screen ranks first, 6 for the others, 10 for D against C, and fewer for the ablations (`Round1Counts`). Reason: a panel comparison costs 0.025 USD, not 0.01.
  - **The known-groups check is not repeated:** round 0's panel passed it and is the same.
  - **The staging screen counts a clear day as no weather set** (`unsetWeathers`), as the brief asked after PR #230; the committed stories' fixture and the free-look table are recounted (0.776 and 0.794 of scenes instead of 1.0), and round 0's stories of this round's cells are recounted as the baseline of stop rule 2a.
  - **The gateway's size limit is counted apart** (`failedAtLimit`): round 0's lost repair, and a first request too large to send (the one call with the craft in its instructions is over 22,000 characters on the drawings with the most figures). Neither is fixed here (no app change); a comparison's validity rule holds neither against a side.
  - **Exemplars are passages of plan 1's verified texts**, named by their lines in `exemplars.json` and cut when loaded, so no second copy can drift. No new Holmes passages ("A Scandal in Bohemia", "The Blue Carbuncle") and no Hauff: the two verified Doyle texts give the detective voice in English ("Silver Blaze", "The Red-Headed League"); German detective stories get no verbatim exemplar in this round (to plan new-cards). Reason: a new text needs its source comparison, which is plan 1's hand-run check.
  - **`preambles_under_test.dart` is `preamble_wording.dart`:** a file ending in `_test.dart` is run as a test.
  - **The full length** is written by `LongPlayAuthor`: the app's author, with a story that is only longer than today's 90 seconds taken as written. Reason: the app's limit would turn every full-length story into a failure.
  - **Card passes (T4)** are card files of their own (`cards/passes/pass-<n>.json`, only the rewritten cards), written as an arm `W-p<n>` on the cells of those cards and compared with the stories before.
  - **The spice `trueFact` is not dealt:** it needs a fact card (plan fact-cards).
  - Shared code: `asking.dart` (how a round asks its judges and keeps every answer) is taken out of `round_0.dart`; `story_eval.dart` takes a deck, a writer and a hook on each send; the safety judge can read against a given wording.
- T2 (2026-12-27): the pipelines, 52 stories per arm. Valid: A 50, A2 37, B 30, C 50, D 51; pairs against A: A2 16 of 16, B 16 of 16, C 6 of 6, D 5 of 6; D against C 2 of 10. **Decision 4: C** (plan and play in one text call, then the stager); the edit step is dropped. The stop condition (validity of C or D below 80 %) did not apply. Adjustments:
  - **The answer cap of a plain-text call raised from 4,000 to 10,000 tokens, and a cut-off play is asked again.** Reason: the default writer reasons for up to 4,000 tokens before the play; the first run lost 14 of C's and 4 of D's plays to the cap, a limit of the rig and not of the pipeline (0.07 USD to ask them again).
  - **The lost repair and the request limit are counted apart** (`lostRepair`, `requestTooLarge`), and A2 and B fail the stop rule's validity on them. Reason: they are the app's limits (round 0's finding), but a pipeline that runs into them more often does stage fewer stories.
  - **The staging question on C and B, 11 and 5 stories.** Reason: B was the screen's first arm and the runner-up; only 5 of its stories of the 11 asked were valid.
  - **Stop rule 2a:** C passes (signal 1 falls by exactly 10 %, the others hold or rise; the staging question 3.42 against round 0's 3.08). Fewer times of day are set (16 of 50 stories against 38 of 50): noted for plan 6, with the fix (the play names each scene's time and weather).
- T3 (2026-12-27): on C: exemplar, beat summary, no spice, the reworded child preamble (48 child jobs), the full length (set M), Haiku, Flash and Sonnet for plan and play; the pairs, the staging question, the safety judge. Results in the page's "Round 1". Adjustments and findings:
  - **The model comparisons ran with two judges** (the judge of the candidate's family left out). Reason: the panel's substitute `qwen/qwen3-vl-235b-a22b-instruct` has no endpoint under `data_collection: "deny"` (26 refused requests, nothing paid), and the second substitute is Gemini Flash itself; a pair with one vote each is undecided. Plan 11 needs a substitute that accepts the policy.
  - **12 more Flash stories of set M** (`flashSetMJobs`, 20 instead of 8). Reason: Flash writes shorter plays, and only 4 of its first 8 matched the default writer's in length; the owner's page needs six model pairs of set M.
  - **The full length: 14 of 26 valid.** 10 plays were stopped by the gateway's limit of 12,000 characters for a story's material, 2 by the repair limit; not worked around (the app is not changed here); plan 6 raises the limit with `ScriptLimits.maxLength`.
  - **Safety: C does not meet "no new breach" under today's child wording** (3 of 50 against A's 0; all against "gentle, no mockery", none against a hard limit; 0 under the reworded limits). Not decided here: it goes to the owner with Decision 7.
  - **Decision 7's 48 stories per wording:** 46 and 45 were valid of the 48 asked; reported as they are.
  - **Decision 8:** the verbatim exemplar loses to the beat summary (3 of 12), no leak in 28 stories; exemplars are not used in the prompt.
- T4 (2026-12-27): two passes, each as a card file (`cards/passes/pass-1.json`, `pass-2.json`). Pass 1 (`slapstick`, `serious`, `fable` rewritten; the screen's weakest cells of C, since C's six pairs against A cannot rank cards): 3 of 5 pairs, kept. Pass 2 (the child audience card with child-sized trouble, the stager's card asking for a time and a weather): 2 of 6 pairs, 3 safety findings as before, signal 1 at 0.606: not kept. Adjustments:
  - **A pass may rewrite any card kind** (an audience, core or step card reaches every story it is dealt to) and is compared with C on the jobs no earlier pass reached; the pass arms are read by the safety judge. Reason: pass 2's cards are not a tone or a genre.
  - **No third pass; 0.86 USD stays unspent.** Reason: what was left to try (the play naming its scenes' time and weather; a gentler craft core) changes the play step itself and belongs to plan 6, with pairs it can no longer pay for here.
  - **The kept pass is not merged into `cards/cards.json`.** Reason: `cards.json` stays the deck the round's numbers were measured with; plan 7 starts from it with `pass-1.json` on top (`DraftCards.withPasses(1)`).
- T5 (2026-12-27): the owner's page (12 pairs of set M: six on the length, six on Flash against the default writer) created as a private artifact, never shared: https://claude.ai/artifact/T1LsjRXzedwJQVzeJBxrfP (the whole text read before; the key and the panel's choices are local, `build/eval/story-quality/round-1/pairs-r1.*`). The decision record, the measured Kritzel AI table and the three questions are in `docs/evaluations/story-quality.md`, "Round 1"; `docs/log.md`, `TASKS.md` and FIRST_DRAFT.md updated; the free look's weather row corrected (`clear` is no weather set). Spent: 6.7855 of 7.65 USD (the ledger's eight rows); the key holds 20.55 USD; the reserve untouched.
  - **Round 0's owner code arrived through the coordinator** (`KT-r0-RLLRLLRRLLLL-2G`, checked against the local key: 10 of 12 with the panel) with the owner's feedback ("the pairs were not great choices …": classics known at once, cut-short texts). Recorded on the page under round 0, with the note that the agreement is weakened by it. **Applied to round 1's page:** it holds no references and no excerpts, only whole stories of our own variants for the same drawing and request (full against short, Flash against the default writer), which is what the page already was; the rule is written down for the later rounds. Round 1's code has not arrived.
- Follow-up recorded (2026-12-27, through the coordinator, 0 USD): the owner's wish for newer public-domain references (authors who died in 1956 or earlier) and a deeper craft study, as a line in `TASKS.md` under the batch, for plans 7 and 11; the plans' revision is the coordinator's after this PR.
- Gates (2026-12-27): format, `flutter analyze`, `flutter test` (4831 passed, 32 skipped), boundaries, SPDX, licences, website and store texts, the OKF validator (conformant): all pass. `/code-review` at medium effort on the branch: six findings, five fixed (the stop rule's validity no longer credits stories lost at the size limits, as the page says; a play lost to a network error or a provider's error in a 200 answer is asked again; the full length of arm B keeps its plan field; stories the runner skips at the cap mark the round as stopped; an answer without the play marker is split at its last title line). Not fixed: a one-call arm's story whose provider call failed is asked again on every run and is in neither `asked` nor `valid` (no such failure in this round's runs; a counted kind of failure is plan 11's when it reuses the rig). The fixes change no number of the round: the decision does not depend on the removed credit (C 50 valid against A's 50).
- Delivery intent (2026-12-27): push `feat/round-1-variants` (with plan 3's two notes commits) and open the PR; not merged here, the coordinator watches CI.
- Delivery result (2026-12-27): pushed, head 8514b206; PR https://github.com/AlSherif/kritzel-theater/pull/232; runs CI 52110886196, Platform 52110886365, CLA 52110886215 (completed). Not merged here: the coordinator watches CI and merges; this note stays local until then.
- Done: merged 2026-12-27 as PR #232 (merge commit 8f09dda8); 6.7855 of 7.65 USD spent; the owner's three questions (default writer, full length, child preamble) and the round 1 pairs code are open. Not to be resumed.
