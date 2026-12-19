---
type: Plan
title: "M4 · Single plan · Cut-out quality spike"
description: "A spike alongside the batch 'Story writing', starting at once (owner, 2026-12-19: 'no figure can have it face or middle or lower half cut off'): turns the rule into a measured pass or fail check on the 18 actors of the six real photos (head, middle and lower region points inside the cut-out, the figure's full height kept, nothing of another figure), measures today's paths (local cut, seed taps, the AI cut assist with recorded answers, the saved sprite the stage shows), finds where the owner's bad cut-outs come from, and compares improvements: repairing masks with the AI's boxes and parts, new scan hints (head and feet points), an on-device promptable segmentation model of the MobileSAM or EfficientSAM class on the ONNX Runtime the app already ships (quality, time, memory, size, licences), and what the research finds. Up to 1.00 USD on the owner's key. Result docs/evaluations/cut-out-quality.md with the recommendation and the fix's line in TASKS.md, which lands before the sample stories (plan 11) and the one-tap story. No change to existing lib/ files."
tags: [plan, spike, drawings, segmentation, cut-out, cut-assist, sam, onnx, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:55:00Z }
contract_version: 3
plan_id: cut-out-quality-spike
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: e259f3c
---
# M4 · Single plan · Cut-out quality spike

Ticket: none. TASKS.md, M4: "Spike alongside the batch \"Story writing\", now … cut-out quality" and the placeholder
line "Before plan 11 (sample-stories) and before the one-tap story from a picture: the cut-out fix"; the cases of the
M4 line "With the tap-to-segment spike: Real photos …" (the owner's viewing of the story spike, finding F5 in
[story-generation](../evaluations/story-generation.md): the frog with parts missing, the tiny house half cut, the
princess with the bag holding parts of other figures, the girl in her room with parts missing). The owner, 2026-12-19
(FIRST_DRAFT.md, "Effects, lighting and cut-outs"): "The cut outs are still in some parts terrible, before the
automated image to story flow, we need to imrpove that. no figure can have it face or middle or lower half cut off."
Mode **detailed**: paid requests with real children's drawings, model licences, a measurement that later plans
assert.

**When and where:** at once, alongside the batch "Story writing" (plan 1, audio-voices, is running), in its own worktree
`../kritzel-theater-cutout` from `origin/main`, branch `feat/cut-out-quality-spike`. It changes **no existing file in
`lib/`** and adds none there: prototypes live in `test/eval/cut_out/`, the device benchmark in `tool/`, the docs in
`docs/`. So it can't collide with plan 2 (theater-performance), which moves `story_script` and `TagSet` and touches
`drawings`' imports; if plan 2 merges first, this branch rebases on `main` before its PR (test imports only). Shared
docs (`TASKS.md`, `docs/log.md`) are chained with the batch's PRs, never merged in parallel (CLAUDE.local.md).

## Outcome and scope
- **Outcome:** `docs/evaluations/cut-out-quality.md` (type Evaluation) with: the whole-figure check (Decision 2) and
  its ground truth; per actor and per path the pass or fail with the reason (head, middle, lower, height, foreign
  pixels); where the owner's bad cut-outs come from (which step loses or adds what); each improvement measured on the
  same check, with time per photo, memory, app size and licences where a model is involved; the recommendation; the
  fix's scope written into the placeholder line in `TASKS.md` (before plan 11 and the one-tap story); what it means
  for the offline case (the tap-to-segment spike's line in the Offline batch).
- **Acceptance:** the check runs on all 18 actors for every path and method in the report (items reported with the
  height and foreign-pixel parts of the check); the recommended combination passes at least 17 of 18 actors with the
  default model's answers, or the report says why no measured option does and what would; spend within 1.00 USD; no
  existing `lib/` file changed; `flutter test` stays green and its time grows by under 30 s.
- **Non-goals:** no change to the app's cut (that is the fix plan); no model shipped, downloaded at run time or
  committed; no scan contract change (new scan hints are only measured); no tap-to-segment UI; no background plates
  (the background clean-up spike, plan 10).

## Repository and architecture
- The cut: `drawings/review` (`FigureCutter` port in `review/domain/review_ports.dart`: `prepare`, `separate`,
  `cutInBox`, `cutOut`; `OpenCvFigureCutter` in `review/data/imaging/`; the cut assist's pure rules in
  `review/domain/cut_assist.dart`, ADR-0017 "cut assist"); the local presort (`opencv_segmenter.dart`,
  `figuresFromCandidates`); the sprite the stage shows comes from `cutOut` (crop, smooth edge, specks).
- Measurements so far: `test/features/drawings/review/ai_cut_assist_eval_test.dart` (in `flutter test`, no network;
  recorded answers in `docs/evaluations/ai-scan/`; box IoU ≥ 0.6 against `expected.json`: 17 of 18 actors with the
  default `meta/muse-ember-1.1` @minimal), `test/support/real_photos.dart` (loads `expected.json`, the criteria),
  `test/fixtures/drawings/real/README.md`. Box IoU can pass a figure without its head or feet: the owner's bad cuts
  passed it. The developer player's bundle (`test/eval/story_player_bundle_test.dart`) cuts the photos the same way.
- AI path for evals: `test/eval/ai_scan_eval.dart` (the app's `OpenRouterDrawingAnalyzer` through `AiGateway`, only
  the straightened paper area, `data_collection: deny`, `KRITZEL_EVAL_BUDGET_USD` caps a run).
- ONNX Runtime ships already (`flutter_onnxruntime` 1.10.0, MIT, for the own voices; moving to `audio` in plan 1);
  earlier facts on the candidates: [tap-to-segment](../evaluations/tap-to-segment.md) (MobileSAM, EfficientSAM-Ti,
  SAM 2 tiny: Apache-2.0 code and weights, 25–45 MB, SA-1B terms still to read); app size: review C3
  ([Story foundations review](../evaluations/architecture-review-story-foundations.md): the voices already add about
  172 MB to the APK and 194 MB on iOS).
- Local downloads approved by the owner (2026-12-10), local only, in a gitignored throwaway folder deleted afterwards:
  `numpy`, `opencv-python`, `onnxruntime`, model weights from the official repositories or release pages, licences read
  first.

```mermaid
flowchart LR
  truth["expected.json + region points (new, owner confirms)"] --> check["whole-figure check (test/support)"]
  photos["six real photos"] --> local["local cut, seed taps"]
  photos --> assist["cut assist with recorded answers"]
  assist --> sprite["saved sprite (cutOut)"]
  photos -- "paper only, consent, data_collection deny, ≤ 1.00 USD" --> hints["new scan hints: head and feet points (test/eval)"]
  assist --> repair["(a) repair with the AI's boxes, parts, hints (test/eval/cut_out)"]
  photos --> sam["(b) MobileSAM / EfficientSAM-Ti: host via Python ORT, device via tool/ bench"]
  photos --> other["(c) research: other models, classical fixes"]
  local --> check
  sprite --> check
  repair --> check
  sam --> check
  other --> check
  check --> report["cut-out-quality.md + the fix's TASKS line"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Where it runs | Own worktree and branch, no existing `lib/` file changed, prototypes in `test/eval/cut_out/` (pure Dart over `drawings`' review types and OpenCV, as the cut assist eval does), the device benchmark as a debug-only entry `tool/cut_out_bench_main.dart` (like `tool/story_player_main.dart`; not in CI) | Runs beside plan 2 without conflicts; the app's cut changes only in the fix plan | coordinator |
| 2. The whole-figure check (starting definition; the spike may tighten it and records why) | Per actor, on the figure's mask as the family would get it: (1) **regions**: the mask holds the actor's `head`, `middle` and `lower` region points (new ground truth: one point each on the figure's own strokes; a miss within the finger radius, 1.5 % of the sheet's long side, counts as held); (2) **height**: the mask's box reaches the expected box's top and bottom within 5 % of the box height each (no cut-off head, hair, feet or skirt); (3) **clean**: it holds no other actor's seed or region point; (4) box IoU ≥ 0.6 stays as a secondary number. Pass = all of (1)–(3). Items: (2) and (3) with their box and seed, reported only | Box IoU let the owner's bad cuts pass (a figure missing its head can still overlap its box by 0.6); points and the height are cheap, robust to the rough boxes and say what was lost | owner, spike |
| 3. Region ground truth | The spike drafts the 54 region points from the six photos (looking at each figure: the face or head, the middle of the body, the lowest part: feet, paws, skirt hem) into `expected.json` (version 2: an optional `regions` object per actor; the loader reads both versions) and renders an overlay per photo for the owner; the results are marked "draft ground truth" until the owner confirms them; the fix plan asserts the check only after that confirmation | The owner confirmed the boxes the same way (2026-12-11); non-blocking for the spike | spike |
| 4. Paths measured (no spend) | (i) local presort alone (offline); (ii) local with one seed tap per actor and with the extra background taps (README's A and B); (iii) the cut assist with the recorded answers of the default model, the free variant and Haiku; (iv) the sprite `cutOut` makes from (iii) (what the stage shows); the owner's F5 cases traced through (iii) and (iv) to the step that loses or adds pixels | The owner saw (iv); a loss in the crop, the edge smoothing or the speck removal must be found, not only in the mask | spike |
| 5. (a) Repair with the AI | Measured as prototypes on the recorded answers, no spend: grow a mask with the ink pieces inside its finding's grown box that touch it or lie within a small gap and that no other finding claims; add a part the recorded parts answers name (head, legs, tail) whose box the mask misses, cut inside that box; fill holes; and, with spend, ask the scan for two hints per figure (a head point and a lowest point) in a request variant in `test/eval/` only, then use them as must-keep seeds | Uses what the app already asks the AI; a contract change (scan record version bump) would come only with the fix plan | spike |
| 6. (b) Promptable model | MobileSAM and EfficientSAM-Ti (EfficientSAM-S only if size allows), prompted by the AI finding's box, with the hint points of Decision 5 as positive points and the other findings' centres as negative points; offline variant: the seed tap as the only prompt. Quality on the host with Python ONNX Runtime in the throwaway folder (masks written as PNG into gitignored `build/eval/cut-out/`, scored by the same Dart check); time per photo (encoder) and per figure (decoder) and peak memory on the iPhone simulator and the Android emulator through `flutter_onnxruntime` in the bench (and on a real phone if the owner connects one); host and device masks compared on a few figures (mask IoU ≥ 0.98 expected); fp32 and int8 sizes | ONNX Runtime ships already, so only the model's size adds; one scoring path for every method | spike, owner |
| 7. Licences | Only models whose code and weights are under the allowlist are measured; the SA-1B dataset's terms are read for conditions on weights distilled or trained from it and quoted in the report; anything unclear is reported as a blocker for shipping, not for measuring | Hard rules (AGPL, App Store, F-Droid); the tap-to-segment evaluation left SA-1B open | CLAUDE.md |
| 8. (c) Research | Other options the research finds, each with licence, size and a measurement if cheap: e.g. small salient-object or matting models with permissive licences, classical fixes (closing outline gaps before the fill, GrabCut with the hints as definite foreground), Apple Vision's foreground instance masks (iOS 17+ only, no Android: reported, not recommended alone) | The owner asked for the best fix, not a fixed candidate list | spike |
| 9. Budget | At most **1.00 USD** on the owner's key (owner, 2026-12-19, "Either way it should suffice"; on top of the batch's 4.00 USD) (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, read only inside commands, never printed); the default model and Haiku 5.5 only; the key's usage recorded before and after; a run stops at its cap | Hints cost well under a cent per photo; the budget leaves room for repeats | owner |
| 10. Privacy | The six real photos (public in the repository with the owner's consent) go to the vision slot only as the straightened paper area, `data_collection: deny`, as the AI scan evaluation did; answers committed under `docs/evaluations/cut-out-quality/raw/`; overlays of the six photos may be committed as small JPEGs (the owner lifted the derivatives rule for these six photos, 2026-12-19), at most about 2 MB in all | Kids' privacy rules unchanged | CLAUDE.md |
| 11. App size and shipping | The report states the size a recommended model adds (APK and iOS) next to C3's numbers and the F-Droid consequence (ONNX Runtime is prebuilt already for the voices); shipping a model is the owner's decision in the fix plan | A model in the app is an asset the owner weighs against the app size | review C3 |

## Tasks
### T1 — Check and ground truth
- Paths: `test/support/real_photos.dart` (region points, the check), `test/fixtures/drawings/real/expected.json`
  (version 2) and `README.md` ("Whole-figure check"), `test/support/real_photos_test.dart` or the existing loader
  test (both versions load), overlays under gitignored `build/eval/cut-out/regions/`.
- Check: `flutter test test/support test/features/drawings` green; the loader reads version 1 and 2.

### T2 — Today's paths (no spend)
- Decision 4. Paths: `test/features/drawings/review/cut_out_quality_eval_test.dart` (new; in `flutter test`, no
  network, prints the per-actor table and writes it to `build/eval/cut-out/`), helpers in `test/eval/cut_out/`.
- Check: the table for paths (i)–(iv); the F5 cases traced; recorded in the execution notes.

### T3 — Repair prototypes and hints (paid part)
- Decision 5. Paths: `test/eval/cut_out/repair.dart`, the hints request variant beside `test/eval/ai_scan_eval.dart`
  (a new file; the app's request untouched), `docs/evaluations/cut-out-quality/raw/`.
- Check: the check per prototype and combination; spend per run in the execution notes; stop at 1.00 USD.

### T4 — Promptable model
- Decisions 6, 7. Paths: a local Python helper in the throwaway folder (or `scripts/cut_out_sam.py`, not run in CI,
  if it is worth keeping), `tool/cut_out_bench_main.dart` + `tool/cut_out_bench/`, gitignored model cache
  `build/eval/models/` with the files' SHA-256 noted in the report.
- Check: the check per model and prompt variant; device times and memory on both platforms.

### T5 — Research and report
- Decisions 8, 10, 11. `docs/evaluations/cut-out-quality.md`, `docs/evaluations/index.md`; the placeholder line in
  `TASKS.md` gets the fix's scope (and stays before plan 11 and the one-tap story); the Offline batch's tap-to-segment
  line gets the offline numbers; `docs/log.md`.

### T6 — Delivery
- `/code-review` at medium effort (eval code and tool), PR (tests, tool, docs only), CI green, merge with a merge
  commit; the `Done` line on this plan in the PR branch before merging; remove the worktree and the throwaway folder.

## Verification
Format, analyze, `flutter test` (the new eval test runs offline on recorded answers; paid runs skip without the key),
boundary check 0, OKF validator. The measurements are the spike's evidence. Owner acceptance: confirm the region
points on the overlays; look at the before and after cut-outs of the F5 cases; decide on the recommendation (a model
in the app or not).

## Authority
Edits in `test/`, `tool/`, `docs/`, `TASKS.md`, `.gitignore` if a new build folder needs it; no change to existing
`lib/` files and no new `lib/` file; no new dependency in `pubspec.yaml`; local downloads as approved on 2026-12-10
(throwaway folder, deleted); paid requests within 1.00 USD on the owner's key. VCS writes: its own branch and PR.
Stops and asks only for: a licence outside the allowlist that the recommendation would need, more spend.
Blocking questions: none.

## Review
Revision 1 — self-review. Planning decisions with their reasons: own worktree and no `lib/` change (Decision 1: runs
beside plan 2); region points plus height instead of reference masks (Decision 2: 18 hand-painted masks would need
the owner's painting, the points can be checked on an overlay); the model measured with the AI's boxes as prompts,
not taps first (Decision 6: the AI scan is the main path and the one-tap story depends on it; the taps stay the
offline case of the tap-to-segment line); host quality in Python (Decision 6: `flutter_onnxruntime` is a plugin and
doesn't run in `flutter test`).

Approved by the owner 2026-12-19 (revision 1; coordinator's proposal, owner: "2.yes" / "Either way it should suffice").

## Execution notes (nonbinding)
- Start 2026-12-19: worktree `../kritzel-theater-cutout`, branch `feat/cut-out-quality-spike` from `origin/main`
  d8d6711 (the plan's baseline e259f3c plus PRs that touch none of the files this plan relies on); no files changed
  beforehand. The coordinator's instructions: budget 1.00 USD; images from the six photos may be committed (owner,
  2026-12-19, "Images: yes use those six at will"); a model only if it clearly solves what the model-free repairs
  don't (owner: "better of course if we can do without"). Commit b08a0e2 records the owner's answers on curtains,
  images and a segmentation model (FIRST_DRAFT.md, lighting spike revision 2, TASKS.md), as the coordinator asked.
- T1 done: `expected.json` version 2 with 54 region points (drafted from gridded crops of each actor, on the
  figure's own strokes; overlays `build/eval/cut-out/regions/`), `parseTruth` reads versions 1 and 2,
  `checkWholeFigure` with `WholeFigureRules`, README "Whole-figure check", `test/support/real_photos_test.dart`.
  Decision 2 adjusted: the height slack adds the truth boxes' margin of 1 % of the sheet (without it the two red
  birds, cut whole, failed "top": their margin alone is 8 % of their height). `flutter test test/support` green.
- T2 done: `test/features/drawings/review/cut_out_quality_eval_test.dart` with helpers in `test/eval/cut_out/`
  (runs in `flutter test`, offline, about 14 s; every model, repair, hints answer and model mask with
  `KRITZEL_EVAL_DETAILS=1`, which also writes overlays, cut-out strips and `prompts.json` under
  `build/eval/cut-out/`). Default model: presort 4/18, taps A 4, taps B 6, cut assist 11, its sprite 11 (`cutOut`
  loses nothing measurable: every loss is in the mask). The losses come from the assist's split (step 1): a head or
  the lower half stays a leftover (tallest, cat, child, frog with the fence, girl); the smallest's toe tips lie
  outside the AI box; the large princess holds the child's head. Decision 2 tightened: "clean" also fails when more
  than 1 % of a mask lies in another figure's box outside its own (the owner's "parts of other figures"; the points
  alone let the large princess pass).
- T3 done: repairs in `test/eval/cut_out/repair.dart`; best model-free: leftovers joined (whole when ≥ 60 % in the
  grown box, else their part in the box touching the figure), trimmed to ink (gap 4 px), the actors' boxes
  arbitrating, holes filled: 17/18 with the default answers (sprite 17/18), free 16, Haiku 15 (their misses are box
  misses: no child box, the birds' boxes merged). Hints request (`test/eval/cut_out/hints*.dart`, answers in
  `docs/evaluations/cut-out-quality/raw/`): spend 0.0006 USD probe (default, cat) + 0.0040 USD default (6 photos) +
  0.0112 USD Haiku (6 photos) = 0.0164 USD; key usage 0 before; 0 privacy violations. The hint points themselves
  don't help (kept as must-keep: 11/18); the hints answer's own boxes give 16/18 (default) and 17/18 (Haiku).
- T4 done: EfficientSAM Ti and S, the authors' ONNX exports (Hugging Face Space `yunyangx/EfficientSAM`,
  Apache-2.0) in the gitignored `build/eval/models/`, SHA-256: Ti encoder
  `84ed466ffcc5c1f8d08409bc34a23bb364ab2c15e402cb12d4335a42be0e0951` (24,799,761 B), Ti decoder
  `a62f8fa5ea080447c0689418d69e58f1e83e0b7adf9c142e2bd9bcc8045c0b11` (16,565,728 B), S encoder
  `3eea4544db4647570ca5bea8ab6bbe057f2fc767ad089c14b8f67f482a2493ed` (89,558,337 B), S decoder
  `d40a537f617c8ced3b2034b6971bc16cc291c49d3d80f740a394cdb78f0e1d06` (16,565,728 B). Host (`scripts/cut_out_sam.py`,
  ONNX Runtime 1.32, M2 Pro CPU): encoder 656 ms (Ti) and 1,386 ms (S) per photo, decoder 17 ms per figure, peak RSS
  1.85 GB. Check: S with the AI box 17/18 (18/18 grown with ink pieces), Ti 14/18 (15), seed only 5 and 3. Device bench
  `tool/cut_out_bench_main.dart`: iPhone 17 simulator Ti 732 ms, S 1,541 ms per photo, 23–25 ms per figure; Android
  emulator (Medium Phone API 37, my own AVD; Pixel_7 was another session's) Ti 3,341 ms, S 7,191 ms, 73 ms per figure;
  masks identical to the host's (IoU 1.00). Not measured: MobileSAM (no published ONNX encoder; export needs PyTorch,
  outside the approved downloads) and int8 (the quantizer needs the `onnx` package, likewise). Adjustment: the model
  masks are grown with the ink pieces they touch (Decision 5's growth), which brings back the owl's feet on the
  branch. The recommended repair adds "boxes arbitrate" between actors (fixed and movable things excluded: the
  branch's box covers the owl's feet), found after the stricter "clean" rule; the eval's default run covers only the
  default model and that repair (about 14 s), the rest with `KRITZEL_EVAL_DETAILS=1`.
- T5 done: `docs/evaluations/cut-out-quality.md` (results, where the pixels go, repairs, hints, the model with host and
  device numbers, licences with the SA-1B terms quoted from a mirror of the licence text, research: EdgeSAM is
  non-commercial, U²-Net Apache-2.0, BiRefNet MIT, Apple Vision iOS 17+), images under
  `docs/evaluations/cut-out-quality/` (6 region overlays, 19 before and after strips; 1.2 MB with the raw answers),
  `docs/evaluations/index.md`, the fix's scope in the `TASKS.md` placeholder line, the spike line ticked, the offline
  numbers on the tap-to-segment line, `docs/log.md`. Recommendation per the owner's rule: the model-free repair (17/18),
  no model now. The half-cut house of F5 doesn't reproduce (whole with today's code and the default answers).
- Review: `/code-review` at medium on the branch: 3 findings, all in the paid hints runner, all fixed (privacy
  violations counted per model, the record reset before each request, a missing `figures` list no longer crashes
  after a paid answer).
- Gates 2026-12-19: format, analyze, `flutter test` (2,214 passed, 398 s; the new files alone about 16 s: the eval 14 s,
  the check and hints tests about 2 s, so the suite grows by under 30 s), boundary check 0, SPDX 0, OKF validator
  conformant (2 known warnings); no `lib/` file changed. Rebased on `origin/main` db4ba67. Intent: push the branch
  and open a PR (not merged by this session; PR #116, audio-voices, also touches `TASKS.md` and `docs/log.md`, so the
  later of the two rebases before merging).
- Pushed 85e1839 and opened PR #119 (https://github.com/AlSherif/kritzel-theater/pull/119); CI runs 50515459941 (CI),
  50515459980 (Platform), 50515460133 (CLA). Not merged by this session (the coordinator merges); the venv and the
  downloaded models are deleted; the worktree stays until the merge.
- Merged as PR #119 (merge commit dc46f5b1dd241c4d67305e1e9ee641eae64d530a, 2026-12-19) after a rebase onto `main`
  586420c (PR #116; `docs/log.md` conflict resolved keeping both entries), CI green at a9540d5; worktree
  `../kritzel-theater-cutout` and the local branch removed.
- Done: merged 2026-12-19; the owner's three decisions (region points, the before and after cut-outs, the
  recommendation) are open in the evaluation. Not to be resumed.
