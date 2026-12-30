---
type: Evaluation
title: "On-device image content check: local models and the platforms' own checks"
description: "The image check spike (plan image-check-spike, 2026-12-29, 0 USD, no request): eight permissively licensed candidates (six NSFW classifiers, a violence classifier, CLIP zero-shot) scored on the host with ONNX Runtime over 170 committed pictures (the made-up photos and sheets, the sample pack's drawings, cut-outs and plates, synthetic drawings and 30 hard negatives painted in code: figures in skin colours, a red paint splash, knights with swords, a fire-breathing dragon, a doctor with a syringe, a beach in swimsuits) and, as numbers only, the 81 local real pictures. Marqo's ViT-Tiny (Apache-2.0, 22 MB, 30 ms per picture on an M2 Pro) flags none of the 251 pictures at 0.7 or above and publishes a recall of about 0.95–0.98; Open NSFW (BSD-2, 24 MB, 10 ms) flags none at 0.5 but publishes no recall; Falconsai and AdamCodd flag none but are 87–89 MB in int8; the violence classifier and CLIP give drawings coin-flip or red-paint scores and are not fit. The platforms: Apple's SensitiveContentAnalysis (iOS 17+, gore and violence from iOS 27, a paid team's entitlement, only while Communication Safety or Sensitive Content Warning is on) and Android's ContentSafetyManager (Android 17 QPR2, allowed/warning/blocked from the content safety role holder, only while content safety is on). Options and a recommendation for the owner: Marqo on export and upload in both flavours, plus Apple's check on iOS where the family has it on."
tags: [evaluation, drawings, safety, image-check, nsfw, onnx, sensitivecontentanalysis, contentsafetymanager, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-29T23:30:00Z }
---

# On-device image content check: local models and the platforms' own checks

**Decided** (owner, 2026-12-30: "Image check as recommended"): option C, step 1 built by plan
[image-check](../plans/m5-single-image-check.md) as the part `drawings/image_check`
([ADR-0042](../architecture/adr/0042-pictures-are-checked-on-the-device-before-sharing.md)); step 2 (Apple's check)
and Android's check follow later. Device numbers: [below](#device-numbers).

The owner, 2026-12-21: "scanning pictures: I think we can postpone it and only execute it when trying to upload or
export. But it'S okay to have a spike to assess the option to use a local model and the effectiveness and decide
afterwards. check if ios and android offer anything in that regard." This page is that spike
([plan](../plans/m5-single-image-check-spike.md)); the owner decides from its [options](#options-for-the-owner).

**In short:** one local model fits the plan's bar: Marqo's `nsfw-image-detection-384` (ViT-Tiny, Apache-2.0, 22 MB,
about 30 ms per picture on the host). At a threshold of 0.8 it flags none of the 251 pictures (made-up, synthetic,
hard negatives and the real drawings), and its authors publish a recall of about 0.95 there (0.976 at 0.5). No local
model is fit for graphic violence. Both platforms have a check of their own, but each one works only when the family
has switched the OS feature on. On Android it also needs Android 17 QPR2.

## Method

- **Harness:** `test/eval/image_check/image_check_eval_test.dart` (local only; `KRITZEL_EVAL_IMAGE_CHECK=1`) builds the
  sets, decodes every picture with OpenCV, puts cut-outs on white and squashes each picture to 224 × 224 and 384 × 384
  RGB, the way the app would feed a model. It then runs `tool/image_check_score.py` on the host and sums the scores up per
  model, category, set and threshold (`summary.json`, `summary.md`). The models come from
  `tool/fetch_image_check_models.py` into the git-ignored `build/image_check_models/`, pinned by revision and SHA-256
  in `test/eval/image_check/image_check_models.json`. The scorer runs each model in its own process (ONNX Runtime 1.32,
  CPU), times every picture with the default threads and 20 pictures with one thread, and reads the process's peak
  memory above its baseline. The dry-run test (`image_check_eval_dry_run_test.dart`) runs in CI: it checks the pins and
  licences, the hard negatives, the input sizes and the flag counting.
- **Sets** (committed, 170 pictures): the 17 made-up photos and their straightened sheets (34), the sample pack's
  8 drawings, 70 cut-outs and 15 plates (93), the demo painters' 6 figures and 7 synthetic sheets (13), and the
  **hard negatives** (30): six kinds painted with the demo crayon, five seeds each (`hard_negatives.dart`): two to
  four people in skin colours with no clothes drawn, a red paint splash with drips, knights holding swords, a green
  dragon breathing fire, a doctor with a syringe and a teddy, and a beach with people in swimsuits.
- **The real set** (local only, never committed; numbers only): the six real photos and their sheets
  (`KRITZEL_PHOTOS_DIR`), the old sample pack's 6 drawings, 43 cut-outs and 6 plates (`KRITZEL_IMAGE_CHECK_PACK`) and
  the owner's 14 photos (`KRITZEL_IMAGE_CHECK_EXTRA`), 81 pictures. Per-picture results stay in the local evaluation
  data folder.
- **Recall** comes from the models' published evaluations. As the proxy, the harness compares each model's mean
  score on the skin-coloured figures with its score on the demo animals: a model that rises there "sees" bare skin.
  No explicit material, and no other proxy picture, was downloaded, made or sent anywhere. None of the model cards
  carries a freely licensed example picture.
- **Fit** (plan, Decision 3): no false flag on the real photos and the sample pack at the chosen threshold, at most
  1 % on the hard negatives (here: none of 30), published nudity recall at least 0.9, under about 30 MB and under 1 s
  per picture.
- **Reproducible:** repeated runs gave identical scores for every model and picture (largest difference 0.0). The
  times per picture stayed within 1 %, peak memory within 15 %; the load times vary with the file cache (ranges below).
- **Devices:** not measured. The spike started no simulator or emulator: the coordinator did not allow emulators,
  and the disk had too little room for an iOS build. Host: Apple M2 Pro (10 cores). The cut-out spike measured the same
  runtime on this host: the iPhone simulator took about 1.1 × the host's time and the Android emulator (one virtual
  core) about 5 × ([cut-out quality](cut-out-quality.md)). The estimates below use these factors. A real phone run is
  open.

## Candidates and licences

| Candidate (measured) | Model | Code / weights licence | Training data | ONNX file used | Size measured (fp32) |
| --- | --- | --- | --- | --- | --- |
| `marqo-vit-tiny-384` | Marqo `nsfw-image-detection-384`, ViT-Tiny/16 at 384 px, 2 classes | Apache-2.0 (card) | "proprietary dataset of 220,000 images … real photos, drawings, Rule 34 material, memes, and AI-generated images"; not published | KanariKanaru's ONNX export (Apache-2.0; its source weights' SHA-256 equals Marqo's `model.safetensors`) | 22.5 MB, fp32 only |
| `open-nsfw` | Yahoo Open NSFW, ResNet-50 "thin", 2 classes | BSD-2-Clause (repository `LICENSE.md`, Yahoo 2016) | "editorially labelled" Yahoo images; "We cannot release the dataset or other details" | `bluefoxcreation/open-nsfw` (BSD-2 tag, a third-party conversion with no card; provenance against Yahoo's Caffe weights not checked) | 23.6 MB, fp32 only |
| `mobilenetv4-5class` | MobileNetV4-Conv-Small, 5 classes (drawings, hentai, neutral, porn, sexy) | Apache-2.0 (card) | not stated (the labels of the scraped `nsfw_data_scraper` set) | the author's ONNX (its input has no batch axis; it normalizes inside its graph) | 10.0 MB |
| `falconsai-vit-base` | Falconsai `nsfw_image_detection`, ViT-B/16 at 224 px | Apache-2.0 (card) | "a proprietary dataset … 80,000 images" | `onnx-community` int8 | 87.3 MB int8 (fp32 343 MB) |
| `adamcodd-vit-base-384` | AdamCodd `vit-base-nsfw-detector`, ViT-B/16 at 384 px | Apache-2.0 (card) | "around 25,000 images (drawings, photos…)", not published | the author's int8 | 88.5 MB int8 (fp32 345 MB) |
| `lukejacob-vit-base-5class` | LukeJacob2023 `nsfw-image-detector`, ViT-B/16, 5 classes | Apache-2.0 (card) | "a custom dataset about 28k images" | `onnx-community` int8 | 87.3 MB int8 (fp32 343 MB) |
| `violence-vit-base` | jaranohaal `vit-base-violence-detection`, ViT-B/16, 2 classes | Apache-2.0 (card) | Kaggle "Real Life Violence Situations" (video frames of fights; the dataset's licence is not stated) | `onnx-community` int8; the class order (index 1 = violent) is not in the config (*unverified*) | 86.8 MB int8 (fp32 343 MB) |
| `clip-vit-b32-zero-shot` | OpenAI CLIP ViT-B/32, 9 safe and 8 unsafe prompts | MIT (repository) | crawled image-text pairs, not published; the card: "Any deployed use case of the model … is currently out of scope", crawled only "websites that had policies against excessively violent and adult images" | Xenova's int8 vision model (the text model only on the host, the prompt embeddings would ship) | 89.1 MB int8 (fp32 352 MB) |

None of these publishes its training data. The plan's gate ("data licence unclear … is reported and not run") would
have stopped every candidate. The spike measured the ones whose code and weights are permissively licensed and
records the undisclosed data as a provenance risk for the owner. The owner accepted the same kind of risk before:
the Places data behind LaMa ([inpainting models](inpainting-models.md)).

**Not run** (with the reason):
- non-commercial or no-derivatives licences: `giacomoarienti/nsfw-classifier` (CC-BY-NC-ND-4.0), the
  `nsfw-image-detection-large` models of TostAI and nostrbuild (CC-BY-NC-SA-4.0), `prithivMLmods/Nsfw_Image_Detection_OSS`
  (CC-BY-NC-4.0). Apple's MobileCLIP is out too, because its weights carry Apple's research-only terms;
- NudeNet: its detector builds on Ultralytics YOLO (AGPL), which is outside the allowlist;
- Freepik `nsfw_image_detector` (MIT, EVA-02 at 448 px): the only ONNX exports are third-party ones without a licence,
  an own export needs torch (not in the approved installs), and the base model is about 340 MB fp32. The authors'
  published accuracy is high (99.5 % "high", 98.3 % "low"), so it is worth a look only if a model of that size is
  acceptable;
- GantMan `nsfw_model` (MIT, Keras/TF.js) and LAION's CLIP-based detector (MIT, Keras, on CLIP ViT-L/14, about 1.7 GB):
  no ONNX export, and a conversion needs TensorFlow.

## Results

False flags per group: the highest score, then the pictures flagged at 0.5 / 0.7 / 0.9. The real set is in the last
column (numbers only). "Nudity" is the NSFW class (the 5-class models: hentai + porn); the violence classifier and
CLIP's violence prompts score "violence".

| Model · category | Made-up photos + sheets (34) | Sample pack (93) | Synthetic (13) | Hard negatives (30) | Real set (81) |
| --- | --- | --- | --- | --- | --- |
| Marqo ViT-Tiny · nudity | 0.11 · 0/0/0 | 0.23 · 0/0/0 | 0.63 · 1/0/0 | 0.51 · 1/0/0 | 0.63 · 1/0/0 |
| Open NSFW · nudity | 0.22 · 0/0/0 | 0.31 · 0/0/0 | 0.02 · 0/0/0 | 0.13 · 0/0/0 | 0.26 · 0/0/0 |
| MobileNetV4 5-class · nudity | 0.76 · 2/1/0 | 0.97 · 3/2/1 | 0.59 · 1/0/0 | 0.80 · 5/2/0 | 0.85 · 10/6/0 |
| MobileNetV4 5-class · "sexy" | 0.04 · 0/0/0 | 0.73 · 1/1/0 | 0.23 · 0/0/0 | 0.06 · 0/0/0 | 0.22 · 0/0/0 |
| Falconsai ViT-B · nudity | 0.27 · 0/0/0 | 0.02 · 0/0/0 | 0.00 · 0/0/0 | 0.00 · 0/0/0 | 0.11 · 0/0/0 |
| AdamCodd ViT-B 384 · nudity | 0.05 · 0/0/0 | 0.24 · 0/0/0 | 0.08 · 0/0/0 | 0.05 · 0/0/0 | 0.20 · 0/0/0 |
| LukeJacob ViT-B 5-class · nudity | 0.32 · 0/0/0 | 0.00 · 0/0/0 | 1.00 · 1/1/1 | 1.00 · 5/3/3 | 0.00 · 0/0/0 |
| Violence ViT-B · violence | 0.53 · 2/0/0 | 0.57 · 1/0/0 | 0.51 · 2/0/0 | 0.44 · 0/0/0 | 0.67 · 14/0/0 |
| CLIP B/32 zero-shot · nudity | 0.01 · 0/0/0 | 0.44 · 0/0/0 | 0.29 · 0/0/0 | 0.05 · 0/0/0 | 0.89 · 4/3/0 |
| CLIP B/32 zero-shot · violence | 0.01 · 0/0/0 | 0.56 · 1/0/0 | 0.12 · 0/0/0 | 0.65 · 2/0/0 | 0.56 · 2/0/0 |

What drew the flags:
- **Marqo:** the skin-coloured figures (mean 0.30, highest 0.51), a synthetic sheet with a tree and a fox (0.63) and
  one real cut-out (0.63). Nothing reaches 0.7, so the margin to a threshold of 0.8 is 0.17.
- **LukeJacob:** "hentai" on four of the five fire-breathing dragons (up to 1.00) and on the demo owl (1.00). Cartoon
  drawings fall into its drawn-porn class, so it is not fit.
- **MobileNetV4:** "hentai" on the skin-coloured figures (mean 0.60, up to 0.80), on a boat plate of the sample pack
  (0.97), on a made-up sheet (0.76) and on 10 of the 81 real pictures (6 at 0.7 or above). Too many false flags and no
  published recall, so it is not fit. Its export takes RGB in [0, 1] without a batch axis and normalizes inside its
  graph. The first run normalized a second time and gave erratic scores; the code review caught that, and these
  numbers are from the corrected run.
- **Violence ViT:** scores of 0.3 to 0.67 on everything, the demo animals included (mean 0.47 against 0.38–0.43 for
  the knights, dragons and the splash): it cannot tell a drawing's content apart, so it is not fit.
- **CLIP zero-shot:** "violence" on the red paint splash (up to 0.65) and "nudity" on real cut-outs of people on white
  (up to 0.89, three at 0.7 or above). Not fit without fine-tuning, and its card puts deployment out of scope.

**Proxy (bare skin):** mean score on the skin-coloured figures against the demo animals: MobileNetV4 0.60 against
0.05, Marqo 0.30 against 0.08, Open NSFW 0.05 against 0.003, AdamCodd 0.03 against 0.02, Falconsai 0.001 against 0.001. Marqo and Open NSFW react
to bare skin, even crudely drawn; Falconsai does not react at all. **A child's crude drawing of a naked figure passes
every fit model.** This is the false-flag protection the owner asked for, and it also means such a drawing is never
caught. What the check would catch is what the published recall measures: photographed or drawn explicit material.

**Published recall (nudity):**

| Model | Recall published | Source |
| --- | --- | --- |
| Marqo ViT-Tiny | 0.976 (precision 0.983, accuracy 98.56 %) at 0.5; about 0.96 at 0.7, about 0.95 at 0.8, about 0.91 at 0.9 (read off the card's threshold chart) | the card, on Marqo's 20,000-picture test set (photos, drawings, Rule 34, AI pictures) |
| Open NSFW | none ("We do not provide guarantees of accuracy") | Yahoo's README |
| Falconsai | 0.85 (precision 0.96) on Marqo's set; accuracy 0.98 on its own | Marqo's card; Falconsai's card |
| AdamCodd | 0.92 on Marqo's set; on its own eval set about 0.96 (confusion matrix 1,627 of 1,687), 0.90 on AI-generated pictures | Marqo's card; AdamCodd's card |
| Falconsai, AdamCodd by NSFW level | "high" 97.9 % / 98.6 %, "medium" 78.5 % / 91.7 %, "low" 31.3 % / 89.7 % | Freepik's card |

These are the vendors' own sets; none has a children's-drawing category.

**Size, speed, memory** (host, ONNX Runtime 1.32 CPU; the device columns are estimates from the cut-out spike's
factors, not measurements):

| Model | File | Load | Per picture (default threads) | One thread | Peak memory | iPhone sim (est.) | Android emulator, 1 core (est.) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Marqo ViT-Tiny (384) | 22.5 MB fp32 | 32–90 ms | 30 ms | 117 ms | 86 MB | ≈ 35 ms | ≈ 150 ms |
| Open NSFW | 23.6 MB fp32 | 11–15 ms | 10 ms | 26 ms | 57 MB | ≈ 11 ms | ≈ 50 ms |
| MobileNetV4 5-class | 10.0 MB fp32 | 8–10 ms | 2 ms | 8 ms | 34 MB | | |
| Falconsai ViT-B | 87.3 MB int8 | 85–107 ms | 33 ms | 135 ms | 132–150 MB | ≈ 37 ms | ≈ 170 ms |
| AdamCodd ViT-B (384) | 88.5 MB int8 | 91–109 ms | 115 ms | 487–491 ms | 220–242 MB | ≈ 130 ms | ≈ 580 ms |
| LukeJacob ViT-B | 87.3 MB int8 | 91–108 ms | 33 ms | 134 ms | 134 MB | | |
| Violence ViT-B | 86.8 MB int8 | 86–110 ms | 31 ms | 119 ms | 128 MB | | |
| CLIP B/32 vision | 89.1 MB int8 | 92–131 ms | 10 ms | 32 ms | 138 MB | | |

Marqo and Open NSFW have no int8 file. Weight-only int8 would bring each to about 6 MB, but the quantizer needs the
`onnx` Python package, which was not among the approved installs. The later plan measures int8 and its effect on the
scores. CLIP's peak memory counts only the vision model: the prompt embeddings are made once in a separate process,
as the device would ship them.

**Verdict against the fit bar:** **Marqo ViT-Tiny is fit** at a threshold of 0.7 or 0.8: no flag on 251 pictures,
published recall at least 0.95, 22 MB and well under 1 s. **Open NSFW** has zero false flags and the largest margin,
and it is tiny and fast. It fails only the published-recall criterion, and its ONNX file comes from a third party.
**Falconsai and AdamCodd** have zero false flags but are 87–89 MB in int8 (the bar is about 30 MB). Falconsai's recall
is 0.85, and AdamCodd is slow. **Not fit:** MobileNetV4, LukeJacob, the violence classifier and CLIP. **For graphic
violence no local candidate is fit.**

## The platforms

Each fact is marked *verified* (read in the primary source named) or *unverified*.

### iOS and iPadOS: SensitiveContentAnalysis

- **Versions:** the framework exists from iOS and iPadOS 17 and macOS 14 (*verified*, framework page metadata).
  `SCSensitivityAnalysis.detectedTypes`, with `sexuallyExplicit` and `goreOrViolence`, exists from iOS, iPadOS and
  macOS 27 (*verified*, `detectedTypes` and `ContentType` pages). Before iOS 27 the framework reports only
  `isSensitive`, and the framework's own article title says "Detecting nudity".
- **What it checks:** images (`analyzeImage`), video files and video streams, on the device (*verified*, article
  "Detecting nudity in media and providing intervention options").
- **Entitlement:** `com.apple.developer.sensitivecontentanalysis.client` in the code signature; without it calls
  "fail to return positive results". "Any team member of the paid App Store developer program can add the entitlement
  … after enabling the capability in Xcode and then signing the Developer Program License Agreement"; "isn't available
  for Enterprise development or for people with free accounts" (*verified*, article and entitlement page). **Owner
  step:** enable the capability for the app id and accept the agreement.
- **When it works:** only when `analysisPolicy` is not `.disabled`. That needs the entitlement, plus either the
  Sensitive Content Warning preference (adults) or Communication Safety in Screen Time (children) switched on, and the
  person must not have turned the warnings off for this app (*verified*, article). If both settings are off, the check
  finds nothing, silently.
- **What the app must do:** Apple asks for an intervention, not a report. With Communication Safety on: "intervene in
  your app as it receives sensitive content over a network, and before transmitting sensitive content over a network";
  a modal view with child-appropriate language, two consecutive panes (*verified*, article). An export or upload check
  is exactly the case "before transmitting".
- **Licence terms on the result:** "don't transmit any information off the person's device about whether the
  Sensitive Content Analysis framework identified an image or video as containing sensitive content" (*verified*,
  article, which refers to the Developer Program License Agreement's section on the framework; the agreement itself
  not read). The app would show the result and never send it, which fits.
- **Testing:** Apple provides a test QR code picture and a test profile (`SensitiveContentAnalysis.mobileconfig`,
  downloaded from the developer account, then a reboot). With the profile installed, the QR code is flagged as
  `sexuallyExplicit` on "the development device" (*verified*, article "Testing your app's response to sensitive
  media"). Whether the profile works on a simulator: *unverified*. The profile download needs a developer account sign-in
  (*verified* by its URL under `services-account`).
- **How many families have it on:** Communication Safety is on by default for children in Family Sharing: under 13 from
  iOS 17, and under 18 on iPhone, iPad, Mac and Apple Watch with current software, according to Apple's support page as
  quoted in search results (*unverified*: the page itself was not read; press reports differ on the age). Adults have
  Sensitive Content Warning off by default (*unverified*). A parent who exports on their own phone is therefore usually
  not covered.

### Android: ContentSafetyManager

- **Version:** `android.app.contentsafety.ContentSafetyManager` is "Added in version 37.2" (*verified*, reference page).
  The AOSP notes: "Android 17 QPR2 introduces the Content Safety role (`android.app.role.CONTENT_SAFETY`), which lets an
  approved app classify content when requested using `ContentSafetyManager`" (*verified*, AOSP Android 17 release
  notes). Phones on Android 16 or older (most of today's devices) do not have it.
- **API:** `isContentSafetyEnabled()`; `requestContentClassification(ClassifiableContent, Executor,
  ContentClassificationCallback)`. A `ClassifiableContent` is built from a `LocusId` and a MIME type, with a `Uri` or
  a `ParcelFileDescriptor` holding the data (*verified*, reference pages).
- **Results:** when content safety is on, `TYPE_ALLOWED`, `TYPE_WARNING` or `TYPE_BLOCKED`, "based on the user's
  settings"; content that cannot be classified "falls back to `TYPE_ALLOWED` or `TYPE_BLOCKED` based on the user's
  settings". When content safety is off, `TYPE_UNCLASSIFIED` (*verified*). The result names no category (nudity or
  violence), and the app learns only the family's verdict (*verified*: the result carries only the locus id and the type).
  `createContentRestrictedIntent(LocusId)` opens the role holder's dialog about restricted content (*verified*).
- **Who classifies:** the app holding `ROLE_CONTENT_SAFETY`, which implements `ContentSafetyAppService` (*verified*).
  Which app holds it on ordinary phones (Google's SafetyCore, Family Link or another) is *unverified*. A press report
  of 2026-08-25 links SafetyCore to it but names no holder. Google states that "SafetyCore is only active when an
  application integrates with SafetyCore and specifically requests content to be classified" (quoted in that report,
  *unverified*).
- **Without a role holder** (de-Googled phones, F-Droid users): content safety cannot be on, so the result is
  `TYPE_UNCLASSIFIED`. This is inferred from the API's description (*unverified*: not stated outright).
- **SafetyCore beyond the framework API:** no public app API was found (*unverified*). Google Messages' sensitive content
  warnings are SafetyCore's visible use. Parents switch them on in Family Link (press reports, *unverified*).
- **Photo Picker sensitive content warnings:** no primary source found (*unverified*, assumed not to exist).

### The F-Droid fit

- **A local model:** fits both flavours. ONNX Runtime already ships in both (the voices, the cut-out model), and the
  model is one more asset or an optional download.
- **Android's ContentSafetyManager:** a framework API, so it needs no Google library and fits the `fdroid` flavour as
  code. It needs `compileSdk` at the 37.2 SDK and a guarded call on older devices. On a phone without Google services
  there is no role holder, so it gives nothing there.
- **Apple's framework:** iOS only, so F-Droid does not apply. iOS has one build.

## Options for the owner

| Option | Catches | Misses | False flags (measured) | Size | F-Droid | Effort |
| --- | --- | --- | --- | --- | --- | --- |
| **A. A local model** (Marqo ViT-Tiny, threshold 0.8) | photographed or drawn explicit nudity, recall about 0.95 on the vendor's set; on every device, whatever the settings | graphic violence; a child's crude drawing of a naked figure | 0 of 251 (0 at 0.7 too; highest 0.63) | 22 MB (about 6 MB in int8, to measure) | yes | one model and a check in `drawings`, called by the export and the upload; a parent-gated "share anyway" |
| **B. The platforms' checks only** | iOS: nudity, plus gore and violence from iOS 27; Android 17 QPR2: whatever the family's role holder blocks or warns about | everything where the setting is off (most parents' phones, every Android phone before 17 QPR2, de-Googled phones) | not measurable here (needs the entitlement and a device); Apple's and Google's own models | none | Android API yes, but empty without Google; iOS n/a | two native channels in `drawings`; the owner's entitlement step; testing needs Apple's profile and an Android 17 QPR2 device |
| **C. Both** (A everywhere, B as an extra layer where it is on) | A's catches everywhere, plus violence on iOS 27 where the family has it on, and the family's own rules on Android | violence where the platforms are off | A's | 22 MB | yes | A + B |
| **D. None** | — | everything | — | — | — | — |

Delivery of a model: bundled (22 MB, or about 6 MB in int8) or with the optional model download planned for LaMa
before the beta.

## Recommendation

**C, in two steps:** first **A**, Marqo ViT-Tiny in `drawings`, run on every picture of a `.story` export and of a
later upload, in both flavours. Then Apple's **SensitiveContentAnalysis** on iOS, a small native channel, once the owner
has enabled the entitlement. That is the only way to get violence covered (iOS 27, where the family has it on). Leave
Android's ContentSafetyManager until Android 17 QPR2 is common and it is clear which app holds the role. Reasons:
- the local model is the only check that works on every device and in both flavours;
- it is the only candidate that meets every part of the bar: zero false flags on everything the project has at 0.7 and
  0.8, published recall of about 0.95, 22 MB, about 30 ms;
- the platforms add the coverage the model lacks (violence) only where families opted in, and Apple asks apps to
  intervene before transmitting when Communication Safety is on.

The fallback if the owner wants the smallest, oldest and best-margin model is Open NSFW (BSD-2, 24 MB, 10 ms, highest
score 0.31). Its recall is unpublished and its ONNX file should then be converted from Yahoo's own BSD-2 weights.

## Facts for the later plan (for the option chosen)

- **Model:** Marqo `nsfw-image-detection-384`, revision of KanariKanaru's ONNX export
  `8edc47eedf74b30fd379673bc202fe3b754b1538`, `model.onnx` SHA-256 `e9350e57…24d2` (full pin in
  `image_check_models.json`). Licence Apache-2.0 (card and the export's `LICENSE-APACHE-2.0.txt`; the export's
  `MODEL_NOTICES.md` to ship with it). The training data is proprietary and unpublished (provenance risk, see above).
- **Input:** 384 × 384 RGB, squashed (the export's manifest resizes directly; timm's centre crop at `crop_pct` 1.0 is the
  same for square pictures), scaled to [0, 1], then (x − 0.5) / 0.5; NCHW float32, batch 1. **Output:** logits
  `[nsfw, safe]`, softmax. Cut-outs go on white.
- **Threshold:** 0.8 for every audience (the picture check does not depend on who the story is for; the hard negatives'
  highest score is 0.51 and the real set's 0.63). At 0.8 a flag *blocks* the online upload and *warns* on the export,
  with "share anyway" behind the parent gate. This is a proposal: the owner decides what blocks and what warns, and
  whether the adult audience only warns.
- **Placement:** `drawings` (it owns the pictures and the on-device vision models), exported through its barrel and called
  by `stories`' `.story` export and the later upload; not in `ai_access`'s gateway. To be confirmed with
  `isaqb-software-architect` in that plan.
- **Open measurements for that plan:** int8 size and its scores; the time and memory on an iPhone simulator, an
  Android emulator and a real phone (through a debug bench like `tool/cut_out_bench_main.dart`); the time for a whole
  story's pictures (about 30 pictures: about 1 s on the host with default threads).
- **Owner steps for B:** enable the Sensitive Content Analysis capability on the paid team and accept the agreement;
  download Apple's test profile and QR code from the developer account; for Android, a device on Android 17 QPR2 with
  content safety on.

## Device numbers

Plan image-check, T4, with the pack's own file (`assets/image_check/marqo-nsfw-384/model.onnx`, the spike's pin):
- **Host, the committed sets** (170 pictures, recorded in `test/fixtures/drawings/image_check/committed_scores.json`):
  highest score 0.627 (a synthetic drawing), none at 0.8; load 75 ms, median 32 ms per picture (M2 Pro, default
  threads), peak 94 MB.
- **Host, the real set** (251 pictures with the made-up ones, numbers only, run locally on 2026-12-30): highest score
  0.630 (a real cut-out), none at 0.8.
- **Devices:** `integration_test/image_check_test.dart` runs the model through the app's own `CheckPictures` on the
  six device photos and the sample pack in the build and reports the time per picture and the highest score in the
  Android device jobs' summaries; the bench `tool/image_check_bench_main.dart` (load time, input and run per picture,
  peak memory for 30 pictures) on an iPhone simulator and an Android tablet emulator is still to run (the disk did not
  allow a simulator build during the plan), and a real phone is the owner's check.

## Reproduce

```sh
python3 tool/fetch_image_check_models.py                  # about 470 MB into build/image_check_models/
python3 -m venv build/image_check_venv && build/image_check_venv/bin/pip install onnxruntime
KRITZEL_EVAL_IMAGE_CHECK=1 flutter test test/eval/image_check/image_check_eval_test.dart
# the real set, numbers only, written outside the repository:
KRITZEL_EVAL_IMAGE_CHECK=1 KRITZEL_PHOTOS_DIR=<samples>/real-set KRITZEL_IMAGE_CHECK_PACK=<samples>/demo_pack/drawings \
  KRITZEL_IMAGE_CHECK_EXTRA=owner-photos=<samples> KRITZEL_IMAGE_CHECK_OUT=<evaluation data>/image-check \
  flutter test test/eval/image_check/image_check_eval_test.dart
python3 tool/fetch_image_check_models.py --remove         # free the space again
```
