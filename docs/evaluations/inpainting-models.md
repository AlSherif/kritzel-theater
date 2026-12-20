---
type: Evaluation
title: "On-device inpainting models against the app's fill and the AI step"
description: "The M4 spike on learned on-device inpainters (plan inpainting-models-spike, alongside the batch 'Story writing', after the background clean-up spike): LaMa big-lama (fp32, fp16 weights made here, the OpenCV zoo's int8), MI-GAN 512 and Qualcomm's LaMa-Dilated (a CelebA-HQ face model) as ready ONNX files on the clean-up spike's twelve cases and holes, against the app's fill at 35 %, GPT Image 2.6 flare and Nano Banana 3 (that spike's recorded answers; 0 USD). LaMa is at least as good as the app's fill on all nine photo cases and better on eight (synthetic error 3.9/11.6/2.5 against 6.9/44.1/2.4), short of the AI step; with fp16 weights it is 106 MB and equal to fp32; about 2.0 s per 512 px crop on the iPhone simulator and 3.7 s on an Android emulator (at most 7.3 s per plate, peak 1.33 GB in the debug bench), device outputs equal to the host's. MI-GAN leaves ghost outlines, the int8 LaMa greys the owl, LaMa-Dilated paints a face. Licences of code and weights permissive; the training data (Places) non-commercial, the owner's call. Recommended: LaMa with fp16 weights as the offline fill, delivered with the optional model download, after the owner's training-data decision; torch-only candidates pending the owner's torch decision."
tags: [evaluation, drawings, background-plate, inpainting, lama, mi-gan, onnx, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T05:00:00Z }
---

# On-device inpainting models against the app's fill and the AI step
Status: measured 2026-12-20 with plan [inpainting-models-spike](../plans/m4-single-inpainting-models-spike.md)
(alongside the batch "Story writing"). No app code changed; **0 USD** spent: no AI request, the AI columns are the
recorded answers of the [background clean-up](background-clean-up.md) spike (plan 10). The owner decides below.

## In short
- **LaMa (big-lama) is the one worth having.** On the nine photo cases it is by eye at least as good as the app's fill
  at 35 % on every case and better on eight (the animals' pale sun is clean with both): the figures are gone, the
  paper and its creases go on, the animals' fence and the family's sky scribble are continued, and it invents nothing
  (the app copies a heart into the cat's hole, a red smear into the owl's and white blocks into the girl's). On the
  synthetic cases its error to the truth is 3.9 / 11.6 / 2.5 against the app's 6.9 / 44.1 / 2.4. It does not reach the
  AI step: GPT Image 2.6 flare redraws the crayon style (the sky scribble, the fences) better, and on the owl LaMa
  leaves a pale beige stain where Nano Banana 3 shows clean paper.
- **Size and speed:** the LaMa export is 208 MB (fp32); stored with **fp16 weights** it is **106 MB** and computes the
  same (mean difference in the holes 0.05–0.71 of 255). Host: about 2 s per 512 px crop (Apple silicon, CPU).
  **Devices** (`flutter_onnxruntime`, debug bench): **2.0 s per crop on the iPhone simulator, 3.7 s on an Android
  emulator** (4 cores, 4 GB), at most 4.0 s / 7.3 s per plate (the animals need two crops), peak 1.45 GB / 1.33 GB for
  the whole debug bench; every crop equal to the host's output (mean difference 0.0). That meets the plan's limits
  (about 10 s per plate and 1.5 GB on the emulator).
- **The others:** MI-GAN (28 MB, 0.2 s) leaves ghost outlines of the removed figures (the princesses, the cat, the
  family) and smears the hatching (error 25.8); the int8 LaMa from the OpenCV model zoo (93 MB) turns the owl's hole
  grey-blue, so it is not the same model any more; LaMa-Dilated (Qualcomm's export, a CelebA-HQ face model) paints a
  **face** into the owl's star hole and smears the hatching (41.5).
- **Licences:** LaMa's code and weights are Apache-2.0, MI-GAN's MIT, LaMa-Dilated's Apache-2.0: all on the
  allowlist. The open point is again the training data: big-lama learned from Places (Places-Challenge, scene photos whose
  copyright stays with their owners; the dataset is offered for non-commercial research and education),
  as SA-1B was for EfficientSAM. Not excluding (the owner, 2026-12-20), but the owner's call before shipping.
- **Recommendation:** **ship LaMa big-lama with fp16 weights (106 MB) as the offline fill** where the app now
  copies and fades texture: the local fill for every cut figure becomes LaMa when the model is there, the 35 % fill stays
  the fallback, the optional AI step stays on top. Delivered with the optional model download before the beta (like the
  cut-out model), and only after the owner accepts the training-data terms. MI-GAN, the int8 LaMa and LaMa-Dilated: no.

## Method
- **Cases and holes (Decision 4):** plan 10's twelve cases, unchanged: the six real photos with every expected actor
  cut out as the review cuts it since the cut-out fix (the recorded EfficientSAM-S masks, dilated by 4 px as the app's
  remover does), the three painted light cases (the family's sun, the animals' pale sun, the owl's star with the top of
  the heart) and the three synthetic cases (truth known). The inputs were regenerated with
  `KRITZEL_EVAL_BACKGROUND=1 flutter test test/eval/background_clean_up_eval_test.dart` and equal plan 10's
  `drawing.png`, `hole.png` and `app.png` bit for bit; plan 10's AI answers were copied from the owner's local
  evaluation folder (read only).
- **How a model is applied (Decision 5):** holes closer than 128 px to each other form a group (the animals: two
  groups; every other case one); per group a square crop of the holes' box grown by 128 px on each side, at least
  512 px (the way MI-GAN's own pipeline crops), moved into the sheet and padded by reflection where it is larger than
  the sheet (the synthetic cases, the owl), scaled to the model's 512 × 512 input, filled, scaled back, and only its
  hole pixels kept; groups one after another. The result is pasted **only into the holes** with plan 10's 4 px blend
  (no tone match: the fills already match the paper next to them). Nothing outside a hole changes. Reading "a crop
  around the case's holes" per group keeps the resolution where figures stand far apart.
- **Host (Decision 7):** ONNX Runtime 1.32 (CPU) in a throwaway venv outside the repository (numpy, OpenCV 5.1
  contrib headless, onnxruntime, onnx), `scripts/inpainting_models.py`; each model in its own process; one warm-up
  run, then every case once; Apple silicon, default thread count.
- **Comparison (Decision 6):** the app's fill at 35 % (the owner's baseline), each learned model, GPT Image 2.6 flare
  (raw and pasted; instruction v2 where it ran, the nine photo cases) and Nano Banana 3 (raw; v2 where it ran, else
  run 2, else run 1); plan 10's rubric by eye and its numbers from `scripts/background_clean_up.py` (extended with
  the learned columns): `errorToTruth` (synthetic, mean absolute error in the hole), `inkInHole` (share of the hole
  that looks like a drawn stroke; the drawing's own strokes count, so lower is not always better), `rimStep` (the
  step at the hole's rim), `warmInHole` (sun colour left).
- **Device (Decision 9):** `tool/inpainting_bench_main.dart` (debug-only, outside `lib/`, on the app's
  `flutter_onnxruntime`): the host writes every crop's 512 × 512 input and its own output
  (`build/eval/inpainting-bench/`); on the device each crop runs once to warm up and three times measured; the
  mean absolute difference to the host's output inside the hole checks that the device computes the same.
  Devices: an own iPhone 18 Pro simulator (iOS 27.2) and an own Android emulator (API 34, arm64, 4 cores, 4 GB RAM)
  on the same Apple silicon host, debug builds; LaMa with fp16 weights (the candidate) and MI-GAN (for scale).

## Candidates and licences
Read on 2026-12-20 from the projects' own pages (licence files through the GitHub API).

| Candidate | Code licence | Weight licence | Training data and its terms | Size (as it would ship) | ONNX and provenance | Here |
| --- | --- | --- | --- | --- | --- | --- |
| **LaMa big-lama** (Samsung AI, WACV 2022) | Apache-2.0 ([advimman/lama](https://github.com/advimman/lama) @ `786f593`) | Apache-2.0: the authors publish the weights with the repository, no separate terms; the export is tagged Apache-2.0 | Places-Challenge (Places2 scene photos; README: "The best model (Places2, Places Challenge)"); the perceptual loss used an ADE20K-trained ResNet (training only) | 208.0 MB fp32; **106.2 MB with fp16 weights** (made here, `--halve`) | [Carve/LaMa-ONNX](https://huggingface.co/Carve/LaMa-ONNX) @ `c3c0c9e`, `lama_fp32.onnx`, SHA-256 `1faef530…a4eb68d6`, 512 × 512 fixed (the source the OpenCV model zoo names) | **measured** |
| LaMa big-lama, int8 weights | as above | as above (OpenCV model zoo: "All files in this directory are licensed under Apache License") | as above | 92.6 MB | [opencv_zoo](https://github.com/opencv/opencv_zoo/tree/main/models/inpainting_lama) @ `966be4c`, `inpainting_lama_2025jan.onnx`, SHA-256 `7df918ac…cf74fdf2` (weight-only int8, opset 21) | **measured** |
| **MI-GAN** 512 Places2 (Picsart, ICCV 2023) | MIT ([Picsart-AI-Research/MI-GAN](https://github.com/Picsart-AI-Research/MI-GAN) @ `2b793c5`) | MIT (`LICENSE-WEIGHTS`, "Copyright (c) 2024 Picsart AI Research (PAIR)") | Places2 (the 512 model); distilled from a Co-Mod-GAN teacher the authors trained on the same data (Co-Mod-GAN's own code: BSD-style) | 28.1 MB | [andraniksargsyan/migan](https://huggingface.co/andraniksargsyan/migan) (the first author) @ `406830d`, `migan_pipeline_v2.onnx` (crop, resize, blend inside), SHA-256 `6f1f3530…8a48c40b`; MIT tag | **measured** |
| LaMa-Dilated (Qualcomm AI Hub) | Apache-2.0 (LaMa's) | Apache-2.0 (model card) | **CelebA-HQ** (faces; checkpoint "Dilated CelebAHQ"); CelebA: "available for non-commercial research purposes only" | 183.6 MB (graph 1.0 MB + weights 182.6 MB) | [qualcomm/LaMa-Dilated](https://huggingface.co/qualcomm/LaMa-Dilated), release v0.70.0 `lama_dilated-onnx-float.zip`, SHA-256 `10a77d5e…33013ee3` | **measured** (the only other ready ONNX with permissive weights) |
| MI-GAN 256 Places2 / FFHQ | MIT | MIT | Places2; FFHQ (faces, the dataset CC BY-NC-SA 4.0) | smaller than the 512 model (not downloaded) | PyTorch `.pt` only (Google Drive); ONNX through the authors' export script | pending the owner's `torch` decision |
| AOT-GAN (Microsoft Research Asia) | Apache-2.0 | no separate terms (published with the repository) | Places2; CelebA-HQ | not downloaded | PyTorch only (Google Drive); no ONNX export found | pending the owner's `torch` decision |
| LaMa anime/manga fine-tune ([dreMaz/AnimeMangaInpainting](https://huggingface.co/dreMaz/AnimeMangaInpainting)) | Apache-2.0 (LaMa's) | MIT tag on the model card | big-lama fine-tuned on anime and manga images (sources not stated) | big-lama's size (not downloaded) | pickle checkpoint only (would need `torch`; never unpickled here) | pending the owner's `torch` decision |
| ZITS (Fudan) | Apache-2.0 | not stated | Places2, an indoor set | several networks (wireframe detector, transformer, LaMa-like) | PyTorch only | listed: weight terms unknown |
| MAT (CVPR 2022) | CC BY-NC 4.0 | "for research purposes only" | Places365, CelebA-HQ, FFHQ | – | – | **excluded** (non-commercial) |
| FcF (SHI Labs) | Apache-2.0 except its StyleGAN2-ADA parts (NVIDIA Source Code License: "non-commercially … for research or evaluation purposes only") | not stated; pickle files | Places2, CelebA-HQ | – | – | **excluded** (non-commercial parts, pickle) |
| MangaInpainting (CUHK) | own licence (commercial use only after a written notice) | same | manga | – | – | **excluded** (not on the allowlist) |
| Stable Diffusion inpainting | – | CreativeML OpenRAIL-M (use restrictions) | LAION | about 2 GB and up | – | listed only (size limit, Decision 3) |

**Training-data terms, quoted:**
- **Places (Places365 / Places2 / Places-Challenge)**, used by LaMa, MI-GAN, AOT-GAN: the project's README: "The
  copyright of all the images belongs to the image owners." The download page offers the images for non-commercial
  research and education (as read in planning; `places2.csail.mit.edu` refused connections today, as during plan 10).
- **CelebA / CelebA-HQ**, used by LaMa-Dilated: "The CelebA dataset is available for non-commercial research purposes
  only." ([project page](https://mmlab.ie.cuhk.edu.hk/projects/CelebA.html))
- **FFHQ**, used by MI-GAN 256 FFHQ: "The dataset itself (including JSON metadata, download script, and documentation)
  is made available under Creative Commons BY-NC-SA 4.0 license by NVIDIA Corporation"; the images under CC BY 2.0,
  CC BY-NC 2.0, Public Domain Mark 1.0, CC0 1.0 or U.S. Government Works ([ffhq-dataset](https://github.com/NVlabs/ffhq-dataset)).

Whether such terms bind a model trained on the images is legally unsettled; the code and weights themselves are on the
allowlist. As with SA-1B for EfficientSAM (ADR-0025), a shipped model would record its data terms in its NOTICE.

## Results
Side by side per case, cropped to the holes: the drawing with the hole outlined in magenta (and the truth for the
synthetic cases), the app's fill (35 %), the learned models (LaMa with fp16 weights first; fp32 looks the same), then
GPT Image 2.6 flare raw and pasted and Nano Banana 3 raw:

| | |
| --- | --- |
| ![family](inpainting-models/family-on-meadow-sideways.jpg) | ![family sun](inpainting-models/family-on-meadow-sideways--sun.jpg) |
| ![cat](inpainting-models/cat-by-tree-sideways.jpg) | ![girl](inpainting-models/girl-in-her-room.jpg) |
| ![owl](inpainting-models/painted-owl-on-branch.jpg) | ![owl star](inpainting-models/painted-owl-on-branch--star.jpg) |
| ![princesses](inpainting-models/pencil-princesses-sideways.jpg) | ![animals](inpainting-models/animals-in-enclosures.jpg) |
| ![animals sun](inpainting-models/animals-in-enclosures--sun.jpg) | ![hatching](inpainting-models/synthetic-hatching.jpg) |
| ![colour boundary](inpainting-models/synthetic-colour-boundary.jpg) | ![plain paper](inpainting-models/synthetic-plain-paper.jpg) |

The full sheets (every method of plan 10 plus the learned columns) are local: `build/eval/background/sheets/`.

### Per case (by eye)
| Case | Hole | App 35 % | LaMa | MI-GAN | GPT Image 2.6 flare (v2) |
| --- | --- | --- | --- | --- | --- |
| family (5 people) | 12 % | pale blue haze, the sky scribble lost | **sky scribble continued**, a faint outline of the figures | a pale figure-shaped silhouette | sky continued; the leftmost girl kept (plan 10's leftover) |
| family's sun | 5 % | faint ghost strokes | clean, sky scribble partly continued | faint smudges | sky continued |
| cat | 6 % | grey blob on the ground, **a copied heart** | **clean**, as good as the AI answer pasted | thin ghost lines of the cat | clean |
| girl in her room | 3 % | grey blob and **white copied blocks** | clean paper with a soft grey shade, one small brown speck | a darker figure-shaped smudge | clean; the toy kept |
| owl (half the page) | 46 % | **red smear** copied from the heart | pale beige stain, no shapes | a red-brown smear (the heart continued) | clean paper; the right wing left |
| owl's star (with the heart's top) | 2 % | blocky pink patches | the cut heart's top fades to pale pink (not completed) | a white wedge cut into the heart | **heart completed** |
| princesses (5, pencil) | 35 % | smooth blurred patches | **clean paper, creases continued**, a faint outline in places | ghost outlines of every princess | clean (a crown piece left) |
| animals (5) | 5 % | fences broken, faint leftovers | **fences continued**, a few coloured specks where the owl sat | fences partly continued, the owl's outline | fences closed |
| animals' pale sun | 0.5 % | clean | clean | clean | clean |

### Rubric per method (photo cases)
| Method | Figure gone | No ghost lines | Paper texture | Colours | Style continued | Nothing invented |
| --- | --- | --- | --- | --- | --- | --- |
| App 35 % | yes | partly | partly (smooth) | partly (owl smear) | no | no (heart, blocks, smear) |
| **LaMa** (fp32 and fp16 weights) | yes | mostly (a faint rim outline on some) | **yes** | yes (owl: a beige stain) | partly (fences, sky scribble) | yes |
| LaMa int8 (OpenCV zoo) | yes | mostly | yes | **no** (owl grey-blue) | partly | yes |
| MI-GAN 512 | yes | **no** (figure outlines) | yes | partly (owl smear) | partly | partly |
| LaMa-Dilated (CelebA-HQ) | yes | mostly | partly (soft) | partly | no | **no** (a face) |
| GPT Image 2.6 flare raw (plan 10) | mostly | yes | yes | yes | **yes** | yes with v2 |

### Numbers
`scripts/inpainting_models.py --table` from `metrics.json` (the AI columns: plan 10's raw answers):

| Case | value | app 35 % | MI-GAN | LaMa | LaMa fp16w | LaMa int8 | LaMa-Dilated | GPT 2.6 v2 | GPT 2.6 v1 | NB3 run 2 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| synthetic colour boundary | errorToTruth | 6.9 | 5.2 | **3.9** | **3.9** | 3.9 | 17.8 | – | – | – |
| synthetic hatching | errorToTruth | 44.1 | 25.8 | **11.6** | **11.6** | 11.8 | 41.5 | – | – | – |
| synthetic plain paper | errorToTruth | 2.4 | 2.2 | 2.5 | 2.5 | 2.5 | 2.7 | – | – | – |
| owl | inkInHole | 0.298 | 0.250 | 0.139 | 0.139 | 0.698 | 0.231 | 0.231 | 0.413 | 0.062 |
| owl | rimStep | 10.7 | 3.7 | 3.6 | 3.6 | 3.6 | 4.4 | 3.8 | 3.0 | 2.1 |
| girl | inkInHole | 0.037 | 0.085 | 0.014 | 0.014 | 0.027 | 0.002 | 0.020 | 0.003 | 0.002 |
| family | inkInHole | 0.023 | 0.096 | 0.051 | 0.051 | 0.054 | 0.039 | 0.253 | 0.121 | 0.051 |
| family | rimStep | 7.0 | 6.9 | 6.1 | 6.1 | 6.1 | 6.2 | 5.1 | 3.5 | 3.1 |
| cat | rimStep | 4.5 | 3.7 | 3.6 | 3.6 | 3.6 | 3.8 | 2.8 | 2.7 | 2.5 |
| princesses | rimStep | 4.2 | 3.2 | 3.1 | 3.1 | 3.1 | 3.2 | 1.6 | 1.7 | 1.4 |
| family's sun / animals' sun / owl's star | warmInHole | 0.0 / 0.0 / 0.006 | 0.0 / 0.0 / 0.008 | 0.0 / 0.0 / 0.012 | same | 0.0 / 0.0 / 0.009 | 0.0 / 0.0 / 0.019 | 0.0 / 0.0 / 0.075 | 0.0 / 0.0 / 0.044 | 0.0 / 0.0 / 0.034 |

The plain-paper difference (2.5 against 2.4) is within the paper's grain; LaMa's higher `inkInHole` on the family and
the princesses is the continued sky scribble and paper creases (by eye), not leftovers. Every learned model lowers the
rim step against the app's fill; the AI answers, which redraw the whole area, lower it most.

### Times, memory and size
| Model | File | MB | Host: ms per crop (median) | Host: max ms per plate | iPhone simulator: ms per crop / max per plate / peak MB | Android emulator: ms per crop / max per plate / peak MB |
| --- | --- | --- | --- | --- | --- | --- |
| **LaMa, fp16 weights** | `lama_fp16w.onnx` | 106.2 | 2,041 | 4,304 | **2,020 / 3,991 / 1,451** (load 3.1 s) | **3,670 / 7,326 / 1,331** (load 4.3 s) |
| LaMa, fp32 | `lama_fp32.onnx` | 208.0 | 2,266 | 4,629 | – | – |
| LaMa, int8 weights | `inpainting_lama_2025jan.onnx` | 92.6 | 2,156 | 4,458 | – | – |
| MI-GAN 512 | `migan_pipeline_v2.onnx` | 28.1 | 223 | 598 | 198 / 407 / 1,327 | 401 / 794 / 1,263 |
| LaMa-Dilated (CelebA-HQ) | `lama_dilated.onnx` + `.data` | 183.6 | 1,284 | 3,002 | – | – |

- **Agreement:** every crop of both models gives the host's output exactly on both devices (mean absolute difference
  inside the hole 0.0 per channel value; limit 2), so the device path computes the same as the host.
- **Memory:** the peaks are the whole debug bench's process (the bench started at about 500 MB on iOS and 390 MB on
  Android); MI-GAN's run shows that most of it is the bench and ONNX Runtime's working memory, LaMa adds about 70–125 MB
  on top. The app would load the model only for the fill and close it afterwards (as the cut assist does).
- **Speed:** a simulator or emulator runs on the host's CPU (the emulator on four virtual cores), so these are not
  phone numbers; the app's own fill took 0.6–9.7 s per case on the host in plan 10 (debug JIT), LaMa 2–4.6 s. A plate
  needs one crop per hole group: one for every case here but the animals (two).
- **Host memory** (peak of each model's process: before loading, after one warm-up run, after all cases): MI-GAN
  47 / 467 / 1,068 MB, LaMa fp32 47 / 762 / 1,182 MB, fp16 weights 47 / 773 / 1,202 MB (the fp16 weights are cast back
  to fp32 when the session loads, so they save file size, not memory).

**Size next to the app's other models (review C3):** the own voices add about 172 MB (APK), the cut-out model
106 MB (EfficientSAM-S, fp32). LaMa with fp16 weights would add **106 MB** (a second model of the cut-out model's
size), MI-GAN 28 MB. ONNX Runtime ships already (ADR-0021, ADR-0025), so no new native library.

## Recommendation
**Recommended to ship (the plan's Decision 10 is met):** LaMa big-lama with **fp16 weights (106 MB)**.

- **Why:** by eye at least as good as the app's fill at 35 % on all nine photo cases and better on eight; no worse on
  the synthetic numbers (3.9 / 11.6 / 2.5 against 6.9 / 44.1 / 2.4; the plain paper's 0.1 is the paper's grain); 3.7 s
  per crop and at most 7.3 s per plate on the Android emulator with a peak of 1.33 GB in the debug bench (limits 10 s
  and 1.5 GB); code and weights Apache-2.0.
- **Where in the app:** the local fill for every cut figure (plan 10's default flow) becomes LaMa when the model is on
  the device: per hole group a square crop, scaled to 512 px, pasted only into the holes with the 4 px blend (as here);
  the 35 % fill stays the fallback without the model and for holes the model can't take; the optional AI step (GPT
  Image 2.6 flare, Nano Banana 3) stays on top, since it still redraws the child's style better. It runs on ONNX Runtime,
  which the app already ships; where the adapter sits in `drawings` is the follow-up plan's design question.
- **Size and delivery:** +106 MB, as much as the cut-out model; with the voices the app is already over Google Play's
  200 MB base limit (review C3). So **with the optional model download before the beta** (`TASKS.md`, M5, the cut-out
  model's line): pinned like the cut-out model (release asset, SHA-256 lock, `scripts/fetch_assets.py`), bundled for
  development until that download exists if the owner wants it sooner, as with the cut-out model.
- **First the owner's training-data decision:** big-lama learned from Places-Challenge (images whose copyright stays
  with their owners, offered for non-commercial research and education). As with SA-1B for EfficientSAM, the NOTICE
  would record it; whether to ship on that basis is the owner's call, not a licence check.
- **Not recommended:** MI-GAN (ghost outlines on most photo cases, hatching error 25.8; fast and small, but it fails
  the rubric), the int8 LaMa (the owl's hole grey-blue: not the same model), LaMa-Dilated (a face model: a face in the
  owl's star hole). The fp32 LaMa equals the fp16-weight file at twice the size.
- **What could still beat it:** the anime and manga fine-tune of big-lama (drawn images instead of photos) and AOT-GAN
  publish only PyTorch checkpoints; measuring them needs `torch` in the throwaway venv (the owner's pending decision).

## The owner's decisions
Open (2026-12-20):

1. Ship LaMa with fp16 weights as the offline fill (the 35 % fill as the fallback, the AI step on top)? Recommended:
   yes.
2. The training data: accept Places' terms for a shipped model, recorded in its NOTICE as with SA-1B? Your call.
3. Delivery: with the optional model download before the beta (recommended), or bundled now like the cut-out model?
4. `torch` in the throwaway venv to export and measure the PyTorch-only candidates (the anime/manga LaMa fine-tune,
   AOT-GAN, MI-GAN 256; checkpoints loaded with `weights_only=True`, nothing else unpickled)? Recommended: yes for the
   anime/manga fine-tune before the follow-up plan, since it was trained on drawn images; 0 USD.

## Reproduce
1. `KRITZEL_EVAL_BACKGROUND=1 flutter test test/eval/background_clean_up_eval_test.dart` (the inputs); copy plan 10's
   AI answers (`ai-*.png`, kept outside the repository) into `build/eval/background/<case>/`.
2. A throwaway venv outside the repository: `numpy`, `opencv-contrib-python-headless`, `onnxruntime`, `onnx`; each
   model file downloaded into its own empty folder (URLs, revisions and SHA-256 above); the fp16-weight LaMa with
   `python -I scripts/inpainting_models.py - --halve <lama_fp32.onnx> <lama_fp16w.onnx>`.
3. `python -I scripts/inpainting_models.py build/eval/background --bench build/eval/inpainting-bench
   --model mi-gan-512=<…>/migan_pipeline_v2.onnx --model lama=<…>/lama_fp32.onnx --model lama-fp16w=<…>/lama_fp16w.onnx
   --model lama-int8=<…>/inpainting_lama_2025jan.onnx --model lama-dilated-celebahq=<…>/lama_dilated.onnx`
   (writes `learned-<model>.png` per case, `build/eval/inpainting/<model>.json` with the times, and the bench inputs).
4. `python -I scripts/background_clean_up.py build/eval/background --skip-methods --learned-compact
   docs/evaluations/inpainting-models` (sheets and `metrics.json`); `python -I scripts/inpainting_models.py
   build/eval/background --table build/eval/background/metrics.json` (the tables).
5. Device: copy the model file into `build/eval/inpainting-bench/<model>/`; iOS simulator:
   `flutter run -t tool/inpainting_bench_main.dart -d <simulator> --dart-define=INPAINT_BENCH_DIR=$PWD/build/eval/inpainting-bench --dart-define=INPAINT_BENCH_MODELS=<model>`;
   Android emulator: build `flutter build apk --debug -t tool/inpainting_bench_main.dart`, install it, push
   `bench.json` and one model's folder to `/data/local/tmp/`, copy them with `run-as app.kritzeltheater.kritzel_theater`
   into `app_flutter/inpainting-bench/`, start `.MainActivity` and read `adb logcat -s flutter:I` (one model per launch:
   the bench runs every model whose file is there).

