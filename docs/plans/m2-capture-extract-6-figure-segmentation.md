---
type: Plan
title: "M2 · Capture & extract · 6/8 · Figure segmentation: cut-out candidates with OpenCV, splitting touching figures"
description: A Segmenter port in drawings with an on-device OpenCV implementation that finds figure candidates in a cropped drawing, splits touching or overlapping figures with distance transform and watershed, and produces sprites and masks; tested against synthetic drawings with known masks.
tags: [plan, drawings, opencv, segmentation, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T09:30:00Z }
contract_version: 3
plan_id: figure-segmentation
milestone: M2
batch: "Capture & extract"
revision: 1
mode: detailed
baseline: 7e5240ef0f160863b9920721ce1540038281b53c
---
# M2 · Capture & extract · 6/8 · Figure segmentation: cut-out candidates with OpenCV, splitting touching figures

Ticket: none. TASKS.md, M2: "CV segmentation (opencv_dart) → transparent sprites + bounding boxes", "Split touching or
overlapping figures automatically (distance transform + watershed)", "Segmentation tests on `test/fixtures/drawings/`".
Batch plan 4 of 6 (after [drawing-capture](m2-capture-extract-4-drawing-capture.md)). Mode **detailed**: the core image pipeline, its
quality bar and its test method; the review (next plan) builds on its output.

## Outcome and scope
- **Outcome:** for a saved drawing, `segment` returns figure candidates (mask, box, sprite) quickly and on device;
  touching figures come back as separate candidates where their shapes allow it.
- **Acceptance:** quality thresholds below met on the synthetic set; runs on all four CI devices within the time bound.
- **Non-goals:** no UI beyond a debug-free result list (the review screen is figure-review); no learned model (MobileSAM
  & co. are an evaluation in TASKS.md); no AI naming.

## Repository and architecture
- OpenCV adapter and module subset from drawing-capture (ADR-0008); store and `FigureDraft` from drawing-library;
  painters from demo-drawings; module page `docs/modules/drawings.md` (port `Segmenter` named there).
- Invariant (module page): masks always come from on-device CV, never from an LLM.

### Behavior (binding)
- **Port (domain):** `abstract interface class Segmenter { Future<List<Candidate>> segment(Uint8List drawingJpeg); }`
  with `Candidate { PixelBox box; Mask mask; bool fromSplit; }` and a pure-Dart `Mask` (width, height, `Uint8List`
  0/255, box-relative) that the review's mask tools reuse. Sprite PNG bytes are made from drawing + mask by a data
  helper (`spriteFor(drawing, candidate)`), so edited masks produce sprites the same way.
- **Pipeline (data, OpenCV, off the UI isolate):** work at long side ≤ 1024 px, scale masks back up at the end.
  1. Ink map: gray → adaptive threshold (inverted) plus a saturation threshold, so coloured fill counts as figure even
     without outline; remove specks below 0.02 % of the area.
  2. Bridge small gaps: morphological close with a kernel of ~0.8 % of the long side.
  3. Silhouettes: fill holes (flood-fill the background from the border; everything not reached is figure), so an
     outlined figure with an unpainted inside becomes solid.
  4. Components: connected components; drop those below 0.2 % of the area, merge a small one (< 1 %) into the nearest
     larger one within 2 % distance (detached eyes, whiskers); ignore components touching three or more image borders
     as paper/table remains.
  5. **Split touching figures:** per component, distance transform; local maxima above 0.45 × the component's max
     distance and at least 0.15 × its box diagonal apart become markers; with two or more markers and solidity < 0.85,
     watershed on the silhouette splits it; parts below 1 % area are merged back. Candidates from a split get
     `fromSplit: true` (the review highlights them).
  6. Output at most 24 candidates, largest first; an empty drawing gives an empty list.
- **Time bound:** a 2048 px drawing segments in under 3 s on the CI simulators/emulators (measured in the integration
  test and recorded; fail the test above 10 s to catch regressions without flakiness).

### Diagram
```mermaid
flowchart LR
  J[cropped drawing JPEG] --> I[ink map: adaptive threshold + saturation]
  I --> C[close gaps] --> F[fill holes: silhouettes]
  F --> K[components: drop specks, merge small, drop border junk]
  K --> S{touching? distance transform peaks + solidity}
  S -- one peak --> O[candidates]
  S -- two or more --> W[watershed split] --> O
  O --> P[sprites + masks]
```
All new. Copied (unmarked) into `docs/modules/drawings.md` in T3.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Approach | classic OpenCV pipeline + watershed split | Already planned, offline, no new dependency, deterministic; kids' drawings are mostly outlines. A promptable learned segmenter (MobileSAM-class) is evaluated separately and would plug in behind `Segmenter` | owner 2026-12-08, FIRST_DRAFT |
| Test data | synthetic drawings with known masks, generated at test time from the demo painters | Measurable quality (IoU) without hand-labelled photos; the owner's real photos come later as an extra regression set | planner |
| Quality bar | separate figures: IoU ≥ 0.85 each, no figure missing; touching pairs: split into 2 with IoU ≥ 0.7 in ≥ 80 % of cases; count within ±1 on noisy sheets | Strict where CV is reliable, realistic where shapes merge; the review fixes the rest | planner |
| Mask type | own pure-Dart `Mask` in domain | Shared with the review's editing rules, testable without native code | planner |

## Tasks
### T1 — Synthetic drawing set
- `test/fixtures/drawings/synthetic.dart` (generator, uses `lib/app/demo/demo_art.dart`): renders sheets with known
  per-figure masks: separate figures; touching pairs (overlap 5–25 %); a figure with holes (owl eyes); coloured fill
  without outline; thin pencil-like lines; paper texture, mild noise and a lighting gradient. Seeded, so cases are
  stable. `test/fixtures/drawings/README.md`: how the synthetic set is built and how the real set is used.
- **Real set:** `test/fixtures/drawings/real/` (six photos of real drawings from the owner, with expected results per photo in its `README.md`). Tests here are the README's automatic part: every photo (turned upright first, cropped by
  drawing-capture's code) segments without error within the time bound, with at least as many candidates as the
  README lists actors and at most 24; the outline image per photo is written as a test artifact. The README's
  "ideal" and "acceptable" lines are **not** pass criteria in this batch (they become criteria in the later
  refinement session with the owner); the executor reports in the PR, per photo, how close the result comes.
- Check: generator unit test (masks match painted pixels).

### T2 — Segmenter
- Domain `Segmenter`, `Candidate`, `Mask` (with tests for its operations used here: area, box, union, scale);
  data `OpenCvSegmenter`, `spriteFor`; provider in `drawings/presentation/`.
- Tests on the synthetic set with the quality bar; empty sheet → empty list; 24-candidate cap; determinism.
  Same host-or-integration rule for native OpenCV as in drawing-capture (record which).
- Check: `flutter test test/features/drawings` → pass.

### T3 — Integration test and docs
- `integration_test/segmentation_test.dart`: segments two synthetic sheets and all six real photos on device, asserts candidate counts and the
  time bound, writes a summary line (count, ms) for `results.txt`; screenshot of the candidate outlines drawn over the
  sheet per photo (`segmentation-<photo name>`), to judge quality by eye in the PR.
- Docs: `docs/modules/drawings.md` (pipeline, flowchart, quality bar), `docs/log.md`, `TASKS.md` (tick the three lines;
  the owner's photo task stays open).

### T4 — Delivery (batch pipeline)
Branch `feat/figure-segmentation` (prepared by the previous close-out). CLAUDE.md batch pipeline; close-out onto
`feat/figure-review`.

## Verification
Local gates; `ci.yml` and `platform.yml` green with `segmentation_test.dart` on all four devices; outline screenshots
linked in the PR. Manual (owner, pending, together with figure-review): segment real drawings.

## Authority
Edits to the paths in T1–T3 and adjacent tests; the checks above. Agreed extensions (owner batch approval): **no
dependency changes**; **external runs** and **VCS and remote** as in demo-drawings for branch
`feat/figure-segmentation`; **judgement** as in the CLAUDE.md batch pipeline (thresholds and kernel sizes above are
starting values the executor may tune against the synthetic set; the quality bar is binding). No force push, no push
to `main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval of the M2 plans demo-drawings, drawing-library,
drawing-capture, figure-segmentation, figure-review, backdrops-and-preview, including publishing the six real test
drawings in `test/fixtures/drawings/real/`; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- Start 2026-12-09 in worktree `kritzel-theater-next` on `feat/figure-segmentation` (main e8cf3b7 + 4 voice-quality close-out docs commits, not yet pushed). No pre-existing changes. Baseline 7e5240e is older than main; what earlier plans delivered (OpenCvPaper, DrawingLibrary, demo painters, real photos) matches the plan's assumptions. OpenCV runs in `flutter test` on the host (as in drawing-capture), so the segmentation quality tests run there; the integration test adds device runs.
- T1 done: `test/fixtures/drawings/synthetic.dart` (separate, touching (pushed 5–25 % past first contact), noisy, blank, many-figure sheets; visible masks from each figure's alpha ≥ 64; outline-only figures use the filled path) + README + generator test (painted pixels inside masks, disjoint masks, pairs touch, deterministic). T2 in progress: separate figures IoU 0.97–0.99 already; touching-pair splitting is the open work.
- T2 in progress (committed WIP d04fd99): `Mask`/`Candidate` (domain/mask.dart), `Segmenter` (domain/segmenter.dart), `OpenCvSegmenter`/`segmentSync`/`spriteFor` (data). Separate + noisy sheets: IoU 0.97–0.99, counts exact. Touching pairs (20 cases): 12/20 split with IoU ≥ 0.7 — below the 80 % bar. Tuning decisions so far: holes enclosing an island ≥ 1 % stay open (enclosures/frames); watershed relief = blurred outline map (gray < 0.35 × paper level) 0.8 + inverted distance 0.2; parts < 10 % of the component merged; neighbouring parts with mean Lab distance < 20 merged (a fox's head and body). Failures left: same-colour pairs (owl–hedgehog) where the flood order hands the back figure's regions to the wrong part, and foxes split in 3. Next: assign outline-bounded regions to the part they share most boundary with; local eval harness was an uncommitted test (zz_eval_debug_test.dart).
- Resume point (T2): added `_regroupRegions` (outline-bounded regions follow the part they share most outline with): 12/20 touching pairs still; owl–hedgehog pairs give the hedgehog's belly and face to the owl. Debugging region leaks next (uncommitted).
- Resume point (T2, 2aeb9b6): fixed the region anchors (watershed overwrites its markers: seeds copied first); solidity gate 0.85 → 0.9; same-colour merge 20 → 25 (Lab). Synthetic: separate 0.97–0.99, noisy counts exact, touching 15/20 (75 %, bar 80 %). Failing: hedgehog–fox/fox–hedgehog (3 peaks; the hedgehog's face and belly join the fox's head part) and owl–hedgehog 0.62–0.68. `_enclosedShare` rule tried and disabled (10.0; pixel-pair contact vs pixel edge counts are not comparable) – remove it or fix the measure.
- T2 tuning reached the bar (dbd2449): regions join the peak they are bound to most strongly (Dijkstra over shared outline, cost 1000/contact); regions holding several peaks (leaky pencil outlines) keep the watershed assignment; same-colour merge (Lab < 20) only between painted parts (chroma ≥ 10); cut-off tiny parts dropped. Synthetic: separate IoU 0.97–0.99, touching 20/20 split with IoU ≥ 0.7 (most ≥ 0.9), noisy counts exact. Real (host, upright + cropped): family 6, cat 1, owl 3, princesses 6, animals 6, girl 8 candidates (all ≥ actors, ≤ 24), 60–700 ms. Next: committed tests (opencv_segmenter_test, mask tests), provider + barrel, then T3.
- T2 done (d223cf1): port `Segmenter` + `maxCandidates`, `Mask`/`Candidate` exported from the barrel, `segmenterProvider`; `spriteFor` stays module-internal (data). Tests on the host (OpenCV runs in `flutter test`): mask_test (area, bounds, union, crop, scale), opencv_segmenter_test (quality bar on 4 separate + 20 touching + 4 noisy sheets, blank → empty, 30 figures → 24 largest first, determinism, port via isolate, sprite alpha = mask, real photos ≥ actors ≤ 24 < 10 s, outlines to build/segmentation/). Fix found on the way: views of Mat buffers could dangle after GC (results changed between runs) – pixel readers now copy. `flutter test test/features/drawings` 121 pass. No extra OpenCV module needed (imgproc covers watershed, distance transform, components, contours).
- T3 code: `integration_test/segmentation_test.dart` (2 synthetic 2048 px sheets: exact counts; 6 real photos turned upright + cropped with OpenCvPaper: ≥ actors, ≤ 24; < 10 s each; summary lines; screenshots `segmentation-<name>` of the outlines) + `integration_test/fixtures/real_photos.dart` (all six at 1000 px, q65, ~1 MB; host check at that size: 6/2/2/8/6/8 candidates). Not run locally (CI only, like scan_test). Next: docs, then push + PR.
- Merged origin/main (0c9d781, PR #19 docs, clean). Local gates on the final code: format, analyze, flutter test 402 pass, boundaries, SPDX, licences (no dependency change; no OpenCV module added), docs validator (1 known warning). Intent: first push of `feat/figure-segmentation` (carries the 4 voice-quality notes commits) and open the PR to main.
- Pushed a3cac56 … (head before this note: ce1625b + notes); PR #21 https://github.com/AlSherif/kritzel-theater/pull/21 (body with CI placeholder). Next: /code-review medium, CI watch.
- /code-review medium (7 findings): fixed 1 (unseeded detached bits after a split: nearest-part fill instead of part 0/dropped), 2 (border-junk filter before merging small components), 4 (empty bytes → ArgumentError), 5 (areas computed once for sorting), 6 (`Mask.empty` validates before allocating), 7 (palette comment RGB). Not fixed: 3 (a figure touching three borders is dropped) – that is the plan's binding step-4 rule; noted for the refinement session. CI run 48192430103 (checks) green on a3cac56; platform 48192430312 in progress. Intent: push the review fixes (reruns CI + platform).
- Pushed 93bf83f (review fixes): CI 48193242893, Platform 48193242929. Platform 48192430312 (a3cac56) was cancelled by the new push (android-build passed).
- Merged origin/main d2bdf3a (PR #17 lean iOS runs, #20 docs; clean) per the orchestrator. Platform 48193242929 on 93bf83f still running (android-build passed); intent: push the merge (a code PR now runs Android phone+tablet and iOS phone).
- Pushed b702f0f: CI 48195107513, Platform 48195107485; PR body refreshed (pr-summary, head links).
- Platform 48195107485 (b702f0f): android-test (phone) failed only in segmentation_test's synthetic case ('Surface already converted to an image': two screenshots called convertFlutterSurfaceToImage twice); all six real-photo tests passed on the Android phone. Fix: convert once per test. Intent: push (run 4).
- Pushed 9254d8e (run 4): CI 48197172206, Platform 48197172090.
- Run 4 (9254d8e): checks, android-build, android-test phone + tablet pass (segmentation counts identical to the host; 2048 px synthetic 0.46–0.59 s, real photos 0.1–1.15 s on the emulators). Android screenshots are blank for every image (also the existing scan-library thumbnails: images are not captured from the converted surface), so ci.yml now uploads the host test's outline images (artifact segmentation-outlines; plan T1 'outline image as a test artifact'), and the segmentation screen shows a pre-decoded RawImage on white. Intent: push (run 5; cancels run 4's iOS phone).
- Pushed c8cce49 (run 5): CI 48199657939, Platform 48199658066 (workflow change: full matrix).
- Run 5 (c8cce49): CI 48199657939 pass (artifact segmentation-outlines), Platform 48199658066 pass on every job incl. iOS tablet and ios-build; segment counts identical on all four devices, 0.05–1.2 s per photo. PR body final. Intent: merge PR #21 with a merge commit.
- Merged as 950e245 (PR #21, merge commit), 2026-12-09; remote branch deleted by GitHub. Close-out on feat/figure-review: notes commits cherry-picked, TASKS follow-ups added (three-border figure dropped; blank Android image screenshots).
- Done: merged as 950e245 (PR #21), 2026-12-09. Not to be resumed.
