---
type: Plan
title: "M4 · Single plan · On-device inpainting models (spike)"
description: "A spike alongside the batch 'Story writing', now that PR #128 (the background clean-up spike) is merged: learned on-device inpainters (LaMa big-lama, MI-GAN and the permissively licensed candidates the research finds) fill the holes cut figures leave, as an offline alternative to the AI clean-up step. Same cases and holes as plan 10 (nine photo cases with the EfficientSAM-S masks, the painted sun and star, three synthetic), compared with the app's fill at 35 % (the owner's baseline), GPT Image 2.6 flare and Nano Banana 3 (plan 10's recorded answers, no new requests); quality on the host with ONNX Runtime in a throwaway venv, speed and memory on the iPhone simulator and an Android emulator through flutter_onnxruntime in a debug-only bench under tool/; licences of code, weights and training data recorded, non-commercial weights out, training-data terms left to the owner at shipping time (as with SA-1B). 0 USD. Result docs/evaluations/inpainting-models.md with a recommendation (ship a model, which, at what size, or not). No lib/ change."
tags: [plan, spike, drawings, background-plate, inpainting, lama, mi-gan, onnx, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T01:30:00Z }
contract_version: 3
plan_id: inpainting-models-spike
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: 40798f2
---
# M4 · Single plan · On-device inpainting models (spike)

Ticket: none. TASKS.md, M4: "Spike alongside the batch \"Story writing\", PR #128 merged: on-device inpainting models".
The owner, 2026-12-20 (FIRST_DRAFT.md, "Free and local models (owner, 2026-12-20)"), after plan 10's report excluded
the learned inpainters by its Decision 4 (Places2's terms are non-commercial research): "uh okay, why didn't you
include the local models? anyway let's add a spike to evaluate them. As far as i know you said the models are free to
use just the training data is questionable." Mode **detailed**: model licences and training-data terms, untrusted
downloads, numbers a shipping decision rests on.

**When and where:** alongside the batch "Story writing", **now**: PR #128 (plan 10,
[background-clean-up-spike](m4-story-writing-10-background-clean-up-spike.md), evaluation
[background-clean-up](../evaluations/background-clean-up.md)) merged on 2026-12-20 as `f7a53e5`, and this spike reuses
that plan's harness, cases and recorded AI answers. Own worktree `../kritzel-theater-inpaint` from `origin/main`, branch
`feat/inpainting-models-spike`. No file in `lib/` is changed or added. Shared docs (`TASKS.md`, `docs/log.md`,
`docs/evaluations/index.md`) are chained with the other open PRs, never merged in parallel (CLAUDE.local.md). It may
run in parallel with the [free scan model spike](m4-single-free-scan-model-spike.md) (no shared files but those docs).

## Outcome and scope
- **Outcome:** `docs/evaluations/inpainting-models.md` (type Evaluation) with: per candidate its code licence, weight
  licence, training data and that data's terms (quoted, with the source), size (fp32, and fp16 or int8 where measured),
  ONNX availability and provenance (URL, revision, SHA-256); per case the learned fills beside the app's fill at 35 %,
  GPT Image 2.6 flare and Nano Banana 3 (the owner's two favourites from plan 10); the rubric and numbers of plan 10;
  host time; device time and peak memory on the iPhone simulator and an Android emulator; the size a shipped model
  adds next to the voices and the cut-out model (review C3); the recommendation (ship a model, which, size, delivery
  with the optional model download before the beta, or not) and the owner's decisions.
- **Acceptance:** every measured candidate runs on all twelve cases of plan 10 with the same holes; the device bench
  runs at least the recommended candidate (or the best one, if none is recommended) on both platforms; host and device
  outputs agree (mean absolute difference inside the holes ≤ 2 per channel value, else the cause is reported); 0 USD
  spent; no existing `lib/` file changed; `flutter test` stays green.
- **Non-goals:** no model shipped, downloaded at run time or committed; no change to the app's fill (35 % stays until
  the owner decides plan 10's "15 %" question); no new AI request (the AI columns are plan 10's recorded answers); no
  diffusion models above the size limit (Decision 3) beyond a line in the report.

## Repository and architecture
- **Plan 10's harness** (merged with PR #128): `test/eval/background_clean_up_eval.dart` (cases, the holes from the
  cut assist's model path with the recorded EfficientSAM-S masks `test/fixtures/drawings/real/model-masks`, dilated by
  4 px as in the app, the painted sun and star cases from `test/fixtures/drawings/real/lights.json`, the tone-matched
  paste), its dry-run test, `scripts/background_clean_up.py` (local methods, fades, paste, metrics, side-by-side
  sheets). `KRITZEL_EVAL_BACKGROUND=1 flutter test test/eval/background_clean_up_eval_test.dart` writes per case
  `drawing.png`, `hole.png`, `app.png` (35 %) into gitignored `build/eval/background/<case>/`.
- **Plan 10's AI answers** are paid and kept outside the repository, at `/Users/patric.sherif/private/development/kritzel-theater-evaldata/background/` (272 files, the same as
  plan 10's `build/eval/background/`: per case `ai-*.png` raw and `ai-*-pasted.png`, instruction v1 and v2 (`-v2`),
  Nano Banana 3's second run (`-run2`), plus `ai-runs.json`, `cases.json`, `metrics.json`). T1 copies them; if they are
  gone, the committed crops in `docs/evaluations/background-clean-up/` are the AI reference (by eye only) and nothing
  is requested again.
- **What plan 10 found on the learned models** ([background-clean-up](../evaluations/background-clean-up.md), "Learned
  on-device inpainters"; licences read 2026-12-20, to be confirmed here): LaMa, Apache-2.0 code and weights, a 381 MB
  checkpoint (the generator alone is smaller), Places2 training data, ONNX exports exist; MI-GAN, MIT code and weights
  (`LICENSE-WEIGHTS`), a 29.5 MB official ONNX file (28.1 MB as a pipeline), Places2 and FFHQ (CC BY-NC-SA 4.0)
  training data; none measured.
- **On-device runtime:** `flutter_onnxruntime` (^1.10.0, MIT) ships already for the own voices and the cut-out model
  (ADR-0021, ADR-0025). The device bench follows `tool/cut_out_bench_main.dart` (debug-only entry outside `lib/`, reads a
  host folder on the iOS simulator through a `--dart-define`, the app's documents folder on Android, prints one JSON
  line). The cut-out model's delivery (release asset, `lib/core/pinned_assets.dart`, lock file) is how a recommended
  model would ship later; that is the follow-up plan's work, not this one's.
- **Licence precedent:** EfficientSAM (Apache-2.0 weights, SA-1B research-only data) was accepted by the owner with the
  data terms recorded in its NOTICE (ADR-0025, `docs/evaluations/cut-out-quality.md`, "Licences").

```mermaid
flowchart LR
  pr128["plan 10 harness + cases (PR #128): holes, app 35 %"] --> host["host: ONNX Runtime, throwaway venv (new scripts/inpainting_models.py)"]
  ai["plan 10's recorded AI answers: GPT Image 2.6 flare, Nano Banana 3 (local copy)"] --> sheets
  dl["model downloads: own empty folder, SHA-256 noted"] --> host
  host --> sheets["side-by-side sheets + metrics (extended)"]
  dl --> bench["device bench tool/inpainting_bench_main.dart (new): iPhone sim, Android emulator"]
  host -- "host outputs for the agreement check" --> bench
  sheets --> report["inpainting-models.md (new)"]
  bench --> report
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Licence rule | A candidate is **measured** when its code and its weights are under the allowlist (MIT, BSD, Apache-2.0, Zlib, ISC, MPL-2.0); weights under a non-commercial or otherwise restricted licence (e.g. CC BY-NC, S-Lab) are listed as excluded with the reason and not downloaded. Training data and its terms (Places2/Places365, CelebA-HQ, others) are **recorded and quoted, not a reason to exclude**; as with SA-1B for EfficientSAM, the owner decides at shipping time | The owner: "the models are free to use just the training data is questionable"; plan 10's Decision 4 excluded on training data, which this spike replaces | owner, ADR-0025 |
| 2. Candidates | LaMa (`big-lama`; its generator exported to ONNX, about 200 MB) and MI-GAN (the official ONNX files, 256 and 512 variants) first; then what the research finds with permissive code and weights and an ONNX export or an export path: e.g. AOT-GAN, FcF, MAT, ZITS (each checked for its licences first; a candidate with no permissive weights stays a line in the report). At most five measured | The two well-known small inpainters first; a bounded list keeps the spike short | coordinator, spike |
| 3. Size limit | Measured only up to about 250 MB fp32 per model as it would ship (LaMa's generator fits; its 381 MB training checkpoint is not what ships); larger ones (diffusion inpainters) only listed with size and licence | The app already carries about 172 MB of voices and 106 MB of cut-out model (review C3, ADR-0025) | spike |
| 4. Inputs and holes | Plan 10's twelve cases with its holes, unchanged: the six real photos with every expected actor removed, the three painted light cases (the family's sun, the animals' pale sun, the owl's star), the three synthetic cases (truth known). Images from the six photos may be committed, small (owner, 2026-12-19: "Images: yes use those six at will"; at most about 2 MB in all) | Same holes as plan 10, so every column is comparable | owner, plan 10 |
| 5. How a model is applied | As the authors' or IOPaint-style inference does: a crop around the case's holes (their box grown by a margin, at least the model's receptive context) scaled to the model's input size (512 for LaMa and MI-GAN 512), the output scaled back and pasted **only into the hole** with plan 10's paste (same 4 px blend; tone match only if it helps, then for every model); a hole that covers most of the sheet (the owl, 46 %) runs on the whole sheet at the input size. The executor may change the crop rule once with a recorded reason, then uses it for every model | Fair comparison with plan 10's AI columns, which were pasted the same way; nothing outside a hole changes | spike |
| 6. Comparison | Columns: the app's fill at **35 %** (the owner's baseline for non-AI methods, 2026-12-20: "app 35% as baseline is okay"), each learned model, **GPT Image 2.6 flare** (raw and pasted, instruction v2 on the nine photo cases and v1; the owner's default) and **Nano Banana 3** (the owner's other favourite: run 2 raw, v1, and v2 where it ran); plan 10's rubric by eye (figure gone, no ghost lines, paper texture kept, colours kept, style continued, nothing invented) and its numbers (synthetic error to truth, sun colour left), from `scripts/background_clean_up.py`'s metric and sheet code, extended rather than copied | The owner chose those as the references (FIRST_DRAFT.md, 2026-12-20) | owner |
| 7. Host run | ONNX Runtime (CPU) in a throwaway venv **outside the repository** (`numpy`, `opencv-python-headless`, `onnxruntime`; `onnx` for fp16/int8 conversion; `torch` (BSD-3-Clause) only when a candidate has no trustworthy ONNX export and must be exported from its checkpoint); time per case and peak memory on the host recorded | Same setup as the cut-out spike; the venv is deleted afterwards, nothing enters `pubspec.yaml` | coordinator, plan 10 |
| 8. Untrusted downloads | Each download in its own new, empty directory outside the repository (e.g. `~/kritzel-eval/inpainting/<model>/`); scripts live in the repository's `scripts/` and run as `python -I <script> <paths>`, never from inside a download folder; **no unpickling** of any file except `torch.load(…, weights_only=True)` inside the throwaway venv; ONNX files are loaded by ONNX Runtime only; source URL, revision and SHA-256 of every file recorded in the report; preferred sources: the authors' repositories and release pages, then their Hugging Face pages, then a well-known export (IOPaint) with its provenance stated | Third-party model files are untrusted data | coordinator |
| 9. Device bench | `tool/inpainting_bench_main.dart` (+ `tool/inpainting_bench/` if helpers are needed), debug-only like `tool/cut_out_bench_main.dart`: reads the model file(s) and the prepared crops and masks the host script writes (`build/eval/inpainting-bench/`), runs each case once to warm up and three times measured, prints one line `INPAINT_BENCH {json}` (model, case, input size, time per run, peak memory, mean difference to the host output inside the hole). iPhone simulator (the one `.github/scripts/pick_simulator.py phone` picks) and an Android emulator of this session's own (not another session's AVD); fp32 first, fp16 or int8 only if the host quality stays equal by eye and in the numbers | Simulator times are not phone times (said so in the report); the agreement check proves the device path computes the same | spike |
| 10. Recommendation rule | A model is **recommended to ship** only if, on the photo cases, it is by eye at least as good as the app's 35 % on every case and better on most (rubric), no worse on the synthetic numbers, runs on the Android emulator within about 10 s per plate and about 1.5 GB peak memory, and its code and weights pass Decision 1; the report then gives the size it adds, the delivery (with the optional model download before the beta, TASKS.md M5) and the training-data question for the owner. Otherwise: "not now", with what would change it | The owner's baseline is the app's fill; an offline model must earn its size | spike |
| 11. Cost | **0 USD**: no OpenRouter request; plan 10's AI answers are reused | The owner asked for a local alternative; the AI side is measured | coordinator |

## Tasks
### T1 — Setup and plan 10's data
- Worktree and branch as above, from `origin/main`; copy plan 10's AI answers from
  `/Users/patric.sherif/private/development/kritzel-theater-evaldata/background/` into this worktree's gitignored `build/eval/background/` (read only from the source, never
  changed there); regenerate the inputs with
  `KRITZEL_EVAL_BACKGROUND=1 flutter test test/eval/background_clean_up_eval_test.dart` and check that its holes equal
  the copied `hole.png` files.
- Check: twelve case folders with `drawing.png`, `hole.png`, `app.png`; the AI files present (or the fallback of
  "Repository and architecture" noted in the execution notes).
- Stop if: the regenerated holes differ from plan 10's (the harness or the recorded masks changed since): report it and
  compare on plan 10's copied holes.

### T2 — Research and licences
- Decisions 1–3, 8. For each candidate: repository licence, weight licence (where the weights are published and under
  what terms), training data and its terms (quoted with the source), size, ONNX availability. Downloads only for
  candidates that pass Decision 1, SHA-256 noted.
- Paths: the evaluation's draft (`docs/evaluations/inpainting-models.md`), notes in the execution notes.
- Check: a licence table with one row per candidate looked at, measured or excluded with the reason.

### T3 — Host quality
- Decisions 5–7. Paths: `scripts/inpainting_models.py` (new; local only, not run in CI; SPDX header, docstring with the
  venv's packages and the command) and, for the sheets and metrics, `scripts/background_clean_up.py` (extended with
  learned-model columns and the AI raw column, no copy of its code); outputs in gitignored `build/eval/background/`
  and `build/eval/inpainting/`.
- Check: every measured model on all twelve cases; sheets per case with the comparison columns; metrics JSON; host
  times and peak memory.

### T4 — Device bench
- Decision 9. Paths: `tool/inpainting_bench_main.dart` (+ `tool/inpainting_bench/`), the host script writes the bench
  inputs to `build/eval/inpainting-bench/`.
- Check: `INPAINT_BENCH` lines from the iPhone simulator and the Android emulator for the recommended (or best)
  model, agreement with the host within the acceptance limit; `flutter analyze` clean for `tool/`.

### T5 — Report
- Decisions 4, 6, 10. `docs/evaluations/inpainting-models.md` (type Evaluation: in short, method, licences, results
  with small comparison JPEGs in `docs/evaluations/inpainting-models/`, at most about 2 MB, numbers, times and sizes,
  recommendation, the owner's decisions, reproduce), `docs/evaluations/index.md`; this plan's line in `TASKS.md`
  ticked with the result; a follow-up line in `TASKS.md` only if a model is recommended (shipping it with the optional
  model download, the owner's training-data decision first); `docs/log.md`. The background clean-up evaluation gets a
  one-line pointer to this report where it excluded the learned models.

### T6 — Delivery
- `/code-review` at medium effort on the branch (scripts, bench, docs), confirmed findings fixed; format, analyze,
  `flutter test`, boundary check, OKF validator; PR (scripts, tool, docs only) with a
  `pr-summary` description, CI green, merge with a merge commit; the `Done` line on this
  plan before merging; remove the worktree, the throwaway venv and the download folders.

## Verification
- Local gates (in the worktree): `dart format --output=none --set-exit-if-changed lib test integration_test test_driver tool`,
  `flutter analyze`, `flutter test` (no new test in the default run except what the harness already has),
  `python3 scripts/check_boundaries.py` (0), `python3 scripts/check_spdx.py` (0),
  `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` (conformant; the known warnings only).
- The spike's evidence: the licence table, the sheets and numbers, the `INPAINT_BENCH` lines.
- Owner acceptance (deferred): look at the comparison sheets; decide on shipping a model and on its training-data
  terms.

## Authority
Edits in `scripts/`, `tool/`, `docs/`, `TASKS.md`, and `test/eval/background_clean_up_eval*.dart` only if the harness
needs a small hook (e.g. writing crops); no change to existing `lib/` files and no new `lib/` file; no change to
`pubspec.yaml`. Local downloads: the venv packages of Decision 7 (approved list of 2026-12-10 plus `onnx`, as for the
cut-out fix, and `torch` only for an export) in a throwaway venv outside the repository, model weights per Decision 8;
all deleted afterwards. No OpenRouter request (0 USD). VCS writes: its own branch and PR, merged once green. Stops and
asks only for: a candidate whose recommendation would need a licence outside the allowlist; any spend.
Blocking questions: none.

## Review
Revision 1 — self-review. Planning decisions with their reasons: after PR #128 (it owns the harness, cases and AI
answers); training data recorded but not excluding (the owner's message, the SA-1B precedent); the AI columns from plan
10's recordings (0 USD, same holes); the hole-only paste for every method (plan 10's AI columns were pasted the same
way); `torch` only for exports with `weights_only=True` (some candidates publish only checkpoints).

Revision 1, facts updated 2026-12-20 after PR #128 merged (coordinator): the start (now), where plan 10's AI answers
are kept, plan 10's licence findings and its v2 and run-2 answers as columns; scope, tasks and checks unchanged.

Approved by the owner 2026-12-20 (revision 1): "uh okay, why didn't you include the local models? anyway let's add a
spike to evaluate them. As far as i know you said the models are free to use just the training data is questionable."

## Execution notes (nonbinding)
- Start 2026-12-20: worktree `../kritzel-theater-inpaint`, branch `feat/inpainting-models-spike` from `origin/main`
  `0be339e`; no uncommitted changes before the first edit. The coordinator relays: `torch` is not installed until the
  owner decides (only candidates with a ready ONNX file are measured; torch-only ones are listed as pending the owner's
  decision); copies of the comparison sheets also go to the coordinator's scratchpad.
- T1 done: plan 10's 272 files copied read-only from the evaldata folder (into gitignored `build/eval/background-plan10/`,
  then the missing files into `build/eval/background/`); the regenerated `drawing.png`, `hole.png` and `app.png` of all
  twelve cases equal plan 10's bit for bit; the AI answers (GPT Image 2.6 flare v1/v2, Nano Banana 3 v1/v2/run 2) are present.
- T2 done (licence table to go into the report): measured (ready ONNX, permissive code and weights): MI-GAN 512 Places2
  (official `migan_pipeline_v2.onnx`, Hugging Face `andraniksargsyan/migan` @ `406830d`, MIT, 28.1 MB), LaMa big-lama
  (`Carve/LaMa-ONNX` @ `c3c0c9e` `lama_fp32.onnx`, Apache-2.0, 208.0 MB; the source opencv_zoo names), its weight-only
  int8 copy in opencv_zoo @ `966be4c` (92.6 MB), an fp16-weight copy made here with `--halve` (106.2 MB), and Qualcomm
  AI Hub's LaMa-Dilated (CelebA-HQ checkpoint, Apache-2.0, 183.6 MB, release v0.70.0). Torch-only, pending the owner's
  torch decision: MI-GAN 256, AOT-GAN (Apache-2.0), the anime/manga LaMa fine-tune `dreMaz/AnimeMangaInpainting`
  (MIT tag, pickle checkpoint); excluded by licence: MAT (CC BY-NC 4.0), FcF (StyleGAN2-ADA parts under NVIDIA's
  non-commercial licence, pickle weights), MangaInpainting (CUHK licence with written notice); ZITS (Apache-2.0 code,
  weight licence unstated, several networks) listed; SD inpainting listed only (size, OpenRAIL-M).
- Decision 5's crop rule as applied: holes closer than 128 px form a group, one square crop per group (box + 128 px,
  at least 512, reflection padding outside the sheet), groups filled one after another (reason: the plan's "a crop around
  the case's holes" read per group so far-apart figures, e.g. the animals, keep their resolution; MI-GAN's own pipeline
  crops the same way). Paste: the clean-up spike's 4 px blend without tone match (the fills already match the paper).
- T3 done: `scripts/inpainting_models.py` (new) and `scripts/background_clean_up.py` (learned columns, `blend_paste`,
  `--learned-compact`); all five variants on all twelve cases; LaMa clearly best of the learned ones (synthetic errors
  3.9/11.6/2.5 vs the app's 6.9/44.1/2.4), fp16 weights equal to fp32 (mean difference in the holes 0.05–0.71), the
  int8 copy turns the owl's hole grey (not equal), MI-GAN leaves ghost outlines, LaMa-Dilated (a face model) paints a
  face into the owl's star hole. Host: LaMa 2.0–2.3 s per 512 crop, MI-GAN 0.2 s.
- T4 iOS done: own simulator clone "Inpaint bench iPhone 18 Pro" (iOS 27.2, created for this run); a first build in the
  fresh worktree hung after the package fetch until `flutter build ios --config-only`; LaMa fp16 weights: about 2.0 s
  per crop (max 4.0 s per plate, the animals' two crops), load 3.1 s, peak RSS 1,451 MB (bench start 503 MB), every
  crop equal to the host (mean difference 0.0); MI-GAN: 0.2 s per crop, peak 1,327 MB, equal to the host.
- T4 Android done: own AVD `Inpaint_bench` (API 34 google_apis arm64, 4 cores, 4 GB; created for this run), the debug
  APK of the bench, data copied with `run-as` into `app_flutter/inpainting-bench/`; LaMa fp16 weights 3.7 s per crop,
  max 7.3 s per plate, load 4.3 s, peak 1,331 MB (start 390 MB); MI-GAN 0.4 s per crop, peak 1,263 MB; every crop equal
  to the host (0.0). Decision 10's limits met.
- T5 done: `docs/evaluations/inpainting-models.md` (+ 12 sheets, 1.1 MB), index, log, TASKS.md (ticked, follow-up line
  for LaMa since it is recommended), the pointer in the background clean-up report; sheets also copied to the
  coordinator's scratchpad (`inpaint/`, full sheets in `inpaint/full/`).
- T6 review: `/code-review` (medium) found two issues, both fixed: a crop also wrote other groups' holes back (now
  only its own group's; the model still sees every unfilled hole as unknown) and an empty crop would have crashed the
  bench (`0` int; now `0.0`, and empty crops are skipped). The animals case (the only one with two groups) reran with
  MI-GAN and LaMa fp16w: outputs identical bit for bit, so the measurements stand.
- T6 gates: `dart format` (incl. `tool`), `flutter analyze`, `flutter test` (2,534 passed, 9 skipped), boundary check
  (0), SPDX (0), OKF validator (conformant, the two known warnings). Intent: push `feat/inpainting-models-spike` and
  open the PR (not merged by this session; the coordinator merges once CI is green).
- Pushed `107e362`, PR #131 (https://github.com/AlSherif/kritzel-theater/pull/131); runs: Platform 50574021362, CI
  50574021404, CLA 50574021445. This note is committed locally only (no notes-only push); it goes with the merge-time
  patch.
- Round 2 (the owner's answers 2026-12-20, verbatim "1. yes 2. yes 3. optional download before the beta 4. yes"):
  `torch` in the throwaway venv; `ae66bef` (the on-device AI spike line, FIRST_DRAFT.md answer, log line: checked) and
  `01c6310` (`scripts/inpainting_export.py`, harness and bench take a model's own size) committed; the manga LaMa
  (fp32, fp16 weights), AOT-GAN (the authors' file refused `weights_only=True`, not loaded; the HF mirror's tensors
  found byte for byte in it, loaded) and MI-GAN 256 exported and measured on the host (sheets, metrics.json, tables).
  The previous session stopped during the iOS bench of the manga LaMa; resumed 2026-12-20 by a new session: the
  uncommitted report, FIRST_DRAFT.md, TASKS.md, index, log and background clean-up edits reviewed and kept; the
  device bench for the three reruns on the stopped session's own devices ("Inpaint bench 2 iPhone 18 Pro",
  AVD `Inpaint_bench2`), deleted after.
- Round 2 devices: the stopped session's `simctl launch` script printed nothing on iOS (debugPrint needs `flutter run`),
  so iOS ran with `flutter run` per model as in round 1. The manga LaMa's first export failed to load on iOS
  (`SESSION_CREATION_FAILED`, no kernel for `Cos(7)`: the traced DFT matrices were `Range`/`Cos`/`Sin` on doubles);
  `scripts/inpainting_export.py` now computes them in NumPy and stores them as constants (211.4 / 109.5 MB); the host
  outputs of the new files equal the first export's bit for bit, so the sheets and numbers stand. iOS: manga LaMa
  fp16w 1.40 s per crop, max 2.8 s per plate, peak 1,649 MB; AOT-GAN 1.68 s, 3.3 s, 1,261 MB; MI-GAN 256 0.11 s,
  0.22 s, 1,032 MB; every crop equal to the host (0.0). Android next.
- Round 2 Android (`Inpaint_bench2`): manga LaMa fp16w 2.8 s per crop, max 5.7 s per plate, peak 1,409 MB; AOT-GAN
  3.5 s, 6.8 s, 1,156 MB; MI-GAN 256 0.24 s, 0.5 s, 930 MB; all equal to the host. Report, TASKS.md (the export idea
  in the LaMa line) and log updated; the simulator "Inpaint bench 2 iPhone 18 Pro" and the AVD `Inpaint_bench2`
  deleted (no other device touched); sheets copied to the coordinator's scratchpad (`inpaint/`, `inpaint/full/`).
  `origin/main` unchanged (`a19cc60`), no merge needed. Next: gates, push, PR body.
- Round 2 gates: `dart format` (incl. `tool`), `flutter analyze` (no issues), `flutter test` (2,602 passed, 9 skipped),
  boundary check, SPDX, OKF validator (conformant, the two known warnings). Intent: push `feat/inpainting-models-spike`
  (the round's commits) and refresh the PR #131 body; not merged by this session.
- Pushed `4a0cb2b` before noticing `origin/main` had moved (PRs #132, #133); merged it in (`e3c601c`; conflicts in
  FIRST_DRAFT.md and docs/log.md, both sides kept) and reran the gates on the merge: format, analyze, `flutter test`
  (2,676 passed, 9 skipped), boundaries, SPDX, validator (2 known warnings). Intent: push again, refresh the PR body.
- Pushed `8f8cd37`; PR #131 body refreshed (head-SHA links, the owner's decisions, the three exported models); runs:
  CI 50585882827, Platform 50585882828, CLA 50585880704. Not merged by this session. This note is committed locally
  only (no notes-only push).
- Merged PR #131 with a merge commit (`0061b48`, head `8f8cd37`, CI, Platform and CLA green); worktree, branch, the
  throwaway venv and the downloads (`~/kritzel-eval/inpainting`) removed; the spike's own simulator and emulator were
  deleted after their runs.
- Done: merged as PR #131 on 2026-12-20; LaMa big-lama fp16w decided by the owner (optional download before the beta). Not to be resumed.
