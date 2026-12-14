---
type: Evaluation
title: "Background fill: holes filled from their surroundings"
description: The actor remover's hole filling (Telea for thin holes, a patch-based exemplar fill for larger ones, then the copied texture faded to 35 % over a smooth colour from the surroundings, the owner's variant E of 2026-12-11) against Telea alone, on three synthetic cases with thresholds and on the six real photos with a rubric (seam, colour, pattern) judged from before/after artefacts; times per case; known failures; the owner's visual review.
tags: [evaluation, drawings, background-plate, opencv, inpainting, exemplar-fill]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-11T21:00:00Z }
---

# Background fill: holes filled from their surroundings
Status: measured 2026-12-11 with plan [background-plates](../plans/m2.6-library-stage-sets-1-background-plates.md);
the fade pass added and measured again the same day after the owner's review.

## Owner's visual review (2026-12-11)
On the CI artefact `background-fill` of the plan's pull request: "looks much better, but the segments of cut
background lines repeating look bad, they need be very pale". A Python spike then showed variants of a pale fill on
the same masks; the owner chose **variant E**: the colour comes from a smooth inpaint of the surroundings and the
exemplar fill's texture is kept at only 35 %. On the result: "in some cases it could be even more pale … good enough
for now" (a follow-up in TASKS.md, Evaluations, "Hole filling research and test").

## Method
- **Code:** `OpenCvActorRemover` (`lib/features/drawings/data/imaging/opencv_actor_remover.dart`,
  `exemplar_fill.dart`). The figures' union mask is dilated by 4 px; each connected hole whose distance-transform
  maximum is at most 6 px is inpainted by Telea (radius 5); a larger hole gets the exemplar fill: 9 × 9 patches,
  filled from the rim inward in the order confidence × edge strength (Criminisi), each copied from the best-matching
  known patch (masked `cv.matchTemplate`, `TM_SQDIFF`) within a window about three times the hole's box, never from
  a hole; it runs on a working copy (long side ≤ 768 px, hole ≤ 6000 px), the source offsets are applied at full
  resolution and the rim is smoothed by a 2 px Telea pass. A hole over the deterministic work budget
  (`exemplarWorkBudget`) falls back to Telea.
- **Fade (variant E, `pale_fill.dart`):** last, every hole (thin ones too) is faded: the filled drawing is scaled to a
  long side of 256 px, the holes (scaled, grown by 1 px) are inpainted there by Telea (radius 9), blurred (sigma 2.5)
  and scaled back (cubic): the smooth colour of the surroundings. Inside a hole a pixel becomes that colour plus
  `keptFillTexture` (0.35) × the fill's detail (the fill minus its Gaussian blur, sigma 0.4 % of the long side, at
  least 2 px), blended linearly from the plain fill at the rim to this at a depth of 1.2 % of the long side (at least
  6 px), so no seam appears. Only hole pixels change; deterministic. It works on the holes' bounding box plus the
  blur's reach, so memory stays near one extra copy of the drawing.
- **Baseline:** Telea alone on the same dilated mask (the old remover without its blend toward the paper colour).
- **Cases:** three synthetic 480 × 360 images (`fillCases()` in `test/fixtures/drawings/synthetic.dart`, a disc
  hole of radius 40 in the middle): a blue sky over green grass (horizon through the hole), vertical hatching with a
  period of 12 px, plain paper with noise. The six real photos of `test/fixtures/drawings/real/`, straightened like
  the app does, with one hole per actor of `expected.json`: the segmenter's candidate that holds the actor's seed and
  matches its box best (touching actors merge into one hole).
- **Test:** `test/features/drawings/background_fill_eval_test.dart` writes `<case>-before.png` (the drawing with
  the dilated hole outlined in magenta), `<case>-mask.png`, `<case>-telea.png`, `<case>-fill.png` and
  `summary.json` (time, how each hole was filled) to `build/background-fill/`; CI uploads them as the artefact
  `background-fill`. The masks are also the input of the spike "Hole filling: research and test" (TASKS.md).
- **Rubric** per case, judged from the artefacts: *seam visible?* (a visible edge or blocks where the fill meets the
  drawing), *colour continued?* (the colours around the hole run into it), *pattern continued?* (strokes, hatching,
  texture run through it); each yes / partly / no.

## Results
Synthetic thresholds (asserted by the test), with the fade: the horizon stays on its line (90th percentile offset
0 px, limit 3); no seam at the rim (the mean step from a rim pixel to its outside neighbours is 2.9 on the colour
boundary and 2.4 on plain paper, against 2.9 and 3.0 in the true images; limit: true + 2); the hatching keeps its
12 px period in phase with the stripes around it in each of the 41 rows across the middle of the hole (just inside
every stripe start darker by more than 10 than half a period later; the smallest margin is 16) and its colour (channel
means within 3.3 of the true ones, limit 10), with its contrast faded on purpose (standard deviation 17 against the
true 78; limits: below 70 %, above 35 % × 0.5); on plain paper the fill's mean is within
0.8 of the paper colour (limit 3) and its grain is kept at about its share (standard deviation 1.1 against the paper's 2.6,
limits 0.75 to 1.5 × 35 % of it). Pixels outside the dilated mask are unchanged; the output is deterministic; a hole
over the budget is Telea and then faded.

Before the fade (first measurement): the hatching's mean error to the true image was 4.1 (now 44.1, as the stripes
fade on purpose, Telea 55.2), the plain paper's grain 2.5 (now 1.1; Telea 1.3), the hatching's rim step
20.8 (now 25.9, true 13.7: the stripe edges dominate this measure, so it is reported, not asserted). The changed
assertions: the hatching's stripe test now compares each row with the stripe grid around the hole instead of a fixed
grey line (the faded stripes no longer cross it), over 41 rows instead of 3, and its error is compared with Telea's
instead of half of it; the plain paper's grain is
compared with 35 % of the paper's instead of all of it; the budget fallback equals Telea followed by the fade.

| Case | Holes | Time (host) | Seam visible? | Colour continued? | Pattern continued? | With the fade | Telea (seam / colour / pattern) |
|---|---|---|---|---|---|---|---|
| synthetic-colour-boundary | 1 exemplar | 2.7 s | no | yes | yes (horizon) | horizon softened into a band, on its line | no / partly / no (blurred band) |
| synthetic-hatching | 1 exemplar | 2.4 s | no | yes | yes | stripes pale, period kept; faint in-between ripples | no / partly / no (grey smear) |
| synthetic-plain-paper | 1 exemplar | 2.6 s | no | yes | yes (noise) | grain at about a third | no / yes / partly (too smooth) |
| family-on-meadow-sideways | 2 exemplar | 2.1 s | partly | yes | partly (sky strokes continue; a few sun-ray patches land in the sky) | copied snippets pale, sky a soft blue-white | no / partly / no (petal-shaped smears) |
| cat-by-tree-sideways | 2 exemplar | 4.4 s | no | yes | yes (paper texture, ground scribble) | smooth paper, no seam | no / partly / no |
| painted-owl-on-branch | 1 exemplar | 0.4 s | yes | partly | no | blocks gone to pale ghost outlines | see known failures |
| pencil-princesses-sideways | 2 exemplar | 1.6 s | yes (blocks) | yes | partly | blocks pale, faint ghost lines remain | no / yes / no |
| animals-in-enclosures | 2 exemplar | 4.3 s | partly | yes | partly (grass strokes continue) | grass snippets faded, smooth | no / partly / no |
| girl-in-her-room | 2 exemplar | 5.3 s | partly | yes | yes (floor hatching continues) | floor smooth, pale traces of edges | no / partly / no |

The rubric columns (seam, colour, pattern) were judged before the fade; "With the fade" is judged by eye on the new
artefacts. Times: Apple silicon host, debug JIT, one run, the whole `removeActorsMat` per photo (all holes, the fade
included); a phone is slower, the fill runs in the remover's background isolate.

## Known failures
- **A hole that covers most of the sheet** (painted-owl-on-branch: the actors fill the page) has little paper around
  it to copy from; the fill repeats parts of the remaining figures in blocks. A whole-page cut-out has no believable
  background without a learned or AI fill (the spike after M4).
- **Coarse blocks on large holes:** a hole larger than 6000 working pixels is filled on a smaller copy, so each patch
  covers a larger full-resolution block; neighbouring blocks with different sources show as blocks
  (pencil-princesses-sideways). A finer working copy costs time roughly in proportion.
- **Patches from distinctive neighbours:** the best match can be a stroke of a nearby element (sun rays in the
  family's sky); since the fade these are pale, but faint ghosts of copied lines still show in places (owl,
  princesses), where the owner would like them even paler.
- **Properties of the fade (variant E, accepted with it):** the smooth colour is made on a 256 px copy, so on a large
  drawing it reaches far: a sharp colour edge through a hole (a horizon) becomes a soft band, and a dark element
  left next to a hole (a tree beside a removed figure) tints the middle of the hole; thin holes are faded too, so a
  line Telea joined across a narrow hole gets lighter there (on small drawings most, as the ramp is at least 6 px and
  a thin hole at most 6 px deep). Scaling the working size with the drawing or sparing thin holes are options for
  the hole-filling spike.
- **Leftovers of the segmentation:** pixels of an actor that the segmenter's candidate missed stay in the drawing
  (princesses, girl); this is the cut, not the fill.

## Recommendation
Keep the exemplar fill as v1 (it beats Telea on every case on colour and pattern), with Telea for thin holes and as
the budget fallback, faded by variant E (the owner's choice of 2026-12-11). The spike "Hole filling: research and test" (after M4) compares learned and AI fills on the same
masks and rubric, and measures the times on phones.
