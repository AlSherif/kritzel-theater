---
type: Plan
title: "M5 · Single plan · On-device image content check (spike)"
description: "A 0 USD spike off the critical path (owner, 2026-12-21: the image check is postponed and runs only when a story or picture is exported or uploaded, never before an AI send; a spike assesses the options, the owner decides afterwards). It assesses two ways: (1) a small, permissively licensed on-device model for nudity and graphic violence, measured for false flags on every children's drawing the project has, for size, speed and memory, recall from published numbers and harmless proxies only; (2) what the platforms offer: Apple's SensitiveContentAnalysis framework (iOS 17+, an entitlement for paid teams, active only when Sensitive Content Warning or Communication Safety is on) and Android's ContentSafetyManager (android.app.contentsafety, active only when content safety is on and a role holder is installed), plus Google's SafetyCore and the F-Droid fit. Result docs/evaluations/image-check.md with options and a recommendation for the owner's decision; the image check is planned after it."
tags: [plan, spike, safety, image-check, onnx, drawings, model, licence, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: image-check-spike
milestone: M5
batch: single
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Single plan · On-device image content check (spike)

Ticket: none. `TASKS.md`, M5, the line "On-device image content check (spike)". Inputs:
- the owner, 2026-12-21: "Ideally we should also scan pictures locally for improper content";
- the owner, 2026-12-21, with the batch's approval (replaces Q3): "scanning pictures: I think we can postpone it and
  only execute it when trying to upload or export. But it'S okay to have a spike to assess the option to use a local
  model and the effectiveness and decide afterwards. check if ios and android offer anything in that regard.";
- FIRST_DRAFT.md, "Easy AI access: the owner's decisions" (the third answer).

Mode **detailed**: a model and licence choice for children's pictures and a platform assessment, for the owner's
decision.

**When and where:** a single plan alongside, **off the critical path**: not before or inside the batch "Easy AI access
& content safety", which no longer has an image check. Any time before the plan that builds the `.story` export (the
offline batch's line), so the owner can decide before export exists; 0 USD; its own worktree
`../kritzel-theater-image-check`, branch `spike/image-check` from `origin/main`; removed after its PR merges. It adds
files only under `test/eval/image_check/`, `tool/` and `docs/`; no app code.

**Why a spike first:** the owner decides after it whether there is an image check at all, and which kind: a bundled
model (size, false flags), the platforms' own checks (no model, but only where the family turned them on), both, or
none. The check then runs only on export and upload.

## Outcome and scope
- **Outcome:** `docs/evaluations/image-check.md` (type Evaluation) with:
  - **a local model:** the candidates and their licences; per candidate the false positives on the project's drawings
    by category and threshold, the published recall, the proxy results, size (fp32 and int8 where available), load
    time, time per picture and peak memory on the iPhone simulator and the Android emulator; or the finding that no
    candidate is fit, with what would be needed;
  - **the platforms** (each fact marked *verified* in the primary source or *unverified*):
    - iOS: Apple's SensitiveContentAnalysis: OS versions, what it detects (nudity; gore and violence in newer
      versions), the entitlement and who may get it, the user settings it needs, whether it can be tested on a
      simulator or with a test configuration, how a third-party app may use the result (Apple's licence terms on not
      sending it off the device), and how often families have it on (Communication Safety is on by default for
      children's Apple accounts in recent iOS versions: to check);
    - Android: `android.app.contentsafety.ContentSafetyManager` (API level, `isContentSafetyEnabled`,
      `requestContentClassification` and its results), which app holds `ROLE_CONTENT_SAFETY` on ordinary phones
      (Google's SafetyCore, Family Link or another), what happens on devices without it (de-Googled phones), whether
      Google's SafetyCore offers anything else to apps, and the Photo Picker's sensitive content warnings if they exist;
    - the F-Droid fit of each (a framework API needs no Google library; a Play-services API would be `play` only);
  - the section **"Options for the owner"**: a local model, the platforms' checks, both, or none, each with what it
    catches, what it misses, the false flags, the size, the F-Droid fit and the effort; and a recommendation, which the
    owner decides;
  - for the chosen option, the facts the later plan needs: model, files, licence and provenance, input size,
    thresholds per category and per audience, what blocks and what only warns, delivery (bundled or an optional
    download).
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
  test runs in CI); the platform section and the options for the owner complete.
- **Non-goals:**
  - no app code, no model in `assets/`, no wiring (the image check's plan, after the owner's decision);
  - no Apple or Google developer account, entitlement request or signed agreement (the owner's);
  - no AI requests;
  - no text checks (plan 3).

## Repository and architecture
- ONNX Runtime is already in the app (`flutter_onnxruntime`, used by `audio` voices and `drawings`' cut-out model,
  ADR-0021, ADR-0025); on the host the eval runs the same ONNX files through the `onnxruntime` Python package or
  the Dart runtime in a `flutter test` eval, whichever the cut-out quality spike used
  ([cut-out quality](../evaluations/cut-out-quality.md)); model files go to a gitignored cache
  (`build/image_check_models/`), fetched by `tool/fetch_image_check_models.py` with SHA-256 pins.
- Placement for the later plan (recorded in the evaluation for that plan to confirm): the check is implemented in
  `drawings` (it owns pictures and the on-device vision models, and would own the native channels to the platforms'
  checks) and exported through its barrel; the export and upload paths call it (`stories`' `.story` export, later the
  online sharing upload, both allowed to use `drawings`). Not in `ai_access`'s gateway: the owner moved the check away
  from AI sends.

```mermaid
flowchart LR
  sets[("negatives, hard negatives, proxies")] --> eval["image_check_eval (new, test/eval)"]
  models[("candidate ONNX models (cache, pinned)")] --> eval
  eval --> report["docs/evaluations/image-check.md (new)"]
  docs[("platform docs: iOS, Android")] --> report
  report -->|Options| owner["the owner's decision"]
  owner --> later["image check plan on export and upload (later)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Off the critical path | A single spike alongside, any time before the `.story` export is built | The owner postponed the check to export and upload; nothing in the batch waits for it | owner 2026-12-21 |
| 2. No explicit material | Recall from published numbers and harmless proxies only | Legal and ethical; the project's repository and machines hold children's drawings | judgement |
| 3. What counts as fit | Zero false flags on the six real photos and the sample pack at the chosen threshold, at most 1 % on the hard negatives, published recall at least 0.9 for nudity, under about 30 MB int8 and under 1 s per picture on a mid simulator | The owner's worry is false flags on children's drawings; size matters for the store builds (D4) | judgement |
| 4. Budget | 0 USD | No AI requests | coordinator |
| 5. Platforms | Desk research in Apple's and Google's documentation; a probe only if it needs no account (the iOS entitlement needs a paid team: an owner step, listed) | The owner: "check if ios and android offer anything in that regard"; accounts are the owner's | owner |
| 6. The platforms' role | Assessed as a possible layer, not assumed to be the baseline: both work only when the family turned the OS feature on | First findings (Decision 7); the owner decides | judgement |
| 7. First findings (planning, 2026-12-21) | iOS: SensitiveContentAnalysis needs the entitlement `com.apple.developer.sensitivecontentanalysis.client` (any paid team after enabling the capability and accepting the licence terms; not for free or Enterprise accounts), is active only when Sensitive Content Warning or Communication Safety is on, runs on the device, reports `sexuallyExplicit` and `goreOrViolence`, and no information about whether something was flagged may leave the device (*verified*, Apple's article "Detecting sensitive content in media"). Android: `ContentSafetyManager` (`android.app.contentsafety`, marked "Added in version 37.2") classifies content as allowed, warning or blocked when content safety is on, `TYPE_UNCLASSIFIED` when off; the classification comes from the app holding `ROLE_CONTENT_SAFETY` (*verified*, the reference pages); which app holds it, and Google's plans to open SafetyCore to apps, are *unverified* (press reports) | Starting points for T1b | research |

## Tasks
### T1 — Candidates and licences
- A licence and provenance table for every candidate found (model card, code, weights, data); the ones out with the
  reason.
- Check: the table in the evaluation's draft.

### T1b — The platforms
- Decision 7's open points read in Apple's and Google's documentation; the platform section of the evaluation; the
  owner steps a real check would need (the entitlement, a device with the setting on).
- Check: every fact marked *verified* or *unverified* with its source.

### T2 — Harness and sets
- `tool/fetch_image_check_models.py` (pinned, cached, gitignored), `test/eval/image_check/` (eval, dry-run test), the
  hard negatives painted in code with the existing crayon painter.
- Check: the dry-run test in `flutter test`.

### T3 — Measure
- Every qualified candidate: thresholds swept, per-category scores, size, speed and memory on the iPhone simulator and
  the Android emulator.
- Check: the numbers reproduce on a second run.

### T4 — Write up and deliver
- `docs/evaluations/image-check.md` with the options and the recommendation, `docs/evaluations/index.md`, `TASKS.md`
  (this line ticked with the link; the image check's line notes the owner's pending decision), `docs/log.md`.
- Commit, push, a PR (docs and eval files only), `/code-review` at medium effort, merged once green; then the worktree
  is removed.
- Check: OKF validator (2 known warnings); boundary check 0.

## Verification
The eval's dry-run in CI; the coordinator presents the options to the owner, who decides; the image check is planned
after that decision.

## Authority
Repository edits in `test/eval/image_check/**`, `tool/**`, `.gitignore`, `docs/**`, `TASKS.md`. Agreed extensions:
downloading candidate model files and their model cards from their public hosts into the gitignored cache (no account,
no payment); installing the host `onnxruntime` Python package in the local `.venv` if the eval needs it. No explicit
material, no AI requests. VCS writes: branch, commits, push, PR and merge as above. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: the check's placement
recorded for plan 8). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-21): **approved by the owner** with the batch on PR #163, in these words:

> "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
> audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the see
> the effort and barriers etc.
> Language check: the check should first run on the prompt or rather on the data package that is sent to AI before it
> is sent (block the request and propose a solution based on where the bad language was found). only after that we
> send and check the response
> scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
> have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
> check if ios and android offer anything in that regard.
> The rest as recommended."

"The rest as recommended" settles the open points: the licence exception for Google's Play Integrity and
Play Billing libraries in the `play` flavour only; decision 11 (free models only with an own key, through the
setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
stories a month"; Q1–Q8 as recommended (Q3 replaced by the image answer). The image check left the batch (it runs
only on export or upload, planned after its spike), so the batch has 8 plans and the privacy plan is now plan 8.
This revision: the spike moved off the critical path; it assesses a local model and the platforms' own checks (iOS SensitiveContentAnalysis, Android ContentSafetyManager, SafetyCore, the F-Droid fit) and ends in options for the owner's decision; the later image check runs on export and upload, in `drawings`, not in the gateway; first platform findings recorded (Decision 7).

## Execution notes (nonbinding)
- Start 2026-12-29 (Opus, worktree `../kritzel-theater-image-check`, branch `spike/image-check` from `origin/main`
  0d39fd7b; plan baseline e2b967d, the newer commits change nothing the plan relies on except that the six real photos
  left the repository on 2026-12-23: the real set is read from the local `samples/` through `KRITZEL_PHOTOS_DIR` and
  `KRITZEL_IMAGE_CHECK_PACK`/`_EXTRA`, the committed runs use the made-up set). No pre-existing changes in the worktree.
- Decision (licence gate, one line): a candidate is measured when its code and weights are under the allowlist as the
  publisher states; training data that is only "proprietary"/undisclosed is recorded as a provenance risk for the
  owner (the precedent: inpainting-models, Places accepted by the owner), not a reason to skip; non-commercial or
  research-only weights are out.
- Decision (environment): `onnxruntime` 1.32 in a venv in the git-ignored `build/image_check_venv` instead of the
  main checkout's `.venv` (work only in this worktree); the images are decoded and resized in Dart (OpenCV, as the
  app would), so the venv needs nothing but `onnxruntime` and its `numpy`.
- Decision (devices): no simulator or emulator runs (coordinator: don't start emulators; the disk holds about 10–19 GB
  free, an iOS build needs more); speed and memory measured on the host (default threads and one thread) and set
  against the cut-out spike's host/simulator/emulator ratios; device runs listed as pending.
- T1 done: candidates found on Hugging Face (8 measured, the others recorded with the reason), licences and cards read.
- T1b done: Apple's documentation (SensitiveContentAnalysis article, entitlement, testing article, `detectedTypes`
  iOS 27) and Android's reference pages (ContentSafetyManager, ClassifiableContent, ContentClassificationResult, AOSP
  Android 17 QPR2 notes) read; facts marked in the evaluation.
- T2 done: `tool/fetch_image_check_models.py` (8 candidates pinned by revision and SHA-256 in
  `test/eval/image_check/image_check_models.json`, about 470 MB in `build/image_check_models/`), `tool/image_check_score.py`
  (host ONNX Runtime, one process per model for its peak memory, a small CLIP tokenizer for the zero-shot prompts),
  `test/eval/image_check/` (sets, inputs, summary; 30 hard negatives painted with the demo crayon); dry-run test 5/5.
- T3 done: committed sets 170 pictures, local real set 81 pictures (6 photos, 6 sheets, the old sample pack's 6
  drawings, 43 cut-outs, 6 plates, the owner's 14 photos; per-picture results only in
  `../kritzel-theater-evaldata/image-check/`); every model scored, scores identical on a second run (max difference
  0.0), times within 1 %. Fix on the way: the MobileNetV4 export takes its input without a batch axis (layout `chw`).
  Open NSFW, Falconsai and AdamCodd flag nothing at 0.5 on any set; Marqo flags 3 at 0.5, none at 0.7.
- T4 (write-up) done: `docs/evaluations/image-check.md` (candidates, results, platforms, options, recommendation: C in
  two steps, Marqo first, then Apple's check), `docs/evaluations/index.md`, `TASKS.md` (spike ticked, the image check's
  line notes the pending decision), `docs/log.md`. Gates: format 0 changed, analyze 0 issues, SPDX 0, boundaries 0
  violations (the one PAST MARK, `stories/writing`, predates this branch), OKF conformant (5 warnings, all
  pre-existing), `test/architecture` + `test/eval/image_check` 72 passed.
- Gates on the whole tree: `flutter test` 5856 passed, 174 skipped (local evals).
- `/code-review` (medium) on the branch: 2 findings, both confirmed and fixed: (1) CLIP's peak memory was taken after
  the text model had raised the process's high-water mark (now the prompt embeddings come from a child process; the
  vision model's peak is 138 MB, not 62 MB); (2) the MobileNetV4 export normalizes inside its graph, so the harness
  normalized twice (now it feeds RGB in [0, 1]; the model still flags skin figures, a plate and 10 of 81 real pictures,
  still not fit). Both sets measured again; every other model's scores unchanged (difference 0.0).
- Intent: push `spike/image-check` to `origin` and open the PR (docs and eval files only); the coordinator watches CI
  and merges.
- Pushed `spike/image-check` (head 7cb6cb07) and opened PR #277
  (https://github.com/AlSherif/kritzel-theater/pull/277); runs CI 52629526821, Platform 52629526781, CLA 52629526766.
  This note is a local, unpushed notes-only commit (no CI rerun); the merge is the coordinator's. After the merge:
  remove the worktree (the git-ignored model cache, venv and native build go with it).
- Merged by the coordinator on 2026-12-29 as `559412e6` (PR #277, CI green). The owner's choice among options A–D is
  open; the image check's own plan follows it.
- Done: the image check spike is delivered and merged (PR #277, 2026-12-29). Not to be resumed.
