---
type: Evaluation
title: "Background clean-up: AI image models against the app's fill"
description: "The M4 spike on AI background clean-up and hole filling (plan background-clean-up-spike, alongside the batch 'Story writing'). The same holes (every actor cut out as the review cuts it since the cut-out fix, and, for the owner's day/night need of 2026-12-20, a sun or star painted into the background) on the six real photos and three synthetic cases, filled by the app's fill, paler fades of it (25, 15, 0 %), Telea, Navier–Stokes, FSR and shift-map, and by three AI image models through OpenRouter (FLUX.3 klein, Gemini Nano Banana 3 twice, GPT Image 2.6; only the straightened sheet, data_collection deny). Nano Banana 3 removes every figure and continues the drawn background in the child's style on all nine photo cases in both runs (0.038 USD, 5 to 12 s each); the local methods leave smooth patches and fail on page-filling figures; learned on-device inpainters were excluded by their training data's licence. Recommendation: an optional AI clean-up step behind consent with Nano Banana 3 as the default, pasted into the holes with a tone match, the app's fill staying the offline default; the draft ADR-0016 amendment for an image answer (B12); 1.36 USD spent of 2.00."
tags: [evaluation, drawings, background-plate, ai, inpainting, image-model, lighting, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T02:00:00Z }
---

# Background clean-up: AI image models against the app's fill
Status: measured 2026-12-20 with plan [background-clean-up-spike](../plans/m4-story-writing-10-background-clean-up-spike.md)
(alongside the batch "Story writing"). No app code changed; the decisions below are the owner's.

## In short
- **An AI image model can do it.** Gemini Nano Banana 3, asked to remove the named figures and continue the paper and
  the drawn background, returned a clean, believable plate for **all nine photo cases in both runs**: the blue sky
  scribble and the zigzag hill line continue where the family stood, the fences close where the animals sat, the owl
  that fills half the page becomes wrinkled paper, the hearts and the leaf stay. 0.038 USD and 5–12 s per sheet.
- **The app's fill stays the right offline answer for small holes** (the girl, the cat, a small sun): a soft patch of
  paper, no seam, nothing invented. It cannot continue a drawn pattern (sky scribble, fences) and fails where a figure
  fills the page (the owl: a red smear from the heart next to the hole).
- **Painted suns and stars** (the owner's need of 2026-12-20: remove them at day or night): a small pale sun on plain
  paper is removed by every method; a large sun with rays on a scribbled sky needs the AI (the local fills leave a
  blank paper patch in the sky; Nano Banana 3 and GPT Image 2.6 continue the sky).
- **Paler fades** (25, 15, 0 % of the copied texture): fewer ghost lines, but the hole becomes a smoother, more visible
  blob; 15 % is the useful step, 0 % is too flat on textured paper.
- **Learned on-device inpainters** (LaMa, MI-GAN) were not measured: their weights are trained on Places2 (and
  CelebA-HQ), whose terms allow non-commercial research only (Decision 4). The classical methods (Telea, NS, FSR,
  shift-map) are no better than the app's fill on the photos; shift-map breaks on large holes.
- **Spend:** 1.3595 USD of 2.00 in 42 paid requests (below).

## Method
- **Cases (12):** the three synthetic fill cases of [background-fill](background-fill.md) (a red disc on a
  horizon, on hatching, on plain paper; truth known); the six real photos with **every expected actor** removed; and
  three **painted light sources** from the lighting spike's `test/fixtures/drawings/real/lights.json`: the family's
  sun with rays, the animals' pale sun, the owl's black spider-or-star (optional there, the only star-like mark).
- **Masks (the cut-out fix, PR #123):** each actor's hole is the figure the review now makes: the cut assist with the
  default model's recorded scan answer and the recorded EfficientSAM-S masks (`test/fixtures/drawings/real/model-masks`),
  saved as a sprite at the drawing's size; every actor had a model figure. The family's and the animals' suns have
  model figures; the owl's star has none, so its hole is the ink in its box (which takes the top of the large heart
  with it). The remover dilates every hole by 4 px, as in the app. The owl's figure also holds the large heart (the
  cut-out fix's "the owl keeps the hearts"): its hole is half the page.
- **Local methods:** the app's fill (`removeActorsMat`: Telea for thin holes, the exemplar fill, faded to 35 %),
  **paler fades** (the app's fade re-applied to its own result keeping 25, 15 and 0 % of the original texture deep in
  the hole), Telea alone, and with OpenCV 5.1 contrib in a throwaway venv: Navier–Stokes, FSR fast and shift-map (on
  the holes' box plus 48 px). PatchMatch was not measured: no allowlisted packaged build exists and the app's exemplar
  fill is the patch-based method.
- **AI path:** the straightened sheet only (the cropped paper area), JPEG with a long side of 1,536 px, the request
  built by the app's own client (`OpenRouterClient.chatBody`, so `provider.data_collection: "deny"` is the app's)
  and changed only where an image answer differs (below); the instruction names the things to remove ("Remove every
  figure from this photo of a child's drawing: tallest person, …"), asks to continue the paper and the drawn background
  in the same crayon, paint or pencil style, keep everything else and invent nothing. One request per case and model.
  The answer (about 1 MP, the sheet's aspect) is scaled to the drawing and **pasted only into the hole with a tone
  match**: the smooth difference between drawing and answer around the hole is carried into it before blending over
  4 px, as the app would take it (nothing outside the hole changes).
- **Models (Decision 2):** OpenRouter listed 79 models with image output on 2026-12-20 (three of them its routers); candidates take an image and route
  with `data_collection: deny` (OpenRouter refuses the request otherwise; the API lists no per-provider data policy, so
  the first request per model was the check). The cheapest: **FLUX.3 klein** (Black Forest Labs, 0.009 USD); the
  best by published editing examples: **Gemini Nano Banana 3** (Google); as the budget allowed, a third: **GPT Image
  2.6 flare** (OpenAI, photo cases only) and a **second Nano Banana 3 run** (photo cases) to see whether it repeats.
- **Rubric** (judged by eye on the sheets): figure gone, no ghost lines, paper texture kept, colours kept, style kept,
  nothing invented. **Numbers** (`scripts/background_clean_up.py`, `metrics.json`): the synthetic cases' mean error to
  the truth inside the hole; the share of yellow-orange pixels left in a sun's hole; how much an answer changed the
  sheet outside the hole (alignment); times on the host (Apple silicon, debug JIT for the app's fill).

## Results
Side by side per case (the hole outlined in magenta, the app's fill, its 15 % and 0 % fades, Telea, and each AI
answer pasted with the tone match), cropped to the holes:

| | |
| --- | --- |
| ![family](background-clean-up/family-on-meadow-sideways.jpg) | ![family sun](background-clean-up/family-on-meadow-sideways--sun.jpg) |
| ![cat](background-clean-up/cat-by-tree-sideways.jpg) | ![girl](background-clean-up/girl-in-her-room.jpg) |
| ![owl](background-clean-up/painted-owl-on-branch.jpg) | ![owl star](background-clean-up/painted-owl-on-branch--star.jpg) |
| ![princesses](background-clean-up/pencil-princesses-sideways.jpg) | ![animals](background-clean-up/animals-in-enclosures.jpg) |
| ![animals sun](background-clean-up/animals-in-enclosures--sun.jpg) | ![hatching](background-clean-up/synthetic-hatching.jpg) |
| ![colour boundary](background-clean-up/synthetic-colour-boundary.jpg) | ![plain paper](background-clean-up/synthetic-plain-paper.jpg) |

The full sheets (every method, raw AI answers) are local: `build/eval/background/sheets/`.

### Per case (by eye)
| Case | Hole | App 35 % | Fade 0 % | Telea / NS / FSR | FLUX.3 klein | Nano Banana 3 (two runs) | GPT Image 2.6 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| family (5 people) | 12 % | pale sky patches, faint copied snippets | smooth pale band | blocks and smears | figures gone, grey patches in the sky | **sky scribble, hill line and zigzag grass continued; the held rope gone too** (both runs) | sky continued, a little shifted against the sheet |
| family's sun with rays | 5 % | blank paper in the sky, faint ghosts | blank patch | blank patches, FSR a green edge line | sun gone, two rays left (redrawn blue) | **sun gone, sky scribble continued** (both runs) | sky continued, one ray left as a blue stroke |
| cat | 6 % | grey blob on the ground scribble | grey blob | smears | clean | **ground scribble continued** | scribble continued, shifted |
| girl in her room | 3 % | thin leftover stroke, grey blob | grey blob | smears | clean, faint halo | clean; keeps the toy (not the girl), continues the TV stand's base; faint halo | clean in the answer; pasted with a slight halo |
| owl (fills the page) | 46 % | red smear from the heart, ghost outlines | red smear | radial streaks, FSR a green block | **fails: both wings left** | **wrinkled paper, hearts and leaf kept** (both runs) | pale brown brush strokes left |
| owl's star (with the heart's top) | 2 % | cuts the heart, blurry | blurry heart edge | heart cut flat | heart completed | heart completed (its top a little reshaped) | heart completed |
| princesses (5, pencil) | 35 % | soft patches | soft patches | blocks | crumpled paper continued | crumpled paper continued, a few specks | crumpled paper continued |
| animals (5) | 5 % | fences broken where the animals sat | same | same | fences partly closed | **fences closed**, box and house kept | fences closed, shifted |
| animals' pale sun | 0.5 % | clean | clean | clean | clean | clean | clean |
| synthetic boundary / hatching / paper | 3 % | horizon soft / stripes pale / clean | same, paler | soft / smeared / clean | close to the truth | close to the truth, hatching slightly irregular | not run |

### Rubric per method (photo cases)
| Method | Figure gone | No ghost lines | Paper texture | Colours | Style continued | Nothing invented |
| --- | --- | --- | --- | --- | --- | --- |
| App 35 % | yes | partly (snippets) | partly (smooth) | partly (owl smear) | no | yes |
| Fade 15 % / 0 % | yes | yes / yes | partly / no (flat) | partly | no | yes |
| Telea, NS, FSR | yes | partly | no | partly | no | yes |
| Shift-map | partly (breaks on large holes: a blue blob, copied figures) | no | partly | no | partly | no |
| FLUX.3 klein | partly (owl wings, sun rays left) | partly | yes | yes | partly | yes |
| **Nano Banana 3** | **yes (9/9, both runs)** | yes | yes | yes | **yes** | yes (continues lines and fences; reshapes an occluded heart edge) |
| GPT Image 2.6 | partly (owl strokes, one ray) | partly | yes | yes | yes | partly (re-renders the whole sheet, shifted) |

### Numbers
| Case | Metric | Drawing | App 35 % | Fade 15 % | Fade 0 % | Telea | NS | FSR | Shift-map | klein | Nano 3 | GPT 2.6 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| synthetic boundary | error to truth | 98.5 | 6.9 | 7.2 | 7.3 | 4.9 | 4.4 | 7.4 | 3.9 | 2.8 | 3.0 | – |
| synthetic hatching | error to truth | 82.9 | 44.1 | 53.3 | 56.7 | 55.2 | 55.3 | 65.8 | 3.0 | 6.5 | 11.3 | – |
| synthetic paper | error to truth | 118.6 | 2.4 | 2.4 | 2.3 | 2.7 | 2.3 | 2.4 | 3.0 | 2.2 | 2.3 | – |
| family's sun | sun colour left | 7.2 % | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| animals' sun | sun colour left | 0 (pale) | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

(Error: mean absolute difference per channel value inside the hole; the "drawing" column is the red disc itself.)
Ink and rim-step numbers per case are in `metrics.json`; they don't separate the methods better than the eye does
(a continued scribble and a leftover stroke are both "ink").

How much an answer changed the sheet **outside** the hole (mean per channel value, 8 px away; a re-render or a shift
shows here): FLUX.3 klein 1.0–2.3 (cat 5.7), Nano Banana 3 1.2–2.9, **GPT Image 2.6 4.1–7.8** (it re-renders the whole
sheet at its own scale, so a pasted hole shows a slight offset).

### Times, sizes and cost
| Method | Time per sheet | Where | Cost |
| --- | --- | --- | --- |
| App's fill (35 %) | 0.6–9.7 s | host, debug JIT (a phone is slower; background isolate) | – |
| Paler fade (extra pass) | 0.05–0.12 s | host, Python | – |
| Telea / NS | 0.01–0.65 s | host | – |
| FSR fast / shift-map | 0.04–15 s / 0.1–15 s | host, holes' box only | – |
| FLUX.3 klein | 5.9–9.8 s | OpenRouter images endpoint, ~1 MP answer | 0.0090 USD |
| Nano Banana 3 | 5.0–12.5 s (one 145 s outlier) | chat completions, ~1 MP answer | 0.0374–0.0395 USD |
| GPT Image 2.6 flare | 7.9–10.7 s | images endpoint, ~1.5 MP answer | 0.0325–0.0588 USD |
| Tone-matched paste | 0.02–0.14 s | host, Python | – |

## The painted sun, moon or stars (owner, 2026-12-20)
The lighting spike tags a sun, moon or star painted into the background; the owner wants such a light removable at
day or night. Measured on the three marks of `lights.json` that are a sun or a star:
- **Small, on plain paper** (the animals' pale sun): every method removes it cleanly; the app's fill is enough.
- **Large, with rays, on a drawn sky** (the family's sun): the local methods leave a blank paper patch where the sky
  scribble should be (the hole reads as "something was here"); Nano Banana 3 continues the scribble in both runs.
- **Overlapping another thing** (the owl's star over the heart): the local methods cut the heart flat; the AI
  completes the heart.
- **Where the hole comes from matters:** the family's and the animals' suns had a model figure (the scan found them);
  the owl's star had none and the ink in its box took part of the heart. For the day/night switch the plate without the
  light can be made once when the drawing is saved (one more AI request, or the app's fill offline) and kept next to the
  plate with it; the stage then shows one or the other.

## Recommendation
1. **Add an optional AI clean-up step** ("Clean background with AI") for plates and for the day/night light plate:
   behind consent and the cost gate, the straightened sheet only, `data_collection: deny`, **Nano Banana 3** as the
   default image model (the only one with 9/9 in both runs), the answer **pasted into the holes with a tone match**
   (nothing outside a hole changes, so a re-rendering model can't move the drawing), and shown to the family to
   accept or undo. This is the TASKS.md line "AI hole filling for background plates", now worth doing. One request per
   plate; about 0.04 USD.
2. **Keep the app's fill as the offline default** and the fallback when the family has no key or declines; switch its
   fade from 35 % to **15 %** (fewer ghost snippets on the family's sky and the princesses; the owner asked for paler
   on 2026-12-11), not 0 % (flat blobs on textured paper).
3. **No learned on-device model** for now (licences); no classical method beyond the app's fill (none is better on the
   photos).
4. **The fallback stays offered:** where a family has a drawing of the background alone, it is still the best plate
   (no hole at all); the writer should prefer it when the prompt screen offers one (below).

## What an image answer needs in `ai_access` (B12): draft ADR-0016 amendment
Not applied (Decision 5); for the owner and the plan that adds the step.
- **Request shapes:** chat completions with `modalities: ["image", "text"]` and no JSON `response_format` (Gemini
  image models) and OpenRouter's images endpoint `POST /images` (`prompt`, `input_references` of
  `{type: image_url, image_url: {url: data:…}}`) for image-only models (FLUX, GPT Image, Seedream and others reject chat
  completions). Both carry `provider.data_collection: "deny"`; the images endpoint takes no `require_parameters`.
- **A result type:** `AiImageResult` (bytes, MIME type, size, model, usage) beside `AiResult`; read from
  `choices[0].message.images[0].image_url.url` (a data URL) or `data[0].b64_json`.
- **Checks:** a decodable PNG or JPEG, at most ~4 MP and a few MB, an aspect within a few percent of the sheet's,
  otherwise `AiInvalidOutput`; the kid-safe preamble still goes with the prompt; the output check for text doesn't
  apply (the family sees and accepts the image).
- **Estimate and notice:** a price per image (the model list's `image_output` per token × the answer's tokens, about
  1,300 for 1 MP; or OpenRouter's flat per-image price) in `CostEstimate` and in `AiSendNotice` ("about 0.04 USD per
  picture"); a new slot `imageEdit` in `assets/ai_access/models.json` (Nano Banana 3 first).
- **Quality goal 1 (privacy):** the outgoing image is the straightened sheet, as for the scan; the answer image stays
  on the device like a plate.

## The fallback: a separate background drawing
When the family has drawn the background alone (no figures on it), that sheet is the plate: nothing to fill, no AI,
no cost. What the prompt screen would need: when the family picks a stage set made from such a sheet (a drawing whose
scan found no actor, or one the family marks "background only"), the writer prefers it as the scene's backdrop and
places the figures from the other drawings on it; the prompt screen shows "Use a background drawing" next to the
stage sets. This needs no new AI capability, only the mark and the writer's preference.

## Is more spend worth it?
Not for choosing: Nano Banana 3 was clean on every photo case twice. Worth it later, with the app's step, for about
0.50 USD: ten more real drawings of other families (other materials: felt pen, watercolour, dark paper) with Nano
Banana 3 and Gemini 3.1 Flash Lite Image (the same image price; untested), and a mask-marked instruction (the hole
painted in a flat colour) for a case where the scan's names are wrong.

## Owner's decisions
1. Add the optional AI clean-up step (Nano Banana 3 default, pasted with a tone match, behind consent and the cost
   gate)? Recommended: yes, as the TASKS.md line after this spike, with the ADR-0016 amendment above.
2. The app's fade from 35 % to 15 %? Recommended: yes (a one-constant change with its test thresholds).
3. The day/night light plate: make the plate without a painted sun, moon or stars once when the drawing is saved (AI
   if allowed, else the app's fill)? Recommended: yes, with the lighting work of the next batch.
4. Learned on-device inpainters stay out while their training data is non-commercial; measure one only if a model
   with permissively licensed training data appears? Recommended: yes.
5. The images in `docs/evaluations/background-clean-up/` are derived from the six real photos (allowed by the owner
   for this spike, kept small: 1.2 MB in 12 JPEGs); keep them in the repository?

## Spend
Key usage before: 1.0522 USD; per request group (from each answer's `usage.cost`):

| Group | Requests | USD |
| --- | --- | --- |
| Probes (family's sun: Nano Banana 3; FLUX.3 klein on chat completions refused at 0, then on the images endpoint) | 3 | 0.0467 |
| FLUX.3 klein, the other 11 cases | 11 | 0.0990 |
| Nano Banana 3, the other 11 cases | 11 | 0.4191 |
| Nano Banana 3 repeat, 9 photo cases | 9 | 0.3438 |
| GPT Image 2.6 flare, 9 photo cases | 9 | 0.4509 |
| **Total** | **42 paid (43 sent)** | **1.3595** |

The key's usage read 2.2160 USD after the last request (1.1638 over the start; OpenRouter's counter lagged the
answers' costs at the time of reading).

## Reproduce
```sh
KRITZEL_EVAL_BACKGROUND=1 flutter test test/eval/background_clean_up_eval_test.dart   # inputs and the app's fills
python -I scripts/background_clean_up.py build/eval/background --compact docs/evaluations/background-clean-up
KRITZEL_EVAL_OPENROUTER_KEY=<key> KRITZEL_EVAL_MODELS=google/gemini-nano-banana-3,black-forest-labs/flux-3-image-klein@images \
  flutter test test/eval/background_clean_up_eval_test.dart --plain-name "AI image models"   # costs money
```
Harness: `test/eval/background_clean_up_eval.dart` (cases, masks, request bodies, paste), its dry-run test (no network,
runs in CI) and `scripts/background_clean_up.py` (local methods, fades, tone-matched paste, metrics, sheets; local only).
