---
type: Evaluation
title: "Tap-to-segment model on the device (re-evaluation after segmentation-refinement)"
description: Owner decided 2026-12-10 — yes, a spike after the M2.5 batch. What the local seed taps achieve on the six real photos after plan segmentation-refinement, where a learned tap-to-segment model (MobileSAM, EfficientSAM, SAM 2 tiny via ONNX Runtime; Apple Vision instance masks on iOS 17+) would help, the candidates' licences, sizes, runtime and F-Droid consequences from their public model cards, and a recommendation for the owner's decision against the guiding goal "Ease of Use".
tags: [evaluation, drawings, segmentation, sam, mobilesam, efficientsam, onnx, licence, f-droid, ease-of-use]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T12:00:00Z }
---

# Tap-to-segment model on the device (re-evaluation)
Status: written 2026-12-10 at the end of plan [segmentation-refinement](../plans/m2.5-figure-model-library-3-segmentation-refinement.md).
Update 2026-12-11: the owner confirmed the ground truth with the actor boxes widened to the whole figures; against
them the local pipeline reaches ideal 2/18, acceptable A 3/18 and B 7/18 (numbers below are the 2026-12-10 ones;
current ones in `test/fixtures/drawings/real/README.md`).
**Baseline since 2026-12-17 (plan [ai-cut-assist](../plans/m3-ai-scan-4-ai-cut-assist.md)):** with an AI scan, the
review's proposals alone (no tap) make 15 of 18 actors acceptable (12 ideal) and 20 of 36 items, with the default
model's recorded answers (`docs/evaluations/ai-scan.md`, "Cut assist"; local presort alone: 2/18 and 8/36). The spike
must beat that online and, offline (no AI scan), the seed taps above; the three actors the assist still misses (the
two left princesses, one local figure divided badly between them, and the faint child) are its clearest target.
**Owner's decision (2026-12-10): yes, a spike right after the M2.5 batch and before M3** (option A below, see
"Decision"). No model was downloaded or run: the facts below come from the candidates' public
repositories, model cards and licence files, and the size of ONNX Runtime from the
[neural-voice](neural-voice.md) measurements.

TASKS.md, M2.5: "Tap-to-segment model on the device"; Evaluations: "Tap-to-segment on device". The owner leans yes
because of the guiding goal "Ease of Use" (2026-12-10) and decides with this plan's numbers.

## Result in short
- **The local pipeline with seed taps reaches *acceptable* for 5 of 18 actors with one tap per actor, 6 of 18 with
  an extra tap on each background element an actor is stuck to** (ideal 1/18; the first version of the tool, where a
  tap alone changed nothing, reached 2/18). A single tap now separates the tapped part from the scribble it is stuck
  to (cat, girl, large princess); what stays out of reach is actors that background runs *through* (the animals inside
  their fences), pencil figures merged with or over-split from their neighbours, and people joined to the rainbow and
  the hill line through each other.
- **A learned tap-to-segment model targets exactly that case:** one tap on the figure gives the figure's mask, with the
  background and neighbours left out, independent of the CV pipeline's first cut.
- **Licences are fine:** MobileSAM, EfficientSAM and SAM 2 are Apache-2.0 (code and the weights in the same
  repositories); ONNX Runtime is MIT. All on the allowlist.
- **Cost:** about 11 MB (Android arm64 download) to 28 MB (iOS installed) for ONNX Runtime, plus 25–45 MB for a
  MobileSAM/EfficientSAM-Ti-class model in the app (SAM 2 tiny: about 150 MB at fp32); an F-Droid build needs ONNX
  Runtime built from source (as for the neural voice).
- **Recommendation (unchanged after the single-tap iteration):** yes, as an M3-preparing spike right after the M2.5 batch: MobileSAM or EfficientSAM-Ti, bundled
  (no download), behind the existing `FigureCutter` port, measured on the six photos with the criteria this plan made.
  Keep the local seed taps as the fallback and for the F-Droid build until ONNX Runtime builds from source there.

## What seed taps achieve now (per photo)
Criteria and ground truth: `test/fixtures/drawings/real/README.md` and `expected.json` (box IoU against approximate
boxes, normalized to the straightened sheet). "Taps" = one seed per listed actor.

| Photo | Ideal (auto) | A: one tap per actor | B: plus background taps | Still needed after taps | Where a learned model would help |
| --- | --- | --- | --- | --- | --- |
| family-on-meadow-sideways | 0/5 | 1/5 (5 taps) | 3/5 (10 taps) | two people joined to the rainbow and hill line: erase or lasso | figure vs scribble touching every outline |
| cat-by-tree-sideways | 0/1 | 1/1 (1) | 0/1 (2) | none with one tap; the extra ground tap cuts the paws worse | low-contrast pencil ground under the paws |
| painted-owl-on-branch | 1/1 | 1/1 (1) | 1/1 (1) | none (a tap cuts a little off the wings: IoU 0.83 → 0.74; heart and leaf edges: refine edge) | paint without outlines (wing–heart edge) |
| pencil-princesses-sideways | 0/5 | 1/5 (5) | 1/5 (5) | two princesses in one figure split unevenly, child with the large princess's body, glasses princess over-split: merge, separate again, lasso | crossing thin pencil lines, open outlines |
| animals-in-enclosures | 0/5 | 0/5 (5) | 0/5 (10) | fence pieces stay on every animal: erase per animal | fence lines passing behind and through the animals |
| girl-in-her-room | 0/1 | 1/1 (1) | 1/1 (3) | none | furniture touching the figure |
| **Total** | **1/18** | **5/18** | **6/18** | 12–13 actors need further manual fixes | |
| **Total, widened boxes (2026-12-11)** | **2/18** | **3/18** | **7/18** | 15 (A) and 11 (B) known gaps | |

The rows above were measured on 2026-12-10 against the earlier, too tight actor boxes. Against the ground truth the
owner confirmed on 2026-12-11 (boxes widened to the whole figures) the totals are in the last row: the family's person
in blue becomes ideal, the right red bird passes with the background taps, and the cat and the girl drop out of A
(per photo: `test/fixtures/drawings/real/README.md`). The tap-to-segment spike measures against these.

The paper finding now passes on all six (corners within 3 %, full-frame sheets 4 % with the inset).

## Candidates
Facts from the public repositories (read 2026-12-10): GitHub README, `LICENSE`, file listings.

| Candidate | Code / weights licence | Size | Runtime and native libraries | Notes |
| --- | --- | --- | --- | --- |
| [MobileSAM](https://github.com/ChaoningZhang/MobileSAM) | Apache-2.0 (repository `LICENSE`; weights `weights/mobile_sam.pt` in the same repository) | image encoder 5M parameters (TinyViT), mask decoder 3.876M; `mobile_sam.pt` 40.7 MB | ONNX export supported by the project; ONNX Runtime | "around 12 ms per image" on a GPU (8 ms encoder, 4 ms decoder); phone speed not published |
| [EfficientSAM](https://github.com/yformer/EfficientSAM) (Ti) | Apache-2.0 (repository `LICENSE`; weights in the repository) | ONNX files in the repository: encoder 24.8 MB, decoder 16.6 MB (combined 41.4 MB); S variant 98 MB zipped | ONNX files ready (`export_to_onnx.py`); ONNX Runtime | separate encoder and decoder: encode once per drawing, decode per tap |
| [SAM 2](https://github.com/facebookresearch/sam2) tiny (`sam2.1_hiera_tiny`) | Apache-2.0 (code and checkpoints; parts BSD-3-Clause) | 38.9M parameters, about 150 MB at fp32 | ONNX export by the community, not by the project; ONNX Runtime | 91.2 FPS on an A100; video features not needed here |
| Apple Vision `VNGenerateForegroundInstanceMaskRequest` | system framework | 0 MB | iOS 17+ only, no Android | foreground instances, not tap-guided; a method channel; no equivalent on Android without Play Services (F-Droid rule) |

**Runtime (from the neural-voice measurements):** ONNX Runtime (MIT) adds about 11 MB to an Android arm64 download
(30.6 MB uncompressed per ABI; a universal APK carries all ABIs) and about 28 MB installed on iOS. If the theater later
adopts `sherpa_onnx` for voices, the same ONNX Runtime serves both.

**Expected app-size increase:** runtime 11–28 MB plus model 25–45 MB (MobileSAM or EfficientSAM-Ti, fp32; int8
quantization would roughly quarter the model, quality to be measured) ≈ 40–75 MB. SAM 2 tiny: ≈ 160–180 MB, too large
for the benefit.

**F-Droid:** the Flutter ONNX Runtime packages ship prebuilt binaries, which F-Droid doesn't accept. The F-Droid build
needs ONNX Runtime built from source (a CMake project, tens of minutes per ABI, cacheable like OpenCV in
[ADR-0008](../architecture/adr/0008-opencv-from-source.md)) or a flavor without the model that keeps the seed taps.

**Bundling versus download:** a download on first use would be a new network access and touch the hard rules (kids'
privacy, no background network); bundling avoids that and keeps the app offline. Recommended: bundle.

## Recommendation and the owner's options
Measured against "Ease of Use": after this plan one tap per actor is enough for 5 of 18 actors (6 with the extra
background taps); on 4 of 6 photos a family still needs cut lines, erasing or lasso to get clean figures. A learned model would make "one tap per figure" the whole job in most of these
cases; the price is app size and an ONNX Runtime build for F-Droid.

- **Option A (recommended): M2.5 follow-up spike, then decide on shipping.** Run MobileSAM and EfficientSAM-Ti on the
  host and on the CI devices against `expected.json` (acceptable count, taps, time per tap, memory), behind
  `FigureCutter` (a second implementation of `separate`/a new "tap to cut out" call), no change to stored data.
  Needs the owner's go-ahead for the dependency (ONNX Runtime, MIT, allowlisted) and the model files in the repository
  or a release asset.
- **Option B: in M3**, together with the AI boxes (the LLM names figures; boxes could prompt the model).
- **Option C: later**, after M4 (recorded lines), when ONNX Runtime may already be in the app for voices.
- **Option D: no**; keep improving the local pipeline (the 12–13 known gaps are listed in the README).

## Decision
Owner, 2026-12-10: **yes, a spike right after the M2.5 batch and before M3.** Scope: MobileSAM or EfficientSAM-Ti via
ONNX Runtime behind `FigureCutter`, measured against the same 18 actors in `expected.json`. The seed taps stay as the
fallback and for F-Droid: ONNX Runtime ships prebuilt native libraries, so the F-Droid build either compiles it from
source or ships without the model (taps only). Whether a model goes into the app is decided on the spike's numbers.
The spike also checks the weights' and the training data's licences: the repositories license code and weights under
Apache-2.0, but MobileSAM is distilled from SAM and EfficientSAM builds on SAM, both trained on the SA-1B dataset,
whose own terms are to be read for conditions on derived weights.
