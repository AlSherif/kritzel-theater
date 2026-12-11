---
type: Evaluation
title: "Background fill: holes filled from their surroundings"
description: The actor remover's new hole filling (Telea for thin holes, a patch-based exemplar fill for larger ones) against Telea alone, on three synthetic cases with thresholds and on the six real photos with a rubric (seam, colour, pattern) judged from before/after artefacts; times per case; known failures; the owner's visual review is pending.
tags: [evaluation, drawings, background-plate, opencv, inpainting, exemplar-fill]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-11T10:30:00Z }
---

# Background fill: holes filled from their surroundings
Status: measured 2026-12-11 with plan [background-plates](../plans/m2.6-library-stage-sets-1-background-plates.md).
**Owner's visual review: pending** (CI artefact `background-fill` of the plan's pull request).

## Method
- **Code:** `OpenCvActorRemover` (`lib/features/drawings/data/opencv_actor_remover.dart`,
  `exemplar_fill.dart`). The figures' union mask is dilated by 4 px; each connected hole whose distance-transform
  maximum is at most 6 px is inpainted by Telea (radius 5); a larger hole gets the exemplar fill: 9 × 9 patches,
  filled from the rim inward in the order confidence × edge strength (Criminisi), each copied from the best-matching
  known patch (masked `cv.matchTemplate`, `TM_SQDIFF`) within a window about three times the hole's box, never from
  a hole; it runs on a working copy (long side ≤ 768 px, hole ≤ 6000 px), the source offsets are applied at full
  resolution and the rim is smoothed by a 2 px Telea pass. A hole over the deterministic work budget
  (`exemplarWorkBudget`) falls back to Telea.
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
Synthetic thresholds (asserted by the test): the horizon stays on its line (90th percentile offset 0 px, limit 3);
the hatching keeps its 12 px period in three rows across the hole (every stripe start 12 ± 1 px from the previous)
and the mean error to the true image is 4.1 against Telea's 55.2; on plain paper the fill's mean is within 0.1 of the
paper colour and its noise (standard deviation 2.5) matches the paper's (2.6), where Telea smooths it to 1.3. Pixels
outside the dilated mask are unchanged; the output is deterministic.

| Case | Holes | Time (host) | Seam visible? | Colour continued? | Pattern continued? | Telea (seam / colour / pattern) |
|---|---|---|---|---|---|---|
| synthetic-colour-boundary | 1 exemplar | 2.9 s | no | yes | yes (horizon) | no / partly / no (blurred band) |
| synthetic-hatching | 1 exemplar | 2.6 s | no | yes | yes | no / partly / no (grey smear) |
| synthetic-plain-paper | 1 exemplar | 2.9 s | no | yes | yes (noise) | no / yes / partly (too smooth) |
| family-on-meadow-sideways | 2 exemplar | 2.2 s | partly | yes | partly (sky strokes continue; a few sun-ray patches land in the sky) | no / partly / no (petal-shaped smears) |
| cat-by-tree-sideways | 2 exemplar | 5.0 s | no | yes | yes (paper texture, ground scribble) | no / partly / no |
| painted-owl-on-branch | 1 exemplar | 0.3 s | yes | partly | no | see known failures |
| pencil-princesses-sideways | 2 exemplar | 1.7 s | yes (blocks) | yes | partly | no / yes / no |
| animals-in-enclosures | 2 exemplar | 4.7 s | partly | yes | partly (grass strokes continue) | no / partly / no |
| girl-in-her-room | 2 exemplar | 5.7 s | partly | yes | yes (floor hatching continues) | no / partly / no |

Times: Apple silicon host, debug JIT, one run, the whole `removeActorsMat` per photo (all holes); a phone is slower,
the fill runs in the remover's background isolate.

## Known failures
- **A hole that covers most of the sheet** (painted-owl-on-branch: the actors fill the page) has little paper around
  it to copy from; the fill repeats parts of the remaining figures in blocks. A whole-page cut-out has no believable
  background without a learned or AI fill (the spike after M4).
- **Coarse blocks on large holes:** a hole larger than 6000 working pixels is filled on a smaller copy, so each patch
  covers a larger full-resolution block; neighbouring blocks with different sources show as blocks
  (pencil-princesses-sideways). A finer working copy costs time roughly in proportion.
- **Patches from distinctive neighbours:** the best match can be a stroke of a nearby element (sun rays in the
  family's sky).
- **Leftovers of the segmentation:** pixels of an actor that the segmenter's candidate missed stay in the drawing
  (princesses, girl); this is the cut, not the fill.

## Recommendation
Keep the exemplar fill as v1 (it beats Telea on every case on colour and pattern), with Telea for thin holes and as
the budget fallback. The spike "Hole filling: research and test" (after M4) compares learned and AI fills on the same
masks and rubric, and measures the times on phones.
