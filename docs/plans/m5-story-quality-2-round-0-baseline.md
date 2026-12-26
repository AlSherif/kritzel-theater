---
type: Plan
title: "M5 · Story quality · 2/11 · Round 0: where today's stories stand"
description: "Second plan of the batch: today's writer on the 60 cells, the references and the dull controls through the same judges, the known-groups check that decides which judges are trusted, the owner's first 12 blind pairs, and the distance between our stories and the references in numbers; up to 3.15 USD on the eval key."
tags: [plan, stories, writing, eval, baseline, judges, budget, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: round-0-baseline
milestone: M5
batch: "Story quality"
revision: 2
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 2/11 · Round 0: where today's stories stand

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 2. Inputs:
- plan [quality-harness](m5-story-quality-1-quality-harness.md) (the harness, the references, the matrix, the
  budget and its ledger);
- the owner's answers of 2026-12-26, verbatim: Q10 "alright" (12 blind pairs per round); Q11 "toped up to 30
  already, so yes"; Q12 "okay" (three real sample pictures as text input).

Mode **detailed**: paid requests, and the result decides whether the judges can be trusted for every later round.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** after plan 1 is merged; can run alongside "Lights & stage" (no app code changes). Branch
`feat/round-0-baseline`.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:**
  - a baseline: about 160 stories from today's writer (the default model at its effort, the single call) on the 60
    cells × 2–3 drawings (set M, and set R locally), with their code signals and screen scores;
  - the **staging baseline**: the staging screen's six signals for today's writer, and the panel's answer to "Does
    the stage support the story, or is it decoration?" on the 40 calibration stories;
  - the known-groups result per judge, and the panel that later rounds use;
  - the distance to the references: the panel's win rate of references over today's stories, per tone and genre;
  - the owner's 12 picks and their agreement with the panel;
  - a short report for the owner before the larger rounds start.
- **Acceptance:**
  - `docs/evaluations/story-quality.md`, "Round 0", holds: stories asked and valid, the code signals' table, the
    screen's per-criterion means, the staging signals and the staging question's mean with its commonest reasons, the known-groups table per judge, the pairs table (references vs today, controls
    vs today), the owner's agreement, cost and time per story, the ledger row;
  - every judge in the panel passed the known-groups check, or was replaced and the replacement passed;
  - the spend is at or below 3.15 USD;
  - no text of set R, no judge answer and no story of set R is in the diff.
- **Non-goals:** any change to the writer, its prompts or the app; variants and ablations (plan 4).

## Repository and architecture
Runs the harness; adds only `test/eval/story_quality/round_0_test.dart` (live, skipped without
`KRITZEL_EVAL_OPENROUTER_KEY`, like every live eval) with its dry run, and the report's numbers.

- The baseline is written by the app's own builder and writer, as `test/eval/story_eval.dart` does
  (`buildStoryRequest`, `OpenRouterScriptAuthor`), for the audiences the cells name.
- Raw answers and stories: `build/eval/story-quality/round-0/` (git-ignored) for set M, kept afterwards in
  `../kritzel-theater-evaldata/story-quality/round-0/`; set R only there.
- The owner's page: 12 pairs from set M, chosen to spread over tones and genres: six "reference vs today", three
  "control vs today", three "today vs today" (two stories of one cell, to see how much one cell varies). The
  coordinator hands the page to the owner and the code back.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Budget | Up to **3.15 USD** on the eval key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed). Estimate 2.75: 160 baseline stories 0.32, the screen of 200 texts 0.12, calibration of 40 texts by three strong judges 0.96, 40 pairs of baseline against reference 1.20, the staging question on 40 stories by three judges 0.15 | The owner, Q11 | owner 2026-12-26; plan 1, Decision 1 |
| 2. One run, no tuning | Round 0 measures and changes nothing; a judge prompt may be corrected once if a judge misreads the task (a misread is: its reasons contradict its pick in more than 10 % of pairs), and the affected pairs are asked again within the cap | A baseline that is tuned is no baseline | report §5.5 |
| 3. When a judge fails | It is replaced by the next strong model of the same price class and another family from `judges.json`'s reserve list; if two fail, the plan stops and reports: the rubric or the prompts are at fault, not the models | The panel needs three families | plan 1 |
| 4. Report before the larger rounds | The plan ends with a report to the owner: the numbers, three best and three worst stories of set M with the judges' reasons, the 12 pairs' agreement, and what round 1 will test | The owner, Q11 (the research's proposal the owner agreed to: "I report after round 0 with the numbers before the larger rounds start") | owner 2026-12-26 |

## Tasks
### T1 — The run
- `round_0_test.dart` with its dry run; run it: baseline, signals, the staging screen, screen.
- Prerequisite: set R's scan records are found (plan 1, T4); if not, run set M only and report it.
- Stop if: fewer than 85 % of the stories are valid (the writer or the harness is broken: report before judging).
- Check: the dry run; the ledger row.

### T2 — Calibration and pairs
- The known-groups check; the panel's pairs; the staging question; the safety judge on every story.
- Stop if: Decision 3's second case, or the cap is reached (report what was measured).
- Check: the known-groups table; the spend.

### T3 — The owner's pairs
- Build the page; hand it to the coordinator; read the code back; compute the agreement.
- Check: 12 picks recorded. Pending, not failed, if the owner hasn't read them when the rest is done: the plan
  merges without them and the agreement is added by the next plan's first task.

### T4 — Report and docs
- `docs/evaluations/story-quality.md` ("Round 0", the ledger), `docs/log.md`, `TASKS.md`; the report to the owner.
- Check: the OKF validator; `flutter test test/eval/story_quality`.

## Verification
All gates of CLAUDE.md "Build & test" (the diff is a test file and docs). The live run is local and reported with
its numbers.

## Authority
Repository edits in `test/eval/**`, `docs/**`, `TASKS.md`. Local writes below
`../kritzel-theater-evaldata/story-quality/`. Agreed extension, with the batch's approval: paid OpenRouter requests,
text only, up to 3.15 USD on the owner's eval key, `provider.data_collection: "deny"`; three real pictures' stored
scan descriptions as text. No dependency. VCS writes as the batch pipeline describes.

**Blocking questions:** none.

## Review
Revision 2 (2026-12-26, the owner's approval and its change): approved with the batch ("yes. with those changes i approve the batch as recommended"). The owner's change: round 0 records the staging baseline (plan 1's staging screen, free) and asks the panel the staging question (about 0.15 USD); the cap is 3.15 USD.

Revision 1: self-review (2026-12-26): the cap, the stop rules and the place of every local text are named; the
owner's pairs can't block the merge. Approved by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
- 2026-12-26: started on `feat/round-0-baseline` in the worktree `../kritzel-theater-story`, from `origin/main` b1431690 (PR #228, the harness; the plan's baseline b25b0636 plus the harness and docs merges: nothing the plan relies on changed otherwise). The working tree was clean; the branch held one local commit, plan 1's `Done` line.
- Before the first paid send (2026-12-26), as plan 1's notes require: (1) the judges' ids and prices against OpenRouter's live list (491 models): `google/gemini-3.1-pro` is not listed, its live id is `google/gemini-3.1-pro-preview` (2 / 12 USD per million tokens), swapped in `judges.json` and the dry runs; every other judge, substitute and the writer (`meta/muse-ember-1.1`, 0.07 / 0.35) is listed at the planned price; (2) `keyUsageAtApprovalUsd` recorded as 0.00 in `budget.json` (the key reported a usage of 0 of its limit of 30 USD; `ledger_test.dart` follows).
- T1 done (2026-12-26): `test/eval/story_quality/round_0.dart` (the round: jobs, phases, the answers kept per file so a second run sends nothing, the report), `round_0_test.dart` (live, skipped without the key) and `round_0_dry_run_test.dart` (6 tests on the committed stories and fake judges). 165 stories asked (120 of set M: 60 cells on two drawings each; 5 cells a second time; 40 of set R as text only, local), 149 valid (90.3 %, above the stop at 85 %); the 16 failures are all "no repair was sent: the repair request would be beyond the limits" (12 too long), filed in `TASKS.md`. Decisions: (a) the engine is its own file beside the test, so the dry run can run it (the plan named only the test); (b) `sarcastic` asked as the typed prompt "A sarcastic story." with no tone, the way a family can today; (c) 165 instead of "about 160": the five second answers feed the today-against-today pairs; (d) set R runs round 1's 24 cells and the idea cells first, one picture per cell; (e) own lines the writer lost count as invalid.
- T2 done (2026-12-26): the screen (182 texts, two judges), the known-groups check (10 reference-control and 12 reference-story pairs decide: every panel judge passed, nobody replaced; both screen judges passed), 30 more pairs (31 reference-story in all, 8 story-control, 3 again), the staging question (40 stories), safety (149 stories, 2 flagged). Decisions: (f) 31 reference-story pairs instead of the planned 40 + 40, the first 12 serving the check as well: a panel comparison costs about 0.025 USD, three times the plan's guess, and 9 references find no partner within 25 % of their length; (g) the beat summaries were not judged; (h) the staging answer's limit raised from 400 to 1500 output tokens after Gemini's answer was cut off in 4 of the first 6 stories (8 paid requests lost); (i) the ledger waits until two reads of the key's usage agree, and the "known" row, read too early, is corrected and marked; (j) no prompt was corrected (picks against the judge's own scores: 1 of 156 votes) and nothing was rerun (Decision 2). Finding: every judge recognised every reference, so "without the recognised pieces" has no pairs; recorded in the report with a proposal for the final round.
- T3 (2026-12-26): the page `pairs-r0.html` built from set M only (6 references against today's stories, 3 controls against today's, 3 times two answers to one request), with `pairs-r0.key.json` and the panel's picks in `pairs-r0.panel.json` beside the round's records (`build/eval/story-quality/round-0/`, copied to `../kritzel-theater-evaldata/story-quality/round-0/`); also as a private page for the owner (the whole text read first: no set R content). **The owner's picks are pending**: the code the page shows goes through `ownerAgreement`, and the agreement line is added to the report by the next plan's first task.
- T4 done (2026-12-26): `docs/evaluations/story-quality.md`, "Round 0" (every table of the acceptance list, three best and worst of set M with the judges' reasons, what round 1 tests), the judges table's id, `docs/log.md`, `TASKS.md` (the round ticked, the lost repair filed). Documentation impact check: the page is the only concept that describes the round; `docs/modules/stories.md` names the harness folder and needs no change. Spend: 2.6618 of 3.15 USD in seven ledger rows (971 requests); the key holds 27.3382 of 30 USD.
- Gates (2026-12-26): format, `flutter analyze`, `flutter test` (4753 passed, 31 skipped), boundaries, SPDX, licences, website and store texts, the docs validator (conformant): all pass; no text of set R in the diff (every string of the local records checked against the added lines). `/code-review` at medium effort: 8 findings, all confirmed. Fixed: the ledger row survives a failed key read; a kept panel answer is found under either order shown; a run without set R's jobs is refused while set R's stories are kept; a story lost to an unreachable AI is asked again; too few pairs is "not measured", not a failed judge; a replaced screen judge leaves the means; the owner's page and its key are written once. Not fixable without paying again, recorded in the report as a limit: on set M the language and the drawing go together (both follow the cell's count), so round 1 must separate them. After the fixes the report was rebuilt from the kept answers (no request sent): identical, the owner's page and key unchanged.
- Delivery intent (2026-12-26): push `feat/round-0-baseline` and open the pull request; no merge and no wait for CI in this session (the coordinator watches the run).
- Delivery result (2026-12-26): pushed `feat/round-0-baseline` at a399bc0d; PR https://github.com/AlSherif/kritzel-theater/pull/229; runs CI 51917350316, Platform 51917350325, CLA 51917350323. Not merged; this notes commit stays local. Pending: CI, the merge, the `Done` line, the owner's 12 pairs.
- Done: merged as PR #229 (7f9c6d31) on 2026-12-26; the owner's 12 pairs (https://claude.ai/artifact/T3MsZstqLzUqsdbLQ3GSri) are pending, their agreement line goes into the report when the code arrives. Not to be resumed.
