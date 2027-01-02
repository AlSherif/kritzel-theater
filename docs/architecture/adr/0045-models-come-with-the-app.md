---
type: Decision
title: "ADR-0045: Models come with the app, in one kind of pack"
description: "Accepted 2027-01-02 with plan app-size (revision 2) - the own voices, the cut-out model and the image check's model are pinned packs that ship inside every build, their 32-bit weights stored at half precision where the results stay as good, read through one PinnedPack in lib/core; the app downloads nothing, the stores' on-demand packs are not used, and every release build is checked for its models and against size marks that only the owner raises. Replaces 'store downloads come later' (ADR-0021) and 'the optional download before the beta' (ADR-0025); amends ADR-0042."
tags: [adr, core, audio, drawings, models, voices, delivery, app-size, play-store, app-store, f-droid, privacy, accepted]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-02T12:00:00Z }
---

# ADR-0045: Models come with the app, in one kind of pack
Status: **accepted** 2027-01-02 by the owner with plan [app-size](../../plans/m5-single-app-size.md), revision 2 ("Okay
for now but make sure the results are as good"; on the larger background model in the app too: "Download size as per
updated recommendation"). Builds on [ADR-0004](0004-data-ownership.md) (a module's own folder), amends
[ADR-0021](0021-spoken-lines-clips-voice-packs.md), [ADR-0025](0025-cut-assist-on-device-model.md) and
[ADR-0042](0042-pictures-are-checked-on-the-device-before-sharing.md).

## Context
The own voices, the cut-out model and the image check's model are files of 11 to 90 MB that the ONNX Runtime opens by path.
Each had its own adapter with the same steps, and ADR-0021 and ADR-0025 expected a download from the stores before the
beta, because Google's limit was thought to be 200 MB. Read again on 2027-01-02, Google allows 500 MB for the base module and
Apple 4 GB; above 200 MB both only ask on mobile data. The app was an estimated 311 MB (Android) and 305 MB (iPhone) to
download. The sample stories should speak at the first start, without a network, and only `ai_access` connects to
anything.

## Decision
1. **A model is a pack:** files pinned by size and SHA-256 in a lock (`assets/{voices,cut_out,image_check}/*.lock.json`), with
   their licence texts and credits, read through `PinnedPack` (`lib/core/pinned_pack.dart`, over `PinnedAssets`). Its owner
   (`audio`, `drawings`) keeps the port, the meaning of the files and the fallback. `lib/core` knows no model.
2. **Packs come with the app.** Whatever a first start, a first scan or an export needs is never a later download.
3. **Half precision when the results stay as good.** Every 32-bit weight of at least 1 KB is stored with 16 bits and
   turned back into 32 bits when the model is loaded (`scripts/shrink_models.py`), so the app computes as before. Each
   file is measured against its original and goes back to it alone when it is worse; the owner compares the voices himself.
   The changed files are in our release `half-precision-models-v1`, which is never changed, and their credits say what was
   changed. A changed pack gets the next `version`, so Android's old copy is deleted.
4. **The app downloads nothing,** the larger background model (plan [lama-fill](../../plans/m5-single-lama-fill.md))
   included. A pack that should come later needs the owner's yes and an amendment here, because it would be the first connection
   outside `ai_access`: a second source behind `PinnedPack`, one host for all builds, used only after its SHA-256 matches,
   resumed, started by a parent who sees its size, removable, and named in the privacy texts.
5. **The stores' own on-demand packs are not used:** Google's need a proprietary library, Apple's exist only from iOS 26,
   and F-Droid would need a third way.
6. **Every release build is checked:** `scripts/check_release_bundle.py` fails when a pinned file is missing, damaged or
   unknown (an F-Droid build may lack one), and `scripts/check_app_size.py` compares the estimated download with the marks
   in `scripts/app_size_limits.json`: Play and App Store warn at 300 MB and fail at 330. Only the owner raises a mark.

## Consequences
- No first connection outside `ai_access`, no waiting screens, no new dependency, and one reader instead of three copies.
- A full storage is tried again at the next use; a file that doesn't match its lock is not tried again in that app run.
- Every new model costs every family download and storage; the marks force that decision each time.
- Above 200 MB both stores ask on mobile data; the owner accepted that.
- Android keeps a second copy of the models it uses, because the runtime opens models by path only.
- An arm64 phone downloads about 185 MB instead of 308, an iPhone about 182 MB instead of about 305 (release builds of
  2027-01-02). These are estimates (each file packed by itself). The Play Console and App Store Connect show the real ones
  after the first upload.
- Going back: the old lock entry and the next pack version. No family data is involved.

## Alternatives
- **Install-time asset packs (Play):** no library needed, but they only move files out of the base module. The answer if it
  ever comes near 500 MB.
- **On-demand packs from the stores:** see decision 5.
- **An own download from our GitHub release:** one way for all builds, but consent, progress, resume, errors, removal and
  privacy texts for about 49 MB.
- **Only the voice of the phone's language:** neither store chooses Flutter assets by language without packs.
- **8-bit models:** smaller still, but the cut-out model lost one of 18 figures (ADR-0025); not measured for the voices.
- **Opening the models inside the APK:** own native code, to save a copy that is half as large now.
