---
type: Plan
title: "M5 · Single plan · Clean test inputs and who may speak"
description: "The story tests' inputs are set right after the input check of 2026-12-29: scan answers in the story's language, every drawing in both languages, own lines that name their speakers, six standard drawings and two named hard cases, cells that say what a drawing must carry, judges who are told the order, per-drawing signals; in the app every actor may speak and a thing's \"makes sounds\" is a noise, measured before it is kept; the skewed comparisons are run again; 1.60 USD."
tags: [plan, stories, evaluation, inputs, playwright, scan, judges, matrix, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-29T12:00:00Z }
contract_version: 3
plan_id: eval-inputs
milestone: M5
batch: single
revision: 1
approval: 'approved by the owner 2026-12-29 ("Yes go ahead")'
mode: detailed
baseline: 2d1c27ac
---
# M5 · Single plan · Clean test inputs and who may speak

Ticket: none. `TASKS.md`, M5, under the batch "Story quality". Branch `feat/eval-inputs`. Inputs:

- the input check of 2026-12-29 (read only, 0 USD): its findings 1 to 10, its "What we can still trust" and its
  checklist; the report itself stays outside the repository (it names set R), its numbers go on the page
  [Story quality](../evaluations/story-quality.md) with this plan;
- the owner, 2026-12-29, verbatim:
  1. "it's quite terrible that we have been evaluating techniques and models on bad input. make sure to always check
     input for any test or evaluation cases properly, otherwise the results may be totally wrong."
  2. "Should we not just english everything force english stories and german everything for german stories? This
     should be the normal usecase and should provide a clean test setup."
  3. "i think lines need to be set separately and always be tied to an actor or the narrator or possibly a set of
     possible speakers. Any of, all of, only, whatever works. I dont see why adding an orphaned line should be
     possible." (built by the plan [own-lines-speakers](m5-single-own-lines-speakers.md); here only the test lines
     get their speakers);
  4. "Yes go ahead", to: this fix of the test inputs and of the "silent" rule, with up to 1.60 USD from the reserve
     `dearer-final-run`, and the plan own-lines-speakers before story plan 10;
- the coordinator's two corrections to the report: the DeepSeek re-run covers **all four audiences** (in the second
  DeepSeek test every audience had sea-animal pairs and three English pairs with German names); and there is **no
  nameless own-lines cell** (the narrator rule is code with a unit test, and with decision 3 an orphan line will not
  exist).

Mode **detailed**: paid runs, a change to what the app's writer is told, results the owner decides from.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**Approval:** approved by the owner 2026-12-29: "Yes go ahead".

## Outcome and scope

- **Outcome, test side:**
  - every made-up drawing has a recorded scan answer in German and in English; a story's request is built from the
    answer in the story's language;
  - a run's jobs put every drawing in both languages and every audience in both languages; nothing is tied;
  - six standard drawings, each with two or more figures who may speak in both languages; `birthday-table` and
    `sea-animals-in-tanks` are named hard cases, run and reported apart;
  - a cell says what it needs (`needs`) and what it avoids (`avoid`); the matrix test fails when a job lands on a
    drawing that cannot carry it;
  - own-lines cells name their speakers from the drawing's figures who may speak;
  - every judge (screen, panel, critic, the owner's page) is told the order: audience, wish, idea, tone, genre,
    own lines with speakers, the picture, who may speak;
  - per drawing a round counts narrator-only plays, things with lines and sameness;
  - the sample and test-pack recipes no longer contradict their drawings;
  - the input checklist and the rule "every evaluation states which inputs were checked" stand on the page.
- **Outcome, app side (kept only if measured, Decision 6):** every figure with the role `actor` may speak; a
  thing's "makes sounds" means a noise of its own, never words, unless the family gives it a line or names it in
  the wish; the scan's question, the playwright's sheet, the stager's request text and the play check say so
  together.
- **Outcome, results:** the comparisons the check found skewed are run again on the corrected inputs and recorded
  with what still holds and what does not; the owner gets a pairs page for V4 Pro against Gemini.
- **Acceptance:**
  - `flutter test test/eval/story_quality test/eval/story_eval_dry_run_test.dart` passes with the new tests: the
    language of every request's names, title and setting; the crossing table (each drawing × language, each
    audience × language, no drawing over a fifth of a run where six are used); `needs`/`avoid` (a deliberately
    wrong pairing fails); own lines filled with names that exist in that drawing and may speak; the judges'
    requests carry the order and `{{audience}}`; the new signals on made-up plays;
  - every paid run's row is in the ledger under `eval-inputs`, their sum at most 1.60 USD; `budget.json` has the
    line and the reserve at 4.10 USD; `ledger_test.dart` passes;
  - the page has: the check's findings as numbers, the checklist, "What still holds", and one section per re-run
    with its inputs table, the checklist filled in, counts per drawing and the result;
  - all gates of CLAUDE.md "Build & test"; nothing made from a real drawing is committed (the guard test).
- **Non-goals:** the own-lines rows and speaker picker in the app (plan own-lines-speakers); V4 Pro as the teen
  writer (its own plan, which waits for this plan's result); running round 0 or round 1 again (plan final-round
  replaces them on the corrected inputs); English names for the sample pack's drawings (a product question, listed
  for the owner); a new choice of set R's pictures beyond the reader's rule (Decision 9).

## Repository and architecture

```mermaid
flowchart LR
  A["scan-answers/ (de) and scan-answers/en/ (new)"] --> B["loadInputPhotos(language) (changed)"]
  M["matrix.json: needs, avoid, setMHard, speakers in own lines (changed)"] --> J["cleanJobs (new)"]
  B --> J
  J --> R["runPipelineCheck: the app's WriteStory"]
  R --> S["signals: narrator-only, things with lines, sameness (new)"]
  J --> O["orderOf(job): what the judges are told (new)"]
  O --> P["screen, panel, critic brief, pairs page (changed)"]
  R --> P
  F["facts.role"] --> C["commissionOf: speaks (changed)"]
  C --> W["play sheet, play check, play card (changed)"]
```

- **Inputs:** `test/support/test_photos.dart` (`scanAnswersDir`, new `scanAnswersDirOf(language)`: German stays in
  `photos/scan-answers/`, where the cut-out, mouths and one-tap tests read boxes from; English in
  `photos/scan-answers/en/`), `test/eval/story_inputs.dart` (`loadInputPhotos(names:, language:)`, parsed with that
  language), `test/eval/story_quality/matrix.dart` (`setMInputs(names, language:)`, `loadRealSet(language:)`).
- **Matrix:** `matrix.json` (`setMDefault` the six, `setMHard` the two, per cell `needs` and `avoid`, own lines
  with `{1}`, `{2}`), `matrix.dart` (`DrawingCast`, `Matrix.fits`, `Matrix.jobIn` filling the speakers),
  a new `test/eval/story_quality/clean_inputs.dart` (`cleanJobs`: cells × drawings × languages, crossed; `orderOf`;
  the checklist's printed tables). The old builders (`pipelineCheckJobs`, `round0Jobs`, round 1's) stay as the
  record of how the past runs were laid out, each with a comment naming its fault; new runs use `cleanJobs`.
- **Judges:** `judges.dart` (`JudgedText.order`, `screenRequest`, `pairRequest`), `prompts/screen.md`, `pair.md`
  (`{{audience}}`), `critic_brief.dart`, `pairs_page.dart` (`PairInput` with the picture and who may speak),
  `story_text.dart` (an effect is named, a bare role id is not shown).
- **Signals:** `signals.dart` (`narratorOnly`, `thingsWithLines`, `samenessOf` per drawing).
- **The app:** `lib/features/stories/playwright/domain/play_commission.dart` (`CommissionFigure.speaks`),
  `writing/domain/play_commission_source.dart`, `playwright/data/prompts/play_prompts.dart`,
  `playwright/domain/play_checks.dart`, `assets/stories/playwright/cards.json` (the play card's sentence),
  `writing/domain/story_request_text.dart` (the stager's "speaks or silent"),
  `drawings/ai_scan/data/ai/scan_request.dart` (the question). No module or part dependency changes.
- **The runs:** a new `test/eval/story_quality/eval_inputs_test.dart` (env-gated like `names_check_test.dart`,
  `KRITZEL_INPUTS_RUN=silent|writers|lines|little`, every run through `runPipelineCheck` and the ledger), output
  below `build/eval/story-quality/eval-inputs/` (git-ignored).
- **Recipes:** `tool/sample_stories/sample_recipe.dart`, `test/eval/story_inputs.dart` (the test pack's wishes).

## Decisions

| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | Where the English answers live | `scan-answers/en/<name>.json`; the German ones stay in `scan-answers/` and are the `de` set | Ten tests read boxes from `scan-answers/<name>.json` and its copy guard; moving them would touch all of them for no gain. `scanAnswersDirOf` hides the asymmetry |
| 2 | How the English answers are made | The app's own scan request with the language English, the default scan model, the same straightened sheet as the German scan; read one by one before use; a broken one is asked again once | The owner: English stories get English scan answers. A translation of the German answers would keep the casts identical but would not be what an English family's scan gives. The two languages' casts are shown side by side on the page |
| 3 | Standard drawings | The six of the check (`knights-and-dragon-sideways`, `night-camp-with-moon`, `pony-under-a-rainbow`, `boy-in-the-kitchen`, `beach-day`, `tadpole-family`), kept only if each has two or more actors in both languages' answers (the test checks it; a drawing that fails in English is replaced by the next of the 17 that passes, recorded) | Finding 5 |
| 4 | Crossing | `cleanJobs` deals cell i to drawing `i mod n` and language by `(i + i ~/ n)` parity, then checks: each drawing and each audience has both languages, within one of even | Finding 4; the test prints and asserts the table |
| 5 | Own lines | `{1}`, `{2}` in `matrix.json` are filled with the first and second figure of the drawing that may speak, by the name the request gives it; five cells, all with speakers (the fifth starts with a narrator line, named so) | Finding 2 and the coordinator's correction: no nameless cell |
| 6 | The "silent" fix is kept only if measured | Before (the app as on `main`) against after, same 16 jobs twice (sea animals, night camp, street, kite × 4 cells, both languages crossed): kept when narrator-only plays on drawings with actors fall and things with lines fall, valid stories do not fall by more than one, and the blind critic does not prefer "before" in more than half the pairs. Otherwise the app change is reverted, the finding stays on the page and in `TASKS.md` | The owner's go was for a measured fix |
| 7 | Who may speak, in the app | `speaks` = the figure's role is `actor` (its placement's role where it is placed), or the family names it as the speaker of an own line, or its name stands in the wish. A thing (movable or fixed) with "makes sounds" is listed as "a thing; makes a noise of its own, no words". A speaking thing is a play-check problem (one repair, as today for a silent figure) | Finding 1. The role already means "a character that could speak and act" in the scan's question. A family that wants a talking teapot makes it an actor or gives it a line |
| 8 | The scan field | `makesSounds` keeps its name, its column and its place in the scan format; only the question's wording changes ("a noise of its own in a story (a barking dog, a ringing clock, a honking car); talking is not a noise"). No `scanFormatVersion` bump, no migration: the stored value's type and meaning for the stage (the figure sounds or wiggles when shown) do not change, and old answers read right under the new rule | The format rules ask for a bump when the stored format changes; it does not. The switch "Speaks / makes sounds" keeps its label for now (open point for the owner, below) |
| 9 | Set R | The reader takes the language like set M's; the choice rule stays (a new choice would change which real pictures are read: the owner's step). One-actor pictures are labelled in every table from now on | Finding 8; set R is not part of this plan's runs (no English answers for it) |
| 10 | The live check in both languages | Read from the shipped writer's 48 stories of the writers' run (the same code path, `runPipelineCheck` with the shipped models, crossed languages, all four audiences), not written a second time; said so on the page | The same stories would be written twice; the 0.13 USD goes to the known-groups check |
| 11 | The known-groups check | Run once more after the judges' prompts change, with what the budget leaves: the two screen judges on the references and controls first; the panel's deciding pairs only if at least 0.25 USD is left. What cannot be paid is named as pending for plan final-round, whose paid judges are the first to use the new prompts | Round 0's check cost 0.56 USD; this plan's re-runs are judged by the blind critic and the owner, not by the paid judges |
| 12 | ADR | If the fix is kept: an amendment to ADR-0015 ("makes sounds" is a noise; who speaks follows the role) | The decision outlives the plan |

**Budget (1.60 USD, line `eval-inputs`, moved from `dearer-final-run`, 5.70 → 4.10):**

| Run | Stories | About USD |
| --- | ---: | ---: |
| English scan answers | 17 scans | 0.02 |
| The "silent" fix, before and after | 32 | 0.26 |
| V4 Pro (fitted) against Gemini, 24 cells, all four audiences, two samples a side | 96 | 0.77 |
| Own lines with speakers, 5 cells × 2 drawings × 2 languages | 20 | 0.16 |
| The little ones, both decks, 7 cells, 2 samples | 28 | 0.22 |
| The known-groups check | | what is left (about 0.17) |

Stop rule: a run starts only when its estimate fits what is left; if the writing runs alone would pass 1.60 USD,
stop and hand back with the amount.

## Tasks

Each task ends with a line in the execution notes and a commit. **Before every paid run** the checklist is filled
in from printed requests (one full request per drawing and kind of cell, read) and noted.

### T1 — Records and the budget line
- `FIRST_DRAFT.md`: the owner's four decisions, verbatim, dated; `TASKS.md`: this plan's line, the line of
  own-lines-speakers before plan 10, the note on "V4 Pro as the teen writer" (waits for this re-run), a note on
  plan final-round (uses `cleanJobs` and the checklist); `budget.json` and the page's "Budget".
- Check: `flutter test test/eval/story_quality/ledger_test.dart`.

### T2 — English scan answers
- A recording test (env-gated) sends the 17 sheets with the app's scan request in English; answers to
  `scan-answers/en/`; `scanAnswersDirOf`; `loadInputPhotos(language:)`, `setMInputs(language:)`.
- Read all 17; table of both languages' casts (actors, who may speak, things that sound, names) for the page.
- Stop if: the scan model refuses under `data_collection: "deny"` or more than three answers are unusable.
- Check: a test parses every answer in both languages; the copy guard still passes.

### T3 — Matrix: standard and hard drawings, needs and avoid, speakers, crossing
- `matrix.json`, `matrix.dart`, `clean_inputs.dart`, `matrix_test.dart`.
- `needs`: `twoSpeakers` (own lines, `prompt-04`, `prompt-08`, the ideas `newFriend`, `thatsMine`, `sharing`,
  `race`, `swapped`); `avoid`: the cake drawings for `birthdaySurprise` and `prompt-07`, `fightTheDragon` only where
  a dragon is; a job that does not fit moves to the next drawing that does, and the test fails when none does.
- Check: the matrix tests, the dry runs of the older rounds unchanged.

### T4 — The judges are told the order
- `orderOf(job, input)`; `JudgedText.order`; the two prompt files; the critic's reading file; `PairInput`;
  `story_text.dart`.
- Check: `judges_dry_run_test.dart`, `critic_brief_test.dart`, `pairs_page_test.dart` with new cases.

### T5 — Per-drawing signals
- `signals.dart`, `signals_test.dart`; a small reader that prints them per drawing and arm for a run folder.

### T6 — Recipes
- `sample_recipe.dart` (the dog's and the boats' title and setting, "Oktopus:" in the own lines),
  `story_inputs.dart` (the test pack's "Flitzi", the hill). Stories already committed are not rewritten (plan
  final-round's first task writes new ones); the affected tests pass.

### T7 — The "silent" fix, measured
- Run "before" with the app as on `main`: 16 jobs (4 drawings × 4 cells, languages crossed), one sample each;
  make the app change (Decision 7 and 8) with unit tests (`play_text_test.dart`, `openrouter_playwright_test.dart`,
  the request text tests, the scan request test); run "after" on the same 16 jobs; counts and the blind critic's pairs; decide by
  Decision 6; ADR amendment if kept; `docs/modules/stories.md`, `drawings.md`.
- Before these runs: merge `origin/main` if plan fact-cards has landed (it changes the writer's deal).

### T8 — The re-runs
- Writers (96), own lines (20), the little ones (28); the live check's numbers from the shipped arm (Decision 10);
  signals per drawing; the blind critic on set M (pairs per audience, both samples); the known-groups check
  (Decision 11).
- The owner's pairs page: 24 pairs, each with its input above it, what differs, two samples a side; written to the
  session's scratchpad with its key, not published.

### T9 — The page and the docs
- `docs/evaluations/story-quality.md`: "The input check (2026-12-29)", the checklist and the standing rule, "What
  still holds and what does not", the re-runs; marks on round 0's tables and the other skewed results;
  `docs/evaluations/index.md`, `docs/log.md`; `document-with-okf`; the OKF validator.

### T10 — Delivery
- Merge `origin/main`, all gates, `/code-review` at medium effort, push, open the PR; no merge.

## Verification

Gates of CLAUDE.md "Build & test". The paid runs are checked by their own counts (asked, valid, per drawing) and by
reading: at least one story per drawing and arm is read whole before any number is reported. Pending after this
plan: the owner's pairs; the panel's known-groups check if the budget did not carry it.

## Authority

Repository edits in `test/**`, `tool/sample_stories/**`, `lib/features/stories/**`,
`lib/features/drawings/ai_scan/data/ai/scan_request.dart`, `assets/stories/playwright/cards.json`, `docs/**`,
`TASKS.md`, `FIRST_DRAFT.md`. Paid requests to OpenRouter with the eval key, at most 1.60 USD, every request with
`provider.data_collection: "deny"`, set M only (set R is not sent by this plan). Branch `feat/eval-inputs`,
commits, push and one pull request; no merge. No dependency change.

**Blocking questions:** none. **Open point for the owner, not blocking:** the switch "Speaks / makes sounds" on a
figure keeps its label; with Decision 7 it means a noise for a thing and nothing for an actor (actors always may
speak). Whether it should become "Makes a noise" and whether a family should be able to make an actor mute is the
owner's to say; the default here is no change to the switch.

## Review

Revision 1: self-review (2026-12-29). Architecture quick check (`isaqb-software-architect`, planning mode): no
module or part dependency changes (`writing` fills `playwright`'s commission as before); the scan format is
untouched (Decision 8); the changed meaning of "makes sounds" for the writer is recorded as an ADR-0015 amendment
(Decision 12).

## Execution notes (nonbinding)
- 2026-12-29: started on `feat/eval-inputs` from `origin/main` 2d1c27ac; the worktree was clean (no changes of the
  owner's in it). Both plans committed (10408f02).
- T1 done: the owner's decisions in `FIRST_DRAFT.md`; `TASKS.md` (this plan, own-lines-speakers before plan 10, the
  V4 Pro plan waits, the final round's note); the budget line `eval-inputs` 1.60 USD (`dearer-final-run` 5.70 → 4.10,
  the cap 23.90); `ledger_test.dart` passes.
- T2 done: 17 English scan answers in `test/fixtures/drawings/photos/scan-answers/en/`, recorded with the app's own
  scan request in English and the app's vision model (0.0118 USD, entered in the ledger by hand: the scan harness has
  its own budget). Checked before sending: only the committed made-up photos (`KRITZEL_PHOTOS_DIR` unset), the app's
  request, `data_collection: deny` on every send. Read afterwards, all 17: valid, in English; the lake still read as
  "sea", the rug as grass (recorded as hard cases, not corrected: an answer is what the app would get).
  `loadInputPhotos(language:)` and `scanAnswersDirOf` read them.
- T3 done: `matrix.json` with the six standard drawings, the two hard ones (`setMHard`) and the old four
  (`setMBefore`, which the old rounds' builders keep using, so their jobs do not change); `needs` and `avoid` on cells
  and ideas; own lines as `{1}: …` filled from the drawing's speakers; `clean_inputs.dart` (`CleanInputs`, `cleanJobs`
  with the crossing rule of Decision 4, `Crossing`, `orderOf`); `clean_inputs_test.dart` fails on a tied or misfit
  matrix. Adjustment: the new own-lines cell `lines-05` sits in a list `added` beside `cells`, so the old rounds' cell
  numbers stay.
- T4 done: the screen and pair prompts name the audience (`{{audience}}`), the judges and the blind critic's reading
  file get the whole order (`orderOf`: audience, language, length, wish or idea, tone, genre, own lines with their
  speakers, the picture, who may speak); the owner's pairs page shows it above each pair (`PairInput.ofOrder`).
- T5 done: `narratorOnly`, `thingsWithLines` and `samenessOf` in `signals.dart` with tests.
- T6 done: the sample recipes' rug and lake (`sample-set-dog`, `sample-set-boats`), the own-lines sample's speakers by
  the drawing's names, the test pack's "Flitzi", "Hügel" and "Teppich". The packs themselves are rebuilt by their own
  tools at a cost and were not rebuilt here (the recipes take effect at the next build).
- The runner `eval_inputs_test.dart` (runs `silent-before`, `silent-after`, `writers-G`, `writers-A`, `lines`,
  `little`; by hand: the input check `INPUTS_PRINT`, the counts, the critic's selection, the owner's pairs);
  `runPipelineCheck` takes the input per job (`inputOf`), so a story gets the scan answer in its language.
- T7, measured (32 stories, 0.3140 USD by the key's count; the first run's own cap of 0.16 USD cut eight stories
  after their play was written, which cost 0.02 USD twice). Checked before each run, from `inputs.md` of the run: the
  crossing table (each drawing 2 German and 2 English, each cell 2 and 2), the casts in both languages, one whole
  request per drawing and kind of cell, the judges' order; before the second run that both arms' jobs are the same
  and that no sheet says "silent" or "can speak" any more. Before → after: valid 16 → 16; stories in which a thing
  speaks 10 → 0; narrator-only 0 → 0; median speaking roles 2 → 3 (sea animals 1 → 2.5: before, the lamp was the only
  one with lines); narrator's share 0.24 → 0.21; play repairs 3 → 2. The blind critic's pairs: pending.
  Decision 7 as built: a figure speaks when its role is actor (by the drawing's facts or on a stage set), when the
  family names it as the speaker of an own line, or when its name stands in the wish as a whole word. Left as they
  were, on purpose: round 1's rig (`pipeline/prompts.dart`) and the names check's arms, which record what was sent
  then (the names cards find their line in the shipped deck by its new sentence).
- Adjustment (budget): the little ones' run is 14 stories on the shipped deck (round 1b's seven kinds of cells, each
  in both languages), not 28 on two decks: round 1's deck is no deck of the app's pipeline and no longer ships, a
  story costs about 0.009 USD and not 0.008, and the plays the little ones' are held against are the writers' run's
  (same drawings, same pipeline).
- T7 decided: the blind critic (a fresh Fable reader, the made-up set only, the order above every play) picked the
  play after the fix in 12 of 16 pairs, three of four on every drawing; mean rank 19.0 → 14.0. By Decision 6 the fix
  is kept; ADR-0015 amended (Decision 12), the module page updated.
- 2026-12-29: `origin/main` with plan fact-cards (PR #261) merged in while the first writers' run was under way; it
  changes the playwright's request, so the run was stopped and its 22 stories discarded (0.2073 USD, in the ledger).
  Conflicts in `cards.json` and `play_commission_source.dart`, both sides kept. With the facts' sentence the largest
  request passed its size limits by 44 characters: the card's sentence was shortened to "A thing has no lines: it
  acts, and its noise is stage business, never words." (after the measurement; the writers' run on it has no thing
  with a line in the shipped writer's 48 plays). The fact-cards notes commit cherry-picked, its `Done` line added,
  the local branch `feat/fact-cards` deleted (the coordinator's steps).
- T8 done. Checked before each run from its `inputs.md`: the crossing table (writers: every drawing two German and
  two English and once with each audience, each audience three and three), the casts in both languages (no silent
  character, no thing that speaks), one whole request per drawing and kind of cell, that both writers' jobs and
  requests are the same but for the fitted cards' last word on the language card, that no fact is dealt (the rig's
  requests carry no fact deck), the own lines' speakers by the drawing's names in the story's language.
  Writers: 48 of 48 valid on each side, 0.4375 and 0.4341 USD; the critic (four readers, one for each audience)
  picks the shipped writer in 44 of 48 pairs, 11 of 12 for each audience. Own lines: 10 stories (five cells, two
  drawings, two samples; cut from 20 for the budget), 24 of 24 lines word for word by their speaker, 0.0770 USD. The
  live check's numbers are the shipped arm's (Decision 10). The owner's pairs page: 24 pairs, local.
  Not run, the budget ended (0.12 USD left): the little ones' run (14 stories, about 0.13 USD) and the known-groups
  check (Decision 11); both are in `TASKS.md` for plan final-round.
- T9 done: the page's section "The input check (2026-12-29) and its re-runs", the checklist with the standing rule
  (13 points: the report's 12 and "a change of the app under a run starts the run again"), marks on the old
  sections, `docs/log.md`, `TASKS.md`; the OKF validator: conformant.
- Code review (medium) on the branch, eight findings. Fixed: an own line with a speaker the drawing has no figure
  for was counted as said right when the narrator said it (now `unknownSpeaker`; the runs recounted: unchanged); the
  stager's sheet called a thing "silent" that the family gave a voice (one rule now, `StoryRequest.givenVoice`); a
  run asked failed stories again and wrote over them (only what a cap left out now); a story on disk for another
  drawing or language under the same id was read as the job's (now refused); the things of a job are read from its
  own sheet. Not changed, by the plan's Decision 7 and for the owner: a thing the wish only mentions may speak; the
  stage set editor's switch "Speaks / makes sounds" no longer gives a thing lines; an own line's speaker is matched
  by the figure's name as listed (plan own-lines-speakers makes the speaker a pick).
- Gates (2026-12-29): `dart format` 0 changed; `flutter analyze` no issues; `flutter test` 5,521 passed, 73 skipped
  (before the review fixes; after them `test/features/stories`, `test/eval`, `test/architecture` and `test/tool`
  again); `check_boundaries.py` 0 violations, `PAST MARK lib/features/stories/writing` 9,1xx lines against 9,000 (it
  was past on `main` since fact-cards, 9,097; this plan adds about 50; the next cut is the owner's to name);
  `check_spdx.py` 0; drift code current.
- Delivery intent: push `feat/eval-inputs` and open the pull request against `main`; no merge by this session.
- Delivery result (2026-12-29): pushed `feat/eval-inputs` at 0a420d62; pull request #263 opened against `main` (https://github.com/AlSherif/kritzel-theater/pull/263); CI run 52435370599, Platform run 52435370592. Not merged and CI not awaited by this session (the coordinator watches and merges).
- Done: merged as PR #263 (merge commit 77dab415, 2026-12-29; 1.4817 of 1.60 USD spent; the owner's 24 pairs, V4 Pro against Gemini on clean inputs, are on a private page, their code pending). Not to be resumed.
