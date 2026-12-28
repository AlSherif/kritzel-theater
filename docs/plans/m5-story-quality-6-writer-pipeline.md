---
type: Plan
title: "M5 · Story quality · 6/11 · The writer as a pipeline: plan, play, edit, stage"
description: "Sixth plan of the batch: the app's writer becomes the pipeline round 1 confirmed (ADR-0038): `stories/playwright` gets the `StoryPlan`, the `Play` and the `Playwright` port with its adapter on plain-text requests; `WriteStory` orchestrates deal → plan → play → edit → stage → check and reports progress per step; the stager takes the play's lines by reference (LLM format 4) and can't change a spoken word; change rounds, own lines, one tap and translation keep working; the single call stays as a switchable fallback; a live check up to 0.50 USD."
tags: [plan, stories, writing, playwright, pipeline, llm, format, use-case, budget, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: writer-pipeline
milestone: M5
batch: "Story quality"
revision: 1
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 6/11 · The writer as a pipeline: plan, play, edit, stage

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 6. Inputs:
- [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md), decisions 1, 3, 4 and 6;
- round 1's decision record ([story-quality](../evaluations/story-quality.md), "Round 1": the confirmed variant,
  the length, the edit step) and the rig's prompts in `test/eval/story_quality/pipeline/` and `cards/`;
- plans [craft-cards](m5-story-quality-3-craft-cards.md) (the part, the deck) and
  [writer-slot](m5-story-quality-5-writer-slot.md) (text requests, the slot `writer`);
- the owner's answers of 2026-12-26, verbatim: Q1 "ok"; Q2 "sure maybe write it slowy in the theme heading style,
  add some more text, like input or something else that fits, if it takes longer." (the progress this plan reports
  is what plan 9 shows); Q4 "as recommended but i tend to yes.";
- `lib/features/stories/writing/`: `domain/write_story_use_case.dart` (`WriteStory`), `domain/script_author.dart`
  (`ScriptAuthor`, `AuthoredStory`, `AuthorProblem`), `domain/story_request.dart`, `domain/own_lines.dart`,
  `data/openrouter_script_author.dart`, `data/llm/` (format 3: `story_llm_format.dart`, `story_llm_mapping.dart`,
  `staging_format.dart`, `staging_mapping.dart`, `story_llm_instructions.dart`); `docs/modules/stories.md`,
  "Writing (part)".

Mode **detailed**: the core write path, a new LLM format version, paid requests.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** after plans 3, 4 and 5, **and after plan 8 of "Lights & stage" (writer-lights) is merged**: both
edit `story_llm_instructions.dart`, the staging format and the mapper. Until then it waits; the coordinator
settles the order in `TASKS.md`. Branch `feat/writer-pipeline`. If round 1 confirmed variant B, this plan shrinks
to Decision 9; if none, it is withdrawn.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome** (written for variant D; for C the edit step is off by configuration):
  - `playwright/domain`: `PlayCommission`, `StoryPlan`, `Play`, the port `Playwright`, the pure checks;
    `playwright/data`: `OpenRouterPlaywright` on text requests of the slot `writer`;
  - `WriteStory.write` runs: deal → plan → play → edit → stage → check, and reports
    `WriteProgress` (`dealt(cards)`, `planned(title)`, `played(firstLine)`, `edited`, `staged`) on a stream the
    caller may ignore;
  - the stager receives the play with numbered lines and answers in LLM format 4, naming lines instead of typing
    them; every spoken word of the stored script is the play's;
  - the family's own lines are fixed lines of the play, word for word and in order, checked on the play (not only
    on the script);
  - a change round: `playOf(script)` derives the play; a change of the story reruns from the play step with the
    old play, the plan when the session still has it, and the family's request; a pure staging change ("make it
    night", decided by a small rule on the request's words and, when unclear, treated as a story change) reruns the
    stage step only;
  - one estimate before writing covers every step and a possible repair; consent and the cost gate are asked once;
  - cancel stops between steps and inside a step as today; what was paid for is kept and reported (`AuthorProblem`
    carries the sends);
  - a developer switch (`KRITZEL_WRITER=single`, and a constant the lab can flip) writes with today's single call;
  - with full length kept by round 1: `ScriptLimits.maxLength` is 200 s, the plan chooses "short" or "full" unless
    the commission names one.
- **Acceptance:**
  - unit tests (`test/features/stories/playwright`, `…/writing`):
    - the plan parser reads every label of the plan prompt, keeps an unknown label (ADR-0026), and accepts a plan
      with a missing optional label; a plan without beats or a title is a problem with one repair;
    - the play parser reads speakers, lines and bracketed stage business, in German and English; the checks:
      own lines kept, at most the length band's words (+15 %), speaking roles are figures of the commission or the
      narrator;
    - format 4: the mapper fills each referenced line; a reference twice, a missing line or an unknown reference is
      a problem for the one repair; after it, a missing line is appended to its scene in order (counted as a need),
      never dropped; `spokenLinesKept(play, script)` holds for every mapped fixture;
    - `WriteStory`: the order of steps, progress events, a failure in each step (`WriteFailed` with the paid sends),
      cancel between steps, `WrittenLate`;
    - the change round's two paths; `playOf` round-trips a staged story's lines;
    - the estimate sums the steps;
  - the dry-run evals (`story_eval_dry_run_test.dart` and a new `pipeline_dry_run_test.dart` on a fake OpenRouter
    with text and JSON answers) pass;
  - widget tests of "Make a story" and the review at phone and tablet sizes (portrait, landscape) pass with a fake
    `WriteStory` that emits progress (the busy overlay still shows; plan 9 changes its look);
  - `integration_test/make_story_test.dart`, `one_tap_story_test.dart` and the change-round test pass on Android
    phone and tablet in CI with the fake author and playwright wired through `appOverrides()`;
  - the live check (Decision 8): on 16 cells of the matrix, valid stories at least round 1's rate for the variant
    minus one story; no changed spoken word; references wrong after the repair in at most 5 % of stories; the
    median wait at most 30 s (35 s at full length);
  - `python3 scripts/check_boundaries.py`; `writing` stays under 9,000 lines and its new size is recorded.
- **Non-goals:** the new card texts, "sarcastic", the preamble (plan 7: this plan ships the craft core and step
  prompts, and today's tone, genre and idea texts); fact cards (plan 8); the wait screen's look (plan 9); the
  storage format (plan 10: nothing new is stored here); translation (unchanged, structured).

## Repository and architecture
- **`playwright/domain/`** (pure):
  - `play_commission.dart`: `PlayCommission` (figures: name, kind, tags, "makes sounds"; places in plain words;
    wish; own lines; `DealtCards`; audience id; language; length or null);
  - `story_plan.dart`: `StoryPlan` (premises, obvious, choice, want, obstacle, turn, cost, lastImage,
    runningElement, voices by figure, beats, title, length, `extras`, and `text`, the plan as written);
  - `play.dart`: `Play` (title, `PlayLine`s: speaker or narrator, text, stage business before and after; `text`);
    `playOf(Script)` lives in `writing` (it knows the script's steps) and builds a `Play`;
  - `playwright.dart`: `abstract interface class Playwright { Future<Planned> plan(PlayCommission);
    Future<Played> write(PlayCommission, StoryPlan); Future<Played> edit(PlayCommission, StoryPlan, Play);
    Future<Played> revise(PlayCommission, StoryPlan?, Play, List<String> requests); Future<double?>
    estimateCostUsd(PlayCommission, {required bool edit}); }`; results carry the cost and sends; problems are
    `PlaywrightProblem` (AI failed, unsuitable, invalid, own lines lost), mapped one to one to `AuthorProblem` by
    `writing`;
  - `play_checks.dart`.
- **`playwright/data/`**: `openrouter_playwright.dart`; `prompts/` as Dart string builders that read the deck's
  `core` and step cards (the texts come from `cards.json`, moved from the rig); the labelled-text parsers.
- **`writing/domain/`**: `write_story_use_case.dart` (the orchestration, `WriteProgress`); `story_request.dart`
  (builds the `PlayCommission` beside the `StoryRequest`; it is 859 lines, past its cap of 750: the commission's
  builder goes into a new `play_commission_source.dart`, nothing else is added there); `script_author.dart`
  (`ScriptAuthor.stage(StoryRequest, Play)` beside `write`, which stays for the fallback; `change` gains the
  stage-only path).
- **`writing/data/llm/`**: format 4 (`story_llm_format.dart`: the version, `line` on narration and dialogue steps;
  `story_llm_instructions.dart`: a staging-only instruction text without "You write …", with "Stage this play;
  name each line once, in order; add no line"; `story_llm_mapping.dart` and `staging_mapping.dart`: references).
  Format 3 stays readable (the fallback and recorded answers).
- **Wiring**: `writing/presentation/writing_providers.dart` (`playwrightProvider`), `lib/app` overrides for tests.
- **Fakes**: `test/support/` gets a `FakePlaywright` beside the fake author.

```mermaid
sequenceDiagram
  participant S as Screen (maker, one_tap)
  participant W as WriteStory (changed)
  participant P as Playwright (new, slot writer)
  participant A as ScriptAuthor.stage (new, slot story)
  S->>W: write(story)
  W->>W: build request and commission, deal cards
  W-->>S: dealt
  W->>P: plan(commission)
  P-->>W: StoryPlan
  W-->>S: planned(title)
  W->>P: write(commission, plan)
  P-->>W: Play
  W-->>S: played(first line)
  W->>P: edit(commission, plan, play)
  P-->>W: Play (revised)
  W->>A: stage(request, play)
  A-->>W: script with the play's lines by reference
  W->>W: validate, one repair, store
  W-->>S: Written
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Variant | The one round 1 confirmed by plan 4's Decision 4; the steps are a small configuration (`WriterSteps`: plan and play as one call or two, edit on or off) so a later round can change it without code | The owner, Q1: "ok", if round 1 confirms it | owner 2026-12-26 |
| 2. Lines by reference | LLM format 4 as ADR-0038, decision 4; the fallback (typed lines with `spokenLinesKept` and one repair) is built only if the live check misses the 5 % mark | A spoken word can't change, the answer is shorter | ADR-0038 |
| 3. The plan is plain text with labels | Parsed leniently; the text itself is kept in `StoryPlan.text` | A JSON plan would bring the format's cost back into the thinking step (Tam et al. 2024) | report §2.8 |
| 4. Progress is a stream beside the result | `write` keeps returning `Future<WriteEnd>`; progress goes to an optional sink | Callers that don't show progress (tests, one tap's chain) don't change | ADR-0002 amendment (use cases) |
| 5. Own lines | Given to the play step as fixed lines; checked on the play and again on the script | Today's rule, one step earlier | plan script-author, Decision 4 |
| 6. Change rounds | A story change reruns from the play; a staging change reruns the stage step. The rule that tells them apart is a pure function with a word list (light, weather, time, place, size, side, music, effect words in German and English); a request it can't place is a story change | Rerunning the play for "make it night" would rewrite lines the family liked | report §4.2 |
| 7. Nothing new is stored | The plan lives in the session; a reopened story's change round runs without it | Storage format v8 waits for v7 of "Themes & design" (plan 10) | ADR-0038, decision 6 |
| 8. Live check | Up to **0.50 USD** on the eval key: 16 cells on the confirmed writer model (and the default, if they differ), one round, through the app's own `WriteStory` | The rig measured prompts, not this code; references are new | plan 1, Decision 1 |
| 9. If round 1 confirmed B | Only: a `plan` string first in the writer's schema (format 4 without references), the craft core in the instructions, no new port | The cheapest form that was measured to help | plan 4 |
| 10. The fallback's life | The single call stays behind the developer switch until the final round (plan 11) confirms the pipeline on the whole matrix; plan 11 removes it | A way back while the stage work lands around it | ADR-0038, consequences |

## Tasks
### T1 — The play's model and parsers
- `playwright/domain` and the parsers with their tests; fixtures from the rig's answers of set M (made-up drawings).
- Check: `flutter test test/features/stories/playwright`.

### T2 — The playwright's adapter
- `OpenRouterPlaywright`, the prompts from the deck (the `core` and step cards added to `cards.json`, format minor
  version raised), the fake, the dry run.
- Check: `flutter test test/features/stories/playwright test/eval/pipeline_dry_run_test.dart`.

### T3 — Staging by reference
- Format 4, the staging-only instructions, the mapper, `stage`, the repair, `spokenLinesKept`.
- Check: `flutter test test/features/stories/writing`; the round-trip tests of the mapper still pass for format 3.

### T4 — `WriteStory`
- The orchestration, progress, the estimate, cancel, failures, the developer switch; `maker` and `one_tap`
  controllers pass the sink through (no UI change).
- Check: `flutter test test/features/stories`; `python3 scripts/check_boundaries.py`.

### T5 — Change rounds and `playOf`
- The two paths, the rule, the tests.
- Check: `flutter test test/features/stories/writing`; the change-round integration test.

### T6 — Length (only if round 1 kept it and the owner agreed)
- `ScriptLimits.maxLength`, the asked limits in the prompts, the validation's tests; the theater's and the
  editor's tests that assume 90 s.
- Check: `flutter test`.

### T7 — Live check
- Prerequisite: T1–T5 green. Run Decision 8's check; write the numbers.
- Stop if: the cap is reached; or validity is more than two stories below round 1's (report before changing
  prompts); or references miss the 5 % mark (build Decision 2's fallback, rerun the 16 cells within the cap).
- Check: the thresholds of Acceptance; the ledger row.

### T8 — Docs
- `docs/modules/stories.md` ("Playwright (part)", "Writing (part)": the flow, format 4, the sequence diagram
  above without its new/changed marks), ADR-0038 (status: accepted for the confirmed variant; the live check's
  result), ADR-0003 (a note: LLM format 4), `docs/evaluations/story-quality.md`, the glossary (plan, play,
  commission, stager), `docs/log.md`, `TASKS.md`. Run `document-with-okf`.
- Check: the OKF validator; `python3 scripts/check_boundaries.py`.

## Verification
All gates of CLAUDE.md "Build & test"; `make_story_test`, `one_tap_story_test` and the change-round test on
Android phone and tablet in CI. No native change: no local iOS run. Deferred to the owner: one written story on a
phone and a tablet (listed in `TASKS.md`).

## Authority
Repository edits in `lib/features/stories/**`, `lib/app/**` (wiring), `assets/stories/**`, `test/**`,
`integration_test/**`, `docs/**`, `TASKS.md`. Agreed extension, with the batch's approval: paid OpenRouter requests,
text only (made-up drawings' descriptions), up to 0.50 USD on the owner's eval key, `provider.data_collection:
"deny"`. No dependency, no storage format change. VCS writes as the batch pipeline describes.

**Blocking questions:** none of its own; it starts only when round 1 confirmed a variant (plan 4) and the owner
answered the length question (plan 4, Decision 6; without an answer T6 is left out).

## Review
Revision 1: self-review (2026-12-26): the port's shape, the format's change and the change round's two paths are
settled; the conflict with "Lights & stage" plan 8 is an ordering rule; the storage format is untouched. Approved
by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
- Start (2026-12-28): branch `feat/writer-pipeline` from `origin/main` at 2572e98a (baseline b25b0636; "Lights &
  stage" closed, plan 8 writer-lights merged as PR #245); the tree was clean, nothing of the owner's to preserve.
  What changed since the baseline, and how this run takes it:
  - **The confirmed variant is C** (round 1, Decision 4): the plan and the play in one text answer, no edit step,
    then the stager. `WriterSteps.pipeline` is that; the port also has `plan`, `write`, `edit` and `revise`, and
    one more method than the plan lists, `planAndWrite`, for the one answer.
  - **The writer slot** (plan 5): Gemini 3.8 Flash writes plan and play on `AiModelSlot.writer`, Muse Ember 1.1
    stages on `story`; kept (the owner).
  - **Length** (the owner, 2026-12-27: "sure"; a choice beside the short story, short the default): T6 is built.
    A commission without a length is asked short, not "the plan chooses" (the owner's answer; the full length with
    Flash would also go past Kritzel AI's 0.0072 USD a story). Nothing offers the full length to a family yet
    (the brief's `length` is plan 10's, the choice's place plan 9's); `StoryToWrite.length` carries it for the
    lab and the evals.
  - **Four audiences** (ADR-0039): the commission's audience id may be `little`; its play is asked at
    `lengthLittle` (45 to 60 seconds) whatever length was named. An audience without its own audience card gets
    the child's (main's deck has none for `little`; plan 7 brings it). Every step goes through the gateway, which
    puts the audience's preamble first.
  - **The deck stays main's** (plan 7's `cards-2.json` is not pulled in): the tones, genres and ideas as they are;
    added from round 1's rig, word for word: the craft core, the audience cards `child`, `teen`, `adult`, the
    language cards and the steps `plan`, `play`, `planAndPlay`, `edit`, `lengthShort`, `lengthFull`; new:
    `lengthLittle`. The prompts read every card by kind and id and nothing else of the deck, so plan 7 swaps the
    file without touching the pipeline. The change round's task and the repair's wording are mechanics and stay
    in code (plan 7's deck has no card for them).
  - **One sentence added to the `play` step card** (round 1's note for this plan, "The stage"): each scene opens
    with a line of stage business naming the time of day and the weather or light, a light says where it comes
    from, and a change of light or weather is said where it happens. **For plan 7:** `cards-2.json`'s `play` step
    needs this sentence too when it replaces the deck; its `stage` step card is not read by the app (the stager's
    task is the format's and lives in `writing`).
- T1 done (2026-12-28): `playwright/domain` (`PlayCommission` with `PlayLength`, `StoryPlan`, `Play`, the port
  `Playwright` with `WriterSteps`, results and problems, `play_checks.dart`), the parsers in `playwright/data`
  (`plan_text.dart`, `play_text.dart`), the card file at version 2 with the kinds `core`, `audience`, `language`
  and `step` (schema `story-craft.v2.schema.json`; version 1 still reads). Decisions: the card file's version is
  an integer, so "minor version raised" is 1 → 2; a speaker the commission doesn't list is no problem (a name
  that is a word of another language is said in the story's language), a silent figure that speaks, more than
  six speakers and a figure speaking without figures are; a play's problems never make it unusable (asked again
  once, kept when the second answer is no better), only an answer no play can be read from does; a lost own
  line is reported with the play and not thrown (the stage's check reports it with the story the family may
  keep, as today). Fixtures: two of round 1's answers for the made-up night camp drawing.
  `flutter test test/features/stories/playwright`: 41 passed.
- T2 done (2026-12-28): `OpenRouterPlaywright` (text requests on the slot `writer`, the gateway's one loop with
  the play's check and a repair request of its own, the failures one to one), the prompts
  (`data/prompts/play_prompts.dart`, from the deck's cards; the commission as plain words), `playwrightProvider`
  and `writerStepsProvider` (the developer switch `KRITZEL_WRITER=single`; in `playwright/presentation`, beside
  the adapter they wire, not in `writing`), `FakePlaywright`. The dry run of the whole pipeline needs
  `WriteStory` and comes with T4. `flutter test test/features/stories/playwright`: 56 passed (every audience's
  preamble before the step's instructions, `little` at its own length).
- T3 done (2026-12-28): staging by reference. `ScriptAuthor.stage(request, play)` on the slot `story` with the
  stager's instructions (`stageInstructions`: the stage's whole grammar and every light, weather and effect word
  and mapper rule as before, nothing about writing a story), LLM format version 4, `resolveLines`
  (`data/llm/line_references.dart`), `spokenLinesKept`, `playOf` and `isStagingRequest` (in `playwright/domain`,
  on `script` only), `commissionOf` (`writing/domain/play_commission_source.dart`), the stager's requests and
  their budgets (`data/stage_requests.dart`). The single call's instructions are byte-identical to before (the
  two texts share one body). Decisions and deviations:
  - **A line is named in the `say` step's `text` (`"L4"`), not in a new `line` field** (the plan's sketch): the
    schema stays as it is, because a new field would grow the grammar the structured output is held to (the
    limit the story spike met); a line typed word for word is still recognised.
  - **Wrong references never block.** A line named twice, missing, unknown or out of order is told to the
    gateway's one repair; after it the app puts it right (the second naming left out, a missing line put back
    after the line before it in its scene) and counts it in the story's needs (`LineNeeds`), so every line of
    the play is said once and no paid answer is dropped. A narrator's line is always the narrator's; a figure's
    lines go to the role most of them were given to. A staging whose script still doesn't say exactly the
    play's lines (a scene's steps unreadable, a role over the cast's limit) is blocked: no story passes with a
    changed line. Decision 2's fallback (typed lines) is therefore not built unless T7 misses the 5 % mark.
  - **The play's own lines are checked on the play only** (Decision 5 says "again on the script"): with lines
    by reference the script says exactly the play's lines, so the second check can find nothing; the stage step
    sends no own-lines repair.
  - **Round 1b's finding** (stage business that doesn't show the story): the stage task says that what a line or
    a bracket says happens is a step right before or with that line, that a figure the story hasn't brought in
    isn't in "start" and enters when the story says so, that whoever speaks is on stage, and that there is no
    movement, light or effect the play gives no reason for.
  - **A staging change reruns the stage step** (Decision 6, as worded): the play, the staging so far without its
    steps (the cast, each scene's place, look and who stands where; left out when there is no room) and the
    family's changes; the answer is a whole staging. A first design that sent the staged story and took back
    only the changed scenes did not fit the gateway's 22,000 characters for about half of round 1's stories.
  - **Request sizes (the follow-up of writer-lights; review "Lights & stage", H2), settled:** the request is
    split, so the wish and the craft cards (plan 7's too) go to the playwright and the stage's grammar and
    vocabularies to the stager. Taken from H2: (1) each section of the stager's request has a budget
    (`StageBudget`: instructions 11,000, vocabularies 4,400, staging wish 600, the play 2,400 or 4,400 for full
    length, the family's material the rest: 3,600 or 1,600) and `test/eval/stage_budget_test.dart` holds the
    longest instructions and all 249 eval requests to them with the largest play (measured: instructions 10,718
    with a restaging, vocabularies 3,979, wish 535, the largest brief material 2,941, the longest request
    21,974); (2) the repair is counted without the answer it repairs: the sheet and the play give way to the
    answer in five steps, the last without the vocabularies and with the play as cues, which leaves the answer
    at least 8,562 characters (round 1's longest answer with numbered lines: 7,232; the single call's repair
    left about 4,300); (3) room for what is coming: 282 characters in the instructions, 421 in the vocabularies
    (plan B's props), and format v7's brief and plan 7's cards go to the playwright's request, which is at
    most about 9,000 characters. The stager's sheet leaves out what only a playwright reads (tags, the
    placements' descriptions, the wish and the cards' texts) and gets brief when needed: figures the play doesn't
    name without their description, library candidates it doesn't name left out. `ScriptAuthor.canStage` says
    before the play is paid for whether a play of the asked length fits (a full play fits 233 of the 249 eval
    requests; a short one all). Not done: the gateway's limit itself (`ai_access`, outside this plan).
  - H6 (`_needsLightEffect`) untouched.
  `flutter test test/features/stories test/eval`: 1,725 passed (32 skipped); `flutter analyze` clean; `check_boundaries.py` 0
  violations; `writing` has 8,646 lines.
- T4 done (2026-12-28): `WriteStory` runs the pipeline (deal → plan and play → stage) with the playwright and
  the stager behind their ports, reports each step (`WriteProgress`: dealt with the cards, planned with the
  title, played with the first line, edited, staged), sums the estimate and what was paid over the steps, stops
  between two steps when the caller stopped waiting, says with its failure what the sends so far cost, and keeps
  the single call behind `writerStepsProvider` (`KRITZEL_WRITER=single`). `StoryMakerController.writeProgress`
  and `OneTapController.writeProgress` hold the last step (no UI change; the playbill of plan 9 shows it). The
  device tests' fake gateways answer the playwright's request with the story's play and the stager's with the
  story (`integration_test/support/pipeline_answers.dart`). `test/eval/pipeline_dry_run_test.dart` runs the
  app's `WriteStory` with the real playwright, stager and gateway on a fake OpenRouter. Checks:
  `flutter test test/features/stories test/eval test/architecture` green, `check_boundaries.py` 0 violations
  (no new dependency between parts: `writing → playwright` and `maker`, `one_tap → playwright` were there);
  **`writing` is 8,921 lines** (limit 9,000; 8,646 after T3), `playwright` 2,265. Decisions:
  - **`WriteProgress` and the play's steps (`writePlay`) live in `playwright/domain`**, not in `writing`: they
    know only the playwright's port, and `writing` stays under its limit.
  - **A full play is written short when the stager would have no room for it** (the request's size, T3), with
    the need "a short play (no room for a full one)" on the story; nothing is refused for it.
  - **A play the language check flags can't be shown "anyway"** (`AuthorUnsuitableAnswer` without a story):
    the stager's request would carry the flagged words and the gateway's check of outgoing text would refuse
    it. Letting a parent stage a flagged play needs a way through that check, which is `ai_access`'s and not
    this plan's: a follow-up in `TASKS.md` for the owner. A flagged staging keeps "Show anyway" as before.
  - **Cancel between two steps stops before the next paid send and stores nothing**
    (`WrittenLate(stored: false)` with the sends and their cost): the play alone is no story the library
    could hold (no storage format for it before plan 10). Inside the stage step it is as before: the story
    that arrives late is stored as a draft.
  - **Consent and the cost gate are asked once, with the slot `story` and the summed estimate**, as before;
    the one-tap screen asks `WriteStory.maxCostUsd` instead of the author's.
  - **The stored `answer`** (what the writer said, for the wishes' report) is the stager's answer, with line
    numbers in place of the words.
  - **The word check guard** (`test/architecture/language_check_instructions_test.dart`) now also reads the
    stager's instructions and the deck's 13 prompt cards (53 cards in all).
- T5 done (2026-12-28): change rounds. A request that only stages (`isStagingRequest`: a staging word, no
  story word, no quoted text, at most 6 words; anything unclear is a story change) reruns the stage step on the
  story's own play (`playOf(script)`) with the staging so far and the requests; any other request goes to
  `Playwright.revise` with the old play and "Scene n: …" for a scene's request, then the stager stages the new
  play. A story whose script has steps the app doesn't know, or no spoken line, and every story under the
  single switch, changes with the old change round. Covered by `write_story_pipeline_test.dart` (both paths,
  the fallbacks), `stage_by_reference_test.dart` (the rule), the maker's widget tests and
  `integration_test/make_story_test.dart` (a scene's change through the fake gateway). The session doesn't
  keep the plan yet (`revise` gets none): plan 10 stores it with the story.
- T6 done (2026-12-28): `ScriptLimits.maxLength` is 200 seconds (it was 90); the stager's instructions and the
  repair hint name the limit from the constant. The single call still asks for 30 to 90 seconds, the playwright
  for the commission's length (short 60 to 90 seconds, full two to three minutes, the little ones' 45 to 60
  seconds). `flutter test` (the whole suite): green after the script tests were moved to the new limit.
  - **Deviation: a stage set's play-through keeps 90 seconds** (`ScriptLimits.maxPlayThroughLength`, used by
    the theater's `stage_set_show.dart`, a path the plan doesn't name). The plan expected only the theater's
    tests to change; with the constant alone a family's "Play through" of a long stage set would have grown from
    90 to 200 seconds, which nobody asked for. The theater's tests are unchanged.
  - T4 and T5 share one commit (the change rounds live in the same use case as the first write).
- T7 done (2026-12-28): the live check, through the app's `WriteStory` with the shipped models (Gemini 3.8 Flash,
  Muse Ember 1.1) and the gateway's preambles and word check, 16 cells of set M, four for each audience (`little`,
  `child`, `teen`, `adult`), four at full length. On the shipped state: **16 of 16 valid** (threshold 14), **no
  changed spoken word, no line reference wrong after the repair**, median wait **19.5 s short** (30 s), **36.0 s
  full length** (35 s; four stories, three of them with a repair). Over all 42 stories of the check: 42 valid,
  0 and 0, 19.2 s short (29 stories), 31.0 s full (13 stories). Numbers and findings:
  `docs/evaluations/story-quality.md`, "The pipeline in the app: the live check". **Spent 0.3501 of 0.50 USD**
  (the key's usage 10.5892 → 10.9393; six ledger rows).
  - **The full length's wait misses its mark by one second in the 16-story run and meets it over all full-length
    stories.** Not a stop rule of T7 (those are the cap, validity and the references); reported to the owner.
    The full length is not offered to families yet.
  - **Two faults found by reading the stories, fixed and checked again:** a verse's running lines and a
    speaker alone on its line were read as stage business (the play card's sentence, the reader, a repair for
    lines read by guess), and a play of 20 words passed (a play under half its band's fewest words is asked
    again). Plan 7's deck has to carry the play card's two added sentences (T1's and this one).
  - **Set M only.** Set R's scan records are not on this worktree's path (`KRITZEL_REAL_SCAN_RECORDS` unset),
    and the check counts mechanics, not quality: the final round reads the stories of both sets.
  - **The validity threshold** is read as 14 of 16: round 1's 50 of 52 for C is 15.4 of 16, less one story.
  - Cost per story: 0.0065 USD short without a repair, 0.0083 USD on average over the 16 (Kritzel AI budgets
    0.0072): a follow-up in `TASKS.md` for the owner.
- T8 done (2026-12-28): docs. `docs/modules/stories.md` (the parts list, the level-2 diagram's labels, "The play
  (plan writer-pipeline)", "The pipeline", the caps, the sizes), ADR-0038 "As built", a note in ADR-0003 (LLM
  format 4), `docs/architecture/architecture.md` (the ports, the parts' words, "Make a story", the ADR list), the
  glossary (play, playwright, stager, line reference, full length), `docs/log.md`, `docs/evaluations/story-quality.md`
  (the live check, six ledger rows), `TASKS.md` (the task ticked; the writer-lights size follow-up settled; the
  follow-ups: a flagged play, Kritzel AI's cost per story, `writing`'s size, the full length's wait and the
  stager's repairs, plan 7's deck, the owner's device check). `document-with-okf` impact check: no further page
  affected (`ai_access` already names the playwright and the stager on their slots; the theater's and the
  editor's pages name no story length). OKF validator: conformant (5 warnings, all tolerated links to root files
  from before). `check_boundaries.py`: 0 violations.
- Code review done (2026-12-28): `/code-review` at medium on `origin/main...feat/writer-pipeline`, ten findings.
  Fixed (commit "the code review's findings"): (1) lines out of the play's order are said in its order again by
  the same steps, so a swapped pair no longer fails a paid story; (2) `isStagingRequest` takes a staging word
  only as a whole word with its endings and allows one other word besides the small ones ("hello", "window",
  "Morgen hat der Hase Geburtstag" are story wishes); (3) a restaging's estimate is its own request's (with
  the staging so far and the changes); (5, in part) a change round revises a play only when the stager has
  room, and a first write beyond the limit says so in its problem; (6) a change round reruns the pipeline only
  for a story whose every scene speaks; (7) a line number too long to be one names no line; (8, in part) a kept
  play beyond six scenes or six speakers is brought within them (`stageable`, every word kept), and the scene
  count is a play problem for the one repair; (9, in part) a heading without brackets ("Scene 2: At the pond")
  is stage business; (10) a figure is called in a play by a name a play can write (`playName`).
  Not fixed: (4) not confirmed: a library figure the play doesn't name stays choosable ("Other figures it may
  use", by id and name), as the comment says. (5, rest) a play far over its length beside a material near the
  limit is still refused after the play is paid (nothing is sent to the stager; the message is right now). (8,
  rest) a play still twice its length after its repair fails at the 200 s limit. (9, rest) another unbracketed
  line with a colon is read as a speech: unknown speakers are allowed on purpose (a translated name).
  `writing` is 8,974 lines (26 below the mark; the cut `translation` is the follow-up in `TASKS.md`).
  The live check was not run again after these fixes (they change no prompt; the dry runs cover them).
- Gates (2026-12-28, final state): `flutter test` whole suite 5,259 passed, 35 skipped, 1 failed (the round-1
  dry run compared the old "too large" message; fixed, `test/eval` then 194 passed); `dart format` clean;
  `flutter analyze` clean; `check_boundaries.py` 0 violations; `check_spdx.py` 0; `check_licenses.sh` passed;
  OKF validator conformant; website and store text checks 0 problems.
- Device tests (2026-12-28, an own Android emulator, phone, API 34, `--flavor play`, deleted afterwards):
  `make_story_test` (3), `one_tap_story_test` (7), `language_check_test` (2), `one_tap_idea_test` (3),
  `ai_wishes_test` (2), `story_trip_test` (2) and `story_versions_test` (3) passed. Screenshots looked at:
  the one-tap progress list and the story's review. iOS: no native change, left to the nightly run.
- Intent (2026-12-28): push `feat/writer-pipeline` and open the pull request; no merge by this session (the
  coordinator watches CI and merges).
- Result (2026-12-28): pushed at `fc02c9cf`; PR #248 (https://github.com/AlSherif/kritzel-theater/pull/248)
  opened. It conflicted with `main` in `docs/log.md` (PR #247 had merged): `origin/main` merged into the branch
  (docs only, both log entries kept), pushed at `292ad372`. Runs on that head: CI 52285154198, Platform
  52285154112 (in progress when this session handed back). Not merged by this session.

- Done: merged 2026-12-28 as PR #248 (merge commit 1e4068fa; CI green on the first run); 0.3501 of 0.50 USD; the owner's device check is open (a story by one tap and by "Make a story" on a phone and a tablet with a real key, each changed once by a staging wish and once by a story wish); follow-ups in `TASKS.md`. Not to be resumed.
