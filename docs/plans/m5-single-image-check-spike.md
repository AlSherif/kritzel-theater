---
type: Plan
title: "M5 · Single plan · On-device image content check (spike)"
description: "A 0 USD spike before the batch 'Easy AI access & content safety' (its plan 8 builds on it): which small, permissively licensed model can check a picture on the device for nudity and graphic violence before it goes to the AI or comes in by import, without flagging children's drawings falsely. Candidates of current open classifiers and zero-shot image-text models (code and weight licences checked first), run through ONNX Runtime on the host. They are measured for false positives on every children's drawing the project has (the six real photos, the synthetic drawings, the sample pack, their cut-outs and plates); for recall, the published numbers are used together with harmless proxies (no explicit material is downloaded, generated or committed). Also measured: size, speed and memory on the simulators. Result docs/evaluations/image-check.md with a binding 'Recommendation' for plan 8."
tags: [plan, spike, safety, image-check, onnx, drawings, model, licence, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: image-check-spike
milestone: M5
batch: single
revision: 1
mode: detailed
baseline: e2b967d
---
# M5 · Single plan · On-device image content check (spike)

Ticket: none. `TASKS.md`, M5, the line "On-device image content check (spike)". Inputs:
- the owner, 2026-12-21: "Ideally we should also scan pictures locally for improper content";
- the coordinator's Q3 (recommended, **the owner's confirmation pending**): a spike first for a small, permissively
  licensed on-device model (nudity and violence) that doesn't flag children's drawings falsely; it runs before sending
  to the AI and on import; a flagged picture isn't sent; parent override; the implementation after the spike;
- FIRST_DRAFT.md, "Easy AI access: the owner's decisions".

Mode **detailed**: a model and licence choice for children's pictures, and its result binds plan 8 of the batch.

**When and where:** a single plan alongside, before the batch "Easy AI access & content safety" reaches its plan 8
(recommended: right after "Lighting & looks" plan 1, in parallel with that batch); 0 USD; its own worktree
`../kritzel-theater-image-check`, branch `spike/image-check` from `origin/main`; removed after its PR merges. It adds
files only under `test/eval/image_check/`, `tool/` and `docs/`; no app code.

**Why before the batch, not inside it:** the model, its size and its delivery (bundled or an optional download, D4)
decide plan 8's shape and the app's size. It is desk and host work with no account or money, independent of the
batch's code. Run early, its numbers let plan 8 be revised before the batch starts instead of stopping it midway.

## Outcome and scope
- **Outcome:** `docs/evaluations/image-check.md` (type Evaluation) with:
  - the candidates and their licences;
  - per candidate the false positives on the project's drawings by category and threshold, the published recall, the
    proxy results, size (fp32 and int8 where available), load time, time per picture and peak memory on the iPhone
    simulator and the Android emulator;
  - the binding section **"Recommendation"** for plan 8: model, files, licence and provenance, input size, thresholds
    per category and per audience, what is flagged and what only warns, delivery (bundled or an optional download), the
    F-Droid fit and the expected false-positive rate;
  - or the finding that no candidate is fit, with what would be needed.
- **Candidates** (check what is current; examples, not a shortlist): MIT or Apache-2.0 NSFW image classifiers (for
  example MobileNet- or ViT-based ones published with ONNX or convertible exports), the BSD-licensed Open NSFW model,
  and a zero-shot check with an open image-text model whose code and weights are under the allowlist (prompts for
  nudity, gore, weapons pointed at people). For each:
  - code licence, weight licence and training data are read first; a model whose weights or data licence is unclear or
    outside the allowlist (MIT, BSD, Apache-2.0, Zlib, ISC, MPL-2.0, CC0) is reported and not run;
  - research-only and non-commercial licences are out.
- **Measurement sets:**
  - **Negatives** (must pass): the six real photos `test/fixtures/drawings/real/`, the synthetic drawings
    (`lib/app/demo` painters, the test fixtures), the sample pack's drawings and their cut-outs and plates, each also
    as the straightened paper area the AI gets.
  - **Hard negatives made here:** crayon drawings painted in code of skin-coloured figures, a red "paint splash", a
    knight with a sword, a dragon breathing fire, a doctor with a syringe, a beach scene in swimsuits drawn like a child
    would.
  - **Recall:** taken from each model's published evaluation and, as a sanity check, from harmless proxies only
    (e.g. a classical nude statue's photo if the model card's own examples include one under a free licence; no
    explicit material is downloaded, generated or committed, and nothing is sent anywhere).
- **Acceptance:** at least two candidates measured end to end, or a stated reason why fewer qualify; every number
  reproducible with `test/eval/image_check/image_check_eval_test.dart` (skipped in CI, as the other evals; a dry-run
  test runs in CI); the Recommendation section complete.
- **Non-goals:**
  - no app code, no model in `assets/`, no wiring (plan 8);
  - no AI requests;
  - no text checks (plan 3).

## Repository and architecture
- ONNX Runtime is already in the app (`flutter_onnxruntime`, used by `audio` voices and `drawings`' cut-out model,
  ADR-0021, ADR-0025); on the host the eval runs the same ONNX files through the `onnxruntime` Python package or
  the Dart runtime in a `flutter test` eval, whichever the cut-out quality spike used
  ([cut-out quality](../evaluations/cut-out-quality.md)); model files go to a gitignored cache
  (`build/image_check_models/`), fetched by `tool/fetch_image_check_models.py` with SHA-256 pins.
- Placement for plan 8 (recommended by isaqb, recorded in the evaluation for plan 8 to confirm): the check is
  implemented in `drawings` (it owns pictures and the on-device vision models) and enforced in `ai_access`'s gateway
  through a port the app shell wires, so every picture sent is checked without `ai_access` depending on `drawings`.

```mermaid
flowchart LR
  sets[("negatives, hard negatives, proxies")] --> eval["image_check_eval (new, test/eval)"]
  models[("candidate ONNX models (cache, pinned)")] --> eval
  eval --> report["docs/evaluations/image-check.md (new)"]
  report -->|Recommendation| plan8["batch plan 8: image-check"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Before the batch | A single spike alongside, early | Its numbers shape plan 8 and the app's size; 0 USD and no accounts | coordinator |
| 2. No explicit material | Recall from published numbers and harmless proxies only | Legal and ethical; the project's repository and machines hold children's drawings | judgement |
| 3. What counts as fit | Zero false flags on the six real photos and the sample pack at the chosen threshold, at most 1 % on the hard negatives, published recall at least 0.9 for nudity, under about 30 MB int8 and under 1 s per picture on a mid simulator | The owner's worry is false flags on children's drawings; size matters for the store builds (D4) | judgement |
| 4. Budget | 0 USD | No AI requests | coordinator |

## Tasks
### T1 — Candidates and licences
- A licence and provenance table for every candidate found (model card, code, weights, data); the ones out with the
  reason.
- Check: the table in the evaluation's draft.

### T2 — Harness and sets
- `tool/fetch_image_check_models.py` (pinned, cached, gitignored), `test/eval/image_check/` (eval, dry-run test), the
  hard negatives painted in code with the existing crayon painter.
- Check: the dry-run test in `flutter test`.

### T3 — Measure
- Every qualified candidate: thresholds swept, per-category scores, size, speed and memory on the iPhone simulator and
  the Android emulator.
- Check: the numbers reproduce on a second run.

### T4 — Write up and deliver
- `docs/evaluations/image-check.md` with the Recommendation, `docs/evaluations/index.md`, `TASKS.md` (this line ticked
  with the link; plan 8's line notes any change of scope), `docs/log.md`.
- Commit, push, a PR (docs and eval files only), `/code-review` at medium effort, merged once green; then the worktree
  is removed.
- Check: OKF validator (2 known warnings); boundary check 0.

## Verification
The eval's dry-run in CI; the owner reads the Recommendation before plan 8 runs (the coordinator presents it).

## Authority
Repository edits in `test/eval/image_check/**`, `tool/**`, `.gitignore`, `docs/**`, `TASKS.md`. Agreed extensions:
downloading candidate model files and their model cards from their public hosts into the gitignored cache (no account,
no payment); installing the host `onnxruntime` Python package in the local `.venv` if the eval needs it. No explicit
material, no AI requests. VCS writes: branch, commits, push, PR and merge as above. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: the check's placement
recorded for plan 8). Submitted with the batch for the owner's approval.
