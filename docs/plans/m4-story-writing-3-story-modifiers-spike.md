---
type: Plan
title: "M4 · Story writing · 3/11 · Spike: story modifiers (tone, genre, seeds)"
description: "Finds a small set of writer inputs that clearly vary stories from the same figures and the same (or no) prompt: tones, genres and prepared story seeds, measured with the story spike's eval tooling through the real ai_access gateway (difference between modifiers, validity, cost) on the nine eval inputs, including the no-prompt case; settles review C6 (the names tone and genre for the writer's inputs, the fixed mapping tone to the script's StoryMood, glossary entries). Paid requests within 1.20 USD of the owner's new key. Result docs/evaluations/story-modifiers.md; feeds plans 4, 5 and 7."
tags: [plan, spike, stories, writing, ai, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: story-modifiers-spike
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 3/11 · Spike: story modifiers (tone, genre, seeds)

Ticket: none. TASKS.md, M4: "Spike: story modifiers" (owner, 2026-12-18: before the writer, whose input depends on it),
with review C6 ([review](../evaluations/architecture-review-story-foundations.md)). Batch plan 3 of 11, after plan 2.
Mode **detailed**: paid requests, and its answers shape the format (plan 4), the writer (plan 5) and the prompt screen
(plan 7).

## Outcome and scope
- **Outcome:** `docs/evaluations/story-modifiers.md` with: the recommended modifier list (about 4–6 tones, 4–6 genres,
  6–10 story seeds, each with its German and English label and the instruction text the writer sends), the no-prompt
  case, how much each modifier changes the stories (measured), validity and cost, the fixed mapping tone →
  `StoryMood` (calm, cheerful, exciting, spookyButKind), and the names (C6). The glossary gets "tone", "genre", "story
  seed", "story mood" and "effect style".
- **Acceptance:** each recommended modifier changed the stories visibly against the same input without it (the
  report's measure below), at least 90 % of answers valid after one repair, total spend within the budget.
- **Non-goals:** no app code in `lib/` (eval code in `test/eval/` only; the LLM format moves to `lib/` in plan 5);
  no new model choice (Muse Ember 1.1 at `low`, Haiku 5.5 fallback stay); no story language selection.

## Repository and architecture
- Eval tooling of the story spike: `test/eval/story_eval.dart`, `story_format.dart` (the LLM format prototype, 952
  lines), `story_inputs.dart` (nine inputs built offline from the six real photos, 19 family prompts),
  `story_models.json`, `story_eval_test.dart` (run only with `KRITZEL_EVAL_OPENROUTER_KEY`; `KRITZEL_EVAL_BUDGET_USD`
  caps a run), `story_eval_dry_run_test.dart`; results under `docs/evaluations/story-generation/`; the developer player
  `tool/story_player_main.dart` with `story_player_bundle_test.dart`. Plan 2 moved their imports (`stories/script`).
- The script already has `StoryScript.mood` (`StoryMood`) and `style` (`StoryStyle {paper, crayon}`), "open for the
  story modifiers spike"; the AI scan's tags use the categories `mood:` and `style:` for drawings (ADR-0017): C6.

```mermaid
flowchart LR
  inputs["9 eval inputs + prompts (with and without)"] --> eval["story_eval (test/eval)"]
  mods["tones x genres x seeds (new)"] --> eval
  eval -- "ai_access gateway, data_collection deny, text only" --> or[[OpenRouter]]
  eval --> report["story-modifiers.md + results json (new)"]
  report --> plans["plans 4, 5, 7"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Names (C6) | The writer's inputs are **tone** (how it feels: e.g. funny, exciting, calm bedtime, spooky-but-kind, a little sad but hopeful) and **genre** (what kind of story: e.g. fairy tale, adventure, rhyming, slapstick, everyday); "mood" stays the script's effect pace (`StoryMood`), "style" the effect look (`StoryStyle`); the AI scan's tag categories keep their names (they describe drawings). Tone maps to `StoryMood` by a fixed table the report proposes; genre has no script field | Review C6: one word, three meanings | review |
| 2. Candidates | Tones and genres above plus the report's own picks (at most 8 each tried); seeds: 10 short prepared prompts for "no idea" (e.g. "a lost thing is found", "a birthday surprise"), German and English | Owner, 2026-12-18 | owner |
| 3. Measure | Per input and model: the story without a modifier vs with each, compared by a fixed rubric the agent scores by reading (plot, wording, ending, effects used) plus cheap automatic signals (scene count, lines, effect kinds, mood chosen, word overlap with the unmodified story); "no prompt" with figures and stage set only, with and without a seed | The story spike's method (read by hand, plus numbers) | spike |
| 4. Runs | Flow c only (decided); models: Muse Ember 1.1 at `low` and Haiku 5.5 at `low`; inputs: the nine, a subset per modifier if the budget asks (report which) | Keeps the spend small | spike |
| 5. Budget | At most **1.20 USD** in total (owner, 2026-12-19: the new key holds 4.00 USD for the batch), on the owner's new key (`~/.config/kritzel-eval/openrouter.key`, read only inside the command as `KRITZEL_EVAL_OPENROUTER_KEY="$(cat …)"`, never printed or logged); per run `KRITZEL_EVAL_BUDGET_USD` ≤ 0.40; the report states the spend from the key's usage before and after (stories cost 0.001–0.03 USD each, the story spike's 184 jobs 1.18 USD) | Owner put the key in place for the batch's spikes (2026-12-19) | owner |
| 6. Watching | The developer player bundle (`KRITZEL_STORY_BUNDLE=1`) gets the modified stories, so the owner can watch a few on the phone; the owner's viewing is optional and doesn't gate plan 4 | Recommended: the batch continues with the report's recommendations; the owner can change the list later (it is a list in `writing/domain`) | coordinator |

## Owner's answers (revision 2)
- Budget **1.20 USD** (was 2.00; the new key's 4.00 USD are split over the batch). Stop at the cap and report.
- Decision 6 confirmed: the batch continues with the report's list; the owner can change it later.
- The tones and genres also feed the sample stories (plan 11), which showcase them.

## Tasks
### T1 — Eval support
- Paths: `test/eval/story_eval.dart`, `story_format.dart` (a `tone`, `genre`, `seed` input and their instruction
  text), `story_inputs.dart`, `story_eval_test.dart` (env `KRITZEL_STORY_TONES`, `KRITZEL_STORY_GENRES`,
  `KRITZEL_STORY_SEEDS`), the dry-run test (new cases, no request).
- Check: `flutter test test/eval/story_eval_dry_run_test.dart` passes; `flutter test` passes.

### T2 — Runs (paid)
- Note the key's usage, run in slices of ≤ 0.40 USD, record each run's spend in the execution notes; stop at 1.20 USD
  and report what is left unmeasured.
- Results: `docs/evaluations/story-modifiers/` (answers as JSON like the story spike's; no images, no real photos).
- Stop if: the gateway refuses (consent, credit) or a run fails for infrastructure twice: report, don't retry blind.

### T3 — Report and glossary
- `docs/evaluations/story-modifiers.md` (type Evaluation): question, method, numbers per modifier, the recommended
  list with labels and instruction texts, the tone → `StoryMood` table, the no-prompt answer, cost per story with a
  modifier, decisions for the owner; `docs/evaluations/index.md`; architecture §12 glossary entries (Decision 1);
  `TASKS.md` line ticked with the result; `docs/log.md`.
- Check: OKF validator conformant.

### T4 — Delivery
- Batch pipeline: branch `feat/story-modifiers-spike`, `/code-review` medium (eval code), PR, CI green, merge, next
  plan's branch `feat/script-format-v3`.

## Verification
Format, analyze, `flutter test` (eval tests skip without the key), OKF validator. The paid runs are the spike's
evidence; their spend is in the report. Owner acceptance (optional, listed in the PR): watch a few modified stories in
the developer player; change the list if wanted.

## Authority
Edits in `test/eval/`, `tool/` (bundle only), `docs/`; paid OpenRouter requests through `ai_access` within 1.20 USD on
the owner's key (approved with this plan). No new dependency. VCS writes as the batch pipeline describes. Blocking
questions: none.

## Review
Revision 1 — self-review; submitted for approval with the batch.
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-19, baseline c6e61ec, branch `feat/story-modifiers-spike` from `origin/main` ea565c8 (plans 1 and 2
  merged as PRs #116 and #120; PRs #117–#119 landed: docs, the eval's `stageEffectEndsOf`, the cut-out spike), with
  plan 2's two notes commits on top; worktree clean before the first edit. Adjustments to what plans 1–2 delivered:
  the eval already imports `stories/stories.dart` (the part `stories/script`); nothing in `lib/` changes, so the
  `audio` module, the theater parts and the closure rule don't touch this spike. Key usage before: 0.0164 USD (the
  cut-out spike's), limit 6.
- T1 done: `test/eval/story_modifiers.dart` (7 tones, 8 genres, 10 seeds with ids, German and English labels and the
  instruction text; the run kinds `base`, `again`, `blank`, `blankAgain`, `tones`, `genres`, `seeds`, `combos` and the
  prompts each derives), `StoryModifier` and `StoryPrompt.tone/genre/seed` (an empty text = no prompt) in
  `story_inputs.dart`, `describeWish` in `story_format.dart` (the modifiers go into the request text after the
  prompt; the instructions stay the story spike's word for word, so base and modified requests differ only there),
  `story_eval.dart` (prompt shards per model, each with its own client; tone/genre/seed in results and script tags),
  `story_eval_test.dart` (env `KRITZEL_STORY_MODIFIER_RUNS`, `_TONES`, `_GENRES`, `_SEEDS`, `_INPUTS`, `_SHARDS`; out
  `docs/evaluations/story-modifiers/`), `story_modifiers_signals.dart` with its opt-in test (signals.json, readable
  texts for the rubric). Decisions: (1) one base prompt per input chosen without a tone of its own (`room-screen`,
  `animals-party`, `cat-hearts`, `meadow-dance`, `owl-branch`, `princess-heart`, `path-lost`, `library-winter`,
  `scan-home`; 5 German, 4 English), so a modifier isn't fighting the prompt; (2) the base is asked twice (`again`)
  to measure how much two answers to the same request differ: a modifier counts only above that noise floor; (3)
  seeds run without a prompt on six inputs, against a blank run (no prompt, no seed) asked twice; (4) the moods are
  not told with a tone, so the runs show which `StoryMood` each tone gets unprompted (the mapping's evidence).
  Checks: format, analyze clean; dry run 9 passed (4 new).
- T2 slice 1 (base, again, blank, blankAgain, 7 tones; Muse Ember 1.1 `low` and Haiku 5.5 `low`; cap 0.40): 186
  jobs, 171 valid first, 186 valid after the repair; runner's spend 0.3054 USD; key usage 0.0164 → 0.3298 (0.0080
  from the parallel spikes). Decision: an 8th tone `serious` added after slice 1 (the owner's TASKS line names
  "serious" next to funny and sad), run with the genres. The full `flutter test` that ran beside the slice failed
  once in `opencv_metadata_test` (two `flutter test` processes rebuilt `libdartcv.dylib` at the same time); the file
  passes alone (5 passed); 2229 passed / 5 skipped otherwise.
- T2 slice 2 (8 genres and the tone `serious`; cap 0.40): 162 jobs, all valid after the repair; runner's spend
  0.2972 USD; key usage 0.3298 → 0.6351 (0.0081 from the parallel spikes).
- T2 slice 3 (10 seeds without a prompt on six inputs, 4 tone-and-genre and 2 seed-and-tone combinations on three;
  cap 0.40): 156 jobs, all valid after the repair; runner's spend 0.2602 USD; key usage 0.6351 → 0.8929 (0.0025
  from the parallel spikes).
- T2 slice 4 (decision: a revised `exciting` instruction, because reading showed slice 1's changed mood and pace
  every time but the plot only a little; run `revised`, cap 0.10): 18 jobs, all valid; 0.0335 USD; key usage
  0.8929 → 0.9248. The revision is clearly stronger (marker gain 3.6 vs 2.6, rises in 94 % vs 83 % of pairs; read:
  a real near-miss in the plot) and is the recommended text.
- T2 done: 522 jobs (Muse Ember 1.1 `low` and Haiku 5.5 `low`, flow c), 522 valid after one repair (485 at the
  first answer); spend by the runner 0.8963 USD of 1.20; key usage 0.0164 → 0.9248 (0.9084, of which 0.0121 from the
  parallel spikes). Stopped there: the questions were answered, the rest stays unspent. Results in
  `docs/evaluations/story-modifiers/` (`raw/`, `scripts/`, `results.json`, `signals.json`; text only, no images).
  The developer player's bundle (`story_player_bundle_test.dart`) now also takes these answers under
  `stories/modifiers/`, tagged with tone, genre and seed (the player's filter finds them by those words).
- T3 done: `docs/evaluations/story-modifiers.md` (question, method, numbers per modifier, about 70 stories read with
  the rubric, examples, the recommended list with ids, labels and instruction texts, the tone → `StoryMood` table, the
  no-prompt answer, cost, owner decisions), the evaluations index, architecture §12 (tone, genre, story seed, story
  mood, effect style; review C6), `TASKS.md` ticked with the result, `docs/log.md`. Decisions: (1) six tones = the
  owner's own list (funny, exciting with the revised text, calm, spooky, sadHopeful, serious); `dreamy` worked too but
  shares calm's mood, kept in reserve; `cozy` dropped (read like the base); (2) six genres (fairyTale, rhyme,
  slapstick, detective, fable, musical); `adventure` and `everyday` dropped (the writer's default); (3) all ten seeds;
  (4) recommend that the request also states the table's mood (the models picked it 18 of 18 unprompted). No
  FIRST_DRAFT.md entry: the list is the batch's working default (Decision 6), the owner's choice stays open. Checks:
  OKF validator conformant (2 known warnings), boundaries 0, SPDX clean.
- Gates: format (0 changed), analyze clean, boundaries 0, SPDX clean, licences (exit 0, no dependency change), OKF
  conformant; `flutter test` 2232 passed / 5 skipped, 2 failed in `drawing_figure_chooser_test` (phone portrait and
  landscape: 0 outlines instead of 3) while the code review ran beside it; the file passes alone (with the dry run, 13
  passed), so counted as load flakes, not this plan's (no `lib/` change). The developer player's bundle builds (698
  stories, 522 of them this spike's). `/code-review` medium on the branch: 1 finding, confirmed and fixed: an id
  filter (`KRITZEL_STORY_TONES` …) also started its own run when runs were named, so rerunning `revised` with
  `KRITZEL_STORY_TONES=exciting` would have re-sent and overwritten slice 1's `tone-exciting`; now
  `modifierRunsFrom` adds a filter's run only when no run is named, with a dry-run case (dry run 9 passed).
- Push intent: `git push -u origin feat/story-modifiers-spike` (no rebase needed: `origin/main` is still ea565c8) and a PR to `main`.
- Pushed `feat/story-modifiers-spike` at 2e05329; PR #121 (https://github.com/AlSherif/kritzel-theater/pull/121); runs on the head: CI 50536093777, Platform 50536093967, CLA 50536093782. This notes commit stays local (no notes-only push); next: CI green, merge, `feat/script-format-v3` with the `Done` line.
- Merge intent: PR #121 with a merge commit at head 2e05329 (orchestrator's go, all checks green).
- Merged as PR #121 (merge commit c7a8b3c, head 2e05329) on 2026-12-19; the remote branch was deleted on merge; next plan's branch `feat/script-format-v3` from `main`.
- Done: 2026-12-19, merged as PR #121 (c7a8b3c); the owner's answers on the list are recorded on `feat/script-format-v3` (FIRST_DRAFT.md, plan script-author revision 4). Not to be resumed.
