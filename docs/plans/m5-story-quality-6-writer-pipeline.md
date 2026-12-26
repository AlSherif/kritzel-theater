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
