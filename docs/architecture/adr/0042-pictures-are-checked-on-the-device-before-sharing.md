---
type: Decision
title: "ADR-0042: Pictures are checked on the device before sharing"
description: "Accepted 2026-12-30 with plan image-check (revision 1; the owner: 'image check plan: approved as recommended'). Before a family exports a .story or uploads a story, the pictures it would send are checked on the device by Marqo's nsfw-image-detection-384 (ViT-Tiny, Apache-2.0, bundled as a pinned pack; 11.3 MB at half precision since plan app-size, ADR-0045). The check lives in a seventh part image_check of drawings: CheckPictures takes encoded bytes with the caller's ids and any number of checkers, ScoreChecker flags at 0.8 for every audience, decideShare is the one rule (export: warn, a grown-up may share anyway behind the parent gate; upload: block; not checked: export goes on with a note at the gate, upload is blocked). The result is never stored, logged or sent, and the check never runs before an AI send, at scan time or in the background. It catches explicit nudity, misses graphic violence and a child's crude drawing; the model's training data is proprietary. Apple's SensitiveContentAnalysis and Android's ContentSafetyManager can join later as further checkers."
tags: [adr, drawings, image-check, nsfw, onnx, model, licence, privacy, sharing, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-30T22:00:00Z }
---

# ADR-0042: Pictures are checked on the device before sharing
Status: **accepted** 2026-12-30 with plan [image-check](../../plans/m5-single-image-check.md), revision 1 (the owner:
"image check plan: approved as recommended", with the defaults of its questions Q1 to Q4), after the
[image check spike](../../evaluations/image-check.md) (option C, step 1; the owner: "Image check as recommended").
Builds on [ADR-0025](0025-cut-assist-on-device-model.md) (an on-device model through `flutter_onnxruntime`, pinned
files through `PinnedAssets`) and [ADR-0004](0004-data-ownership.md) (the module's own folder).

## Context
The owner (2026-12-21): "scanning pictures: I think we can postpone it and only execute it when trying to upload or
export." A `.story` file that a family sends on, and later an online upload, carry the family's pictures (figures,
plates, stage set snapshots). Before they leave the device the app should notice a picture that is not right for
sharing, without sending it anywhere to find out (kids' privacy) and without bothering a family that only plays.

The spike measured nine candidate models and both platforms' own checks on 251 pictures (the made-up sets, hard
negatives that look like skin or bodies, and the owner's real drawings locally): only Marqo's ViT-Tiny was small,
permissively licensed and quiet on children's drawings (highest score 0.63; none at 0.8). Apple's
SensitiveContentAnalysis needs an entitlement and a parent's switch; Android's ContentSafetyManager needs Android 17
QPR2. No local model is fit for graphic violence.

## Decision
1. **Where:** a seventh part `image_check` of `drawings` (`lib/features/drawings/image_check/`, depends on `library`
   only for the OpenCV helpers). `drawings` owns the pictures and the on-device vision models; no new module, no new
   module dependency; `stories` reaches it through `drawings.dart`.
2. **Input:** encoded bytes with the caller's own id (`PictureToCheck`): the export checks exactly what it packs,
   plates and snapshots that `stories` owns included. No picture is skipped, sampled or cut.
3. **Checkers:** `CheckPictures` takes a list of `PictureChecker`s that answer per picture `clear`, `flagged` or
   `notChecked`. A picture is flagged when any available checker flags it; a flag wins over "not checked". Step 1 has
   one checker, `ScoreChecker` over the model's score, flagged at `ImageCheckRules.flagAt` = **0.8 for every story
   audience** (the check does not read the audience). Apple's check (yes or no, not a score) and Android's join later
   as further checkers without touching the callers.
4. **The model:** Marqo `nsfw-image-detection-384`, KanariKanaru's ONNX export at revision `8edc47ee…`, `model.onnx`
   unchanged (fp32, 22,450,633 bytes, SHA-256 `e9350e57…24d2`, the public export's hash), with
   `LICENSE-APACHE-2.0.txt` and the export's `MODEL_NOTICES.md`, pinned in `assets/image_check/image_check.lock.json`
   and fetched at build time by `scripts/fetch_assets.py`; on Android copied once into
   `<app support>/drawings/image-check-model/marqo-nsfw-384-v1/`. Input: decoded, alpha on white, grey made colour,
   squashed to 384 × 384 with area resampling, RGB, NCHW float32, `(x / 255 − 0.5) / 0.5`; output logits
   `[nsfw, safe]`, softmax, the first is the score. One session per check, closed before it returns. A build without
   the file has a checker that is never available. No int8 file: its recall cannot be measured without explicit
   pictures, which the project neither makes nor downloads.
5. **The one rule** (`decideShare`, read by both callers so it cannot drift):

   | Outcome | export | upload |
   | --- | --- | --- |
   | clear | share (after the caller's parent gate) | share |
   | flagged | warn: a grown-up may "share anyway" behind the parent gate | block |
   | not checked | share, with "The pictures could not be checked on this device." at the gate | block |

6. **The flow** (`sharePicturesAfterCheck`): a wait with "Stop" only after 300 ms; the warning is written for a
   child and shows no picture and names no reason; the flagged pictures are shown only to a grown-up, after the
   parent gate, in the parent area's look, with what the check thinks, that it can be wrong and that nothing leaves
   the device. A grown-up who chose "share anyway" is not asked the gate again by the caller.
7. **Privacy:** the result (flag, score, which picture) never leaves the device, is never written to storage and is
   never logged; nothing is remembered between exports (each checks again). The check runs only when the family
   exports or uploads: never before an AI send, at scan time or in the background. Guarded by
   `test/architecture/image_check_guard_test.dart` (nothing in `ai_access`, `ai_scan`, `scanning` or `review`
   reaches it; the part imports no `ai_access`, HTTP, `shared_preferences`, drift, and `dart:io` only in the model's
   opener) and `no_logging_guard_test.dart`.

## What it catches and misses
It catches photographed or drawn explicit nudity (Marqo publishes a recall of about 0.95 at 0.8 on its own set; the
project cannot measure it, as it makes and downloads no explicit picture). It misses graphic violence and a child's
crude drawing of a naked figure. The threshold-0 device test proves the path from the tensor to the finding.

## Provenance
The model's training data is proprietary and unpublished; Marqo describes it only in outline. The weights are
published under Apache-2.0. Recorded in the pack's `credits.txt`, on the licences page and here, as with SA-1B for the
cut-out model.

## Consequences
- +22.5 MB per build (and the same again in app storage on Android); both Android flavours and iOS ship it. An
  F-Droid build without the file still shares exports (with the note) and blocks uploads.
- The `.story` export and import plan calls the flow after it has collected the bytes it will pack and before its
  parent gate and share sheet, with an architecture test that the share call is reached only through the flow's
  result; the upload's plan does the same with `ShareWay.upload`. Whether an imported `.story`'s pictures are checked
  is decided there.
- Later checkers: step 2, Apple's SensitiveContentAnalysis on iOS (after the owner's entitlement step); step 3,
  Android's ContentSafetyManager (when Android 17 QPR2 is common). When the optional download path exists, this pack
  moves onto it as a pack that is always installed.

## Alternatives rejected
- Checking at scan time or before an AI send: the owner placed it on export and upload; a check that a family never
  needs to see is noise, and the AI send has its own provider-side moderation.
- Sending the pictures to a moderation service: breaks kids' privacy.
- A per-audience threshold: the picture check does not depend on who the story is for.
- Storing a verdict or an "already allowed" mark: would store the result and raise a format question; the check takes
  about a second for a story's pictures.
- Placing the rule in `stories`: the upload may not live there; one table in the part that checks serves both.

## Amendment (2027-01-02, plan app-size, [ADR-0045](0045-models-come-with-the-app.md)): the model at half precision
The file is no longer the unchanged export: its 32-bit weights are stored with 16 bits (11.3 MB instead of 22.5 MB) and
turned back into 32 bits when it is loaded. On the 170 committed pictures no score moved by more than 0.0007 and none
crossed 0.8. It comes from the release `half-precision-models-v1` (the licence texts still from the export's revision), its
credits name the change, and the pack's version is 2. It stays in the app; there is no download path to move it to.
