---
type: Plan
title: "M4 · Single plan · Cut-out fix"
description: "The cut-out fix the owner chose after the cut-out quality spike (2026-12-19): the cut assist cuts every AI finding with EfficientSAM-S (ONNX on the app's flutter_onnxruntime) prompted by the finding's box, grows it with the ink pieces it touches and lets the findings arbitrate, with the model-free repair (leftovers joined, trimmed to ink, boxes arbitrate, holes filled) as the fallback when the model is absent, fails or times out. int8 is measured first and used only if it keeps 18/18. The model is bundled now (fetched at build time from a GitHub release of the repo, pinned by SHA-256, not in git); the optional download comes before the beta with the voices' store-ready delivery. checkWholeFigure asserted at 18/18 with the model and at least 17/18 for the fallback on the default model's recorded answers, sprite included. ADR for the model, its licence (Apache-2.0) and provenance with the SA-1B note."
tags: [plan, drawings, review, cut-assist, cut-out, segmentation, efficientsam, onnx, model, licence, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T21:00:00Z }
contract_version: 3
plan_id: cut-out-fix
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: dc46f5b
---
# M4 · Single plan · Cut-out fix

Ticket: none. TASKS.md, M4: "Before plan 11 (sample-stories) and before the one-tap story from a picture: the cut-out
fix" (plan_id `cut-out-fix`). Input: the [cut-out quality spike](m4-single-cut-out-quality-spike.md) and its
[evaluation](../evaluations/cut-out-quality.md); the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Effects, lighting and
cut-outs", subsection "Cut-out model"). Mode **detailed**: a model shipped in the app (licence, provenance, app size,
memory), a new port, build and CI changes, a remote write (a GitHub release).

**When and where:** alongside the batch "Story writing", in its own worktree `../kritzel-theater-cutfix` from
`origin/main`, branch `feat/cut-out-fix`; it merges before plan 11 (sample-stories) and before the one-tap story.
Plan 2 of the batch (theater-performance) runs in `../kritzel-theater-next` and moves `story_script` into
`stories/script`, splits `theater` into parts and touches `drawings`' imports and `architecture-rules.json`: if it merges
first, rebase on `main` before the PR (imports, the rules file, the architecture docs). Shared docs (`TASKS.md`,
`docs/log.md`, `FIRST_DRAFT.md`) are chained with the batch's PRs, never merged in parallel (CLAUDE.local.md).

## Outcome and scope
- **Outcome:** in the review, every open AI finding with a box is cut by the on-device model (box prompt), grown with
  the ink pieces it touches; the findings' masks don't overlap; what the local presort found outside them stays as
  figures without a finding. Without the model (not in the build, fails, times out) the cut assist runs as today plus
  the spike's model-free repair. The review shows the result as today (figures marked "Found by the AI"); no new screen.
- **Acceptance:** with the default model's recorded answers (`meta-muse-ember-1.1-minimal`) on the six real photos,
  `checkWholeFigure` passes **18/18** actors with the model (recorded model masks, see Decision 9) and **≥ 17/18** with
  the fallback, each on the working mask and on the sprite `cutOut` saves; the owl's lower region point is checked and
  visible on its overlay; the model's licence is on the app's licence page; the release APK and iOS app sizes are
  measured; the model runs on the iPhone and iPad simulators and the Android emulators in an integration test.
- **Non-goals:** no scan contract change; no run-time download (before the beta, Decision 3); no settings entry; no
  model for the offline path (seed taps: 3–5/18, spike); no new top-level module; no change to the hard rules.

## Repository and architecture
- **Today's cut assist:** `assistCut` in `lib/features/drawings/review/domain/cut_assist.dart` (steps 0–3: pieces
  joined, merges split, matching, cut in the box; `CutAssistRules`), called by `ReviewController._withAnalysis`
  (`review/presentation/review_controller.dart`; on any error it falls back to `withFindings`). Image work behind the
  `FigureCutter` port (`review/domain/review_ports.dart`), OpenCV adapter `review/data/imaging/opencv_figure_cutter.dart`
  in `Isolate.run`. Wiring: `figureCutterProvider` in `review/presentation/review_providers.dart`.
- **The spike's prototypes** (to move into `lib/`): `test/eval/cut_out/repair.dart` (`recommendedRepair`,
  `_InkPieces.grow/trimmed`, `filledHoles`, `arbitrated`, `withLeftovers`, `leftoverInside` 0.6, gap share 0.004,
  trim gap 4 px), `modelRepairs` ("grown with ink pieces"); the eval
  `test/features/drawings/review/cut_out_quality_eval_test.dart` with `test/eval/cut_out/*`; the check
  `checkWholeFigure`/`WholeFigureRules` in `test/support/real_photos.dart`; ground truth
  `test/fixtures/drawings/real/expected.json` v2; host model runner `scripts/cut_out_sam.py`; device bench
  `tool/cut_out_bench_main.dart` (shows the `flutter_onnxruntime` calls, inputs `batched_images` [1,3,H,W] floats 0..1,
  decoder `image_embeddings`, `batched_point_coords` [1,1,2,2] box corners in pixels, `batched_point_labels` [2,3],
  `orig_im_size` [H,W] int64; outputs `output_masks` logits ×3 and `iou_predictions`; best by predicted IoU, logit ≥ 0).
- **ONNX Runtime and bundled models today:** `flutter_onnxruntime` (MIT) in `audio/voices/data/neural/onnx_voice.dart`;
  `BundledVoicePacks` (`audio/voices/data/bundled_voice_packs.dart`): asset manifest check, iOS opens files in the app
  bundle, Android copies once per pack version into app storage checked by size and SHA-256 against the bundled lock,
  older versions deleted, licences on Flutter's licence page; `scripts/fetch_voices.py` + `assets/voices/voices.lock.json`
  (schema version 1: `packs.<id>.files[]` with `path`, `url`, `sha256`, `size`, `license`); `.gitignore` keeps only
  `credits.txt`; CI fetches and caches in `.github/workflows/platform.yml` (two jobs, about lines 101 and 243).
- **Network guard** `test/architecture/network_guard_test.dart`: only `lib/features/ai_access/data/` uses network APIs.
  Unchanged by this plan (no run-time download).
- **Rules:** `architecture-rules.json` (`drawings → ai_access, resources`; parts of `drawings`: `review → library,
  ai_scan`); `domainForbidden` doesn't list `flutter_onnxruntime` yet.

### Binding design
- **Port** (`review/domain/review_ports.dart`, pure Dart):

  ```dart
  /// On-device promptable segmentation for the cut assist (ADR, Decision 11): one mask per box.
  abstract interface class FigureModel {
    /// Whether the model is in this build and its files check out (no model: the fallback).
    Future<bool> available();

    /// Masks of [image]'s size for [boxes] (0..1 of [image]), in order; null where the model
    /// gives nothing. One encoder run per call; throws on failure (the caller falls back).
    Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes);
  }
  ```
  A `FigureModel` that is never available (`noFigureModel`) is the default in widget tests and the F-Droid case.
- **Adapter** `review/data/model/efficient_sam_figure_model.dart`: opens encoder and decoder sessions per `cutBoxes`
  call and closes them in `finally` (the S model's sessions hold about 1 GB; nothing stays loaded); image decode to a
  planar RGB float tensor and logits → `Mask` in `Isolate.run` (OpenCV/`dart:typed_data`, like the cutter); no logging
  of images, masks or times in release builds. Model files through `review/data/model/bundled_cut_out_model.dart` on the
  shared core helper (below); Android copy folder `<app support>/drawings/cut-out-model/<pack>-v<version>/` (the
  module's own file folder, ADR-0004).
- **New `FigureCutter` operations** (data, OpenCV, `Isolate.run`; names may differ, behaviour as the prototypes):
  `growWithInk(image, mask, box, claimed)` (ink pieces bridged across 0.4 % of the long side, touching the mask, at least
  half inside the box grown by `CutAssistRules.boxGrowth`, at most a third claimed; repeated; holes filled),
  `trimToInk(image, mask)` (ink within 4 px, holes filled), `fillHoles(mask)`. The rules that decide which pixels go to
  which finding (leftovers joined, arbitration) are pure domain code in `review/domain/` (`cut_assist.dart` or a new
  `cut_repair.dart`), with their thresholds in `CutAssistRules`.
- **`assistCut` gains `FigureModel? model`** (default none). Order:
  1. findings taking part = open findings with a box, without background findings on a background element (as today);
  2. **model path** when `model != null && await model.available()`: `cutBoxes` for all of them within
     `CutAssistRules.modelTimeout` (30 s per image); each mask `growWithInk` (claimed = the other findings' model masks);
     **arbitration** between findings: a pixel in two masks goes to the finding whose box holds it alone, else to the one
     with the smaller box (a heart inside the owl's box is the heart's); a finding whose mask is empty or null is cut as
     today (`cutInBox`); a mask that is an existing figure (`others`, overlap ≥ `existingFigureOverlap`) is left out as
     today. The local presort's figures lose the model figures' pixels; a rest of at least `minKeptPartShare` stays a
     figure without a finding, smaller rests are dropped (specks). Each finding's figure is marked `foundByAi`;
  3. **fallback** (no model, `available()` false, an exception or the timeout): today's steps 0–3, then per figure with a
     finding the spike's recommended repair (leftovers joined: whole at ≥ 60 % in the grown box, else their in-box part
     touching the figure, never one holding another finding's centre; joined leftovers leave the leftovers; trimmed to
     ink; actors' boxes arbitrate, fixed and movable findings don't; holes filled).

  The review figures stay disjoint among the new figures (saved references as today). `ReviewController` passes
  `ref.read(figureModelProvider)`; its existing catch stays the last fallback.
- **Shared helper** `lib/core/pinned_assets.dart` (technical, no business rule, imports no module): reads a lock of
  schema version 1 from the asset bundle, tells which packs are in the build, gives each file as an openable path (iOS in
  place, else a copy checked by size and SHA-256 into a caller-given folder, older versions deleted) and loads a pack's
  licence texts. `BundledVoicePacks` moves onto it without behaviour change (its tests unchanged and green);
  `bundled_cut_out_model.dart` uses it. One delivery code path for the store-ready delivery before the beta.
- **Model files:** `assets/cut_out/cut_out.lock.json` (schema version 1, pack `efficientsam-s`: encoder, decoder,
  `LICENSE-efficientsam`, `NOTICE-efficientsam` with the provenance), `assets/cut_out/efficientsam-s/credits.txt`
  committed, the rest fetched; URLs `https://github.com/AlSherif/kritzel-theater/releases/download/cut-out-model-v1/<file>`.
  `scripts/fetch_voices.py` becomes `scripts/fetch_assets.py` (every lock in a fixed list: voices and cut-out; same
  `--check`); a release asset is never replaced (a new model is a new tag and lock entry).
- **Licence page:** `registerCutOutModelLicence` exported from `drawings.dart`, called in `lib/main.dart` next to
  `registerVoiceLicences`: credits, Apache-2.0 text and the NOTICE.
- **Rules file:** `flutter_onnxruntime` joins `domainForbidden`.

```mermaid
flowchart TD
  ctrl["ReviewController._withAnalysis"] --> assist["assistCut (changed): findings with a box"]
  assist --> avail{"FigureModel available? (new port)"}
  avail -- "yes" --> sam["EfficientSamFigureModel.cutBoxes (new): encoder once, decoder per box"]
  sam -- "masks" --> grow["FigureCutter.growWithInk (new)"]
  grow --> arb["arbitrate between findings (new, domain)"]
  arb --> rest["presort minus model figures: leftovers (new)"]
  sam -- "error or 30 s timeout" --> old
  avail -- "no (not in the build, F-Droid)" --> old["today's steps 0-3"]
  old --> repair["model-free repair (new, domain + FigureCutter.trimToInk, fillHoles)"]
  rest --> review["review figures, Found by the AI"]
  repair --> review
  files["assets/cut_out (new): lock + fetched model, pinned_assets in lib/core (new)"] --> sam
  release[["GitHub release cut-out-model-v1 (new, build time only)"]] -- "scripts/fetch_assets.py, SHA-256" --> files
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Model | EfficientSAM-S (the authors' ONNX exports, Hugging Face Space `yunyangx/EfficientSAM`, Apache-2.0), box prompt (labels 2 and 3), grown with ink pieces | Spike: 18/18 (S alone 17/18, Ti 14/18); the owner: "the 3rd pics … is by far superior" | owner, spike |
| 2. Licence | Accepted under Apache-2.0 despite the SA-1B fine-tuning (the dataset's "research purposes only" terms; Meta ships SAM and SAM 2 weights trained on SA-1B under Apache-2.0; the full SA-1B licence text could only be read from a mirror). Recorded in the ADR, the NOTICE and the lock's `license` field | Owner: "1. yes" | owner |
| 3. Delivery | **Bundled now**, fetched at build time from the repo's own GitHub release, pinned by SHA-256 (not in git); the **optional download comes before the beta** with the voices' store-ready delivery (a TASKS line) | A run-time download would be the app's first connection outside `ai_access` (network guard, kids' privacy non-negotiable), contradict ADR-0021's "no third-party host at run time", add a downloader with progress, resume, storage, removal, failure states, settings and phone/tablet tests, and decide which module owns delivery for voices and the model (possibly a new module: owner). The store mechanisms (Play Asset Delivery, iOS on-demand resources) may make an own downloader unnecessary; deciding them once for both is cheaper. The owner: "for now we can add it into the app" | owner, ADR-0021 |
| 4. Host | A release `cut-out-model-v1` in `AlSherif/kritzel-theater` (not "latest"), assets: the chosen encoder and decoder, `LICENSE-efficientsam` (the EfficientSAM repository's Apache-2.0 text at a pinned commit), `NOTICE-efficientsam` (source URLs and revisions, the upstream SHA-256s, the quantization command and tool versions if int8, the SA-1B note); notes say the same | Our own pinned host for a possibly quantized file; the later download uses the same release. Owner: "3. sure that's fine" | owner |
| 5. int8 | Measured first with a dev-only script `scripts/quantize_cut_out_model.py` (onnxruntime `quantize_dynamic`, weights int8; the executor tries MatMul/Gemm only and all ops) in a throwaway venv (`onnx`, `onnxruntime`, `numpy`, `opencv-python-headless`; deleted afterwards, never shipped). **int8 is used only if** with the app's model path (Decision 7) it passes 18/18 on the default answers, its item count is at most 2 below fp32's, its masks on the iPhone simulator and the Android emulator equal the host's (IoU ≥ 0.99, `tool/cut_out_bench_main.dart`) and its encoder on the iPhone simulator takes at most 1.25× fp32's; else fp32 | App size 106 MB → about 28 MB expected; quality first (owner's rule: 18/18) | coordinator |
| 6. Gate | No parent gate and no setting: bundled, costs nothing, sends nothing. For the later download: no gate either (no cost, no child data), a Wi-Fi hint; decided in that task | The gate guards settings, money, sharing and deleting (CLAUDE.md) | plan |
| 7. Pipeline | Binding design above: model per finding, ink growth, arbitration (box alone, else the smaller box), leftovers kept, today's `cutInBox` for an empty model mask, fallback to today's steps 0–3 plus the spike's repair on any failure or after 30 s | The arbitration between model masks is new (the spike scored each actor alone): it removes a held heart from the owl when the AI found the heart, and keeps masks disjoint as the review expects | plan |
| 8. Placement | Port in `review/domain`, adapter and file access in `review/data/model/`, rules in `review/domain`, wiring in `review/presentation/review_providers.dart` (`figureModelProvider`), licence via `drawings.dart` from `lib/main.dart`; the generic pinned-asset code in `lib/core/pinned_assets.dart` with `BundledVoicePacks` moved onto it | `drawings/review` owns the cut (ADR-0017); no new module or module dependency; `lib/core` holds technical code used by two modules; one delivery path for the beta task | isaqb check |
| 9. Checks without the plugin | `flutter test` can't run `flutter_onnxruntime`: the model's raw masks per finding for the default answers are recorded on the host (`scripts/cut_out_sam.py --findings`, the chosen model) into `test/fixtures/drawings/real/model-masks/` (one PNG per photo and finding at working size, plus `manifest.json` with the model files' SHA-256s; a test fails when they differ from `assets/cut_out/cut_out.lock.json`); a recording `FigureModel` fake serves them. The device runs the real model in an integration test | The spike showed device masks equal the host's (IoU 1.00 on both platforms); derived images of the six photos may be committed (owner, 2026-12-19), kept small (expected under 1 MB) | spike, owner |
| 10. Owl | Check both owls' lower region points (the painted owl's on its thin left foot at (0.407, 0.816), the animals' owl's on its box's bottom edge): each must lie on the figure's own stroke (snap to the nearest ink of that foot if not, recorded); re-render the region overlays with larger, high-contrast markers and labels and commit them; the owner looks at them again. The painted owl's "feet skipped, hearts kept" by the model alone is fixed by the ink growth (feet) and the arbitration (hearts, when the AI found them); whatever stays is reported as a known limit in the evaluation | Owner: "except for the owl where I can't see the bottom one … it skips the feet and keeps the hearts" | owner |
| 11. ADR | ADR-0025 (the next free number at execution; 0023 and 0024 are taken by plans 2 and 6 of the batch) "The cut assist cuts with an on-device model" (accepted): model, prompt, pipeline and fallback, bundling and release hosting, licence tracking (the lock's `license` field, NOTICE, licence page; `scripts/check_licenses.sh` covers Dart packages only and is unaffected), the SA-1B note and the owner's acceptance, consequences (size, memory, time, F-Droid: the flavour may leave the model out and falls back). Notes on ADR-0017 (cut assist) and ADR-0021 (the shared pinned-asset helper; the store delivery covers the model) | Expensive to reverse, licence-relevant | CLAUDE.md |
| 12. App size | Measured after the build: release APK (arm64) and iOS app, before and after; expected +106 MB (fp32) or about +28–32 MB (int8) on today's ~206 MB APK and ~227 MB iOS app, and on Android the same again once in app storage. Accepted for test builds now (owner: bundling is fine "for now"); store builds wait for the delivery task | Review C3 | owner |
| 13. Tests for existing flows | Integration tests that run the cut assist with a fake AI now meet the real model in the build: they keep their assertions where the result stays right, assert the model's (correct) result where it changes, or override `figureModelProvider` with `noFigureModel` when they test something else; each choice recorded | Keeps the suite meaningful | plan |

## Tasks
Order: T1, T4, T2, T3, T5, T6, T7, T8. T2 scores fp32 and int8 with T4's pipeline on host masks in the gitignored
`build/eval/cut-out/sam/` (the eval reads them as in the spike); T3 publishes the chosen files; T5 records the fixtures
from exactly those files. Commit after each task and append a line to the execution notes.

### T1 — Owl points and overlays
- Decision 10. Paths: `test/fixtures/drawings/real/expected.json` (only if a point moves), `test/eval/cut_out/overlays.dart`
  (markers), `docs/evaluations/cut-out-quality/regions/*.jpg` (re-rendered), `integration_test/fixtures/real_truth.dart`
  regenerated **with the region points** (and its generator/copy check `test/features/drawings/real_truth_copy_test.dart`).
- Check: `flutter test test/support test/features/drawings/real_truth_copy_test.dart` green; the owl overlays show every
  point.

### T2 — int8 measurement and the model choice
- Decision 5. Paths: `scripts/quantize_cut_out_model.py` (new, dev only, SPDX header, not in CI), `scripts/cut_out_sam.py`
  (int8 variants; `--findings` mode writing per-finding masks for the default answers), the eval's `prompts.json`
  writer in `test/eval/cut_out/` (per-finding boxes), `tool/cut_out_bench_main.dart` (int8 names). Downloads: the fp32
  files from the Space at a pinned revision, checked against the spike's SHA-256s (execution notes of the spike plan).
- Check: the int8 rule's four numbers in the execution notes; the choice recorded.
- Stop if: neither fp32 nor int8 reaches 18/18 with the app's pipeline after T4 (then report to the owner).

### T3 — Release and lock
- Decision 4. Remote write: `gh release create cut-out-model-v1 --latest=false` with the chosen files, LICENSE and NOTICE
  (note the intent before, the URL and asset SHA-256s after in the execution notes; never overwrite an asset).
- Paths: `assets/cut_out/cut_out.lock.json`, `assets/cut_out/efficientsam-s/credits.txt`, `.gitignore`, `pubspec.yaml`
  (assets), `scripts/fetch_voices.py` → `scripts/fetch_assets.py`, `.github/workflows/platform.yml` (fetch and cache both
  folders; cache key over both locks), `CLAUDE.md` ("Build & test" line), comments that name the old script in `lib/`
  and `integration_test/`.
- Check: `python3 scripts/fetch_assets.py` then `--check` → all files verified; a second run fetches nothing.

### T4 — Core helper, port, adapter, pipeline
- Binding design. Paths: `lib/core/pinned_assets.dart` (new), `lib/features/audio/voices/data/bundled_voice_packs.dart`
  (onto the helper), `review/domain/review_ports.dart`, `review/domain/cut_assist.dart` (+ `cut_repair.dart` if split),
  `review/data/imaging/opencv_figure_cutter.dart`, `review/data/model/` (new), `review/presentation/review_providers.dart`,
  `review/presentation/review_controller.dart`, `drawings.dart`, `lib/main.dart`, `architecture-rules.json`; tests:
  `test/core/pinned_assets_test.dart`, `test/features/audio/voices/bundled_voice_packs_test.dart` (unchanged, must pass),
  `test/features/drawings/review/cut_assist_*_test.dart` (model path, arbitration, fallback on throw and timeout,
  absent model), fakes of `FigureCutter`/`FigureModel` where tests implement the port.
- Check: `flutter test test/core test/features/drawings test/features/audio` green.

### T5 — The whole-figure check asserted
- Decision 9. Paths: `test/fixtures/drawings/real/model-masks/` (new, recorded with the chosen model),
  `test/eval/cut_out/` (a recording `FigureModel`; the eval uses the production `assistCut` for both paths; the
  prototypes in `repair.dart` stay only for reported rows or go), `test/features/drawings/review/cut_out_quality_eval_test.dart`
  (asserts: model 18/18 and fallback ≥ 17/18, each on mask and sprite, default answers; items and the other models
  reported), a manifest test against the lock.
- Check: `flutter test test/features/drawings/review/cut_out_quality_eval_test.dart` green; the suite's time grows by
  under 30 s.

### T6 — Device runs
- Decision 13. Paths: `integration_test/cut_out_model_test.dart` (new: the review on the six real photos with a fake
  analyzer serving the default model's recorded answers (generated fixture `integration_test/fixtures/real_scan_answers.dart`
  with a copy check in `test/`), a spy around the real model adapter; asserts the model ran for every finding with a box
  and at least 17/18 actors pass `checkWholeFigure` on the device (the 1000 px fixtures differ from the full-size photos;
  the device's exact count recorded), and the owl's figure holds no heart's seed; logs times per photo in debug only);
  existing integration tests as Decision 13; `tool/cut_out_bench_main.dart` for the int8 check.
- Check: the new file and the affected ones (`review_test.dart`, `ai_scan_test.dart`, `own_voice_test.dart`,
  `voice_settings_test.dart`) on an iPhone and an iPad simulator locally (`pick_simulator.py`), Android phone and
  tablet in CI; timings and peak memory in the execution notes.

### T7 — Docs
- ADR-0025 (new), notes on ADR-0017 and ADR-0021, ADR index; `docs/modules/drawings.md` ("The cut assist", the review
  part's files, the level-2 diagram's `review` node), `docs/modules/audio.md` (the helper), `docs/architecture/architecture.md`
  (§2 stack line: ONNX Runtime also in `drawings`; §4 the cut-out model next to the own voices: size, memory, build-time
  download from the release; §9 ADR row; §11 risk: memory on older phones, SA-1B), `docs/evaluations/cut-out-quality.md`
  (a "Fix" section: the owner's decisions, int8 numbers, results of both paths, the owl, sizes),
  `docs/evaluations/index.md` if its line changes, `TASKS.md` (tick this plan's line), `docs/log.md`,
  `CLAUDE.md`'s `arch:project-specifics` stack line (`flutter_onnxruntime` in `audio` and `drawings`). Run `document-with-okf` as the impact
  check.
- Check: OKF validator conformant (known warnings only); `python3 scripts/check_boundaries.py` 0.

### T8 — Delivery
- Gates (Verification), `/code-review` at medium effort on the branch with confirmed findings fixed, push, PR (body from
  `pr-summary`, head-SHA links), CI green, merge with a merge commit, `Done` line, worktree removed.

## Verification
- Local gates in the worktree: `flutter pub get`, `python3 scripts/fetch_assets.py --check`, `dart run build_runner build`
  (no diff), `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`,
  `flutter test` (network guard unchanged and green), `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`,
  `scripts/check_licenses.sh` (unchanged: no new Dart package).
- Behaviour evidence: T5's assertions (model 18/18, fallback ≥ 17/18, sprites included), T4's unit tests of the
  fallback triggers, T6 on simulators/emulators with the real model; sizes measured from release builds
  (`flutter build apk --release --target-platform android-arm64`, `flutter build ios --release --no-codesign`).
- CI: the PR's Android phone and tablet runs; iOS in the nightly run.
- **Pending owner checks:** a real phone and tablet (time per photo and memory, including an older device); the
  re-rendered owl overlays; the cut-out strips of the six photos with the model.

## Authority
- Edits: the paths in the tasks plus adjacent tests, fakes and generated fixtures; `CLAUDE.md` only its "Build & test"
  script line and, inside `arch:project-specifics`, the stack line (ONNX Runtime also in `drawings`).
- Downloads (local, throwaway venv and gitignored `build/eval/models/`, deleted afterwards): `numpy`,
  `opencv-python-headless`, `onnxruntime`, `onnx` (pip); the EfficientSAM ONNX files from the Hugging Face Space at a
  pinned revision; the EfficientSAM `LICENSE` from GitHub at a pinned commit.
- Remote writes: the GitHub release `cut-out-model-v1` in `AlSherif/kritzel-theater` (approved by the owner,
  2026-12-19: "3. sure that's fine"); the branch, its PR and the merge. Nothing else touching accounts, secrets,
  repository settings or app stores.
- Stops and asks: a licence outside the allowlist; neither model variant reaches 18/18 with the app's pipeline; the
  core extraction would change the voice packs' tested behaviour; anything needing a new module or moved data
  ownership.
- Blocking questions: none.

## Review
Revision 1 — self-review and an architecture check with `isaqb-software-architect` (planning mode): placement in
`drawings/review` (owner of the cut, no new module or dependency), the port with a never-available default, the
pinned-asset helper in `lib/core` (technical, two users, one delivery path for the beta), no run-time network (the
guard stays), the build-time source added to §4 and §11 rather than the context view (no run-time external system),
`flutter_onnxruntime` banned from domain code. Submitted for the owner's approval.

## Execution notes (nonbinding)
- Approved by the owner 2026-12-19 ("yes i approve"), revision 1, with the release `cut-out-model-v1` and the throwaway venv for quantization.
- Start: worktree `../kritzel-theater-cutfix`, branch `feat/cut-out-fix` from the plan branch (67a7437 on `main` dc46f5b); no files changed beforehand. The voices were copied from the main checkout (`fetch_voices.py --check`: 16 verified).
- T1 done: both owls' lower points checked against the ink map and by eye on 5× crops. The animals' owl's lies on its left foot's pencil outline (kept). The painted owl's (0.407, 0.816) lay at the fork between two toes, at the stroke's light edge: snapped to the darkest stroke within 8 px, the foot's joint (0.411, 0.811) (`expected.json`; the eval's numbers unchanged: assist 11/18, repair 17/18). Region overlays re-rendered with large white-ringed markers and labelled tags (`H0`, `M0`, `L0`), plus enlarged crops of both owls' lower points (`regions/*__owl-lower.jpg`; `regionZoom`); `integration_test/fixtures/real_truth.dart` regenerated with the region points (a one-off generator from `expected.json`, not committed), the copy check compares the points too.
- T4 done: `FigureModel` port with `noFigureModel` (`review_ports.dart`), `FigureCutter.growWithInk/trimToInk/fillHoles` (list-based: one isolate trip and one ink-piece labelling per call; `trimToInk` only trims, holes are filled by the caller as in the prototype), `assistCut(model:, modelTimeout:, repair:)` with `_modelCut` and `_repaired`, the rules in `cut_repair.dart` (`arbitrateFindings`, `withLeftovers`, `boxesArbitrate`) and `CutAssistRules` (`modelTimeout` 30 s, `inkGapShare`, `trimGap`, `leftoverInside`, `restOpening`), the adapter `review/data/model/` (`EfficientSamFigureModel`, `BundledCutOutModel`), `figureModelProvider`, `registerCutOutModelLicence` (main), `lib/core/pinned_assets.dart` with `BundledVoicePacks` on it (its tests unchanged and green), `flutter_onnxruntime` in `domainForbidden`. Decisions (measured on the six photos, default answers): (1) the fallback's repaired figures arbitrate their shared pixels with actors first (else the branch's smaller box took the owl's feet: 16/18); (2) the actors' boxes hand out only leftovers and actors' figures, not other findings' (a heart the AI found stays the heart's; items acceptable by box IoU 17 → 19 of 36), and background leftovers only to background findings (as step 0; the code-review test of the bush); (3) a rest of a local figure in the model path is opened by 2 px before the share rule (a sliver along a finding's edge is no figure). Fallback 17/18 (mask and sprite), the spike's prototype 17/18. `ai_cut_assist_eval_test`: actors acceptable 17 → 18 (raised), items acceptable 20 → 19 (lowered, reason in the test). `flutter test test/core test/features/drawings test/features/audio`: 1,203 passed.
- T2 done: fp32 files from the Space `yunyangx/EfficientSAM` at revision `d8dbb1eee73bfb3392aa6f6e8944aeb13f3f4036` (SHA-256s equal to the spike's); int8 with `scripts/quantize_cut_out_model.py` (onnx 1.24.0, onnxruntime 1.32.0, `quantize_dynamic`, QInt8 weights) in a throwaway venv outside the repo: MatMul/Gemm only 26.0 + 4.9 MB, all ops 23.0 + 4.9 MB. Scored with the app's pipeline on host masks per finding (`scripts/cut_out_sam.py --findings`, eval `(m) model path`): **fp32 18/18**, int8-matmul 17/18 and int8-all 17/18 (both cut the right red bird short at the bottom); items (height and clean) fp32 21/36, int8 20/36 (within 2); host encoder fp32 1,361 ms, int8 1,112 / 1,074 ms (ratio 0.82 / 0.79). The int8 rule fails on its first number (18/18), so the device IoU and the simulator encoder time were not measured. **Choice: fp32** (106 MB). The fallback scores 17/18 on the same run; figures without a finding per photo: model path 5/1/2/3/6/0, fallback 4/1/0/2/6/0.
- T3 intent: create the release `cut-out-model-v1` in `AlSherif/kritzel-theater` (`--latest=false`, tag on `main` dc46f5b... at the current `origin/main`) with the verified fp32 encoder and decoder, `LICENSE-efficientsam` (the repository's LICENSE at d525f622e6f640acf5a0fc37c7ca1f243da5bde0) and `NOTICE-efficientsam` (provenance, SHA-256s, the SA-1B note).
- T3 done: release https://github.com/AlSherif/kritzel-theater/releases/tag/cut-out-model-v1 (not latest, tag on `origin/main` ea565c8) with the four verified assets, re-downloaded into a fresh folder and checked: encoder `3eea4544…93ed` (89,558,337 B), decoder `d40a537f…1d06` (16,565,728 B), `LICENSE-efficientsam` `c71d239d…0ab4` (11,357 B), `NOTICE-efficientsam` `38e9b1fb…ba67` (1,775 B). `assets/cut_out/cut_out.lock.json` and `credits.txt`, `.gitignore`, `pubspec.yaml`, `scripts/fetch_voices.py` → `scripts/fetch_assets.py` (both locks, same `--check`), `platform.yml` (four jobs: one cache of both folders keyed by both locks), `CLAUDE.md`'s script line, the two integration tests' comments. `fetch_assets.py` then `--check`: 20 verified; a second run fetched nothing.
- Rebased on `origin/main` ea565c8 (PR #120, theater-performance): `docs/log.md` kept both entries; `main.dart` keeps the stage wiring and the licence call; the review's domain files import `library_model.dart` (ADR-0023's domain import closure). Analyze and the boundary check clean.
- T5 done: `test/fixtures/drawings/real/model-masks/` (43 PNGs, one per finding with a box of the default answers, 208 KB, with `manifest.json`) recorded with `scripts/cut_out_sam.py --findings` from the files `fetch_assets.py` downloaded from the release (identical to the host fp32 run); `RecordedFigureModel` and `modelMaskDirs` (`test/eval/cut_out/recorded_model.dart`); the eval runs the production `assistCut` before the fix (`repair: false`, reported), as the fallback and on the model path, and asserts **model path 18/18 on mask and sprite** and **fallback 17/18 on mask and sprite**; the prototypes run only with `KRITZEL_EVAL_DETAILS=1`/`KRITZEL_CUT_OUT_ALL=1`; new report sections: figures without a finding per photo and the items an actor's figure holds; `model_masks_manifest_test.dart` checks the manifest against the lock. Eval time about 23 s (spike: 14 s). The owl: on the model path neither owl holds an item (the painted owl's hearts stay theirs); the fallback's painted owl holds the top-left heart's leftover piece, the spider and the pink leaf (its box is the whole sheet), reported as the fallback's known limit; the added rule "a leftover lying mostly in several findings' grown boxes joins only the smallest" took the branch off it (fallback still 17/18, items acceptable 19/36).
- T7 done (device numbers and sizes follow with T6): ADR-0025 (0024 is reserved by plan 6 of the batch), notes on ADR-0017 and ADR-0021, ADR index; `drawings.md` ("The cut-out model", part files, level-2 node, public interface), `audio.md` (the shared helper), `architecture.md` (§2 stack, §4 bundled models, §5 `core` and `drawings` rows, §9, §11 risk), the evaluation's "Fix" section and status, the strips re-rendered (before the fix, fallback, EfficientSAM-S), `docs/evaluations/index.md`, `TASKS.md` (line ticked; the download follow-up says int8 was not used), `docs/log.md`, `CLAUDE.md`'s stack line. `document-with-okf` impact check: three more findings applied (drawings' public interface, the `core` and `drawings` rows of §5). OKF validator conformant (the two known FIRST_DRAFT warnings).
- T6 (in progress): `integration_test/cut_out_model_test.dart` drives `ReviewController.load` (the review's own pipeline, without the screen) on the six 1000 px photos with the real OpenCV adapters and the bundled model behind a spy, the default model's recorded answers stored with `applyAnalysis` (`integration_test/fixtures/real_scan_answers.dart`, copy check `test/features/drawings/real_scan_answers_copy_test.dart`); it asserts that the model cut every actor's finding (a background finding over a background element is left out by design, so "every finding with a box" became "every actor's"), at least 17/18 whole and no heart in the painted owl. iPhone 18 Pro simulator (iOS 27.2): **18/18**, every finding cut by the model (43 of 43), review load 2.7–4.4 s per photo, peak RSS 1,665 MB; iPad Pro 13" (M5): 18/18, 2.8–4.8 s, 1,660 MB. The first iOS build failed: the fresh worktree's generated SwiftPM package said iOS 15.0 (`ios/Flutter/ephemeral`, not in git); regenerated with `flutter build ios --config-only`, nothing committed. Decision 13: `ai_scan_test` (c) ("a figure the AI sees as two is split") failed with the model (every finding is cut and marked, so "Figure 2/3" carry the badge too) and runs with `noFigureModel` now: it tests the fallback's split; (a), (b) keep the model and pass; `stage_set_drafts_test` (analysis, then the review) passes with the model unchanged; `review_test`, `own_voice_test`, `voice_settings_test` don't reach the model (no analysis) and pass unchanged. `int8` bench (`tool/cut_out_bench_main.dart`) not run: int8 failed its first criterion.
- Code review (`/code-review` medium, 3 findings, all confirmed and fixed): (1) the 30 s timeout only stopped waiting: the run now gets `cancelled` (port `cutBoxes(..., {cancelled})`), the adapter checks it before the encoder, after it and before each decoder run and frees its sessions, and runs wait for each other (never two encoders); (2) on the model path a background finding over a background element (left out of the model) no longer named that element: the findings the model didn't take now match the local figures with `withFindings`, as without the model; (3) `available()` (on Android the first copy and SHA-256 of 106 MB) ran before the time limit and a failed check repeated on every review: it is under `modelTimeout` now and `BundledCutOutModel.files()` asks once per app run. Tests added; the eval's numbers unchanged. `flutter test` before the fixes: 2,258 passed, 4 skipped (7:54).
- T6 done: after the review fixes, iPhone 18 Pro again 18/18 (2.9–4.4 s per review load, peak 1,669 MB) and `ai_scan_test` passed; iPad Pro 13" (M5): `cut_out_model_test`, `ai_scan_test`, `stage_set_drafts_test`, `review_test`, `own_voice_test`, `voice_settings_test` all passed (iPhone: the same files passed, `ai_scan_test` after the Decision 13 change). Android phone and tablet run in CI. App size from release builds with and without the model's files (`flutter build apk --release --target-platform android-arm64`, `flutter build ios --release --no-codesign`): APK 262,176,862 → 360,573,884 B (+98.4 MB), iOS `Runner.app` 227.1 → 333.3 MB (+106.2 MB). The items before the fix and of the fallback read 15/36 in the standard eval run (16/36 in the details run; reported, not asserted).
- T8: rebased on `origin/main` c7a8b3c (PR #121, story-modifiers-spike; `docs/log.md` and `docs/evaluations/index.md` keep both sides). Gates on the rebased branch: `flutter pub get`, `fetch_assets.py --check` (20 verified), `build_runner` (no diff), `dart format` (0 changed), `flutter analyze` (no issues), `flutter test` 2,264 passed, 5 skipped (7:10), `check_boundaries.py` 0, `check_spdx.py` 0, `check_licenses.sh` permissive only, OKF validator conformant (2 known warnings). Throwaway venv, model downloads and release staging deleted. Intent: push `feat/cut-out-fix` and open the PR (not merged by this session).
- Pushed `feat/cut-out-fix` at 6680414; PR #123 https://github.com/AlSherif/kritzel-theater/pull/123 opened; CI 50543094279, Platform 50543094243, CLA 50543094247 (completed). Waiting for CI; not merged.
- Rebased on `origin/main` 681cfd1 (PR #122, script-format-v3; `FIRST_DRAFT.md` and `docs/log.md` keep both sides, `architecture.md`'s `stories` row is main's with this plan's `drawings` change). Quick gates: format, analyze, boundaries 0, SPDX 0, OKF validator conformant (2 known warnings), `flutter test test/core test/features/drawings` 1,004 passed (the model-mask manifest test and the eval included). Intent: force-push with lease and refresh the PR body's links.
- Merged: PR #123 as 51ab696 (merge commit, 2026-12-19) after CI went green at d63f9c8 (one Android shard rerun after a Maven 429); the branch was deleted on GitHub and locally, the worktree removed.
- Done: ready, merged 2026-12-19; the owner's checks (real phone and tablet, the owl overlays, the cut-out strips) are open. Not to be resumed.
