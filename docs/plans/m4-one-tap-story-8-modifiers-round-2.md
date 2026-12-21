---
type: Plan
title: "M4 · One-tap story · 8/8 · Story modifiers round 2 (spike), and the batch close-out"
description: "A second round of the story modifiers spike: refined instruction texts per story idea and per mood (tone), aimed at more surprising and compelling stories, measured again like the first round (the same signals plus a rubric for a twist, stakes and a memorable moment) against round 1's texts on the same inputs and models; up to six new story ideas drafted and measured; the texts that measure better replace round 1's in the modifier list, new ideas that pass join it with German and English labels; the report in the story modifiers evaluation with the chosen texts for the owner. Within 0.40 USD. The last plan of the batch: it does the batch close-out with the D9 size check of stories/writing."
tags: [plan, stories, writing, ai, evaluation, spike, modifiers, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: modifiers-round-2
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 8/8 · Story modifiers round 2 (spike), and the batch close-out

Ticket: none. TASKS.md, M4, "Batch "One-tap story", seventh": "story modifiers round 2 (spike): refined instruction
texts per idea and per mood, more surprising and compelling story ideas, measured again like the first round; the list
stays open (today 8 tones, 7 genres, 21 seeds, plan script-author revision 4)". Inputs: FIRST_DRAFT.md, "Story
modifiers (owner, 2026-12-19)": "let's try to add interesting things that might make for surprising or compelling
stories, the very basic stories may not be that interesting so let's spice it up and stay open to add more. We can add
another spike later to evaluate again, also with refined prompts per idea and maybe even per moode"; the owner's writer
feedback of 2026-12-20 ("not all stories need to be soft … i guess we will adress that with the audience setting");
the [first round](../evaluations/story-modifiers.md) (its method, signals, inputs and the revised "unbearably boring");
`stories/writing/domain/story_modifiers.dart`; plans 4 and 5 (the writer's request with candidates, cast names in the
story language); plan 1's "Rules for every plan of this batch". Batch plan 8 of 8, the last: it closes the batch
(the tablet measurement, planned as plan 9, moved out to the single plan
[tablet-effects](m4-single-tablet-effects.md) after the batch "Lighting & looks"). Mode **detailed**: paid requests and
a change of the writer's instruction texts.

## Outcome and scope
- **Outcome:**
  - **Variants:** for each of the 21 story ideas and the 8 tones, one refined instruction text (round 2) next to round
    1's: concrete beats that make a story worth telling (a goal and what stands in the way, a turn the listener doesn't
    see coming, a moment kids will repeat, an ending that pays off), child-friendly (dark themes stay playful, as round
    1 settled), the length rules unchanged; the genres keep round 1's texts unless a combination measures badly.
  - **New ideas:** up to six drafted ideas in the same spirit (for example a contest that goes wrong, a wish with a
    catch, a creature that is misunderstood, a race against time, a mix-up of who is who, an invention that does
    too much), each with German and English labels and an instruction text.
  - **Measurement** (`test/eval/story_modifiers.dart` and `story_modifiers_signals.dart`, extended): round 1's nine
    inputs and its signals (validity after repair, word distance to the base and between modifiers, the mood and
    exclamation counts, length), plus a reading rubric scored by the session for every story (a twist, stakes, a
    memorable moment, fit to the idea or tone, child-friendly), on the `story` slot's two eval models, round 1 against
    round 2 on the same inputs and seeds.
  - **Applied:** a round-2 text replaces round 1's in `story_modifiers.dart` when it reads clearly better in the rubric
    and keeps the signals (valid, distinct from the base, the tone's mood); a new idea joins the list when it passes the
    same bar; the maker's chips and "Surprise me" take them (ARB labels, widget tests).
  - **Report:** `docs/evaluations/story-modifiers.md`, a new section "Round 2" (method, numbers, examples, what changed,
    cost) with a subsection "Chosen texts" for the owner: every applied text in full (each idea and tone whose text
    changed, round 1's text beside it, and every new idea with its German and English labels), each with the numbers
    that chose it, and the texts kept from round 1 named; stories playable in the developer player as round 1's.
- **Acceptance:** the dry-run test passes in CI; the report lists per idea and tone round 1 against round 2 with the
  rubric and signals; every applied change is backed by its numbers; the modifier list's unit tests and the maker's
  widget tests (the chips at the four sizes in both languages) pass; the spend stays within 0.40 USD.
- **Non-goals:** no new tone or genre (the owner chose them; an idea is the open list); no audience setting (before the
  beta); no looks per tone (the batch "Lighting & looks"); no change to the writer's format or the request's shape.

## Repository and architecture
- `lib/features/stories/writing/domain/story_modifiers.dart` (`StoryModifier`, `storyTones`, `storyGenres`,
  `storySeeds`, the instruction texts, `toneMoods`), `writing/data/llm/story_llm_instructions.dart` (where the texts go
  into the request), `writing/presentation/story_maker_screen.dart` (chips, "Surprise me"), l10n; `test/eval/
  story_modifiers.dart`, `story_modifiers_signals.dart` (+ its test), `story_eval.dart`, `story_inputs.dart`,
  `story_models.json`; results under `docs/evaluations/story-modifiers/`.
- No architecture change: the spike's code stays in `test/eval`, the app change is the texts and labels in `writing`.

No diagram: an evaluation plus a text change in one file; no flow changes.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. What is measured | All 21 ideas and 8 tones, round 1 against round 2, plus up to six new ideas; genres only as round 1's texts (a combination check with two genres) | The owner asked for refined texts per idea and per mood; genres measured clearly already | owner |
| 2. Design | Per idea and per tone: 2 inputs of round 1's nine × 2 models × both rounds; new ideas: 2 inputs × 2 models; about 230 stories at round 1's 0.0017 USD each | Fits the cap with room for one tightening round | spike |
| 3. "Surprising and compelling" | A reading rubric (twist, stakes, memorable moment, fit, child-friendly; 0–2 each) scored by the session on every story, blind to the round where the harness can hide it; the signals stay the gate | A count alone can't see a twist; the first round read stories too | spike |
| 4. Apply what is better | Round 2 replaces round 1 per text only where it is clearly better in the rubric and keeps the signals; new ideas that pass join the list with labels in both languages | The owner: "spice it up and stay open to add more"; the owner, 2026-12-20: "do it your way, then report on the chosen texts" | owner |
| 5. Budget | At most **0.40 USD** on the owner's key, usage before and after in the execution notes; stop at the cap and report what was measured | The key has little left | owner |
| 6. Docs | `docs/evaluations/story-modifiers.md` "Round 2", `stories.md` (the list), glossary unchanged unless a term changes, `TASKS.md` (the line ticked), `docs/log.md` | Evaluations keep the evidence | rule |

## Tasks
### T1 — Variants and new ideas
- Paths: `test/eval/story_modifiers.dart` (round-2 texts as variants, the new ideas), `story_modifiers_signals.dart`
  and its test (the rubric's record), the dry-run test.
- Check: `flutter test test/eval/story_modifiers_signals_test.dart` and the dry run.

### T2 — Runs (paid)
- Decisions 2, 3 and 5: the runs, the reading, results under `docs/evaluations/story-modifiers/round-2/`.
- Check: the spend within 0.40 USD. Stop if: the key's usage would pass the cap.

### T3 — Apply and report
- Paths: `lib/features/stories/writing/domain/story_modifiers.dart`, l10n (labels of new ideas), the modifier list's unit
  tests, the maker's widget tests (four sizes, both languages), `docs/evaluations/story-modifiers.md`.
- Check: `flutter test test/features/stories/writing`.

### T4 — Docs and delivery
- Decision 6. Batch pipeline: branch `feat/modifiers-round-2`, `/code-review` medium, PR (the chosen texts for the
  owner, each with its numbers and linked to the report's "Chosen texts", the spend), CI green, merge.

### T5 — Batch close-out
- Batch pipeline (owner, 2026-12-15): after this plan's merge, on `docs/close-one-tap-story` from `main` (the unpushed
  notes commits cherry-picked, the `Done` line there): `TASKS.md` (the batch's lines ticked; the next steps: the
  architecture review of "One-tap story", then "Lighting & looks" with its plans 2, 3 and 6 revised first, see the notes
  in plans 2, 4, 5, 6, 7 and 8 of this batch, then the single plan [tablet-effects](m4-single-tablet-effects.md), then
  the architecture review of "Lighting & looks"), `CLAUDE.md` "Batches" (this batch done with its PRs, next: its
  architecture review), `docs/log.md`. The D9 check: count `stories/writing`'s hand-written lines (no `*.g.dart`) and,
  above about 8,000, add the TASKS line "revisit `stories` (D9)" for the review. Push, docs-only PR, merged once green
  without waiting for the owner.
- Check: the OKF validator (2 known warnings); `python3 scripts/check_boundaries.py` 0 violations.

## Verification
All gates of `CLAUDE.md` "Build & test"; the dry run; the unit and widget tests; the report's numbers. Owner acceptance
(pending, a few cents on the owner's key): make two stories with a changed idea and one with a new idea; read the
report's examples.

## Authority
Repository edits as listed (`test/eval/**`, `docs/evaluations/story-modifiers*`, `stories/writing/domain/
story_modifiers.dart`, the maker's labels, tests, docs). Agreed extension: paid OpenRouter requests, text only, within
**0.40 USD** on the owner's key. No new dependency, no format change. VCS writes as the batch pipeline describes,
including the close-out branch and its docs-only PR (`TASKS.md`, `CLAUDE.md` "Batches", `docs/log.md`). Blocking
questions: none.

## Owner answers (2026-12-20)
Owner answers (2026-12-20): question 13: "do it your way, then report on the chosen texts".

1. **Applying the results:** the session applies round-2 texts that measure better and adds new ideas that pass
   (Decision 4); the report's "Chosen texts" and the PR list them for the owner, who can remove any later.
2. **The close-out moves here** (questions 14 and 15: "Better to move it?", then "Measurements later as suggested."):
   the tablet measurement left the batch, so this plan is the last and closes it (T5).
3. **Robustness:** On the marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed" For this plan: the modifier ids stay open strings in the brief (an unknown id is kept, as
   today); the close-out lists in `TASKS.md` which closed lists this batch left for the extensibility spike.

Approved by the owner 2026-12-20 with the answers above.

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 6 (writer-looks) puts defaults per tone (looks, weather, season, time of day) next to the tone texts this plan
may revise: it reads the tones from `story_modifiers.dart` as they are after this plan, and its live check's "each of the
8 tones once" uses the revised texts. The samples' rewrite after "Lighting & looks" (in format v5, since plan 1 took v4; "with the story
modifiers round 2") uses them too.

## Review
Revision 1 — self-review (2026-12-20); no structural change (eval code in `test/eval`, texts in `writing`'s domain), so
the `isaqb-software-architect` check found nothing to decide. Revised the same day after the owner's answer (revision 1, before the approval): the session applies what measures better and reports the chosen texts; then the batch
close-out (T5), since the tablet measurement became a single plan after "Lighting & looks". Approved by the owner
2026-12-20 with the answers above (revision 1).

## Execution notes (nonbinding)
- Start 2026-12-21: branch `feat/modifiers-round-2` from `origin/main` 0b5cecd (plan 7 merged as PR #158) plus plan 7's
  notes commit and its `Done` line; baseline fe5f95c (since then plans 1–7; the modifier list and the writer's request
  shape unchanged); worktree clean before the first edit. Eval key usage before: 3.1381 USD (cap: 3.5381).
- Decision (adapting to plans 1–7): round 2 runs on the app's own writer (`story_eval.dart`: `buildStoryRequest`,
  `OpenRouterScriptAuthor`, `PolicyGateway`), not round 1's prototype writer; so round 1's texts run again on it (the
  `-r1` jobs) and both rounds meet on the same inputs, models and writer. A candidate text reaches the request by
  swapping its line in the request text before each send (`WriterPrompt.rewrites`, strict on the first send: a line
  not found stops the job unsent); a new idea is built with the carrier idea `wish` and its line swapped. Why: the app
  code stays unchanged until the texts are chosen.
- Decision: inputs per Decision 2 — tones on `cat-hearts` (German, one screen) and `path-lost` (English, three screens),
  ideas without a prompt on `girl-in-her-room` (German) and `path-three-screens` (English); base, again, blank and
  blank again on them (the noise floor on this writer); combinations: `exciting`+`rhyme`, `calm`+`fairyTale` on
  `cat-hearts`, both rounds. Why: one German and one English input each, and a three-screen input so the scene count
  can move (plan 4's note: Haiku wrote one scene in 7 of 8 stories).
- Fix: `story_eval_test.dart` built no prompts unless `KRITZEL_STORY_LIBRARY=1` (plan 4's library branch caught the
  other branches' `else` inside its loop); the branches are explicit now. Why: round 2 needs the non-library path.
- T1 done: round-2 texts (8 tones, 21 ideas), 6 new ideas (`misunderstoodMonster`, `raceAgainstTime`, `whoIsWho`,
  `invention`, `bigShow`, `upsideDownDay`), `Round2Run`/`round2Prompts`, the runner's rewrites and `variant`, the
  signals' round-2 reader (`flattenParts`, `readRound2Answers`, `roundDistances`, scenes per model), the blind reading
  and the rubric's record; dry run and signals tests pass.
- T2 pilot: base, again, blank, blank again (16 stories, all valid, 3 repaired) for 0.0290 USD by the runner: 0.0018
  USD a story on the app's writer (Muse 0.0014, Haiku 0.0022), more than round 1's 0.0017 estimate. Deviation from
  Decision 2: the 21 list ideas run each on one of the two inputs in turn (both models, both rounds: 84 stories, not
  168); tones (64), new ideas on both inputs (24) and combinations (8) as planned. Why: 180 stories ≈ 0.32 USD leaves
  ≈ 0.05 USD for one tightening round within the cap.
- T2 runs: tones and combinations (0.1491, three Haiku combinations skipped by the run's budget, three Haiku tone jobs
  rerun for 0.0144), new ideas (0.0216), the 21 ideas (0.1561; all 84 valid). Deviation: the new ideas ran each on one
  input as well (12 stories, not 24) to keep the cap. Key usage 3.1381 → 3.5032 USD (0.3651); runner 0.3702.
  Blind reading done for every tone, the combinations and the new ideas (scores outside the repository until resolved).
  Round 2's `serious` and `dreamy` each wrote one story too long for 90 s on the path (after the repair), so the one
  tightening round adds "Keep it short: a few lines per scene." to both (`-r2t`, 8 stories, cap 0.025).
- T2 done: the tightening run (8 stories, all valid, 0.0194). Spend: runner 0.3896 USD in all (0.0290 + 0.1491 +
  0.0144 + 0.0216 + 0.1561 + 0.0194); key usage 3.1381 → 3.5145 USD (0.3764), within the 0.40 cap; no paid request
  after this. 192 jobs, 185 valid (3 Haiku combinations skipped by a run's budget; 4 too long for 90 s after the
  repair). The session read and scored all 177 valid stories with a modifier, base or blank (blind to the round within
  each modifier: codes, shuffled; keys and scores in `round-2/reading/`, resolved into `round-2/rubric.json`).
- Decision (the bar of Decision 4, made concrete): a round-2 text is applied when its rubric mean (0–10) is at least
  1.0 above round 1's on the same stories' inputs and models, and its stories stay valid as often as round 1's, keep
  the tone's mood and stay above the noise floor's word distance (0.665 with a prompt, 0.766 without). Why: "clearly
  better" needs a number; one point of ten is one criterion moving a full step on half the stories.
- T3 code done: `story_modifiers.dart` takes round 2's texts for all 8 tones (`serious`, `dreamy` tightened) and 17 of
  the 21 ideas (round 1's kept for `race`, `rescue`, `somethingEscapes`, `unexpectedVisitor`: under the bar), and 4
  new ideas at the end (`misunderstoodMonster`, `raceAgainstTime`, `upsideDownDay`, `bigShow`; not `whoIsWho` 4.5,
  `invention` 6.5: under the list's level). Deviation: the new ideas' labels live in the list's `en`/`de` fields like
  every modifier's (since plan script-author), not in the ARB files. The eval keeps round 1's texts (`round1Tones`,
  `round1Seeds`) so the `-r1` jobs stay reproducible; the dry run checks the app list holds the chosen texts. Unit
  tests (25 ideas, the new ones last) and a widget test of every idea chip at the four sizes in both languages pass;
  `flutter test test/features/stories/writing` 222 passed.
- T3 done: the report "Round 2" in `docs/evaluations/story-modifiers.md` (method, results, scene counts, examples,
  chosen texts beside round 1's, cost, deviations, reproduce), its summary and description; `docs/modules/stories.md`
  (25 ideas), `docs/log.md`, `TASKS.md` (the line ticked; the one-scene finding as a note under writer-looks, the
  writer's next live run). Scene counts: Haiku's one-scene stories are a one-screen-input-without-prompt effect (room:
  9 of 11 → 6 of 11; path 4 of 10 → 3 of 10; with a tone 0); the refined texts lower it, don't remove it.
- T4 gates: `flutter pub get`, `fetch_assets.py --check` (20 verified), format (0 changed), `flutter analyze` (no
  issues), `flutter test` (3334 passed, 17 skipped), boundaries (0 violations), SPDX (0 missing), licences (permissive
  only), the OKF validator (conformant, the 2 known warnings); no drift change (no build_runner). `/code-review` medium
  on `origin/main...feat/modifiers-round-2`: no important findings. Next: push `feat/modifiers-round-2` and open the PR.
- PR: pushed `feat/modifiers-round-2` (8d29951), opened https://github.com/AlSherif/kritzel-theater/pull/160; it
  conflicted with `main` (PR #159 added log lines on the same day), so `main` was merged in (only `docs/log.md`, both
  entries kept; main's change is docs only) and pushed as head 3dec67f; body links refreshed to it. Runs on 3dec67f:
  CI 50789649448, Platform 50789649401. Not merged (the coordinator watches CI and merges).
- Done: PR #160 merged into main as 3c77ba9 (head 3dec67f, CI and Platform green); the batch closed on
  `docs/close-one-tap-story` with its close-out PR (`TASKS.md`, `CLAUDE.md` "Batches", `docs/log.md`, the D9 check:
  `stories/writing` 9,271 lines, so "revisit `stories` (D9)" goes to the review). Not to be resumed.
