---
type: Plan
title: "M5 · Single plan · The app fits the stores: half-size models, one pack reader, a size check"
description: "How the own voices, the cut-out model and the image check's model reach the device before the beta. Measured 2027-01-02: the app is an estimated 311 MB (Android) and 305 MB (iPhone) to download, inside both stores' hard limits (Google's base limit is 500 MB now, not 200). Every model stays in the app and nothing is downloaded later; the large model files are stored at half precision, which halves them: about 188 and 181 MB, and about 286 and 279 MB once the better hole filling (LaMa) is in the app, which the owner wants before the beta and which has a plan of its own. Condition of the owner: the results stay as good as now; a file that gets noticeably worse keeps its original, and he compares the voices himself before the merge. One reader (PinnedPack in lib/core) serves every model's owner; a release build without a model fails its check; a size check in CI warns at 300 MB and fails at 330 MB. No store library, no new network access, no new screen; 0 USD."
tags: [plan, app-size, models, voices, cut-out, image-check, delivery, play-store, app-store, f-droid, ci, adr, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-02T02:00:00Z }
contract_version: 3
plan_id: app-size
milestone: M5
batch: single
revision: 2
approval: 'approved by the owner 2027-01-02 with changes ("Okay for now but make sure the results are as good"; "Download size as per updated recommendation"): the results as good as now are a condition, he compares the voices before the merge, and LaMa goes into the app before the beta (own plan)'
mode: detailed
baseline: dcd826ca
---
# M5 · Single plan · The app fits the stores: half-size models, one pack reader, a size check

Ticket: none. `TASKS.md`, M5: the lines "Before the plan that adds the LaMa download, and before the beta", "Store-ready
voice delivery", "Optional download of the cut-out model", "Voice downloads from the stores" and "A release build
without the cut-out model warns or fails". Source of the finding: the "Story writing" review's
[D4](../evaluations/architecture-review-story-writing.md).

Written on Opus, the owner's exception for this plan (2027-01-02). Executes on Opus.

Mode detailed: it changes model files the app depends on, a shared helper of two modules, CI, and two earlier decisions
of the owner.

**Approval:** approved by the owner on 2027-01-02 with changes, which revision 2 works in ("The owner's answers"). No further
approval is needed.

## In short

- **The problem is smaller than we thought.** Google raised the limit for an app's base part: it is 500 MB now, not
  200 MB. Apple's is 4 GB. Today's app fits both.
- **The files get half as large.** The big model files store every number with 32 bits. With 16 bits they compute almost the
  same. The app goes from about 311 to **188 MB** (Android) and from 305 to **181 MB** (iPhone), with everything still in it.
- **The results must stay as good as they are now.** That is the owner's condition. A file that gets noticeably worse
  keeps its original, the others go on. For the voices numbers are not enough: he listens before the merge.
- **LaMa comes into the app too, before the beta**, by its own plan
  ([lama-fill](m5-single-lama-fill.md)). The app is then about **286 MB** and **279 MB**. Both stores ask above 200 MB on
  mobile data, as they would today. The owner accepted that.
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

| The whole app | Today | After this plan | With LaMa (106 MB, about 98 packed) |
| --- | --- | --- | --- |
| Android download, arm64 phone (estimate) | 311 | 188 | 286 |
| iPhone download (estimate) | 305 | 181 | 279 |
| iPhone, installed | about 381 | about 248 | about 354 |
| Android, a second copy of the models in use | up to 287 | up to 155 | up to 261 |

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
  larger than estimated (about 227 MB after this plan, 325 MB with LaMa). Only App Store Connect shows the real figure, after the
  first upload.
- **LaMa's 98 MB packed is an estimate:** its file wasn't packed here; the other half-precision files pack to 92 or 93 %.
- **Per file that keeps its original:** each voice +29, the cut-out model +49, the picture check +10, the German
  pronunciation +6.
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
4. `scripts/check_app_size.py` measures an APK, AAB, IPA or `Runner.app`; it warns and fails at
   marks that leave room for LaMa. CI runs it on every release APK it builds.

**What the family notices**

| Moment | Today | After this plan |
| --- | --- | --- |
| Install on mobile data | the store asks (over 300 MB) | Google Play doesn't ask until LaMa is in; then both stores ask, as today |
| First start, the sample stories | the own voices speak at once, offline | the same |
| First AI scan | the cut-out model is there | the same |
| Export | the picture check is there | the same |
| Little storage on Android | a voice that can't be unpacked is replaced by the system's voice, a cut by the cut without a model | the same, but half the space is needed. All three models are tried again at their next use |
| A broken file | checked by SHA-256, never used | the same |
| App update | the store brings the changes | the same. Changed models are unpacked once more; the old copies are deleted |
| A failed or interrupted download | the store's business | the same: the app itself downloads nothing |

**Acceptance:**
- **The results are as good as now:** every file that ships at half precision met its bar in T1, and the owner heard no
  difference that bothers him in the voices.
- The size check passes on CI's release APK and on a local iOS release build (packed estimate).
- `check_release_bundle.py` fails on a bundle without a model, with a damaged one, and with a file no lock names.
- Nothing in the app opens a new connection (the network guard test is unchanged and passes).
- All gates of `CLAUDE.md`, "Build & test".

**Non-goals:** a download inside the app; store asset packs; LaMa (its own plan, after this one); 8-bit models; a smaller sample pack (follow-up F1);
ONNX Runtime for F-Droid (its own task); store uploads.

## The owner's answers (2027-01-02, verbatim)

To revision 1 and its four questions:
> Okay for now but make sure the results are as good. Also did we aleardy have the lama results planned in? Will it get worse now

And to the updated recommendation that followed (models at half size in the app; as good as now as a condition; LaMa into the app
before the beta at about 286 MB, tried on a slower device first):
> Download size as per updated recommendation

So:
1. **Q1, all models stay in the app at half size, no download: yes.** This replaces his answer of 2026-12-19 ("optional
   download, before the beta") for the cut-out model, and the plan to let the stores deliver the voices.
2. **Q2, the picture check's model too: yes, with the bar** (no score moves by more than 0.001, T1).
3. **Q3, a new release in the public repository for the smaller files: yes.**
4. **Q4, LaMa: into the app before the beta**, not behind it and not as a download. Its own plan,
   [lama-fill](m5-single-lama-fill.md), builds on this one.
5. **The condition:** if cut-outs, the picture check or the voices get noticeably worse, the original files stay. He compares the
   voices himself before the merge.

**Will it get worse?** Nothing of LaMa is lost: it was measured at half precision from the start (106 MB), and that is the
file that goes in. What gets smaller here are the other models, and each is measured against its original first.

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
- Marks in `scripts/app_size_limits.json`: `play` and `ios` **warn at 300 and fail at 330** (10^6 bytes, packed estimate);
  `fdroid` only reports. Why these:
  - with LaMa about 286 is expected on a phone and about 290 in CI, so normal work neither warns nor fails;
  - 300 leaves about 10 MB for new sample stories, and then somebody looks;
  - 330 is a large file nobody decided on, or a model that kept its original. It is far enough below Google's 500 that
    the real size, which only the console knows, can't surprise us;
  - until LaMa is in, the mark is loose by about 100 MB. A wrong model file is caught by the bundle check (T4) anyway.
- **Raising a mark is the owner's decision**, like the size marks of the code. The named next cut is F1.
- CI measures the x86_64 APK. Its libraries pack about 4 MB larger than a phone's (30.0 against 26.2), so CI errs on the strict
  side: about 192 MB is expected there after this plan, 290 MB with LaMa.

### Alternatives

| Option | Download | Why not (now) |
| --- | --- | --- |
| **A. Everything in the app, half precision** | 188 / 181 | chosen |
| B. Install-time asset packs (Play) | as A | They need no library, but they only move files out of the base part. At 188 of 500 MB there is no reason, nor at 286. They are the answer if the base ever comes near 500 MB |
| C. On-demand packs from the stores | 139 | a Google library outside the two exceptions; Apple-hosted only from iOS 26; two native adapters, and F-Droid needs a third way |
| D. Own download from our GitHub release | 139 | one way for all three builds, but a first connection outside `ai_access`, consent, progress, resume, errors, removal and privacy texts, to save 49 MB |
| E. Only the voice of the phone's language | 144 to 153 | neither store can choose Flutter assets by language without packs; families with two languages would have to download |
| F. 8-bit models | smaller still | the cut-out model lost one of 18 figures (2026-12-19); not measured for the voices, which would need a listening round. Not needed |
| G. Open the models inside the Android APK, no second copy | as A | `flutter_onnxruntime` opens models by path only. Own native code to save storage that this plan already halves |

## Decisions

| Decision | Choice | Why | Source |
| --- | --- | --- | --- |
| Delivery for the beta | everything in the app (A) | it fits; offline at once; no new trust or screens | owner, 2027-01-02 |
| Shrinking | half precision, per file only if it passes T1's bar | the results must stay as good as now | owner, 2027-01-02 |
| The voices | the owner compares six pairs before the merge; one he finds worse keeps its original file | a number doesn't say how a voice sounds | owner, 2027-01-02 |
| The marks | warn at 300, fail at 330 | fit an app with LaMa, far below 500 | this plan |
| A file that misses its bar | that file stays as it is, the others go on | the files are independent | this plan |
| Image check's model | halved if scores move by at most 0.001 | see Q2 | owner, 2027-01-02 |
| Host for the build | a new release of our repository | same way as `cut-out-model-v1`; less depends on Hugging Face | owner, 2027-01-02 |
| Home of the reader | `lib/core`, next to `PinnedAssets` | technical, no business rule; `resources` is pure Dart; a module would own nothing | repo, D4 |
| F-Droid | the same files; only "missing" is allowed | the ONNX Runtime question there is open and separate | `TASKS.md` |
| LaMa | into the app before the beta, by its own plan after this one | the better hole filling; a downloader isn't needed for it | owner, 2027-01-02 |

## ADR draft

To be written by T7 as `docs/architecture/adr/<next free>-models-come-with-the-app.md`. 0044 is taken on a branch,
so 0045 is expected. Status: accepted with the owner's approval of 2027-01-02.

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
> 4. Nothing is downloaded by the app, LaMa included (owner, 2027-01-02). A pack that should be downloaded later needs the
>    owner's yes and an amendment of this ADR, because it would be the first connection outside `ai_access`: a second
>    source behind `PinnedPack`, one host for all builds, used only after its SHA-256 matches, resumed, started by a
>    parent who sees its size, removable, named in the privacy texts.
> 5. The stores' own on-demand packs are not used.
> 6. The size of every release build is checked against marks that only the owner raises.
>
> **Consequences.** No first connection outside `ai_access`, no waiting screens, one reader instead of three. Each new
> model costs every family download and storage, so the marks force a decision each time. Above
> 200 MB both stores ask on mobile data; the owner accepted that. Android keeps a second copy of the models it uses. Replaces "store downloads come later" in ADR-0021 and "the optional download comes before the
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
    difference at least 25 dB. **Then the owner listens:** six pairs (three German, three English), the same line with the
    same settings and the same random part, as audio files he can play, in a local folder and on a private page (the
    lines are the sample stories'). Which of the two is the smaller file is said only after he answered.
- Check: the script's output, copied into the execution notes.
- A file that misses its bar is not a reason to stop: its original stays, and the PR says so with the numbers.
- Stop if: the originals that stay, together with LaMa's 98 MB, would pass the fail mark of 330 MB (e.g. both voices). Then
  the owner chooses between the mark and the file.

### T2 — The release, the locks and everything recorded from the models
- The release `half-precision-models-v1` with the changed files, their licence texts and notices. Note the
  intent in the execution notes before creating it. It is never changed afterwards.
- `assets/{voices,cut_out,image_check}/*.lock.json`: URL, size and SHA-256 of the changed files; the rest stays. Lock version
  stays 1.
- Licences: each `credits.txt`, `NOTICE-efficientsam` and a notice for the picture check say that the weights were changed to
  16 bits and by whom (Apache-2.0 section 4b, CC BY 4.0 for the English voice).
- `version: 2` for the four packs in the three adapters.
- Record again: `test/fixtures/drawings/photos/model-masks/`, `test/fixtures/drawings/image_check/committed_scores.json`.
- Depends on: T1.
- If the owner prefers an original voice after listening, its lock entry and `credits.txt` go back. Nothing else changes.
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
- Stop if: the APK is over 230 MB with all files halved (then LaMa doesn't fit under the mark). Don't raise a mark;
  report the table to the owner.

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
- `TASKS.md`: this plan's lines; F1; the store build line gets `check_app_size.py`. `docs/log.md`.
- `FIRST_DRAFT.md`: the result of the owner's listening. His answers of 2027-01-02 are recorded.
- Check: the docs validator.

### T8 — Delivery
- All gates, `/code-review` at medium effort, PR, CI green. **The merge waits until the owner has compared the six
  pairs.**

## Follow-ups

- **F1:** the sample pictures as lossless WebP: 11.5 MB of PNG become 3.3 MB (measured 2027-01-02; still PNG, only packed
  better: 8.0 MB). With the new sample stories (story plan 11), which rebuild the pack anyway.
- **LaMa in the app:** plan [lama-fill](m5-single-lama-fill.md), right after this one.

## Steps only the owner can do

- Listen to the six pairs (T8).
- After the first upload to each store, tell a session the sizes shown: Play Console, "App size", and App Store Connect, the build's
  file sizes. They replace the estimates in the docs.

## Risks

| Risk | What helps |
| --- | --- |
| A model gets worse in a way the numbers miss | the owner's ears for the voices; the eval's pictures beside each other for the cut-outs; each file can go back alone |
| The real store size differs from the estimate (Apple encrypts the code: up to 46 MB more) | known after the first upload; far below both hard limits either way |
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
  - **one new GitHub release** in `AlSherif/kritzel-theater` (the owner's yes of 2027-01-02);
  - the branch, commits, pushes, one PR and its merge by the pipeline's rules, after the owner listened.
- Not authorized: a new dependency of the app, a network access of the app, a store library, store uploads, a paid runner,
  raising a mark, money.
- Blocking questions: none.

## Architecture check

`isaqb-software-architect`, planning mode, on this revision:
- **Owner:** what a model means, its port and its fallback stay with `audio` and `drawings`. `lib/core` gets only what is
  the same for all: pinned files, copies, licence texts.
- **Depth:** `PinnedPack` has three operations and replaces the steps three adapters repeat. It is the one place where a second source can
  be added later. No interface for that source is built now, because nothing would use it.
- **Structure:** no new module, part, dependency or external system. Domain code isn't touched.
- **Driver:** "fits the stores" has numbers (300 and 330 MB, hard limit 500) and a check in the build.

## Review

- Revision 1 (2027-01-02): self-review (stranger test) done; submitted with four questions.
- Revision 2 (2027-01-02): the owner's answers worked in, approved with them: as good as now as a condition, his ears for the voices,
  LaMa into the app by its own plan, marks at 300 and 330 MB instead of 190 and 200. Baseline moved to `dcd826ca`: PR #321
  changed only the theater's effects, no path named here.

## Execution notes (nonbinding)

- 2027-01-02, branch `feat/app-size` from `772b63e2` (both plans travel in its PR). No file had changes of anyone else. The
  worktree had no compiled OpenCV and no native build was allowed yet; the compiled one of another worktree was copied
  (same lock file, same settings), so the tests ran without a build.
- **T1 measured** (Mac, onnx 1.24.0, onnxruntime 1.32.0; two runs of `make` give the same bytes):

  | File | Bytes before → after | Bar | Result |
  | --- | --- | --- | --- |
  | cut-out model, encoder and decoder | 89,558,337 → 44,873,005; 16,565,728 → 8,468,170 | same figures whole; masks at least 99 % | met: made-up set 30 of 73 before and after, 157 masks, lowest 99.85 %, 84 identical; `ai_cut_assist_eval_test` the same table; real set 18 of 18 before and after, 43 masks, none below 99 % |
  | picture check | 22,450,633 → 11,290,100 | no score moves by more than 0.001, none crosses 0.8 | met: 170 committed pictures, at most 0.00062, none crosses; 12 real ones at most 0.00004 |
  | German pronunciation | 12,364,141 → 6,188,566 | 99.5 % the same | met: 537 of 537 words |
  | German voice | 63,221,984 → 32,003,445 | ten lines: one frame per sound, at least 25 dB | met: first ten lines 38 dB or more; **all 128 lines:** 27 dB or more, 8 lines one frame (12 ms) longer or shorter |
  | English voice | 63,221,984 → 32,003,445 | the same | met on the first ten lines (27 dB or more, one line one frame shorter); **of all 142 lines 4 are below 25 dB** (15.9 to 23.9), 6 one frame shorter |

  Packed (zlib) the files save 123.7 MB, as planned.
- The four English lines: in each, one sound starts one frame (12 ms) earlier or later and the next one makes up for it, so the two recordings don't lie
  exactly on each other for a moment. Keeping the part of the model that decides the lengths at 32 bits (1.1 MB more per
  voice) didn't change these four, so it wasn't done. The owner's ears decide.
- With the voices' own random part (as the app speaks): median 48.6 dB (German) and 38.2 dB (English); one German and three
  English lines below 25 dB (lowest 11.1 and 16.9), 14 lines per language one frame longer or shorter.
- Decision: the owner's six pairs hold, per language, the line with the lowest number, one of another length and a typical one. ONNX
  Runtime seeds a random node by its place in the graph, and the small file has more nodes; `render-pair` therefore gives the random nodes
  fixed seeds, else the pairs would differ by chance.
- Decision: the comparison of the voices runs the app's own text pipeline, so a local, skipped-in-CI test
  (`test/eval/shrink_models/shrink_models_eval_test.dart`) belongs to the script.
- The release `half-precision-models-v1` is put together locally and not created; the coordinator creates it. Next: T2.
- T2 (2027-01-02): release `half-precision-models-v1` made by the coordinator (14 files, hashes compared); `fetch_assets.py`
  fetched the 7 changed files, 23 pinned files verified. Locks, credits and the packs' `version: 2` changed; masks
  (157) and the picture check's 170 scores (167 moved, none across the threshold) recorded again from the shipped files. `test/features/drawings`, `test/features/audio` and the
  two eval folders: 1873 passed; 4 failed on the old folder name, the old URL form and the word "unchanged", adapted, pass.
  Deviation: `test/eval/image_check/image_check_models.json` names the shipped file too, so the recorded scores stay tied to
  the model in the app (`image_check_pack_test.dart`).
- T3 (2027-01-02): `PinnedPack` and `PinnedFileMismatch` built, the three adapters use them; no `domain/` port changed. The
  cut-out model's adapter had no test and got one. Changed behaviour, as planned: after a full storage the cut-out and the picture check's
  model are tried again at the next call (before: once per app run). `test/core`, the voices and `test/features/drawings`:
  1767 passed, 1 skipped; boundary check 0 violations.
- T4 (2027-01-02): `check_release_bundle.py` checks the 23 pinned files and the three locks; `dev_build.py` checks the files before a
  build and has a `--self-test` of its own now (it had none), run in CI with T5. Both self-tests pass. Decision: the locks themselves
  count as pinned, because the app reads them. Tried on the `Runner.app` of 2026-12-25: each old or missing file is named.
- T5 (2027-01-02): `check_app_size.py` and its marks, in `android-release` (table in the job summary) and with its self-test in `ci.yml`;
  `classify_changes.sh` builds the release APK for locks, samples, `fetch_assets.py`, the check and its marks. All self-tests pass. Tried on
  existing builds with the old models: `Runner.app` of 2026-12-25 281.0 MB packed (this plan's number), 327 with the code
  unpacked; the lab's profile APK of 2026-12-28 293.4 (arm64), 297.2 (x86_64). Open: CI's APK and a new `Runner.app`
  (need builds: T6, T8).
- Merged `origin/main` at 258db57f (own lines, #334), no conflict, packages unchanged. On the merge commit 507b8d40: the full `flutter test` run
  6788 passed, 422 skipped; analyze, format, boundaries (0 violations), SPDX, licences and the docs validator fine. T6 waits for
  the coordinator's go (no native build or emulator yet).
- T7 (2027-01-02), before T6 by the coordinator's order: ADR-0045 written, ADR-0021, 0025 and 0042 amended, architecture, module pages,
  `fdroid/README.md`, `TASKS.md` and the log updated; docs validator conformant (5 known warnings). Left: `CLAUDE.md`'s "Build & test" lines, handed
  to the coordinator as a patch, because an agent doesn't change that file on another agent's word; `FIRST_DRAFT.md`, once the owner has listened.
- T6, iOS size (2027-01-02): unsigned release `Runner.app` of 23bc59bd: 250.3 MB installed, **182.1 MB packed** (before: 305, the plan's
  estimate: 181), 230 with the code unpacked. Models 138.3 of it. `check_release_bundle.py --without-impressum` passes, all pinned files as
  locked. Build 7.5 min at a load of 15 to 23.
- T6, Android size (2027-01-02): release APK, arm64, `play`: **184.8 MB packed** (the plan's estimate: 188); `main` (258db57f) built the
  same way with the old models: 308.5 (estimate: 311). Models 138.3 instead of 262.0. The APK files: 282.3 and 405.9 MB (libraries unpacked).
  `check_release_bundle.py --without-impressum` passes. The size is well below the stop mark of 230.
- T6, update on a phone emulator (API 34, release APKs, 2027-01-02): `main` played the sample show with the old voice; this branch installed
  over it (`adb install -r`), sample show again: 18 new lines from the new voice, no crash, only `…-v2` left (50.7 instead of
  81.2 MB). First new line 2.6 s after the tap with the copy (2.1 before), peak memory 531 MB (542 before), at a load of 13 to 21. Found: the old copy is
  deleted when the own voice first speaks after the update, not at the update itself; as designed since ADR-0021.
- `/code-review` (medium, 2027-01-02): one finding, confirmed and fixed: the old copies were deleted only after the new ones were written, so
  a full Android device could keep 287 MB of dead files and lose the models; they are deleted first now (`pinned_assets.dart`, with a test).
  Nothing left unfixed.
- T6, Android emulators (API 34, debug, phone and tablet, commit b56a1707, 2027-01-02): `own_voice_test`, `voice_settings_test`, `cut_out_model_test`,
  `ai_scan_test`, `review_test` and `image_check_test` pass on both at the first try. Phoneme error 0.0 to 0.7 % as before; cut-out model 11 of 18,
  as before, peak memory 1,627 and 1,593 MB; picture check 99 pictures, highest score 0.229, 0.26 to 0.29 s each; voices load in 0.7 to 1.4 s,
  real-time factor 0.08 to 0.14 at a Mac load of 20 to 34 (0.05 to 0.07 on 2026-12-19, load not noted).
- T6, iOS simulators (iOS 27.2, debug, iPhone 18 Pro and iPad Pro 13", with the review's fix, 2027-01-02): the same six files pass on both at the
  first try. Voices load in 0.6 to 0.8 s, real-time factor 0.05 to 0.06, as on 2026-12-19; cut-out model 11 of 18, as on Android; picture check
  0.06 to 0.08 s each, highest score 0.229; Mac load 5 to 37.
- T6, memory: the cut-out's peak on the iPad was 1,807 MB against 1,660 in December, so the same app was run with the old and the new
  files in turn: old 1,753 and 1,777 MB, new 1,784 and 1,824 MB, loading times alike. The new files take about 2 % more; the rest of the
  rise isn't theirs. Not the stop case ("clearly more memory").
- T6 done; the emulators, simulators and build outputs made for it are deleted. Not run: the update test again after the review's fix (the order
  of deleting and copying is covered by unit tests), and a real phone.
- T8, local gates (2027-01-02): `origin/main` merged again at cfecb2b5 (the part `translation`; one conflict in `docs/log.md`, both sides kept). On the
  merge commit aa0e03a7: the full `flutter test` run 6792 passed, 422 skipped; analyze, format, boundaries (0 violations, no size mark past), SPDX, licences,
  self-tests, website and store texts, docs validator fine. Afterwards only documentation changed. The coordinator pushes and opens the pull request;
  open: CI, the size of CI's APK, `CLAUDE.md`'s lines, and the owner's answer on the voices, on which the merge waits.
- The owner's answer on the voices (2027-01-02, six pairs heard blind): "voices. both are fine. B seams to be a tiny bit more clear sometimes but i can't really tell." B was the
  half precision file in four of the six pairs, so no voice is noticeably worse and none goes back to its original file. `origin/main` merged again
  (#341 and #342; one conflict in `docs/log.md`, both sides kept). Remote intent: push, CI, then merge PR #338.
- Done: merged as PR #338 (`ab8fc875`), 2027-01-02. Not to be resumed.
