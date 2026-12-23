---
type: Evaluation
title: "Background clean-up: AI image models against the app's fill"
description: "The M4 spike on AI background clean-up and hole filling (plan background-clean-up-spike, alongside the batch 'Story writing'). The same holes (every actor cut out as the review cuts it since the cut-out fix, and, for the owner's day/night need of 2026-12-20, a sun or star painted into the background) on the six real photos and three synthetic cases, filled by the app's fill, paler fades, Telea, Navier–Stokes, FSR and shift-map, and by three AI image models through OpenRouter (FLUX.3 klein, Gemini Nano Banana 3, GPT Image 2.6 flare; only the straightened sheet, data_collection deny). The owner chose GPT Image 2.6 flare's raw answer as the default and Nano Banana 3 as the other favourite, and keeps the app's fill at 35 %. Its removed huts came from the instruction 'remove every figure'; a refined instruction that names only what goes and lists what stays removed nothing unasked on 9/9 photo cases, and a guard that compares the raw answer with the drawing outside and inside the holes catches the rest for a fallback to Nano Banana 3. Default flow: the local fill for every cut figure, then the optional AI step. Learned on-device inpainters (LaMa, MI-GAN) have permissive code and weights but non-commercial training data; not measured. 1.97 USD spent of 2.00."
tags: [evaluation, drawings, background-plate, ai, inpainting, image-model, lighting, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T09:00:00Z }
---

# Background clean-up: AI image models against the app's fill

> **Removed 2026-12-23:** the pictures and raw records of this page were made from the six real children's drawings
> and left the public repository (plan [replace-real-drawings](../plans/m5-single-replace-real-drawings.md)); links to
> them are plain text now, and the numbers below stay as the record. The committed tests use made-up drawings:
> [Made-up drawings](made-up-drawings.md).

Status: measured 2026-12-20 with plan [background-clean-up-spike](../plans/m4-story-writing-10-background-clean-up-spike.md)
(alongside the batch "Story writing"). No app code changed; the decisions below are the owner's.

## In short
- **The owner's choice (2026-12-20):** GPT Image 2.6 flare's **raw** answer (the whole sheet it returns) as the
  default, Nano Banana 3's raw answer as the other favourite; the app's fill stays at **35 %** for the non-AI path.
- **Why GPT removed the huts:** the first instruction said "Remove every figure from this photo …: bunny, frog, …".
  GPT Image re-renders the whole sheet without a mask and took "every figure" literally: it also removed the pink box
  and the little house on the farm, the girl's red toy, and the owl's stick drawing. It happened on **4 of 9** photo
  cases; the cat's three hearts went with every model (Nano Banana 3 in both runs, FLUX.3 klein, GPT Image).
- **A refined instruction fixes it:** naming only the things to remove and listing every other finding of the scan as
  kept ("Remove only these …: bunny, frog, … Keep every other drawn thing exactly where and as it is, in particular:
  sun, box, big fence, small fence and house. … Remove, add or move nothing else") removed **nothing unasked on 9/9**
  cases with GPT Image (box, house, hearts, toy and stick drawing all kept) and on 4/4 with Nano Banana 3.
- **But it leaves more behind:** without "every figure" GPT Image left the owl's right wing and a small piece of a
  princess's crown, and both models kept the family's leftmost girl (her fixture name "tallest person" doesn't pick her
  out). The app names a thing by the scan's description; adding its place ("on the left") is the next step.
- **A guard** compares the raw answer with the drawing after aligning it (GPT shifts the sheet by up to 2 px): strokes
  lost apart from the holes (a removed hut) and the removed thing's edges still in the holes (a wing left). It flags
  every unrequested removal seen and 3 of the 4 big leftovers, no clean answer, and misses thin or small leftovers (a
  sun ray, the crown piece). On a flag the app asks Nano Banana 3; if that is flagged too, it keeps the local fill.
- **Default flow (owner):** the local fill for every cut figure at once, offline; then the optional AI step. The app
  recommends cutting out every figure and marking the ones that don't matter as background, so the AI gets a complete
  list of what goes and what stays.
- **Learned on-device inpainters** (question 4): LaMa (Apache-2.0 code and weights, ~380 MB download) and MI-GAN (MIT
  code and weights, 29.5 MB ONNX, made for phones) are both trained on Places2 (non-commercial research terms), MI-GAN
  also on faces (FFHQ); none was measured. Below.
- **Painted suns and stars:** a small pale sun goes with every method; a large sun on a drawn sky needs the AI.
- **Spend:** 1.9702 USD of 2.00 in 55 paid requests (below).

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
  and changed only where an image answer differs (below). **Instruction v1** names the things to remove ("Remove every
  figure from this photo of a child's drawing: tallest person, …"), asks to continue the paper and the drawn background
  in the same crayon, paint or pencil style, keep everything else and invent nothing. **Instruction v2** (after the
  owner's review): "Remove only these from this photo of a child's drawing: <the cut things>. Keep every other drawn
  thing exactly where and as it is, in particular: <every other thing on the sheet>. Where a removed thing was,
  continue the paper and the background drawn around it (…) in the same crayon, paint or pencil style. Remove, add or
  move nothing else; keep the framing and size; add no text." The kept list is the fixture's other items (for a light
  case also the actors), as the app would take the scan's other findings. One request per case, model and instruction.
  The answer (about 1 MP, the sheet's aspect) is judged **raw** (scaled to the drawing, as the owner viewed it) and
  also **pasted only into the hole with a tone match** (the smooth difference between drawing and answer around the
  hole carried into it, blended over 4 px; nothing outside the hole changes).
- **Models (Decision 2):** OpenRouter listed 79 models with image output on 2026-12-20 (three of them its routers); candidates take an image and route
  with `data_collection: deny` (OpenRouter refuses the request otherwise; the API lists no per-provider data policy, so
  the first request per model was the check). The cheapest: **FLUX.3 klein** (Black Forest Labs, 0.009 USD); the
  best by published editing examples: **Gemini Nano Banana 3** (Google); as the budget allowed, a third: **GPT Image
  2.6 flare** (OpenAI, photo cases only) and a **second Nano Banana 3 run** (photo cases) to see whether it repeats;
  after the owner's review **GPT Image 2.6 flare with instruction v2** on the nine photo cases and **Nano Banana 3 with
  v2** on four (what the budget left).
- **Rubric** (judged by eye on the sheets): figure gone, no ghost lines, paper texture kept, colours kept, style kept,
  nothing invented. **Numbers** (`scripts/background_clean_up.py`, `metrics.json`): the synthetic cases' mean error to
  the truth inside the hole; the share of yellow-orange pixels left in a sun's hole; how much an answer changed the
  sheet outside the hole (alignment); the **guard** (below); times on the host (Apple silicon, debug JIT for the app's
  fill).

## Results
Side by side per case, cropped to the holes: the drawing with the hole outlined in magenta, the app's fill (35 %),
then the **raw** AI answers (GPT Image 2.6 v2, Nano Banana 3 v2, GPT Image 2.6 v1, Nano Banana 3 v1 in two runs), each
labelled with the guard's verdict (ok, removed, left); the synthetic sheets show the truth, Nano Banana 3 and FLUX.3 klein:

| | |
| --- | --- |
| *(picture removed: family)* | *(picture removed: family sun)* |
| *(picture removed: cat)* | *(picture removed: girl)* |
| *(picture removed: owl)* | *(picture removed: owl star)* |
| *(picture removed: princesses)* | *(picture removed: animals)* |
| *(picture removed: animals sun)* | *(picture removed: hatching)* |
| *(picture removed: colour boundary)* | *(picture removed: plain paper)* |

The full sheets (every method, the fades, Telea, NS, FSR, shift-map, raw and pasted AI answers) are local:
`build/eval/background/sheets/`.

### Per case (by eye, instruction v1)
| Case | Hole | App 35 % | Fade 0 % | Telea / NS / FSR | FLUX.3 klein | Nano Banana 3 (two runs) | GPT Image 2.6 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| family (5 people) | 12 % | pale sky patches, faint copied snippets | smooth pale band | blocks and smears | figures gone, grey patches in the sky | **sky scribble, hill line and zigzag grass continued; the held rope gone too** (both runs) | sky continued, a little shifted against the sheet |
| family's sun with rays | 5 % | blank paper in the sky, faint ghosts | blank patch | blank patches, FSR a green edge line | sun gone, two rays left (redrawn blue) | **sun gone, sky scribble continued** (both runs) | sky continued, one ray left as a blue stroke |
| cat | 6 % | grey blob on the ground scribble | grey blob | smears | clean; **the three hearts removed** | ground scribble continued; **the three hearts removed** (both runs) | scribble continued, shifted; **the hearts removed** |
| girl in her room | 3 % | thin leftover stroke, grey blob | grey blob | smears | clean, faint halo | clean; keeps the toy (not the girl), continues the TV stand's base; faint halo | clean in the answer, but **the red toy removed**; pasted with a slight halo |
| owl (fills the page) | 46 % | red smear from the heart, ghost outlines | red smear | radial streaks, FSR a green block | **fails: both wings left** | **wrinkled paper, hearts and leaf kept** (both runs) | pale brown brush strokes left; **the stick drawing top left removed** |
| owl's star (with the heart's top) | 2 % | cuts the heart, blurry | blurry heart edge | heart cut flat | heart completed | heart completed (its top a little reshaped) | heart completed |
| princesses (5, pencil) | 35 % | soft patches | soft patches | blocks | crumpled paper continued | crumpled paper continued, a few specks | crumpled paper continued |
| animals (5) | 5 % | fences broken where the animals sat | same | same | fences partly closed | **fences closed**, box and house kept | fences closed, shifted; **box and house removed** (the owner's "huts") |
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
| **Nano Banana 3** (v1) | **yes (9/9, both runs)** | yes | yes | yes | **yes** | yes (continues lines and fences; reshapes an occluded heart edge); the cat's hearts removed (1/9) |
| Nano Banana 3 (v2) | partly (the family girl; 3/4 clean) | yes | yes | yes | yes | yes (0/4 removed unasked) |
| GPT Image 2.6 (v1) | partly (owl strokes, one ray) | partly | yes | yes | yes | partly (re-renders the whole sheet, shifted); **removes unnamed things** (4/9) |
| GPT Image 2.6 (v2) | partly (owl wing, family girl, a crown piece) | yes | yes | yes | yes | yes (0/9 removed unasked) |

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
| Nano Banana 3 | 5.0–12.5 s (one 145 s outlier) | chat completions, ~1 MP answer | 0.0374–0.0396 USD |
| GPT Image 2.6 flare | 7.8–10.7 s | images endpoint, ~1.5 MP answer | 0.0325–0.0589 USD |
| Tone-matched paste | 0.02–0.14 s | host, Python | – |
| Guard (alignment and comparison) | about 1–3 s | host, Python (OpenCV ECC on an 800 px copy) | – |

## The refined instruction and the guard (after the owner's review, 2026-12-20)
The owner liked GPT Image 2.6 flare's raw answers except on the farm, where the huts went. With the remaining budget:
instruction v2 (Method) for GPT Image on the nine photo cases and for Nano Banana 3 on four, and a guard computed for
every raw answer (`guard()` in `scripts/background_clean_up.py`, per case in `metrics.json`):
- **Alignment:** the answer is scaled to the drawing, then an affine ECC alignment on an 800 px grey copy removes the
  re-render's shift (GPT: up to 1.7 px and a scale of 0.998–1.002; Nano: under 1 px, except the cat, whose answer has
  another aspect: 22 px).
- **Removed outside the holes:** the strokes of both (darker or more coloured than the paper, on a lightly blurred
  copy), outside the holes grown by 1.5 % of the long side and a 1 % border: drawing strokes with no answer stroke
  within 7 px are *lost*. `lostShare` is their share of the drawing's strokes there; `largestLostApart` the largest lost
  piece (pieces closer than 15 px are one) that does not touch the grown holes' rim, in % of the sheet (a piece
  touching that rim continues a removed figure: feet, a held rope; the sheet's border doesn't count as rim).
- **Left in the holes:** the drawing's strongest edges in the holes (top 10 % of the gradient) that the answer still
  has at half the strength within 2 px (a flat hole without a visible edge has none): `edgesLeft` (share) and
  `largestLeft` (largest piece, % of the sheet).
- **Added** strokes are measured too (`addedShare`) but not judged: the ones seen are a continued sky scribble and the
  paper's shadow that GPT re-renders darker at the sheet's edge.
- **Proposed rule** (`flagged()`): *unaligned* when the alignment doesn't converge, shifts by over 40 px or scales by
  over 3 % (the answer can't be checked, and as a raw plate it would move the drawing); *removed* when
  `largestLostApart` ≥ 0.015 % or `lostShare` ≥ 3 %; *left* when `edgesLeft` ≥ 8 % and `largestLeft` ≥ 0.03 %; else
  *ok*. Any verdict but ok is a flag. Thresholds set by eye on these 49 answers (all aligned); to be checked on more
  drawings.

### Per case, instruction v2
| Case | Model | By eye | Guard | Lost outside | Largest lost apart | Edges left | Largest left | Added | USD |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| family (5 people) | GPT Image 2.6 | sky continued; **the leftmost girl kept** | left | 0.6 % | 0.007 | 11 % | 0.041 | 1.4 % | 0.0467 |
| family (5 people) | Nano Banana 3 | sky continued; **the leftmost girl kept** | left | 1.6 % | 0.000 | 11 % | 0.041 | 0.0 % | 0.0390 |
| family's sun | GPT Image 2.6 | sun gone, sky continued; nothing else changed | ok | 0.1 % | 0.004 | 0 % | 0.000 | 0.4 % | 0.0467 |
| cat | GPT Image 2.6 | cat gone, **hearts kept**, scribble continued | ok | 0.1 % | 0.001 | 0 % | 0.000 | 0.2 % | 0.0507 |
| girl in her room | GPT Image 2.6 | girl gone, **toy kept** | ok | 0.0 % | 0.000 | 0 % | 0.002 | 1.0 % | 0.0509 |
| girl in her room | Nano Banana 3 | girl gone, toy kept | ok | 0.0 % | 0.000 | 0 % | 0.002 | 0.0 % | 0.0389 |
| owl | GPT Image 2.6 | **the right wing left**, a few red specks; stick drawing kept | left | 0.0 % | 0.000 | 22 % | 0.196 | 1.2 % | 0.0389 |
| owl | Nano Banana 3 | wrinkled paper, hearts and leaf kept | ok | 0.7 % | 0.005 | 2 % | 0.065 | 0.0 % | 0.0388 |
| owl's star | GPT Image 2.6 | star gone, heart completed | ok | 0.0 % | 0.004 | 1 % | 0.002 | 0.0 % | 0.0586 |
| princesses | GPT Image 2.6 | crumpled paper; **a small piece of the right princess's crown left** (missed) | ok | 0.3 % | 0.000 | 1 % | 0.009 | 5.2 % | 0.0589 |
| animals (5) | GPT Image 2.6 | fences closed, **box and house kept** | ok | 0.4 % | 0.006 | 3 % | 0.006 | 8.5 % | 0.0474 |
| animals (5) | Nano Banana 3 | fences closed, box and house kept | ok | 0.0 % | 0.000 | 2 % | 0.004 | 0.0 % | 0.0396 |
| animals' sun | GPT Image 2.6 | sun gone | ok | 0.0 % | 0.000 | 12 % | 0.003 | 6.9 % | 0.0555 |

("Lost outside" = `lostShare`; "Largest lost apart" and "Largest left" in % of the sheet; "Added" = `addedShare`.)

### The guard on instruction v1
The same rule on the earlier answers flags exactly the unrequested removals seen by eye: GPT Image on the animals (box
and house; 3.4 % lost, a 0.050 % piece), the cat (the hearts; 6.6 %), the girl (the toy; a 0.032 % piece) and the owl
(the stick drawing, a 0.42 % piece; its brush strokes left too); Nano Banana 3 (both runs) and FLUX.3 klein on the cat (the hearts);
and FLUX.3 klein's owl (both wings left; 39 % of the edges). It misses the thin rays FLUX.3 klein and GPT Image left
of the family's sun. No answer judged clean by eye is flagged.

### Rates
| | Removed something unasked | Left (part of) a thing | Clean |
| --- | --- | --- | --- |
| GPT Image 2.6, v1 | 4/9 (box and house, hearts, toy, stick drawing) | 2/9 (owl strokes, a sun ray) | 4/9 |
| **GPT Image 2.6, v2** | **0/9** | 3/9 (owl wing, family girl, crown piece) | 6/9 |
| Nano Banana 3, v1 (two runs) | 1/9 each (the cat's hearts) | 0/9 | 8/9 each |
| Nano Banana 3, v2 | 0/4 | 1/4 (family girl) | 3/4 |

**Why the family girl stayed with both models:** v2 drops "every figure", so a thing is removed only if its name picks
it out; the fixture names her "tallest person" (from the sideways photo), and on the upright sheet she is not visibly
the tallest. The app sends the scan's description ("girl in a pink dress", German in the scan, translated for the
model) and should add the place on the sheet ("on the left", from the figure's box); not measured (budget).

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
Updated with the owner's answers of 2026-12-20 (the earlier recommendation was Nano Banana 3, pasted with a tone
match, and a 15 % fade; the owner chose otherwise).
1. **Default flow:** when a drawing's figures are cut, the app's **local fill (35 %)** fills every cut figure at once,
   on the device, offline; that plate is always there. The **AI clean-up is an optional step** after it ("Clean
   background with AI"), behind consent and the cost gate, the straightened sheet only, `data_collection: deny`; the
   family sees the result next to the local plate and keeps one.
2. **Cut everything, mark the rest:** the review recommends cutting out every figure and marking the ones that don't
   matter as background (they stay on the plate). That gives the AI step its two lists: the cut figures not marked
   background go, every other finding stays.
3. **GPT Image 2.6 flare, raw, with instruction v2** as the default image model (the owner's choice; 0/9 unrequested
   removals with v2): name only what goes, by the scan's description and its place on the sheet ("the girl in a pink
   dress on the left"), and list every other finding as kept. The raw answer replaces the plate (scaled to the
   drawing; GPT's shift of up to 2 px doesn't matter for a plate, since the figures are cut from the photo).
4. **The guard after every answer** (on the device, OpenCV, about 1–3 s): on a flag, ask **Nano Banana 3** with the
   same instruction (the owner's other favourite; 0.04 USD); if that is flagged too, keep the local plate and say so.
   The guard misses thin or small leftovers, so the family's look stays the last check ("Try the other model" as a
   button costs one more request).
5. **The tone-matched paste** stays available as a mode for a later setting (it can never move or remove anything
   outside the holes), but the owner prefers the raw look.
6. **No learned on-device model** for now (question 4 below); no classical method beyond the app's fill.
7. **The fallback stays offered:** a family's drawing of the background alone is still the best plate (below).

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
  picture"); a new slot `imageEdit` in `assets/ai_access/models.json` (GPT Image 2.6 flare first, Nano Banana 3 as the
  fallback the guard switches to).
- **Quality goal 1 (privacy):** the outgoing image is the straightened sheet, as for the scan; the answer image stays
  on the device like a plate.

## The fallback: a separate background drawing
When the family has drawn the background alone (no figures on it), that sheet is the plate: nothing to fill, no AI,
no cost. What the prompt screen would need: when the family picks a stage set made from such a sheet (a drawing whose
scan found no actor, or one the family marks "background only"), the writer prefers it as the scene's backdrop and
places the figures from the other drawings on it; the prompt screen shows "Use a background drawing" next to the
stage sets. This needs no new AI capability, only the mark and the writer's preference.

## Learned on-device inpainters (the owner's question 4)
"Which are the on device models? did they produce anything useful? can we even use them legally?" None was measured:
the plan kept learned models out because of their training data (Decision 4), and the downloads would have been the
only way to see them work. What they are (licences read on 2026-12-20 from the projects' pages, except where noted):

| Model | What it is | Code licence | Weights licence | Training data | Size | Runtime |
| --- | --- | --- | --- | --- | --- | --- |
| **LaMa** (big-lama, Samsung AI 2021) | the reference learned inpainter; large masks, repeating textures | Apache-2.0 | Apache-2.0 (Hugging Face tag) | Places2 (Places365); a CelebA-HQ variant | 381 MB download (checkpoint); the generator alone is smaller, fp32 | PyTorch; ONNX exports exist |
| **MI-GAN** (Picsart, ICCV 2023) | distilled from Co-Mod-GAN for phones, "an order of magnitude smaller and faster" | MIT | MIT (`LICENSE-WEIGHTS`) | Places2 and FFHQ (faces), teachers trained on the same | 29.5 MB ONNX (28.1 MB as a pipeline with pre- and post-processing) | ONNX Runtime (MIT) |
| Others (MAT, AOT-GAN, FcF, Stable Diffusion inpainting) | transformers, GANs, a diffusion model | not checked in this spike | SD: OpenRAIL-M with use restrictions (not on the allowlist) | Places2, CelebA-HQ, FFHQ; SD: LAION | MAT and AOT-GAN tens to hundreds of MB; SD about 2 GB and up | – |

- **Legally:** the code and weights of LaMa and MI-GAN are on the allowlist (Apache-2.0, MIT), and nothing in them
  conflicts with the AGPL, F-Droid or App Store builds. The open point is the training data: Places2's images are
  offered for non-commercial research and education (from the dataset's download page as last read in planning; the
  page did not answer today), FFHQ is CC BY-NC-SA 4.0. Whether such terms bind a model trained on them is legally
  unsettled; for an app sold in stores and dual-licensed that is the owner's (or a lawyer's) call, not a licence
  check.
- **Useful?** Unknown on children's drawings. Published results are on photos: they continue textures and straight
  structures well, which on our sheets would be the sky scribble and the fences (where the local fill fails), but they
  don't draw in a child's style and blur on large holes (the owl, the princesses). A free host measurement of MI-GAN
  (a throwaway venv with `onnxruntime`, the official ONNX file, the same 12 cases) would answer it in an hour.
- **Recommendation:** none in the app while the training-data question is open. If the owner wants the answer first,
  measure MI-GAN on the host (no spend); shipping it would add ONNX Runtime and a 30 MB model (shared with a later
  tap-to-segment model) and needs the owner's decision on the training data.
- **Measured since** (2026-12-20, the owner's follow-up): [on-device inpainting models](inpainting-models.md): LaMa
  beats the app's fill on 8 of 9 photo cases (equal on the ninth), MI-GAN leaves ghost outlines; the owner decided
  LaMa with fp16 weights as the local fill, an optional download before the beta.

## Is more spend worth it?
Yes, a little, before the app's step is built (about 0.40 USD): instruction v2 with the scan's descriptions and places
on the nine photo cases for both models (does the family girl go?), and ten more real drawings of other families
(felt pen, watercolour, dark paper) to check the guard's thresholds.

## Owner's decisions
Answered on 2026-12-20 (to the earlier list): (1) add the optional AI clean-up step: **yes**; GPT Image 2.6 flare raw as
the default, Nano Banana 3 raw as the other favourite; (2) the fade: **35 % stays** (no 15 %); (3) the plates, the
day/night light plate included: **the local fill for every cut figure by default, then the optional AI step**; the app
recommends cutting every figure and marking irrelevant ones as background; (4) learned on-device models: asked which
they are and whether they can be used (answered above). Open:
1. The AI step as recommended above: instruction v2 with descriptions and places, GPT Image 2.6 flare raw, the guard,
   Nano Banana 3 as its fallback, then the local plate? Recommended: yes, as the TASKS.md line after this spike, with
   the ADR-0016 amendment above.
2. Learned on-device inpainters: keep them out while the training-data question is open, or measure MI-GAN on the
   host first (free)? Recommended: keep out; measure only if the owner wants the answer.
3. The follow-up spend of about 0.40 USD (instruction with descriptions and places; ten more drawings for the guard)?
   Recommended: yes, as the first task of the AI step's plan.
4. The images in `docs/evaluations/background-clean-up/` are derived from the six real photos (allowed by the owner
   for this spike, kept small: 0.8 MB in 12 JPEGs); keep them in the repository?

## Spend
Key usage before: 1.0522 USD; per request group (from each answer's `usage.cost`):

| Group | Requests | USD |
| --- | --- | --- |
| Probes (family's sun: Nano Banana 3; FLUX.3 klein on chat completions refused at 0, then on the images endpoint) | 3 | 0.0467 |
| FLUX.3 klein, the other 11 cases | 11 | 0.0990 |
| Nano Banana 3, the other 11 cases | 11 | 0.4191 |
| Nano Banana 3 repeat, 9 photo cases | 9 | 0.3438 |
| GPT Image 2.6 flare, 9 photo cases | 9 | 0.4509 |
| GPT Image 2.6 flare, instruction v2, 9 photo cases | 9 | 0.4543 |
| Nano Banana 3, instruction v2, 4 photo cases | 4 | 0.1563 |
| **Total** | **55 paid (56 sent)** | **1.9702** |

The key's usage read 2.9050 USD after the last request (1.8528 over the start; OpenRouter's counter lagged the
answers' costs at the time of reading). 0.03 USD of the 2.00 is left.

## Reproduce
```sh
KRITZEL_EVAL_BACKGROUND=1 flutter test test/eval/background_clean_up_eval_test.dart   # inputs and the app's fills
python -I scripts/background_clean_up.py build/eval/background --compact docs/evaluations/background-clean-up
KRITZEL_EVAL_OPENROUTER_KEY=<key> KRITZEL_EVAL_MODELS=google/gemini-nano-banana-3,black-forest-labs/flux-3-image-klein@images \
  flutter test test/eval/background_clean_up_eval_test.dart --plain-name "AI image models"   # costs money
KRITZEL_EVAL_OPENROUTER_KEY=<key> KRITZEL_EVAL_MODELS=openai/gpt-image-2.6-flare@images KRITZEL_EVAL_INSTRUCTION=2 \
  KRITZEL_EVAL_TAG=v2 KRITZEL_EVAL_CASES=<the photo cases> \
  flutter test test/eval/background_clean_up_eval_test.dart --plain-name "AI image models"   # instruction v2
python -I scripts/background_clean_up.py build/eval/background --skip-methods   # the guard for every raw answer
```
Harness: `test/eval/background_clean_up_eval.dart` (cases, masks, request bodies, paste), its dry-run test (no network,
runs in CI) and `scripts/background_clean_up.py` (local methods, fades, tone-matched paste, the guard, metrics,
sheets; local only).
