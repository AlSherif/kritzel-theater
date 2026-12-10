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
- **Ideal:** each person is one clean cut-out (outline included, sky scribble excluded); the sun and the rainbow are
  separate elements; the actor-free backdrop shows sky and hill without person-shaped smears.
- **Acceptable:** sky scribble fragments stuck to an outline, removable with one "refine edge" or a brush stroke.

## cat-by-tree-sideways.jpg
- **Photo:** sideways (up is the photo's right side); the sheet fills the frame; soft shadows on the paper.
- **Actor (1):** the cat (with its tail and stripes).
- **Background element:** the grey pencil tree trunk. **Props or decoration:** three small red hearts.
- **Hard parts:** the cat's back touches the trunk; the trunk is light grey pencil, low contrast; the paper has an
  uneven light gradient.
- **Ideal:** the cat comes out as one figure without trunk pixels (the touching edge split by watershed or one cut
  line); the trunk is its own element; the hearts are three small elements (or one merged group).
- **Acceptable:** the hearts are dropped as specks (they can be added with "lasso new").

## painted-owl-on-branch.jpg
- **Photo:** upright; wrinkled sheet with a curled bottom-right corner, wooden table visible on the right and at the
  top: a good paper-crop case.
- **Actor (1):** the painted owl with both wings and its feet.
- **Background elements:** the black branch line; **props or decoration:** three red hearts, the pink leaf, the black
  spider or star at the top left.
- **Hard parts:** paint without outlines (the wings are loose brush strokes with white gaps); the right wing overlaps
  the large red heart and touches the leaf; the feet stand on the branch.
- **Ideal:** the owl with both wings as one figure, without the heart, leaf or branch; the white gaps inside the wings
  filled (part of the owl); the large heart separate from the wing.
- **Acceptable:** the wing–heart edge needs one cut line or "refine edge"; the feet may lose a few pixels at the branch.

## pencil-princesses-sideways.jpg
- **Photo:** sideways (up is the photo's right side); crumpled sheet, wooden table visible at the left and bottom,
  one paper corner outside the photo: crop must handle a partly cut-off sheet (fallback or a manual corner).
- **Actors (5):** four princesses with crowns (one large at the photo's bottom) and the small child figure between them.
- **Props or background elements:** the picture frame with a smiley, the cupcake or heart, the small box with
  curls, the tick mark, the squiggle, the tree or branch at the photo's right edge.
- **Hard parts:** pencil outlines only, no fill (holes must be filled to get solid figures); thin, light lines with
  gaps; the two upper princesses nearly touch; crumpling creates grey shading.
- **Ideal:** each princess and the child as one solid figure; gaps in the outlines bridged; small objects separate.
- **Acceptable:** a princess whose outline has a big gap needs one lasso or brush fix; small marks dropped as specks.

## animals-in-enclosures.jpg
- **Photo:** upright (landscape); the table shows along the top edge; paper slightly wavy.
- **Actors (5):** the bunny, the frog, the owl in the big enclosure; the two red birds in the small one.
- **Props:** the brown box the bunny peeks over (or background element), the small house between the birds.
- **Background elements:** both fences (oval enclosures), the grey path, the yellow grass scribble, the sun.
- **Hard parts:** the fence line touches or passes behind the frog and the owl; the bunny is partly hidden by the box
  (the cut-out stops at the box edge); actors stand on the grey shading inside the enclosure; small birds close to
  the house.
- **Ideal:** five separate animals without fence pieces; the box separate from the bunny; the fences as background
  elements; the actor-free backdrop keeps both enclosures intact.
- **Acceptable:** fence posts attached to an animal, removed with a brush; the bunny and the box as one candidate
  split with one cut line.

## girl-in-her-room.jpg
- **Photo:** upright (portrait); the sheet fills the frame.
- **Actor (1):** the girl (holding a small object). The small round toy figure by the TV stand may be an actor or a prop.
- **Background elements:** the ceiling lamp, two windows, the wardrobe, the clothes rack, the bed with the clock, the
  TV on its stand, the chair, the chest of drawers with a cup, the bedside lamp with its cable, the box on the floor,
  the pink floor scribble.
- **Hard parts:** many background elements, several touching each other (bed and rack, lamp cable); the girl's feet
  stand on the pink floor scribble; the best case for "actors removed" and for the backdrop composer.
- **Ideal:** the girl as one figure (hair strands included, floor scribble excluded); the furniture as separate
  elements; the actor-free backdrop is the empty room without a girl-shaped smear on the pink floor; the composer can
  build two different rooms from subsets of the furniture.
- **Acceptable:** touching furniture pieces come out as one element (the composer still works with groups).

## Ground truth: expected.json
`expected.json` holds per photo, written by the refinement plan (`docs/plans/segmentation-refinement.md`) from the
straightened sheets and **to be confirmed by the owner**:
- `quarterTurns`: counter-clockwise quarter turns that stand the drawing upright (1 for the sideways photos);
- `fullFrame`: the sheet fills the frame, so the 3 % inset fallback is the expected crop;
- `corners`: the four paper corners in normalized photo coordinates (0..1; top left, top right, bottom right, bottom
  left of the photo as stored), where the sheet's edge meets the photo border if a corner lies outside the photo;
- `actors`: per listed actor a `name`, an approximate `box` `[x0, y0, x1, y1]` and one `seed` point `[x, y]` inside
  the figure, both normalized (0..1) to the straightened, upright sheet, so small crop differences don't matter.

`test/support/real_photos.dart` loads it and computes the criteria below.

## How the tests use these files
- **In the M2 batch (automatic):** the capture and segmentation code runs on every file without errors and within
  its time bound; candidate counts stay in a plausible range (at least the number of actors listed above, at most
  24); the outline images per file are saved as CI artifacts so the results can be judged by eye in each PR.
- **Refinement session (later, with the owner):** approximate boxes or masks for the listed actors are added here,
  the thresholds are tuned against them, and the "ideal" and "acceptable" lines above become pass criteria, together
  with a manual test on a phone and a tablet.
