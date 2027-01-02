---
type: Plan
title: "M5 · Single plan · The app fits the stores: half-size models, one pack reader, a size check"
description: "How the own voices, the cut-out model and the image check's model reach the device before the beta. Measured 2027-01-02: the app is an estimated 311 MB (Android) and 305 MB (iPhone) to download. That is inside both stores' hard limits (Google's base limit is 500 MB now, not 200), but far above the 200 MB at which both stores ask a family on mobile data. Recommended: every model stays in the app and nothing is downloaded later; the large model files are stored at half precision, which halves them with almost the same results, so the app falls to about 188 and 181 MB. One reader (PinnedPack in lib/core) serves every model's owner; a release build without a model fails its check; a size check in CI fails past 200 MB. No store library, no new network access, no new screen. The optional download is designed in the ADR draft and built only with the first pack that needs it (LaMa). 0 USD."
tags: [plan, app-size, models, voices, cut-out, image-check, delivery, play-store, app-store, f-droid, ci, adr, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-02T02:00:00Z }
contract_version: 3
plan_id: app-size
milestone: M5
batch: single
revision: 1
approval: pending
mode: detailed
baseline: 0a8c0c88
---
# M5 · Single plan · The app fits the stores: half-size models, one pack reader, a size check

Ticket: none. `TASKS.md`, M5: the lines "Before the plan that adds the LaMa download, and before the beta", "Store-ready
voice delivery", "Optional download of the cut-out model", "Voice downloads from the stores" and "A release build
without the cut-out model warns or fails". Source of the finding: the "Story writing" review's
[D4](../evaluations/architecture-review-story-writing.md).

Written on Opus, the owner's exception for this plan (2027-01-02). Executes on Opus.

Mode detailed: it changes model files the app depends on, a shared helper of two modules, CI, and two earlier decisions
of the owner.

**Approval: pending.** Four questions for the owner are at "Questions for the owner".

## In short

- **The problem is smaller than we thought.** Google raised the limit for an app's base part: it is 500 MB now, not
  200 MB. Apple's is 4 GB. Today's app fits both.
- **What is left is the 200 MB mark.** Above it, both stores ask a family on mobile data before they download. We are at
  about 311 MB (Android) and 305 MB (iPhone).
- **The cheapest fix is smaller files, not a downloader.** The big model files store every number with 32 bits. With 16
  bits they are half as large and compute almost the same. That alone brings the app to about **188 MB** and
  **181 MB**, with everything still in the app.
- **A family notices nothing**, except a smaller and faster install. No waiting screen, no failed download, no
  difference offline.
- **No Google library, no new host, no new permission, no money.**

## The numbers

Decimal megabytes. "Packed" is gzip level 6, the closest local estimate of what a store sends; Google measures "the
compressed download size" in its console.

| What | File size | Packed | Half precision | Packed |
| --- | --- | --- | --- | --- |
| German voice model | 63.2 | 58.3 | 32.0 | 29.2 |
| German pronunciation model | 12.4 | 11.5 | 6.2 | 5.7 |
| English voice model | 63.2 | 58.3 | 32.0 | 29.2 |
| English pronunciation (already 8 bit) and word list | 19.9 | 15.1 | not changed | 15.1 |
| Cut-out model (two files) | 106.1 | 98.4 | 53.3 | 49.1 |
| Image check model | 22.5 | 20.8 | 11.3 | 10.4 |
| **Models together** | **287.3** | **262.4** | **154.7** | **138.7** |

| The whole app | Today | After this plan | If the image check's model stays as it is |
| --- | --- | --- | --- |
| Android download, arm64 phone (estimate) | 311 | 188 | 198 |
| iPhone download (estimate) | 305 | 181 | 191 |
| iPhone, installed | about 381 | about 248 | about 260 |
| Android, a second copy of the models in use | up to 287 | up to 155 | up to 166 |

Where they come from:
- **Model files:** `assets/*/*.lock.json` (exact sizes). The half-precision files were made on 2027-01-02 with a throwaway
  script outside the repository. T1 makes them again with a committed one.
- **A real release APK:** 411.8 MB, CI job `android-release (play)`, run 53146032310 of 2027-01-01 (x86_64, all three
  models in it). An APK stores native libraries unpacked, and this one also carries about 49 MB of ONNX Runtime for
  other processor types (read from the developer lab APK of 2026-12-28, which has the same library). A Play download
  has neither.
- **Android estimate:** models 262.4 + arm64 libraries 26.2 (packed, from the lab APK) + all other assets 17.9 +
  Java code and resources about 5.
- **iPhone estimate:** the release `Runner.app` of 2026-12-25 (281.0 MB as a ZIP; 354 MB installed; before the image
  check's model and the larger sample pack), brought up to date.
- **Not certain:** Apple encrypts an app's code, which then packs badly. In the worst case the iPhone download is 46 MB
  larger than estimated (**about 227 MB** after this plan). Only App Store Connect shows the real figure, after the
  first upload.
- **Old numbers:** the 206 MB and 227 MB in `TASKS.md` are from 2026-12-19 and count unpacked sizes.

First quality measurement (2027-01-02, on a Mac, half precision against the original; T1 repeats it with the app's own
pipeline):

| Model | Compared on | Result |
| --- | --- | --- |
| Cut-out | 6 made-up drawings, 24 boxes | masks agree to at least 99.6 % (median 99.9 %) |
| Image check | 41 pictures | largest score difference 0.00013 (the threshold is 0.8) |
| Voices, without their random part | 12 random sound sequences each | signal to difference 36 and 47 dB (median); in 4 of 24 the length moves by a frame |
| German pronunciation | 300 random letter strings | 298 the same |

## What the stores allow (read on 2027-01-02)

| Store | Rule | Source |
| --- | --- | --- |
| Google Play | base module 500 MB; one asset pack 1.5 GB; all modules and install-time packs together 4 GB; on-demand and fast-follow packs together 30 GB; all by compressed download size | [Play Console Help](https://support.google.com/googleplay/android-developer/answer/9859372) |
| Google Play | above 200 MB, a family on mobile data sees a dialog that doesn't block | same page |
| Google Play | install-time packs are read with Android's own `AssetManager`, no library; on-demand and fast-follow packs need Google's Play Asset Delivery Library | [integration guide](https://developer.android.com/guide/playcore/asset-delivery/integrate-java) |
| Apple | an app may be 4 GB unpacked, its code 500 MB (iOS 9 and later) | [App Store Connect Help](https://developer.apple.com/help/app-store-connect/reference/app-uploads/maximum-build-file-sizes/) |
| Apple | On-Demand Resources are deprecated since iOS 27; from early 2027 uploads with them are refused for new apps | [App Store Connect Help](https://developer.apple.com/help/app-store-connect/reference/on-demand-resources-size-limits/) |
| Apple | Background Assets: our own host from iOS 16.1, hosted by Apple only from **iOS 26** (`BAAssetPackManager` in the iOS 27 SDK's headers); 200 GB and 200 packs | SDK headers; [App Store Connect Help](https://developer.apple.com/help/app-store-connect/reference/apple-hosted-asset-pack-size-limits) |
| Apple | an app that needs a download to work at its first start must name the size and ask first (4.2.3) | [Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) |
| Apple | iPhones ask before an app over 200 MB on mobile data (the default since iOS 13) | reported by [several sites](https://www.macrumors.com/how-to/download-large-apps-over-cellular-iphone-ipad/); **no Apple page found** |

Google's own page for asset packs still says they are for "games larger than 200MB"; the help page with the limits says
500 MB. The help page is the one that counts, and the Play Console shows the real answer at the first upload.

## Outcome and scope

**After this plan:**
1. The voices, the cut-out model and the image check's model come with the app, at half precision. All three work
   right after the install and offline.
2. `audio` and `drawings` read their models through one small reader in `lib/core`, `PinnedPack`.
3. A release build in which a model is missing, damaged or out of date fails `scripts/check_release_bundle.py`, with
   the command that repairs it. An F-Droid build is exempt from "missing".
4. `scripts/check_app_size.py` measures an APK, AAB, IPA or `Runner.app` and fails past the limit. CI runs it on every
   release APK it builds.

**What the family notices**

| Moment | Today | After this plan |
| --- | --- | --- |
| Install on mobile data | the store asks (over 300 MB) | Google Play doesn't ask. Apple's answer is known after the first upload |
| First start, the sample stories | the own voices speak at once, offline | the same |
| First AI scan | the cut-out model is there | the same |
| Export | the picture check is there | the same |
| Little storage on Android | a voice that can't be unpacked is replaced by the system's voice, a cut by the cut without a model | the same, but half the space is needed. All three models are tried again at their next use |
| A broken file | checked by SHA-256, never used | the same |
| App update | the store brings the changes | the same. Changed models are unpacked once more; the old copies are deleted |
| A failed or interrupted download | the store's business | the same: the app itself downloads nothing |

**Acceptance:**
- The size check passes on CI's release APK at 200 MB or less, and on a local iOS release build by its packed estimate.
- No cut-out, picture check or voice test gets worse (the bars of T1).
- `check_release_bundle.py` fails on a bundle without a model, with a damaged one, and with a file no lock names.
- Nothing in the app opens a new connection (the network guard test is unchanged and passes).
- All gates of `CLAUDE.md`, "Build & test".

**Non-goals:** a download inside the app; store asset packs; LaMa; 8-bit models; a smaller sample pack (follow-up F1);
ONNX Runtime for F-Droid (its own task); store uploads.

## Questions for the owner

**Q1. May all models stay in the app, at half size, with no optional download before the beta?** This changes your
answers of 2026-12-19 ("optional download, before the beta") for the cut-out model and the plan to let the stores
deliver the voices. Both were given when 200 MB was Google's hard limit.
- **(a) Yes (recommended).** About 188 MB. Works offline at once, nothing to explain, nothing to fail.
- (b) The cut-out model as a download from our GitHub release, asked for at the first AI scan. About 139 MB. It costs
  an exception from the rule that only `ai_access` connects, a line in the privacy texts, a waiting screen, and about
  as much work again as this plan.
- (c) The stores deliver it. On Android this needs a third Google library beside the two you allowed. Apple hosts packs
  only from iOS 26, and we support iOS 16. F-Droid would need way (b) as well.

**Q2. May the picture check's model be halved too?** You approved it "unchanged" on 2026-12-30, because its published
hit rate belongs to the original file.
- **(a) Yes, if no score moves by more than 0.001 on all our test pictures (recommended).** The first 41 pictures moved
  by at most 0.00013. A picture would have to sit exactly on the threshold to be judged differently.
- (b) No, it stays. The app is then about 198 MB, with no room left under the mark.

**Q3. May the executing session put the smaller files into a new release of our public GitHub repository**
(`half-precision-models-v1`), beside `cut-out-model-v1`? Recommended: **yes**. The build fetches them from there, the
app never does. All licences allow it; their texts go along.

**Q4. LaMa, the better filling of holes, is planned as an optional download before the beta. May it move behind the
beta?**
- **(a) Yes (recommended).** It is the only thing that would force us to build a downloader before the beta. The app
  fills holes without it today.
- (b) No, before the beta and as a download: its plan then builds the download part of the ADR draft below first.
- (c) No, before the beta and simply in the app: about 286 MB, so both stores ask on mobile data.

**And one small request, no decision needed now:** before the merge, listen to six short pairs of lines (original and
half size, two minutes). I expect no audible difference, but your ears decide.

## Repository and architecture

Read at the baseline:
- `lib/core/pinned_assets.dart` (`PinnedAssets`): reads a lock, says whether a pack's files are in the build, opens
  them in place on iOS and copies them once on Android (checked by size and SHA-256).
- Three adapters repeat the same steps around it: `BundledVoicePacks` (`audio/voices/data`), `BundledCutOutModel`
  (`drawings/review/data/model`), `BundledImageCheckModel` (`drawings/image_check/data`). They differ by accident: after
  a failed copy a voice is tried again, the two models aren't until the next app start.
- `scripts/fetch_assets.py` fetches by lock. `.gitignore` keeps the files out of git. `pubspec.yaml` declares the pack
  **folders**, so a leftover file in such a folder ends up in the app unnoticed.
- `scripts/check_release_bundle.py` knows nothing about models. Its flags `--fdroid` and `--without-impressum` mean the
  same thing today.
- CI builds a release APK in `platform.yml`, job `android-release`. iOS release builds exist only on the owner's Mac.

```mermaid
flowchart LR
  REL["GitHub release half-precision-models-v1"]:::new -->|build time only| F["scripts/fetch_assets.py"]
  HF["Hugging Face, GitHub (unchanged files)"] -->|build time only| F
  F --> AS["assets/*/pack/ + lock files"]:::changed
  AS --> APP["release build"]
  APP --> CB["check_release_bundle.py"]:::changed
  APP --> CS["check_app_size.py"]:::new
  subgraph device [In the app]
    V["audio: VoicePacks port"] --> BV["BundledVoicePacks"]:::changed
    M["drawings: FigureModel port"] --> BM["BundledCutOutModel"]:::changed
    I["drawings: picture check port"] --> BI["BundledImageCheckModel"]:::changed
    BV --> P["core: PinnedPack"]:::new
    BM --> P
    BI --> P
    P --> PA["core: PinnedAssets"]
  end
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
```
Green = new, yellow = changed. No module, no dependency between modules and no external system of the app is added, so the
level-1 diagram stays as it is.

### Half precision

- Every 32-bit weight of at least 1 KB is stored with 16 bits and turned back into 32 bits when the model is loaded (a
  `Cast` node per weight). The app computes with 32 bits as before. Memory and speed while a model runs stay the same.
  The LaMa spike did the same on both platforms ([evaluation](../evaluations/inpainting-models.md)).
- **The file names stay.** A new name would leave the old file in every developer's pack folder and in the next build.
  With the same name, `fetch_assets.py` sees another hash and replaces it.
- Each pack's `version` goes from 1 to 2: old copies on Android are deleted, and lines rendered by the old voice files
  aren't reused.

### `PinnedPack` (`lib/core/pinned_pack.dart`)

```dart
/// One pinned pack of files and where its copies go. What the files mean is the owner's business.
final class PinnedPack {
  PinnedPack({
    required PinnedAssets assets,
    required String id,
    required int version,
    required List<String> files,        // what the owner opens
    required String folder,             // below the app support folder, e.g. 'drawings/cut-out-model'
    required String licenceTitle,
    required List<String> licenceFiles, // with credits.txt
    Future<Directory> Function()? storage,
  });

  /// Cheap: nothing is read or copied.
  Future<bool> present();

  /// Paths by file name, or null: not in the build, no space, or damaged. Calls that overlap share one run. A failure is
  /// tried again at the next call; a file that doesn't match its lock is not (remembered for this app run).
  Future<Map<String, String>?> open();

  /// The entry for the licence page, or null when the pack isn't present.
  Future<LicenseEntry?> licence();
}
```
- The storage paths stay exactly as they are (`theater/voice-packs`, `drawings/cut-out-model`,
  `drawings/image-check-model`), so the old versions are found and deleted.
- `PinnedAssets` throws a typed `PinnedFileMismatch` instead of `StateError`, so `PinnedPack` can tell "damaged" from "no
  space".
- The owners' ports don't change. `NeuralVoice`, `EfficientSamFigureModel` and the picture scorer aren't touched.
- It has no state such as "downloading". That comes with the first pack that is downloaded (ADR draft, rule 4).

### The size check (`scripts/check_app_size.py`)

- Input: `.apk`, `.aab`, `.ipa` or a `Runner.app` folder. Output: a table by group (each model pack, samples, other
  assets, native libraries, code, rest) and one download estimate per processor type. Only that type's libraries count.
- iOS prints two sums: everything packed, and the same with the code unpacked (the worst case above). The limit applies
  to the first.
- Limits in `scripts/app_size_limits.json`: `play` and `ios` warn at 190 and fail at 200 (10^6 bytes); `fdroid` only
  reports. **Raising a limit is the owner's decision**, like the size marks. The named next cuts are F1, then the
  cut-out model as the first downloaded pack.
- CI measures the x86_64 APK. Its libraries pack about 4 MB larger than a phone's (30.0 against 26.2), so CI errs on the strict
  side: about 192 MB is expected there, a warning but no failure.

### Alternatives

| Option | Download | Why not (now) |
| --- | --- | --- |
| **A. Everything in the app, half precision** | 188 / 181 | recommended |
| B. Install-time asset packs (Play) | as A | They need no library, but they only move files out of the base part. At 188 of 500 MB there is no reason. They are the answer if the base ever comes near 500 MB |
| C. On-demand packs from the stores | 139 | a Google library outside the two exceptions; Apple-hosted only from iOS 26; two native adapters, and F-Droid needs a third way |
| D. Own download from our GitHub release | 139 | one way for all three builds, but a first connection outside `ai_access`, consent, progress, resume, errors, removal and privacy texts, to save 49 MB |
| E. Only the voice of the phone's language | 144 to 153 | neither store can choose Flutter assets by language without packs; families with two languages would have to download |
| F. 8-bit models | smaller still | the cut-out model lost one of 18 figures (2026-12-19); not measured for the voices, which would need a listening round. Not needed |
| G. Open the models inside the Android APK, no second copy | as A | `flutter_onnxruntime` opens models by path only. Own native code to save storage that this plan already halves |

## Decisions

| Decision | Choice | Why | Source |
| --- | --- | --- | --- |
| Delivery for the beta | everything in the app (A) | it fits; offline at once; no new trust or screens | Q1, pending |
| Shrinking | half precision, per file only if it passes T1's bar | the smallest risk that gets below 200 MB | measured 2027-01-02 |
| A file that misses its bar | that file stays as it is, the others go on | the files are independent | this plan |
| Image check's model | halved if scores move by at most 0.001 | see Q2 | Q2, pending |
| Host for the build | a new release of our repository | same way as `cut-out-model-v1`; less depends on Hugging Face | Q3, pending |
| Home of the reader | `lib/core`, next to `PinnedAssets` | technical, no business rule; `resources` is pure Dart; a module would own nothing | repo, D4 |
| F-Droid | the same files; only "missing" is allowed | the ONNX Runtime question there is open and separate | `TASKS.md` |
| LaMa | not in this plan | not cheap: a new model path in `drawings` and, as a download, all of D | Q4, pending |

## ADR draft

To be written by T7 as `docs/architecture/adr/<next free>-models-come-with-the-app.md`. 0044 is taken on a branch,
so 0045 is expected. Status "accepted" only with the owner's approval of this plan.

> **Title:** Models come with the app, in one kind of pack
>
> **Context.** Voices, the cut-out model and the picture check are files of 11 to 90 MB that the app opens by path. Each
> had its own adapter and its own plan for a later download. Google's base limit is 500 MB (2027-01), Apple's 4 GB. Both
> stores ask on mobile data above 200 MB. The sample stories should speak at the first start, without a network.
>
> **Decision.**
> 1. A model is a **pack**: files pinned by size and SHA-256 in a lock, with their licence texts, read through `PinnedPack`
>    in `lib/core`. Its owner (`audio`, `drawings`) keeps the port, the meaning of the files and the fallback.
> 2. Packs come with the app. Whatever a first start, a first scan or an export needs is never a later download.
> 3. Weights are stored at half precision when the owner's quality test allows it.
> 4. A pack that is optional by nature may become a **downloaded pack**. Its plan asks the owner, and it follows one shape: a
>    second source behind `PinnedPack`; the repository's own GitHub release over HTTPS, the same for all builds; a
>    file is used only after its SHA-256 matches; an interrupted download goes on where it stopped; a parent starts it
>    after seeing its size; on mobile data it asks once more; it can be removed in the settings; without it the
>    fallback works. Nothing about the family, the device or a drawing is sent, but the host sees an IP address, so the
>    privacy texts name it, and the network guard gets one named exception.
> 5. The stores' own on-demand packs are not used.
> 6. The size of every release build is checked against a limit that only the owner raises.
>
> **Consequences.** No first connection outside `ai_access`, no waiting screens, one reader instead of three. Each new
> model costs every family download and storage, so the limit forces a decision each time. Android keeps a second copy
> of the models it uses. Replaces "store downloads come later" in ADR-0021 and "the optional download comes before the
> beta" in ADR-0025; amends ADR-0042 (the model's file is no longer the unchanged export).
>
> **Alternatives.** B to G above.

## Tasks

One branch `feat/app-size`, one pull request. Order: T1, T2, then T3 and T4 and T5 in any order, T6, T7, T8.

### T1 — Make the smaller files and measure them
- `scripts/shrink_models.py` (new; development only, never in CI or the app, like `scripts/quantize_cut_out_model.py`): reads the pinned
  originals, refuses a file whose SHA-256 it doesn't know, writes the half-precision file, prints sizes and SHA-256,
  and compares both files. Two runs give the same bytes.
- Bars, per file. A file that misses its bar stays as it is:
  - **cut-out:** with the app's pipeline (`scripts/cut_out_sam.py --findings`, then `cut_out_quality_eval_test.dart` and `ai_cut_assist_eval_test.dart` in `test/features/drawings/review/`)
    every figure that came out whole still does, and no mask agrees to less than 99 %. The six real photos from the local
    `samples/`, if they are there: 18 of 18 as before, numbers only;
  - **picture check:** the 170 committed pictures of `test/eval/image_check/` (and the local ones, if there): no score moves
    by more than 0.001, none crosses 0.8;
  - **German pronunciation:** the words of the sample stories and of `german_g2p_test.dart`: the same sounds for at least
    99.5 %; each difference is listed and read;
  - **voices:** ten sample lines each, without the random part: lengths differ by at most one frame per sound, signal to
    difference at least 25 dB. Then six pairs (three German, three English) rendered with the same input and settings,
    on a private page for the owner.
- Check: the script's output, copied into the execution notes.
- Stop if: the cut-out model **and** a voice model miss their bars. The app is then above 200 MB, and Q1 has to be asked again.

### T2 — The release, the locks and everything recorded from the models
- After Q3's yes: the release `half-precision-models-v1` with the changed files, their licence texts and notices. Note the
  intent in the execution notes before creating it. It is never changed afterwards.
- `assets/{voices,cut_out,image_check}/*.lock.json`: URL, size and SHA-256 of the changed files; the rest stays. Lock version
  stays 1.
- Licences: each `credits.txt`, `NOTICE-efficientsam` and a notice for the picture check say that the weights were changed to
  16 bits and by whom (Apache-2.0 section 4b, CC BY 4.0 for the English voice).
- `version: 2` for the four packs in the three adapters.
- Record again: `test/fixtures/drawings/photos/model-masks/`, `test/fixtures/drawings/image_check/committed_scores.json`.
- Depends on: T1, Q1 to Q3.
- Check: `python3 scripts/fetch_assets.py && python3 scripts/fetch_assets.py --check`; `flutter test test/features/drawings test/features/audio`.

### T3 — One pack reader
- `lib/core/pinned_pack.dart` as specified; `PinnedFileMismatch` in `pinned_assets.dart`; the three adapters and their
  licence registration use it and lose their copies of the steps.
- Tests: `test/core/pinned_pack_test.dart` (not in the build; copied once; overlapping calls copy once; no space, then
  space; a damaged file is not tried twice; version 1 is deleted; the licence entry); the three adapter tests adapted.
- Check: `flutter test test/core test/features/audio/voices test/features/drawings`; `python3 scripts/check_boundaries.py`.
- Stop if: a port in `domain/` would have to change.

### T4 — A build without a model fails
- `scripts/check_release_bundle.py`: reads the three locks; every pinned file must be in the bundle with its size and SHA-256; a
  file in a pack folder that no lock names (except `credits.txt`) is a finding. The message names
  `python3 scripts/fetch_assets.py`. `--fdroid` turns "missing" into a note; a damaged or unknown file stays a
  finding. `--without-impressum` no longer means the same as `--fdroid`: CI's APK must have its models.
- `scripts/dev_build.py`: runs `fetch_assets.py --check` first. Missing or old files stop a release or profile build and warn
  for `run` in debug; `--without-models` skips it.
- Check: both `--self-test`s, with new cases for missing, damaged, unknown, and F-Droid.

### T5 — The size check
- `scripts/check_app_size.py` with `--store play|ios|fdroid` and `--self-test`; `scripts/app_size_limits.json`.
- `.github/workflows/platform.yml`, job `android-release`: runs it after the bundle check, with the table in the job summary.
  `ci.yml`: its self-test.
- `.github/scripts/classify_changes.sh` and its test: `release=true` also for `assets/*/*.lock.json`, `assets/samples/*`,
  `scripts/fetch_assets.py` and the two new files. Today a change of a model alone doesn't build the release APK.
- Check: the self-tests; the real numbers of CI's APK and of a local `Runner.app` in the execution notes, beside this plan's
  estimates.
- Stop if: the APK is over 200 MB with all files halved. Don't raise the limit; report the table to the owner.

### T6 — On devices
- Local Android emulators and iOS simulators, phone and tablet each: `own_voice_test`, `voice_settings_test`, `cut_out_model_test`,
  `ai_scan_test`, `review_test` and `image_check_test`. Times and peak memory beside the earlier numbers.
- An update on an Android emulator: install `main`, play a sample story, install this branch over it (`adb install -r`).
  The own voice still speaks, `…-v1` folders are gone.
- A local iOS release build (`flutter build ios --release --no-codesign`), then `check_app_size.py` and
  `check_release_bundle.py --without-impressum` on it.
- Check: all pass; results in the PR.
- Stop if: a model doesn't load on one platform, or needs clearly more memory than before.

### T7 — Documentation
- The ADR above, `docs/architecture/adr/index.md`, amendments in ADR-0021, ADR-0025 and ADR-0042.
- `docs/architecture/architecture.md` (§4 "Bundled models", §9, §11: sizes and the check), `docs/modules/audio.md` and
  `docs/modules/drawings.md` (sizes, `PinnedPack`), `fdroid/README.md`.
- `CLAUDE.md`, "Build & test": the new size of the fetched files, the size check, `--without-models`.
- `TASKS.md`: this plan's lines; F1 and F2; the store build line gets `check_app_size.py`. `docs/log.md`.
- `FIRST_DRAFT.md`: the owner's answers to Q1 to Q4.
- Check: the docs validator.

### T8 — Delivery
- All gates, `/code-review` at medium effort, PR, CI green. **The merge waits for the owner's yes to the six pairs.**

## Follow-ups

- **F1:** the sample pictures as lossless WebP: 11.5 MB of PNG become 3.3 MB (measured 2027-01-02; still PNG, only packed
  better: 8.0 MB). With the new sample stories (story plan 11), which rebuild the pack anyway.
- **F2:** the downloaded pack (ADR draft, rule 4) with LaMa as the first one, per Q4.

## Steps only the owner can do

- Listen to the six pairs (T8).
- After the first upload to each store, tell a session the sizes shown: Play Console, "App size", and App Store Connect, the build's
  file sizes. They replace the estimates in the docs. If Apple's figure is above 200 MB, F1 comes first.

## Risks

| Risk | What helps |
| --- | --- |
| The iPhone download stays above 200 MB because Apple encrypts the code | known after the first TestFlight upload; iPhones then ask, nothing breaks; F1 |
| Little room: about 12 MB on Android | the check warns at 190 MB; F1 gives 8 MB back |
| A half-precision file behaves differently on a phone than on a Mac | T6 on both platforms; each file can go back to the original by its lock entry |
| Google's 500 MB is misread | the Play Console says so at the first upload; option B needs no library and is small |
| GitHub is not reachable during a build | as today: CI's cache, else a build that fails visibly |

Going back: the old lock entries and `version: 3`. No family data is involved.

## Verification

- T1's table: quality. T6: real models on real runtimes, both platforms. T5: size. T4: completeness.
- Gates: `CLAUDE.md`, "Build & test". The lock files trigger CI's emulator tests, the changed scripts the release APK.
- Pending after the merge: the real store sizes; the iPhone and the phone of the owner.

## Authority

- Edits to the named paths, adjacent tests, fixtures and docs; local builds and checks.
- With this plan's approval:
  - a throwaway Python environment outside the repository with `onnx`, `onnxruntime`, `numpy`, `opencv-python-headless` and
    `pillow` (development tools, never shipped, deleted afterwards);
  - reading the pinned originals from Hugging Face and GitHub;
  - **one new GitHub release** in `AlSherif/kritzel-theater` (Q3);
  - the branch, commits, pushes, one PR and its merge by the pipeline's rules, after the owner listened.
- Not authorized: a new dependency of the app, a network access of the app, a store library, store uploads, a paid runner,
  raising a limit, money.
- Blocking questions: Q1 to Q4.

## Architecture check

`isaqb-software-architect`, planning mode, on this revision:
- **Owner:** what a model means, its port and its fallback stay with `audio` and `drawings`. `lib/core` gets only what is
  the same for all: pinned files, copies, licence texts.
- **Depth:** `PinnedPack` has three operations and replaces the steps three adapters repeat. It is the one place where a second source can
  be added later. No interface for that source is built now, because nothing would use it.
- **Structure:** no new module, part, dependency or external system. Domain code isn't touched.
- **Driver:** "fits the stores" has a number (200 MB) and a check in the build.

## Review

- Revision 1 (2027-01-02): self-review (stranger test) done; submitted with four questions.
