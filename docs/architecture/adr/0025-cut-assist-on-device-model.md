---
type: Decision
title: "ADR-0025: The cut assist cuts with an on-device model"
description: Accepted - the review's cut assist cuts every open AI finding with EfficientSAM-S (fp32, the authors' ONNX exports, Apache-2.0) on the device through flutter_onnxruntime, prompted by the finding's box, grown with the ink pieces it touches, arbitrated between findings; without the model (not in the build, a failure, 30 s) the old steps plus a model-free repair. The model is bundled now, fetched at build time from the repository's own GitHub release and pinned by SHA-256 through a shared pinned-asset helper in lib/core; it stays in the app, at half precision since plan app-size (ADR-0045). Licence, provenance and the SA-1B note travel with the files.
tags: [adr, drawings, review, cut-assist, segmentation, efficientsam, onnx, model, licence, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T02:00:00Z }
---

# ADR-0025: The cut assist cuts with an on-device model
Status: **accepted** 2026-12-19 with plan [cut-out-fix](../../plans/m4-single-cut-out-fix.md) (the owner's answers after
the [cut-out quality spike](../../evaluations/cut-out-quality.md): the model "is by far superior"; the licence "1. yes";
the release host "3. sure that's fine"; "optional download, before the beta. for now we can add it into the app").
Amends [ADR-0017](0017-ai-scan.md) (the cut assist), with a note on [ADR-0021](0021-spoken-lines-clips-voice-packs.md)
(the shared pinned-asset helper).

## Context
The cut assist (ADR-0017, plan ai-cut-assist) turns the AI's rough boxes into figures with OpenCV alone: it joins the
local presort's pieces, splits merges, matches and cuts in the box. On the owner's six real photos only 11 of 18
actors came out whole (`checkWholeFigure`: head, middle and lower region points, height, clean). The spike measured a
model-free repair (17/18) and promptable segmentation models on the host and on the simulators: EfficientSAM-S
prompted by the finding's box and grown with the ink pieces it touches gave 18/18; its masks on the iPhone simulator
and the Android emulator equal the host's.

## Decision
- **Model:** EfficientSAM-S, the authors' fp32 ONNX exports (Hugging Face Space `yunyangx/EfficientSAM`, revision
  `d8dbb1ee…`), unchanged. int8 variants (`quantize_dynamic`, MatMul/Gemm only and all ops) were measured with the
  app's pipeline: 17/18 each (one actor cut short), so fp32 stays (the owner's rule: 18/18 first). Encoder once per
  drawing (planar RGB 0..1 at the working size), decoder once per box (corners with labels 2 and 3), the mask with the
  best predicted IoU, logits ≥ 0.
- **Port and placement:** `FigureModel` (`available()`, `cutBoxes(image, boxes)`) in `drawings/review/domain`, with
  `noFigureModel` (never available) as the default; the adapter `EfficientSamFigureModel` and the file access
  `BundledCutOutModel` in `review/data/model/`, wired by `figureModelProvider`. The adapter opens the encoder and
  decoder sessions per call and closes them (nothing stays loaded); image conversion runs in an isolate; nothing about
  images, masks or times is logged.
- **Pipeline** (`assistCut`): the open findings with a box (a background finding a background element covers stays
  out) are cut by the model within 30 s; each mask grows with the ink pieces it touches (`FigureCutter.growWithInk`);
  a pixel two findings claim goes to the one whose box alone holds it, else to the smaller box; an empty mask is cut
  in its box as before; a mask that is a saved figure is left out; the local figures lose the taken pixels and a rest
  (opened by 2 px) of at least `minKeptPartShare` stays a figure without a finding. **Fallback** on no model, an
  exception or the timeout: the steps before, then a repair: leftovers joined (a background piece only to a background
  finding; a leftover in several findings' boxes only to the smallest), holes filled, trimmed to the ink, the actors'
  boxes take back their pieces, holes filled again; repaired figures arbitrate with actors first. The rules are pure
  domain code (`cut_assist.dart`, `cut_repair.dart`, `CutAssistRules`); the image operations are the cutter's.
- **Delivery:** bundled now. `assets/cut_out/cut_out.lock.json` (schema version 1, like the voices' lock) pins the
  encoder, the decoder, `LICENSE-efficientsam` and `NOTICE-efficientsam` by URL, SHA-256 and size; they live as assets
  of the repository's release `cut-out-model-v1` (never replaced: a new model is a new tag and lock entry) and are
  fetched at build time by `scripts/fetch_assets.py` (voices and model, one `--check`), cached in CI by both locks, never
  committed. The app reads them through `lib/core/pinned_assets.dart` (technical, no business rule; also used by the
  voice packs): in place on iOS, copied once into `<app support>/drawings/cut-out-model/efficientsam-s-v1/` on Android,
  checked by size and SHA-256. A build without the files cuts without the model.
- **Licence and provenance:** Apache-2.0 (the EfficientSAM repository's licence at a pinned commit, shipped as
  `LICENSE-efficientsam`); the NOTICE names the source, revisions and SHA-256s and the SA-1B note: the weights were
  fine-tuned on SA-1B, whose own terms grant the images for research; the authors publish the weights under Apache-2.0,
  as Meta does for SAM and SAM 2, and the owner accepted the model on that basis. The lock's `license` field, the
  release notes and the app's licence page (`registerCutOutModelLicence`) carry it; `scripts/check_licenses.sh` checks
  Dart packages only and is unaffected.
- **No gate, no setting:** the model costs nothing and sends nothing.

## Consequences
- The review cuts the six photos' 18 actors whole with the model (recorded masks in `flutter test`; the real model in
  `integration_test/cut_out_model_test.dart`), 17/18 without it.
- The app grows by about 106 MB (on Android the same again once in app storage); store builds wait for the optional
  download before the beta, which reuses the release and the lock. The encoder takes about 1.4 s on a Mac host per
  drawing and its session about 1 GB while it runs: older phones may be slow or short of memory (the 30 s timeout and
  any failure fall back).
- `flutter_onnxruntime` is now used by `audio` and `drawings`; it stays out of domain code (`domainForbidden`).
- An F-Droid flavour may leave the model out; the cut assist then falls back.

## Alternatives
- **The model-free repair alone:** 17/18 and no size cost; kept as the fallback.
- **int8:** about 28 MB instead of 106 MB, but 17/18 with the app's pipeline.
- **EfficientSAM-Ti:** 41 MB, but 14–15/18 in the spike. **SAM 2 tiny** (about 150 MB) larger and not measured;
  **EdgeSAM** non-commercial; **MobileSAM** without a published ONNX encoder.
- **A run-time download now:** the app's first connection outside `ai_access`, a downloader with its states and a
  decision on which module owns delivery; postponed to the store-ready delivery before the beta, decided once for the
  voices and the model.

## Amendment (2027-01-02, plan app-size, [ADR-0045](0045-models-come-with-the-app.md)): in the app, at half precision
There is no optional download before the beta: the model comes with every build. The two files store their 32-bit weights
with 16 bits (53 MB instead of 106 MB) and compute with 32 bits as before; they come from the release
`half-precision-models-v1`, made from the unchanged files of `cut-out-model-v1`. On the made-up set the model path is the
same 30 of 73 and every mask agrees to at least 99.85 %; on the real photos it is the same 18 of 18. The pack's version is 2
(`…/efficientsam-s-v2/` on Android), read through `PinnedPack`. A file that couldn't be copied because the storage was full
is tried again at the next cut.
