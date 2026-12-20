---
type: Plan
title: "M4 · Story writing · 10/11 · Spike: AI background clean-up and hole filling (alongside)"
description: "Runs alongside the batch in its own worktree: can an AI image model remove the figures from a drawing and return a clean, empty background, and how do the app's fill, paler fades, classical methods and a learned on-device inpainter compare? Measured on the background-plates set (six real photos with the owner's go-ahead, three synthetic cases); records what an image answer needs in ai_access (review B12) and the fallback (figures on a separate background drawing). Paid image requests within 2.00 USD on the owner's key (fewer image models; the report says whether more spend is worth it), only the cropped paper area, data_collection deny. Result docs/evaluations/background-clean-up.md; no app code."
tags: [plan, spike, drawings, background-plate, ai, inpainting, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: background-clean-up-spike
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 10/11 · Spike: AI background clean-up and hole filling (alongside)

Ticket: none. TASKS.md, M4: "Spike in the rest of M4: AI background clean-up and hole filling" (owner, 2026-12-18:
"Maybe we can have background fix ai step that removes figures from the background and generates a clean empty
background? let's have a spike for that. otherwise it will be nicer to combine figures with a specific backkground
drawing without figure cutouts."), with review B12 ([Story spike review](../evaluations/architecture-review-story-spike.md)).
Batch plan 10 of 11, **alongside** plans 1–9: it runs in its own worktree (`../kritzel-theater-bg`) from `origin/main`
whenever a session is free after plan 2 is merged (its eval code imports `ai_access` and `drawings` paths), touches no
`lib/` code, and merges as its own PR; it never blocks the sequential plans. Mode **detailed**: paid image requests
with real children's drawings, licence checks of models.

## Outcome and scope
- **Outcome:** `docs/evaluations/background-clean-up.md` with: per method, the clean plates of the set side by side
  (images stay local, only synthetic cases may be committed), a rubric score (figure gone, no ghost lines, paper
  texture kept, colours kept, style kept, nothing invented), time, size and cost; the recommendation (keep the app's
  fill, paler fades, a learned model, an AI image step behind consent, or the fallback "figures on a separate
  background drawing" for the writer to prefer); what an image answer needs in `ai_access` (B12: an image result type,
  size and format checks, price per image in the estimate and `AiSendNotice`, the outgoing image in quality goal 1)
  as a draft ADR-0016 amendment; the paler-fade variants the owner asked for.
- **Acceptance:** every method run on the same masks; spend within the budget; the report's decisions for the owner.
- **Non-goals:** no app change (the AI hole filling line comes only if the owner takes the recommendation); no
  images of real photos in git; no on-device model shipped.

## Repository and architecture
- The app's fill: `drawings` (`BackgroundPlates`, the actor remover: Telea, exemplar fill, fade to 35 %);
  [background-fill](../evaluations/background-fill.md) (method, rubric, the CI artefact `background-fill` with masks);
  real photos `test/fixtures/drawings/real/` (six, with `expected.json`), synthetic cases in the background-fill tests.
- AI path for the eval: `ai_access`' client through the gateway (as `test/eval/ai_scan_eval.dart` does), consent and
  `data_collection: deny`; `AiGateway.complete` returns JSON only today (B12), so the spike calls the image model
  through the client in `test/eval/` and records what the gateway would need.
- Downloads approved by the owner (2026-12-10), local only, in a gitignored throwaway folder deleted afterwards:
  `numpy`, `opencv-python`, `opencv-contrib-python`, `onnxruntime`, model weights from official release pages (LaMa,
  MI-GAN or others), licences read first.

```mermaid
flowchart LR
  set["background-plates set: 6 real photos (owner's go) + 3 synthetic, masks"] --> app["app fill + paler fades"]
  set --> classic["classical: Telea, NS, FSR, shift-map, PatchMatch (local Python)"]
  set --> learned["learned on device: LaMa, MI-GAN (ONNX, local)"]
  set -- "cropped paper only, consent, data_collection deny" --> ai["AI image models via ai_access client (test/eval)"]
  app --> report["background-clean-up.md (new)"]
  classic --> report
  learned --> report
  ai --> report
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Inputs | The background-plates set: the six real photos (the owner's go-ahead, 2026-12-19: "yes"; they went to vision models in the AI scan evaluation under the same rules), plus the three synthetic cases; only the straightened paper area is sent | Kids' privacy: only the cropped paper, after consent, `data_collection: deny` | CLAUDE.md |
| 2. AI models | The image-output models OpenRouter lists at run time that accept an image and honour `data_collection: deny` (checked per provider before the first request); at most two models (the cheapest and the best-looking candidate by published examples), a third only if the budget allows after both; one request per photo and model, the instruction "remove every figure, keep the paper and drawn background, invent nothing" | Measure a few, not all | spike |
| 3. Budget | At most **2.00 USD** on the owner's key (owner, 2026-12-19: the new key's 4.00 USD split over the batch) (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed); a run stops at its cap; the report states the key's usage before and after and whether more models or photos would be worth more spend (with an estimate) | Image requests cost cents to tens of cents each | owner |
| 4. Learned models | Only weights whose code, weight and training-data licences fit the allowlist and the AGPL, App Store and F-Droid rules are measured; others are reported as excluded with the reason | Hard rules | CLAUDE.md |
| 5. B12 | Recorded as a draft amendment in the report, not applied | The owner decides whether the AI step enters the app | review |
| 6. Fallback | The report says whether the writer should prefer a separate background drawing (no cut-outs) when the family has one, and what the prompt screen would need for it | Owner's fallback, 2026-12-18 | owner |

## Owner's answers (revision 2)
- The six real photos may be sent (owner: "yes"); budget **2.00 USD** (was 3.00) with fewer image models; the report
  says whether more spend is worth it.
- The same six photos also become the shipped sample stories (plan 11); this spike's clean plates may serve them if the
  owner takes its recommendation, otherwise plan 11 uses the app's plates.

## Tasks
### T1 — Set and harness
- Paths: `test/eval/background_clean_up_eval.dart` (+ dry-run test), `scripts/` only if a local Python helper is
  needed (not run in CI), gitignored `build/eval/background/` for images.

### T2 — Local methods
- Classical and learned methods on the masks, times and memory on the host (and published mobile figures); paler
  fades (25 %, 15 %, 0 %) of the app's fill.

### T3 — AI runs (paid)
- The owner's go-ahead is given (Decision 1); spend logged per run in the execution notes; stop at 2.00 USD and report.

### T4 — Report
- `docs/evaluations/background-clean-up.md` (type Evaluation), `docs/evaluations/index.md`; `TASKS.md` line ticked;
  `docs/log.md`. Committed images: synthetic cases only.

### T5 — Delivery
- Its own branch `spike/background-clean-up` in the worktree `../kritzel-theater-bg`, `/code-review` medium (eval
  code), PR (docs and `test/eval` only), CI green, merge; remove the worktree and delete the throwaway folder.

## Verification
Format, analyze, `flutter test` (eval tests skip without the key), OKF validator. The runs are the spike's evidence.
Owner acceptance: look at the side-by-side plates on the owner's machine (local folder) and decide.

## Authority
Edits in `test/eval/`, `docs/`; local downloads as approved on 2026-12-10 (throwaway folder, deleted); paid image
requests within 2.00 USD on the owner's key, the six real photos included (go-ahead 2026-12-19). VCS writes: its own
branch and PR. Blocking questions: none.

## Review
Revision 1 — self-review; submitted for approval with the batch.
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-20: worktree `../kritzel-theater-bgclean`, branch `feat/background-clean-up-spike` from `origin/main`
  de8cf59 (baseline c6e61ec; plans 1–4, the cut-out fix PR #123 and the lighting spike PR #124 merged since); clean
  tree. Adjustments: branch and worktree as named in the launch (not `spike/background-clean-up` in
  `../kritzel-theater-bg`); masks are the cut-out fix's EfficientSAM-S figures (recorded `model-masks`, as the review
  makes them) instead of the old segmenter candidates (better masks are what the app now fills); the owner's need of
  2026-12-20 added as cases: a sun, moon or star painted into the background removed (light sources of the lighting
  spike's `lights.json`); the launch allows committing small images derived from the six photos (plan: synthetic
  only); no merge by this session (the orchestrator watches CI). Key usage before: 1.0522 USD (limit 6).
- T1 done: `test/eval/background_clean_up_eval.dart` (+ `_test`, `_dry_run_test`), `scripts/background_clean_up.py`;
  12 cases (3 synthetic, 6 photos with every actor out, 3 painted light sources: the family's sun, the animals' sun,
  the owl's star/spider). Image-only models are served only by OpenRouter's images endpoint (`POST /images`,
  `input_references`, `provider.data_collection: deny`): the harness takes both request shapes (decision: needed to
  measure a cheap model; recorded for the ADR-0016 draft).
- T3 spend: probes 0.0467 USD (nano-banana-3 0.0377 on the family's sun; flux-3-image-klein 404 on chat, 0 USD, then
  0.0090 on the images endpoint); main run 0.5181 USD (flux-3-image-klein 11 × 0.009 = 0.099; gemini-nano-banana-3
  11 × ~0.038 = 0.419); total 0.5648 USD in 24 paid requests, all 200.
- T3 more spend (a third model and a repeat, as the budget allowed): gemini-nano-banana-3 repeat on the 9 photo cases
  0.3438 USD; openai/gpt-image-2.6-flare (images endpoint) on the 9 photo cases 0.4509 USD (probe included). Total of
  the spike 1.3595 USD in 42 paid requests (per the answers' `usage.cost`); the key's usage read 2.2160 after (1.1638
  over the start, lagging); no more paid requests planned.
- T2 done: `scripts/background_clean_up.py` (venv outside the repo: numpy 2.5.5, opencv-contrib-python 5.1.0.95,
  Apache-2.0): NS, FSR fast, shift-map, the app's fade at 25/15/0 % (re-applied to the app's 35 % fill), the AI
  answers pasted with a tone match; LaMa and MI-GAN not measured (Decision 4: trained on Places2, whose terms are
  non-commercial research only; reported as excluded); PatchMatch not measured (no allowlisted packaged build; the
  app's exemplar fill is the patch-based method).
- T4 done: `docs/evaluations/background-clean-up.md` with 12 small sheets in `docs/evaluations/background-clean-up/`
  (1.2 MB, derived from the photos as the launch allows), index, log, TASKS.md (spike ticked, the follow-up line
  annotated). Recommendation: optional AI clean-up step with Nano Banana 3 pasted with a tone match; fade 15 %.
- Checks: format, analyze clean; `flutter test` 2448 passed, 9 skipped; boundaries 0 violations; SPDX 0 missing; OKF
  validator conformant (2 known warnings). `/code-review` medium: 2 findings (an unreadable answer stopped the paid
  run; unknown costs didn't count against the cap), both fixed with dry-run tests (8 pass).
- Intent: rebase on `origin/main`, push `feat/background-clean-up-spike`, open the PR; no merge (the orchestrator
  watches CI); the throwaway venv and downloads in the session scratchpad are deleted at the end.
- Pushed `feat/background-clean-up-spike` at bb017a1 (rebased on `origin/main` 0b4c708, PR #125 merged meanwhile);
  PR #128 https://github.com/AlSherif/kritzel-theater/pull/128; runs: CI 50560002420, Platform 50560002340, CLA
  50560002331. Throwaway venv and downloads deleted; the local outputs stay in `build/eval/background/` for the owner.
  Not merged by this session (the orchestrator watches CI and resumes). This note is committed locally, not pushed.
- Owner's review (2026-12-20, via the orchestrator): GPT Image 2.6 flare raw as the default (except the removed huts),
  Nano Banana 3 raw the other favourite, the app's fill stays 35 %, local fill for every cut figure first and the AI
  step optional after it, the app recommends cutting every figure and marking irrelevant ones as background; question 4
  on on-device models. Asked: a refined instruction, a guard and a rerun within the remaining ~0.64 USD.
- Follow-up done: instruction v2 (`KRITZEL_EVAL_INSTRUCTION=2`: only what goes, the fixture's other items kept; a
  `keep` list in the cases) with a dry-run test; GPT Image 2.6 flare v2 on 9 photo cases (0.4543 USD) and Nano Banana
  3 v2 on 4 (0.1563 USD); total 1.9702 of 2.00. The huts went because of "every figure" (GPT v1 also removed the
  hearts, the toy, the stick drawing: 4/9); v2: 0/9 unrequested removals, 3/9 leftovers (owl wing, family girl, crown
  piece). Guard in `scripts/background_clean_up.py` (ECC alignment; lost strokes apart from the holes, edges left in
  the holes; thresholds by eye on 49 answers): catches every unrequested removal seen, 3 of 4 big leftovers, no false
  flag. Decision: the fixture names stay in the instruction (the app's descriptions with places are recommended, not
  measured; budget). Committed sheets now show the raw answers (the owner judged raw). Evaluation, index, log and
  TASKS.md updated; question 4 answered (LaMa, MI-GAN: licences read from their pages; not measured).
- Checks: format, analyze clean; `flutter test test/eval` 31 passed, 9 skipped; boundaries 0; SPDX 0; OKF conformant
  (2 known warnings). Intent: commit, rebase on `origin/main`, push, refresh the PR #128 body; no merge.
- `/code-review` medium on the follow-up (the first launch reviewed the owner's checkout by mistake; its findings
  concern files outside this branch and were not acted on): 7 findings, all fixed. In the guard: the sheet's border
  no longer counts as the holes' rim; a flat hole has no "edges left"; an alignment that fails or shifts over 40 px or
  scales over 3 % is its own verdict (`unaligned`); verdicts ok/removed/left/unaligned. In the harness: an
  instruction other than v1 writes its own files (`v<n>` tag by default); a v2 run refuses inputs without a keep
  list; a removed name is never also kept; synthetic sheets no longer repeat a tile. Two dry-run tests added (11
  pass). The verdicts on the 49 answers didn't change.
- Rebased on `origin/main` 190043f (PRs #126, #127 merged meanwhile; TASKS.md and docs/log.md kept both sides);
  analyze, format, the eval and architecture tests, boundaries and OKF pass. Intent: force-push the branch (with
  lease), refresh the PR #128 body; no merge.
- Pushed ba4cf41 (force with lease); PR #128 body refreshed; runs: CI 50564940391, Platform 50564940389, CLA
  50564938532 (passed). Not merged (the orchestrator watches CI). This note is committed locally, not pushed.
- Merged PR #128 with a merge commit (f7a53e5ad78a14081d6622212b48df348a86e4df, head ba4cf41, all checks green) by the
  orchestrator's go; the AI answers are kept outside the repository in `../kritzel-theater-evaldata/background/`; the
  worktree, the branch and the throwaway venv are removed.
- Done: the background clean-up spike and the owner's follow-up (refined instruction, guard, question 4) delivered and
  merged as PR #128 (f7a53e5); 1.9702 USD of 2.00 spent; the owner's open decisions are in the evaluation. Not to be resumed.
