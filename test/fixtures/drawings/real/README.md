# Real drawings: test cases and expected results

Six photos of real children's drawings, provided by the owner on 2026-12-08 for M2 (crop, segmentation, review,
backdrops). **This repository is public:** add only drawings the owner is happy to publish, with no names,
signatures, faces or home details, and no location metadata. These files are JPEG (quality 92), re-encoded from
screenshots, so they carry no camera metadata.

"Up" below means the drawing's own up. Three photos are sideways: the family turns them with the rotate button in the
capture step (automatic orientation is not expected in M2).

Kinds follow the app: **actor** (moves, may speak), **prop** (a small thing an actor may hold or use), **background
element** (scenery for backdrops). Where a kind is a judgement call, both are acceptable.

## family-on-meadow-sideways.jpg
- **Photo:** sideways (the drawing's up is the photo's right side); the sheet fills the frame, a little table at the
  top-right corner.
- **Actors (5):** five people standing in a row on the hill line, tallest to smallest.
- **Background elements:** the green hill (scribbled area with its curved outline), the sun with rays, the rainbow
  with its cloud, the small object at the hill's far end (bench or table).
- **Hard parts:** the blue sky scribble touches every figure's outline; the figures are mostly white inside, so their
  fill and the sky must not merge; the hill line runs under their feet.
- **Ideal (prose):** each person is one clean cut-out (outline included, sky scribble excluded); the sun and the rainbow are
  separate elements; the actor-free backdrop shows sky and hill without person-shaped smears.
- **Acceptable (prose):** sky scribble fragments stuck to an outline, removable with one "refine edge" or a brush stroke.

## cat-by-tree-sideways.jpg
- **Photo:** sideways (up is the photo's right side); the sheet fills the frame; soft shadows on the paper.
- **Actor (1):** the cat (with its tail and stripes).
- **Background element:** the grey pencil scribble. In the upright view it lies under the cat like ground (earlier
  read as a tree trunk in the sideways photo; to confirm with the owner). **Props or decoration:** three small red
  hearts.
- **Hard parts:** the cat sits on the grey scribble (its paws touch it); the scribble is light grey pencil, low
  contrast; the paper has an uneven light gradient.
- **Ideal (prose):** the hearts are three small elements (or one merged group); the ground is its own element.
- **Acceptable (prose):** the hearts are dropped as specks (they can be added with "lasso new").

## painted-owl-on-branch.jpg
- **Photo:** upright; wrinkled sheet with a curled bottom-right corner, wooden table visible on the right and at the
  top: a good paper-crop case.
- **Actor (1):** the painted owl with both wings and its feet.
- **Background elements:** the black branch line; **props or decoration:** three red hearts, the pink leaf, the black
  spider or star at the top left.
- **Hard parts:** paint without outlines (the wings are loose brush strokes with white gaps); the right wing overlaps
  the large red heart and touches the leaf; the feet stand on the branch.
- **Ideal (prose):** the owl with both wings as one figure, without the heart, leaf or branch; the white gaps inside the wings
  filled (part of the owl); the large heart separate from the wing.
- **Acceptable (prose):** the wing–heart edge needs one cut line or "refine edge"; the feet may lose a few pixels at the branch.

## pencil-princesses-sideways.jpg
- **Photo:** sideways (up is the photo's right side); crumpled sheet, wooden table visible at the left and bottom,
  one paper corner outside the photo: crop must handle a partly cut-off sheet (fallback or a manual corner).
- **Actors (5):** four princesses with crowns (one large at the photo's bottom) and the small child figure between them.
- **Props or background elements:** the picture frame with a smiley, the cupcake or heart, the small box with
  curls, the tick mark, the squiggle, the tree or branch at the photo's right edge.
- **Hard parts:** pencil outlines only, no fill (holes must be filled to get solid figures); thin, light lines with
  gaps; the two upper princesses nearly touch; crumpling creates grey shading.
- **Ideal (prose):** each princess and the child as one solid figure; gaps in the outlines bridged; small objects separate.
- **Acceptable (prose):** a princess whose outline has a big gap needs one lasso or brush fix; small marks dropped as specks.

## animals-in-enclosures.jpg
- **Photo:** upright (landscape); the table shows along the top edge; paper slightly wavy.
- **Actors (5):** the bunny, the frog, the owl in the big enclosure; the two red birds in the small one.
- **Props:** the brown box the bunny peeks over (or background element), the small house between the birds.
- **Background elements:** both fences (oval enclosures), the grey path, the yellow grass scribble, the sun.
- **Hard parts:** the fence line touches or passes behind the frog and the owl; the bunny is partly hidden by the box
  (the cut-out stops at the box edge); actors stand on the grey shading inside the enclosure; small birds close to
  the house.
- **Ideal (prose):** five separate animals without fence pieces; the box separate from the bunny; the fences as background
  elements; the actor-free backdrop keeps both enclosures intact.
- **Acceptable (prose):** fence posts attached to an animal, removed with a brush; the bunny and the box as one candidate
  split with one cut line.

## girl-in-her-room.jpg
- **Photo:** upright (portrait); the sheet fills the frame.
- **Actor (1):** the girl (holding a small object). The small round toy figure by the TV stand may be an actor or a prop.
- **Background elements:** the ceiling lamp, two windows, the wardrobe, the clothes rack, the bed with the clock, the
  TV on its stand, the chair, the chest of drawers with a cup, the bedside lamp with its cable, the box on the floor,
  the pink floor scribble.
- **Hard parts:** many background elements, several touching each other (bed and rack, lamp cable); the girl's feet
  stand on the pink floor scribble; the best case for "actors removed" and for the backdrop composer.
- **Ideal (prose):** the girl as one figure (hair strands included, floor scribble excluded); the furniture as separate
  elements; the actor-free backdrop is the empty room without a girl-shaped smear on the pink floor; the composer can
  build two different rooms from subsets of the furniture.
- **Acceptable (prose):** touching furniture pieces come out as one element (the composer still works with groups).

## Ground truth: expected.json
`expected.json` holds per photo, written by the refinement plan (`docs/plans/m2.5-figure-model-library-3-segmentation-refinement.md`) from the
straightened sheets and **to be confirmed by the owner**:
- `quarterTurns`: counter-clockwise quarter turns that stand the drawing upright (1 for the sideways photos);
- `fullFrame`: the sheet fills the frame, so the 3 % inset fallback is the expected crop;
- `corners`: the four paper corners in normalized photo coordinates (0..1; top left, top right, bottom right, bottom
  left of the photo as stored), where the sheet's edge meets the photo border if a corner lies outside the photo;
- `actors`: per listed actor a `name`, an approximate `box` `[x0, y0, x1, y1]` and one `seed` point `[x, y]` inside
  the figure, both normalized (0..1) to the straightened, upright sheet, so small crop differences don't matter.

`test/support/real_photos.dart` loads it and computes the criteria below.

## Measured criteria
The actors above are measured against `expected.json` (box IoU between a candidate's box and the ground-truth box,
both normalized to the straightened sheet); the "(prose)" lines describe what isn't measured (background elements,
actor-free backdrops) and are judged by eye.
- **Paper:** every corner within 3 % of the photo's long side of the ground truth; full-frame sheets within 4 % with
  the 3 % inset fallback (`opencv_paper_test.dart`).
- **Ideal (automatic):** one candidate with box IoU >= 0.7 that holds no other actor's seed point. Measured and
  reported per photo (`opencv_segmenter_test.dart`; on CI also in the job summary of the segmentation integration
  test), not asserted.
- **Acceptable (with seed taps):** after "Tap figures" and "Separate", one part with box IoU >= 0.6 that holds no
  other actor's seed. Measured two ways: **A** with one tap per listed actor (a single tap alone in its figure
  separates the tapped part from the rest), and **B** with one tap per actor plus one tap on each background element
  that is merged with an actor (`background` in `expected.json`: the scribble, fence or furniture a figure is stuck
  to). Taps reach 1.5 % of the working long side (a finger). Both are asserted for every actor
  (`opencv_figure_cutter_test.dart`), except the known gaps below, which the test skips by name with their reason.
- The synthetic quality bar (`synthetic_sheets_test.dart`, `opencv_segmenter_test.dart`) stays met; segmentation
  stays under 3 s for a 2048 px drawing on the CI devices (10 s fails).

## Results (plan segmentation-refinement, 2026-12-10)
| Photo | Corner error | Ideal | Acceptable A (taps) | Acceptable B (taps) | Known gaps A (IoU) | Known gaps B (IoU) |
| --- | --- | --- | --- | --- | --- | --- |
| family-on-meadow-sideways | 3.6 % (inset) | 0/5 | 1/5 (5) | 3/5 (10) | tallest 0.56, middle 0.58, second smallest 0.13, smallest 0.17 | middle 0.58, second smallest 0.17 |
| cat-by-tree-sideways | 3.8 % (inset) | 0/1 | 1/1 (1) | 0/1 (2) | none | cat 0.43 |
| painted-owl-on-branch | 2.2 % | 1/1 | 1/1 (1) | 1/1 (1) | none | none |
| pencil-princesses-sideways | 2.8 % | 0/5 | 1/5 (5) | 1/5 (5) | left 0.56, with star 0.43, child 0.22, with glasses 0.55 | same |
| animals-in-enclosures | 1.2 % | 0/5 | 0/5 (5) | 0/5 (10) | bunny 0.23, frog 0.30, owl 0.52, birds 0.51 and 0.19 | bunny 0.11, frog 0.26, owl 0.53, birds 0.58 and 0.40 |
| girl-in-her-room | 3.8 % (inset) | 0/1 | 1/1 (1) | 1/1 (3) | none | none |
| **Total** | all pass | **1/18** | **5/18** | **6/18** | 13 | 12 |

How it got there: with the first version of the tool (a tap alone in its figure changed nothing) A was 2/18; adding
the background taps (B) raised it to 5/18; letting a single tap separate its part (the rest of the figure seeded
automatically far from the tap along the outline relief) raised A to 5/18 and B to 6/18. A first attempt at the
single tap (the rest seeded at distance-transform peaks) raised no count and was replaced. Per actor the best of A and
B covers 7/18 (the cat passes with one tap but not with the extra ground tap, which makes a two-seed split through its
paws; the family's tallest and smallest pass only with B).

Why the gaps stay: the animals sit inside fences that run behind and through them, so every split leaves fence
pieces on an animal (its box grows); in the princesses, two princesses are one figure whose two-seed split is uneven,
the child merges with the large princess's body, and the princess with glasses is over-split into top and legs by the
automatic watershed; two of the family's people are joined to the rainbow and the hill line through each other.
Before this plan: ideal 1/18, corner errors up to 4.0 % (princesses, animals: inset fallback). The colour and
stroke-width cues were tried and removed: neither raised a count (numbers in the plan's execution notes).

## How the tests use these files
- **Automatic:** the capture and segmentation code runs on every file without errors and within its time bound;
  candidate counts stay in a plausible range (at least the number of actors listed above, at most 24); the measured
  criteria above; the outline images per file are saved as CI artifacts so the results can be judged by eye in each
  PR.
- **Manual (owner, pending):** confirm `expected.json` and the cat description; try the seed taps on a phone.
