# Made-up drawings: test cases and expected results

17 made-up "phone photos of children's drawings", generated on 2026-12-22 to replace the real photos in the repository
(sample pack, test fixtures, evaluation pictures; plan `replace-real-drawings`). **No child drew these:** every stroke, the paper, the table, the light
and the camera are computed by the scripts in `tool/made_up_drawings/` (Python, numpy, OpenCV), from fixed seeds. No image was loaded,
traced or embedded, and no AI image service was used (`sources.json`), so no third-party pixels are in any image. The files are JPEG (quality 92) without metadata.

"Up" below means the drawing's own up. Six photos are sideways (three with up at the photo's right side, three at its left).
The last five photos are the movement set (owner, 2026-12-22): water with boats, a street with vehicles, a sky full of
flying things, a beach and a road by a river, so that every kind of movement has scenery to happen in.
The images are published under CC0 1.0 (`LICENSE-images.md`); the generator scripts follow the repository's licence.
Kinds follow the app: **actor**, **prop**, **background element** (`scenery` in `expected.json`).

## Files
- `<name>.jpg`: the photo.
- `<name>/truth.json`: `expected`, `lights` and `mouths` entries for the photo in the shapes of the repository's
  `expected.json`, `lights.json` and `mouths.json`, the list of masks, the profile, medium, assumed age and seed.
- `<name>/masks/<n>.png`: one mask per figure, 8-bit greyscale (0 or 255) at the straightened, upright sheet with its
  long side at 1024 px, the format of `model-masks/<name>/<n>.png`. `n` counts the actors first, then the items, in the
  order of `expected.json`. These are the figures' true pixels (outline figures filled, parts hidden behind another
  figure left out), not a model's answer and not indexed by scan finding; recorded model masks have to be made again.
- `<name>/overlay.jpg`, `<name>/zones.jpg`, `<name>/meta.json` are not committed: the generator writes them (the
  straightened sheet with masks, boxes, seeds, region points, light boxes and background seeds; the stage zones; the
  descriptions this README's photo sections come from). Rebuild: `tool/made_up_drawings/README.md`.
- `expected.json`, `lights.json`, `mouths.json`: the same entries for all photos, in the repository's file shapes;
  `mouths.json` keeps only the actors the app asks parts for (see "Mouths").
- `scan-answers/<name>.json`: the default model's recorded scan answer per photo (see "Recorded answers").
- `model-masks/<name>/<finding>.png` with `manifest.json`: the cut-out model's recorded masks (see "Recorded answers").
- `parts-answers/<name>.json`: the sample pack's recorded parts answers for its eight photos (see "Recorded answers").
- `zones.json`: figure size classes and stage zones for all photos (see "Size classes and stage zones").
- `LICENSE-images.md`, `sources.json`: the images' licence (CC0 1.0) and the record that no third-party pixels are in them.
- `contact-sheet.jpg`: all photos on one sheet.

Boxes enclose the whole figure with a margin of 1 % of the sheet. Seeds lie inside the figure; region points (`head`,
`middle`, `lower`) lie on the figure's own strokes. No actor's mask holds another actor's seed or region point (checked by
the generator). Corners of a sheet that leaves the frame are where its edge meets the photo border; for `fullFrame`
photos they are the photo's corners and the truth is normalized to the photo.

## Size classes and stage zones

Drafted for the spike on figure sizes and stage zones; in `truth.json` per photo and combined in `zones.json`:
- `figures`: one entry per figure, `index` being its mask number (actors first, then items): `name`, `kind`, `what` (a plain
  noun, e.g. "sailing boat"), `typical_height_m` (a sensible real-world height in metres; `null` for sky bodies, which
  also carry `sky_body: true`, and for the elephant's ground strokes) and `moves`: `walks`, `flies`, `swims`, `floats` (on a
  water surface), `drives` (on a road) or `fixed`.
- `horizon_y`: where ground or water meets the sky, 0..1 from the top of the straightened, upright sheet; `null` for
  pictures without a horizon (interiors, the tanks, the dog on its rug).
- `zones`: a list of `{kind, label, polygon}`; `kind` is `sky`, `ground`, `water`, `road` or `surface` (a rug, a table
  top); `polygon` is a list of `[x, y]` points normalized like the boxes (0..1 of the straightened, upright sheet), clipped
  to the sheet. A zone is the area figures may move in: fly in `sky`, walk on `ground` and `surface`, swim in and float on
  `water`, drive on `road`. Zones are bands drawn by hand from the scene's layout, not pixel-exact masks of the scribbles.
- Judgement calls: the heights are typical values (a knight 1.8 m, a dragon 4 m, a toy castle 0.15 m); a rocket and
  balloons count as `flies`, a starfish and a crab as `walks`, a ladybird as `walks` or `flies` as drawn; a boat with its
  rower is one figure with the boat's height.

## Coverage of the difficulty profile

| Profile of the real set | Made-up photos |
| --- | --- |
| sideways photos | knights-and-dragon-sideways, pencil-robots-sideways, street-with-cars-sideways (up = right); dog-on-a-rug-sideways, finger-paint-caterpillar-sideways, road-by-the-river-sideways (up = left) |
| movement: floats and swims (water) | boats-on-the-lake (sailing boat, rowing boat, steamship, duck, fish), beach-day (boat, dolphin, swimmer), road-by-the-river-sideways (canoe, ducks, fish), sea-animals-in-tanks |
| movement: drives (road) | street-with-cars-sideways (car, bus, bike), road-by-the-river-sideways (tractor, lorry) |
| movement: flies (sky) | kite-over-the-meadow (kite, plane, birds, butterflies, hot-air balloon), boats-on-the-lake (gull), beach-day (gulls), road-by-the-river-sideways (heron) |
| movement: walks (meadow, sand, pavement) | all outdoor scenes; beach-day (sand), street-with-cars-sideways (pavement), kite-over-the-meadow and road-by-the-river-sideways (meadow) |
| scenery mixes | beach-day (sea, sand, sky), road-by-the-river-sideways (sky, meadow, road, bank, river), boats-on-the-lake (lake, far shore, sky) |
| light, low-contrast graphite; figure on a grey pencil ground | dog-on-a-rug-sideways |
| outlines touch a sky scribble, a hill line or a rainbow | knights-and-dragon-sideways (sky, hill), night-camp-with-moon (night sky, grass), pony-under-a-rainbow (rainbow, grass) |
| painted figure with filled areas, wrinkled sheet, curled corner, table (crop case) | painted-elephant-with-balloons; also finger-paint-caterpillar-sideways, snail-garden-watercolour |
| thin crossing pencil lines, open outlines, figures close together, sheet partly outside | pencil-robots-sideways |
| interior with furniture next to a person | boy-in-the-kitchen, birthday-table |
| many figures in separate areas | sea-animals-in-tanks |
| light sources | sun: knights, elephant, tadpole-family, snail, caterpillar, pony; moon, stars, fire, lantern: night-camp; lamp, candle: kitchen; lamp: tanks; candles: birthday; stars: robots |
| faces with clear mouths | tadpole-family, birthday-table, night-camp-with-moon, knights-and-dragon-sideways |
| paper-crop cases (table visible) | elephant, robots, night-camp (all four sides), tanks, snail, caterpillar, pony (carpet, punched holes) |

## knights-and-dragon-sideways.jpg
- **Photo:** sideways (the drawing's up is the photo's right side); the sheet fills the frame; a soft arm shadow at the bottom left. (1160 x 1680 px; drawn as a child of about 6 would, in coloured pencil.)
- **Actors (4):** three knights with helmet, sword and shield standing on the hill line, tallest to smallest, and the green dragon breathing fire.
- **Background elements:** the grey tower with its flag, the sun with rays; the hill line with the green scribble below and the blue sky scribble are textures, not items.
- **Hard parts:** the blue sky scribble touches the knights' outlines and their swords; the knights are white inside, so their inside and the paper must not merge with the sky; the hill line runs under every foot; the dragon's flames reach towards the small knight.
- **Ideal (prose):** each knight is one clean cut-out with helmet plume, sword and shield, without sky scribble; the dragon with its tail, wing and flames is one figure; the actor-free backdrop keeps sky, hill and tower without knight-shaped smears.
- **Acceptable (prose):** sky scribble fragments stuck to an outline or a sword, removable with one "refine edge" or a brush stroke; the flames cut off the dragon.
- **Truth:** 4 actors, 2 items, 4 background seeds, 1 lights (0 optional), 4 mouth entries; `quarterTurns` 1, `fullFrame` true.

## dog-on-a-rug-sideways.jpg
- **Photo:** sideways (the drawing's up is the photo's left side); the sheet fills the frame; a strong light gradient and two soft shadows on the paper. (1280 x 1680 px; drawn as a child of about 5 would, in graphite pencil, a little red coloured pencil.)
- **Actor (1):** the dog (floppy ears, spots, curled tail, red collar).
- **Background element:** the grey pencil rug with its fringe (a texture, not an item). **Props:** the ball, the bone, the food bowl.
- **Hard parts:** all four paws stand in the grey rug scribble; the graphite is light and low in contrast; the light falls off across the sheet, so one threshold does not fit both ends; the ears and spots are shaded in the same grey as the rug.
- **Ideal (prose):** the dog is one figure with ears, tail, paws and collar, without the rug; ball, bone and bowl are three small elements; the rug stays in the backdrop.
- **Acceptable (prose):** the paws lose a few pixels at the rug or carry a strip of it, fixed with one "refine edge"; the bowl's kibble dropped as specks.
- **Truth:** 1 actors, 3 items, 1 background seeds, 0 lights (0 optional), 1 mouth entries; `quarterTurns` 3, `fullFrame` true.

## painted-elephant-with-balloons.jpg
- **Photo:** upright; wrinkled sheet with a curled bottom-left corner, wooden table visible on the left and at the bottom, the sheet's top and right edges leave the frame: a paper-crop case. (1190 x 1290 px; drawn as a child of about 5 would, in poster paint.)
- **Actor (1):** the painted grey-blue elephant with its ear, raised trunk, four legs and tail.
- **Background elements:** the brown ground strokes, the green bush, the sun with short rays; **props or decoration:** three balloons (red, yellow, blue) with strings, the black bird.
- **Hard parts:** paint without outlines (the ear is loose brush strokes with white gaps); the trunk overlaps the red balloon; the back leg touches the bush; the feet stand in the ground strokes; dry-brush streaks let paper show inside the body.
- **Ideal (prose):** the elephant with ear, trunk and tail as one figure, without the balloon, bush or ground; the white gaps inside the ear filled (part of the elephant); the red balloon separate from the trunk.
- **Acceptable (prose):** the trunk–balloon edge needs one cut line or "refine edge"; the feet may lose a few pixels at the ground; the balloon strings are dropped.
- **Truth:** 1 actors, 7 items, 0 background seeds, 1 lights (0 optional), 1 mouth entries; `quarterTurns` 0, `fullFrame` false.

## pencil-robots-sideways.jpg
- **Photo:** sideways (the drawing's up is the photo's right side); crumpled sheet, dark wooden table visible at the left and bottom, the sheet's top-right corner lies outside the photo: the crop must handle a partly cut-off sheet. (1150 x 1290 px; drawn as a child of about 7 would, in graphite pencil, outlines only.)
- **Actors (4):** the big robot with spring arms and wheels, the round robot with a spiral on its belly, the alien with three eyes and tentacle legs, the small robot dog.
- **Props or background elements:** the rocket, the planet with a ring, three stars, the small flag; the ground line, the antenna ray and the craters are textures.
- **Hard parts:** pencil outlines only, no fill (holes must be filled to get solid figures); several outlines stay open (the big robot's body and one leg, the round robot's head, the alien's body); the big robot's spring arm crosses the round robot's hand; the ground line runs through every foot and the antenna ray crosses the round robot's antenna; crumpling creates grey shading.
- **Ideal (prose):** each robot, the alien and the robot dog as one solid figure; gaps in the outlines bridged; the rocket, planet, stars and flag separate.
- **Acceptable (prose):** the two robots come out as one candidate and need one cut line where the arms cross; an open outline needs one lasso or brush fix; stars dropped as specks.
- **Truth:** 4 actors, 6 items, 0 background seeds, 3 lights (0 optional), 4 mouth entries; `quarterTurns` 1, `fullFrame` false.

## sea-animals-in-tanks.jpg
- **Photo:** upright (landscape); the table shows along the top edge; paper slightly wavy. (1220 x 910 px; drawn as a child of about 6 would, in felt-tip pens with coloured pencil and wax crayon fills.)
- **Actors (6):** the octopus, the striped fish, the starfish behind the rock and the crab in the big tank; the blue fish and the green fish in the small one.
- **Props:** the rock the starfish looks over (or background element), the small castle between the two fish. **Background elements:** both tanks (blue rectangles), the sea plant, the lamp over the tank; the water and sand scribbles and the bubbles are textures.
- **Hard parts:** the big tank's line passes behind the octopus's arms and touches the crab's claw; the starfish is partly hidden by the rock (the cut-out stops at the rock's edge); the crab and the octopus's arms stand in the sand scribble; the sea plant touches the striped fish's tail; small fish close to the castle.
- **Ideal (prose):** six separate animals without tank lines; the rock separate from the starfish; the tanks as background elements; the actor-free backdrop keeps both tanks intact.
- **Acceptable (prose):** a piece of the tank line attached to the octopus or the crab, removed with a brush; the starfish and the rock as one candidate split with one cut line.
- **Truth:** 6 actors, 6 items, 5 background seeds, 1 lights (0 optional), 6 mouth entries; `quarterTurns` 0, `fullFrame` false.

## boy-in-the-kitchen.jpg
- **Photo:** upright (portrait); the sheet fills the frame; folded once across the middle; the photographer's shadow along the bottom. (1284 x 1690 px; drawn as a child of about 7 would, in black felt-tip pen with coloured pencil fills.)
- **Actors (2):** the boy holding up a wooden spoon; the orange cat by the stove (may be an actor or a prop).
- **Background elements:** the ceiling lamp, the window with the moon, the clock, the shelf with cups, the fridge, the table, the chair, the stove with a pot and steam; **props:** the cake with a candle on the table, the cat's bowl; the floor scribble is a texture.
- **Hard parts:** many background elements, several touching each other (table and cake, chair and the boy's foot, stove and pot); the boy's hand reaches the cake's candle rays and his feet stand on the floor scribble; the fold runs through the boy's head; the best case for "actors removed" and for the backdrop composer.
- **Ideal (prose):** the boy as one figure (hair spikes and the spoon included, floor scribble excluded); the cat separate from the stove and the chair; the furniture as separate elements; the actor-free backdrop is the empty kitchen without a boy-shaped smear on the floor.
- **Acceptable (prose):** touching furniture pieces come out as one element (table with cake, stove with pot); the spoon cut off and added with one brush stroke.
- **Truth:** 2 actors, 10 items, 2 background seeds, 2 lights (1 optional), 2 mouth entries; `quarterTurns` 0, `fullFrame` true.

## night-camp-with-moon.jpg
- **Photo:** upright (landscape), turned a few degrees; dark wooden table visible on all four sides. (1240 x 930 px; drawn as a child of about 6 would, in wax crayon.)
- **Actors (3):** the girl in the red dress holding a lantern, the boy holding a stick over the fire, the sitting fox.
- **Background elements:** the campfire, the yellow tent, the crescent moon; **props or decoration:** five yellow stars; the dark blue night-sky scribble and the green grass scribble are textures.
- **Hard parts:** the dark blue sky scribble touches both children's heads and arms and the tent; the boy's stick reaches into the flames; the lantern's rays belong to the girl; everyone stands on the grass scribble; wax crayon lines are broad and broken by the paper's tooth.
- **Ideal (prose):** each child as one figure (lantern with the girl, stick with the boy) without sky or grass; the fox with its tail; fire, tent, moon and stars as separate elements, each light marked.
- **Acceptable (prose):** sky scribble fragments on a head, removed with one "refine edge"; the stick's tip left in the fire; small stars merged with the sky scribble.
- **Truth:** 3 actors, 8 items, 3 background seeds, 8 lights (0 optional), 3 mouth entries; `quarterTurns` 0, `fullFrame` false.

## tadpole-family.jpg
- **Photo:** upright (portrait); the sheet fills the frame; lightly creased, a soft shadow on the left. (1284 x 1700 px; drawn as a child of about 3 to 4 would, in wax crayon.)
- **Actors (5):** four tadpole people (a head with a face, legs and arms growing out of it): the big blue one, the red one, the small green one, the purple one; and the brown many-legged animal.
- **Background elements:** the sun with rays; **props or decoration:** the orange scribble knot; the green ground line and the blue rain strokes are textures.
- **Hard parts:** figures are outlines of single broad crayon lines whose ends overlap or miss; arms and fingers are thin lines far from the head; the big one's hand nearly reaches the red one's hand; the legs of the small ones end close to the ground line.
- **Ideal (prose):** each tadpole person as one figure with all its arms, fingers and legs; the animal with all its legs; the sun with its rays as one element.
- **Acceptable (prose):** fingers or a foot cut off and added with one brush stroke; the scribble knot dropped or cut as one blob.
- **Truth:** 5 actors, 2 items, 0 background seeds, 1 lights (0 optional), 5 mouth entries; `quarterTurns` 0, `fullFrame` true.

## birthday-table.jpg
- **Photo:** upright (landscape); the sheet fills the frame; flat paper, even light with a soft shadow at the top right. (1250 x 925 px; drawn as a child of about 8 would, in felt-tip pens.)
- **Actors (5):** four children with party hats (the girl with plaits standing at the left, the singing boy and the child with the tongue out sitting behind the table, the grinning boy standing at the right) and the dog under the table.
- **Background elements:** the table, the garland of pennants; **props:** the cake with five candles, the present, two cups, three balloons with strings.
- **Hard parts:** the two sitting children end at the table's edge (their outline is open there); the dog stands between the table's legs; the cake, cups and present stand on the table's line; hands reach towards the cake and a balloon string; saturated felt-tip fills in the same colours on figures and props.
- **Ideal (prose):** each child as one figure with hat, hair and arms, the sitting ones cut at the table's edge; the dog separate from the table's legs; cake, present, cups and balloons as separate elements; the candles marked as lights.
- **Acceptable (prose):** a sitting child comes with a strip of the table; a balloon string attached to a hand, cut with one line.
- **Truth:** 5 actors, 8 items, 1 background seeds, 1 lights (0 optional), 5 mouth entries; `quarterTurns` 0, `fullFrame` true.

## snail-garden-watercolour.jpg
- **Photo:** upright (landscape), turned a little; the paper is cockled from the water; a blue tablecloth shows as a narrow strip around the sheet. (1260 x 920 px; drawn as a child of about 8 would, in pencil outlines with watercolour over them.)
- **Actors (3):** the snail with its spiral shell and eye stalks, the butterfly, the ladybird.
- **Background elements:** three flowers (red, yellow, blue) with leaves, the sun with rays, the blue cloud; the green grass washes and blades are textures.
- **Hard parts:** the washes have soft, uneven edges and run past the pencil outlines; the snail's foot lies in the green grass wash and the colours meet; the snail's tail touches the yellow flower's stem; the ladybird's legs reach into the grass; pale washes (cloud, snail body) are low in contrast on cockled paper.
- **Ideal (prose):** the snail (shell, body, eye stalks) as one figure without grass; the butterfly with all four wings and feelers; the ladybird with its legs; flowers, sun and cloud as separate elements.
- **Acceptable (prose):** a strip of grass wash on the snail's foot, removed with one "refine edge"; the eye stalks cut off and added with a brush stroke.
- **Truth:** 3 actors, 5 items, 2 background seeds, 1 lights (0 optional), 3 mouth entries; `quarterTurns` 0, `fullFrame` false.

## finger-paint-caterpillar-sideways.jpg
- **Photo:** sideways (the drawing's up is the photo's left side); thick paper, wavy from the paint; the table shows at the right and at the top. (1150 x 1560 px; drawn as a child of about 3 to 4 would, in finger paint.)
- **Actors (2):** the caterpillar (a red head and seven green and yellow dabs with legs and feelers), the red ladybird with black dots.
- **Background elements:** two flowers made of dabs (pink, blue) on green stems, the sun with smeared rays, the blue cloud of dabs; the green finger strokes at the bottom and the blue rain dabs are textures.
- **Hard parts:** the caterpillar is a chain of separate dabs in two colours that only just touch; its legs reach into the green finger strokes; paint ridges and thin middles change brightness inside one dab; the flowers' petals are separate dabs too.
- **Ideal (prose):** the caterpillar as one figure from head to last dab, with feelers and legs; the ladybird with its head; each flower as one element with its stem.
- **Acceptable (prose):** the caterpillar comes out in two or three parts, joined with one brush stroke; legs merged with the grass strokes, cut with one line.
- **Truth:** 2 actors, 4 items, 1 background seeds, 1 lights (0 optional), 2 mouth entries; `quarterTurns` 3, `fullFrame` false.

## pony-under-a-rainbow.jpg
- **Photo:** upright (portrait); a sheet with two punched holes lying on a grey carpet, the carpet shows at the right and at the bottom. (1200 x 1660 px; drawn as a child of about 9 would, in coloured pencil.)
- **Actors (3):** the brown pony with a yellow mane and tail standing under the rainbow, the child in a purple dress holding out an apple, the blue bird sitting on the rainbow.
- **Background elements:** the rainbow (six bands), two clouds, the sun with a face and rays; **props:** two small flowers in the grass; the grass scribble and blades are textures.
- **Hard parts:** the pony's ear and head reach into the rainbow's inner bands; the bird's feet stand on the rainbow's top band; the child's apple and hand touch the rainbow's right foot; all hooves and feet stand on the grass scribble; fills run over the outlines.
- **Ideal (prose):** the pony with mane, tail and all four legs as one figure without rainbow or grass; the bird separate from the rainbow; the child with the apple; rainbow, clouds and sun as separate elements.
- **Acceptable (prose):** a piece of a rainbow band on the pony's ear or tail or under the bird, removed with one "refine edge"; the apple cut off and added with a brush stroke.
- **Truth:** 3 actors, 6 items, 2 background seeds, 1 lights (1 optional), 3 mouth entries; `quarterTurns` 0, `fullFrame` false.

## boats-on-the-lake.jpg
- **Photo:** upright (landscape); the table shows at the right and at the bottom. (1240 x 920 px; drawn as a child of about 7 would, in felt-tip pens with coloured pencil fills.)
- **Actors (6):** the sailing boat, the rowing boat with a rower, the steamship with two funnels and smoke, the duck, the jumping fish, the gull in the sky.
- **Background elements:** the lighthouse on the far shore, the sun, the cloud; **props:** the red buoy; the green far shore, the water line and the blue water scribble with wave lines are textures.
- **Hard parts:** every hull sits in the blue water scribble and wave lines touch it; the oars reach far out of the rowing boat into the water; the ship's smoke is pale pencil; the fish's splash lines are water-coloured; the lighthouse stands on the shore line.
- **Ideal (prose):** each boat as one figure (mast, sail, oars, funnels and smoke included) without water; the duck and the fish separate from the wave lines; lighthouse, sun and cloud as separate elements.
- **Acceptable (prose):** a strip of water scribble under a hull, removed with one "refine edge"; the oars or the smoke cut off and added with a brush stroke.
- **Truth:** 6 actors, 4 items, 3 background seeds, 2 lights (0 optional), 4 mouth entries; `quarterTurns` 0, `fullFrame` false.

## street-with-cars-sideways.jpg
- **Photo:** sideways (the drawing's up is the photo's right side); the sheet fills the frame; lightly creased, a soft shadow in one corner. (1180 x 1660 px; drawn as a child of about 5 to 6 would, in wax crayon.)
- **Actors (4):** the red car, the yellow bus with two faces in its windows, the child on a blue bike, the woman walking a dog on the pavement.
- **Background elements:** the house with a red roof, the block of flats, the tree, the street lamp, the traffic light, the sun, the cloud; **props:** the bird; the grey road with its yellow dashes and the road's edge lines are textures.
- **Hard parts:** car, bus and bike stand in the grey road scribble and the yellow dashes run behind their wheels; the bus's roof touches the road's far edge line under the houses; the bike is thin lines with open wheels; the dog hangs on the woman's lead line.
- **Ideal (prose):** car, bus and the child with the bike as three figures without road; the woman with the lead and the dog as one figure (or two); the houses, tree and lamp as separate elements; the actor-free backdrop is the empty street.
- **Acceptable (prose):** grey road scribble on a wheel, removed with one "refine edge"; the dog cut off the lead and kept as its own figure.
- **Truth:** 4 actors, 8 items, 3 background seeds, 2 lights (1 optional), 3 mouth entries; `quarterTurns` 1, `fullFrame` true.

## kite-over-the-meadow.jpg
- **Photo:** upright (portrait); the sheet fills the frame; folded once lengthwise; a soft shadow at the top left. (1240 x 1700 px; drawn as a child of about 8 would, in coloured pencil.)
- **Actors (8):** the child holding the kite string, the kite with its tail, the plane, the blue bird, two butterflies, the hot-air balloon, the rabbit in the meadow.
- **Background elements:** the sun, two clouds; **props:** two small V-shaped birds; the meadow scribble, grass blades and flowers are textures.
- **Hard parts:** the kite's thin string runs across half the sheet into the child's hand; the kite's tail bows are small separate shapes on a line; the plane's trail dashes are loose; the child and the rabbit stand in the meadow scribble; butterflies are small.
- **Ideal (prose):** the kite with tail and string as one figure, cut from the child at the hand; the plane with wings and tail fin; each flying animal on its own; the meadow stays in the backdrop.
- **Acceptable (prose):** the child and the kite come out as one candidate joined by the string, split with one cut line; the string dropped; the V birds dropped as specks.
- **Truth:** 8 actors, 5 items, 2 background seeds, 1 lights (0 optional), 6 mouth entries; `quarterTurns` 0, `fullFrame` true.

## beach-day.jpg
- **Photo:** upright (landscape), turned a little; dark wooden table visible on all sides; paper wavy from the paint. (1250 x 930 px; drawn as a child of about 5 to 6 would, in poster paint.)
- **Actors (7):** the child with a bucket and the crab on the sand, the dolphin and the child with a swim ring in the sea, the sailing boat, two gulls in the sky.
- **Background elements:** the sandcastle with a flag, the parasol, the sun, the white cloud; **props:** the beach ball; the painted sky, sea and sand bands and the white wave strokes are textures.
- **Hard parts:** the whole sheet is painted: every figure lies on a painted band, so there is no paper to separate it; the cloud and the sail are white paint on blue; the dolphin is grey on blue with low contrast; the swimmer's ring and the hull sit in the sea colour; the sandcastle is a darker sand colour on sand.
- **Ideal (prose):** each figure cut from its band by colour; the sailing boat with mast and both sails; the dolphin with fin and tail; the three bands stay as the backdrop without figure-shaped holes.
- **Acceptable (prose):** the sandcastle or the dolphin need a lasso; a rim of sea colour around the swimmer, removed with one "refine edge".
- **Truth:** 7 actors, 5 items, 4 background seeds, 1 lights (0 optional), 6 mouth entries; `quarterTurns` 0, `fullFrame` false.

## road-by-the-river-sideways.jpg
- **Photo:** sideways (the drawing's up is the photo's left side); lightly creased sheet, wooden table at the left and at the bottom. (1160 x 1560 px; drawn as a child of about 9 would, in graphite pencil outlines with coloured pencil fills.)
- **Actors (9):** the cow and the sheep on the meadow, the tractor and the lorry on the road, the angler on the river bank, the canoe with two paddlers, the duck with three ducklings and the fish in the river, the heron in the sky.
- **Background elements:** the tree, the sun, the cloud; the hill line, meadow, grey road with dashes, river bank and the blue river scribble are textures.
- **Hard parts:** grey pencil outlines on coloured scribbles in every band; the vehicles' wheels stand in the grey road scribble (grey on grey); the angler's rod and line cross the bank line into the river; the paddles reach into the water scribble; the ducklings are small and close together; the sheep is an open wool outline.
- **Ideal (prose):** each animal and vehicle as one figure without its band's scribble; the canoe with both paddlers and paddles; the duck family as one group (or four figures); the angler with rod and line.
- **Acceptable (prose):** road scribble on the wheels, removed with one "refine edge"; the fishing line dropped; the ducklings merged with the duck.
- **Truth:** 9 actors, 3 items, 4 background seeds, 1 lights (0 optional), 7 mouth entries; `quarterTurns` 3, `fullFrame` false.

## Ground truth: expected.json
`expected.json` (version 2) holds per photo, written by the generator from the figures it drew (exact by construction):
- `quarterTurns`: counter-clockwise quarter turns that stand the drawing upright (1: up at the photo's right side,
  3: up at its left side);
- `fullFrame`: the sheet fills the frame, so the 3 % inset fallback is the expected crop;
- `corners`: the four paper corners in normalized photo coordinates (0..1; top left, top right, bottom right, bottom
  left of the photo as stored), where the sheet's edge meets the photo border if a corner lies outside the photo;
- `actors`: per actor a `name`, a `box` `[x0, y0, x1, y1]` around the whole figure and one `seed` point `[x, y]` inside
  it, both normalized (0..1) to the straightened, upright sheet, so small crop differences don't matter;
- `regions`: per actor one point `[x, y]` each on the figure's own strokes in its head or face (`head`), the middle of
  its body (`middle`) and its lowest part (`lower`), normalized like the seeds;
- `background`: one seed per background texture that touches an actor (the B taps below);
- `items`: per inanimate item or background element a `name`, a `kind` (`prop` or `scenery`), a `box` and a `seed` on
  its own strokes, normalized like the actors.

The actors' criteria are asserted; the items are measured and reported only. `test/support/test_photos.dart` loads the
file (`loadTruth`) and computes the criteria below. `zones.json` and the `figures`, `horizon_y` and `zones` entries of
each `truth.json` are read by no code yet (input for the figure size classes and stage zones spike).

## Whole-figure check
The owner, 2026-12-19: "no figure can have its face or middle or lower half cut off". `checkWholeFigure`
(`test/support/test_photos.dart`) measures each actor's figure as the family gets it:
1. **regions:** the mask holds the actor's `head`, `middle` and `lower` region points; a point counts as held when a
   mask pixel lies within a finger's radius of it (1.5 % of the sheet's long side);
2. **height:** the mask's box reaches the expected box's top and bottom within 5 % of the box's height plus the boxes'
   margin of 1 % of the sheet;
3. **clean:** it holds no other actor's seed or region point, and at most 1 % of its pixels lie in another figure's
   box outside its own.

Pass = all three; box IoU ≥ 0.6 stays a secondary number. Items have no region points: only (2) and (3) apply to them.

## Measured criteria
- **Paper:** every corner within 3 % of the photo's long side of the ground truth; full-frame sheets within 4 % with
  the 3 % inset fallback (`opencv_paper_test.dart`).
- **Ideal (automatic):** one candidate with box IoU >= 0.7 that holds no other actor's seed point. Measured and
  reported per photo (`opencv_segmenter_test.dart`; on CI also in the job summary of the segmentation integration
  test), not asserted.
- **Acceptable (with seed taps):** after "Tap figures" and "Separate", one part with box IoU >= 0.6 that holds no
  other actor's seed. Measured two ways: **A** with one tap per actor, and **B** with one tap per actor plus one tap
  on each background texture that touches an actor (`background` in `expected.json`). Taps reach 1.5 % of the working
  long side (a finger). Both are asserted for every actor (`opencv_figure_cutter_test.dart`), except the known gaps
  below, which the test skips by name with their reason.
- The synthetic quality bar (`synthetic_sheets_test.dart`, `opencv_segmenter_test.dart`) stays met; segmentation
  stays under 3 s for a 2048 px drawing on the CI devices (10 s fails).

## Mouths: mouths.json
Per actor that the app asks parts for (its cut-out at least `DrawingAnalysis.minPartsLongSide`, 200 px, on its long
side in the straightened drawing, and cut by the model path), whether its figure shows a drawn mouth (a mouth, a
beak, a snout's mouth); `null` where it can't be told (not counted). The mouths' live check
(`test/eval/mouths_eval_test.dart`) measures the parts request's `mouth` against it.

## Recorded answers
- `scan-answers/<name>.json`: the default model's scan answer (`meta/muse-ember-1.1`, effort `minimal`, the app's
  request and parser), recorded once on 2026-12-23 through OpenRouter with `data_collection: deny` (17 answers,
  0.0124 USD with a probe; `test/eval/ai_scan_eval_test.dart`). Offline tests use them in place of the AI: the cut
  assist, the figure proposals, the mouths, one-tap and free-model dry runs. Other models' answers are not recorded.
- `model-masks/<name>/<finding>.png`: the cut-out model's mask per finding of the recorded scan answer (EfficientSAM-S,
  the bundled model files, onnxruntime 1.32.0; `manifest.json` holds their hashes and the timings), made with
  `scripts/cut_out_sam.py --findings` at the working size. `RecordedFigureModel` serves them to the cut-out quality
  check, so `flutter test` needs no model run.
- `parts-answers/<name>.json`: the parts and mouths of the sample pack's actors (`tool/sample_stories`, plan
  `sample-pack-artefacts`, Decision 3) for the pack's eight photos: per finding of the recorded scan answer, the parsed
  answer as the parts record stores it. Asked once on 2026-12-29 as the one-tap chain asks them (one request per
  drawing, `meta/muse-ember-1.1`, effort `minimal`, German, the app's gateway with the word check and
  `data_collection: deny`): 29 actors, 8 requests, 0.0049 USD; the raw responses are kept outside the repository. The
  pack's build applies them offline.
- A new answer replaces the old one; the numbers below are then measured again.

## Results
Measured on 2026-12-23 with this repository's code (plan `replace-real-drawings`, Decision 5: the bars stay, the
assertions' floors are the measured values, and every miss is a known gap the test skips by name with its measured
number). Where macOS and the Linux CI runner differ (OpenCV), the floor is the lower count and a figure that passes
on only one of them is a known gap with both numbers: pony-under-a-rainbow/pony after the taps B is acceptable on
macOS and 0.41 on Linux, so B is 20/73 on macOS and 19/73 on Linux. Columns: candidates of the automatic segmentation; actors ideal (box IoU ≥ 0.7, automatic); actors
acceptable after the taps A and B (box IoU ≥ 0.6); items acceptable after the taps (reported only); actors that pass
the whole-figure check with the fallback cut (boxes and repair, no model) and with the model path (recorded masks).

| Photo | Actors | Items | Candidates | Ideal | Acceptable A | Acceptable B | Items A | Items B | Whole, fallback | Whole, model path |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| knights-and-dragon-sideways | 4 | 2 | 7 | 0 | 1 | 1 | 0 | 0 | 1 | 3 |
| dog-on-a-rug-sideways | 1 | 3 | 2 | 1 | 1 | 1 | 0 | 0 | 0 | 1 |
| painted-elephant-with-balloons | 1 | 7 | 5 | 1 | 1 | 1 | 1 | 1 | 0 | 1 |
| pencil-robots-sideways | 4 | 6 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 4 |
| sea-animals-in-tanks | 6 | 6 | 8 | 2 | 2 | 2 | 2 | 1 | 1 | 1 |
| boy-in-the-kitchen | 2 | 10 | 4 | 0 | 0 | 0 | 4 | 3 | 2 | 1 |
| night-camp-with-moon | 3 | 8 | 3 | 0 | 0 | 0 | 0 | 0 | 3 | 3 |
| tadpole-family | 5 | 2 | 7 | 4 | 4 | 4 | 0 | 0 | 2 | 2 |
| birthday-table | 5 | 8 | 4 | 0 | 1 | 2 | 3 | 2 | 2 | 2 |
| snail-garden-watercolour | 3 | 5 | 7 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| finger-paint-caterpillar-sideways | 2 | 4 | 18 | 0 | 0 | 0 | 1 | 1 | 1 | 1 |
| pony-under-a-rainbow | 3 | 6 | 5 | 0 | 0 | 2 | 2 | 2 | 2 | 2 |
| boats-on-the-lake | 6 | 4 | 14 | 1 | 3 | 3 | 2 | 1 | 1 | 2 |
| street-with-cars-sideways | 4 | 8 | 6 | 0 | 0 | 0 | 4 | 4 | 1 | 1 |
| kite-over-the-meadow | 8 | 5 | 11 | 4 | 2 | 2 | 1 | 1 | 2 | 2 |
| beach-day | 7 | 5 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| road-by-the-river-sideways | 9 | 3 | 9 | 1 | 1 | 2 | 1 | 1 | 3 | 4 |
| **Total** | **73** | **92** | | **14** | **16** | **20** | **21** | **17** | **21** | **30** |

- **Paper** (`opencv_paper_test.dart`): 11 of 17 within the bounds; the six gaps, each skipped by name with its largest
  corner error: painted-elephant-with-balloons 6.8 % (curled corner, sheet leaves the frame), snail-garden-watercolour
  17.5 % (a quad off the sheet), pony-under-a-rainbow 6.4 % (sheet on a carpet), street-with-cars-sideways 13.0 % and
  kite-over-the-meadow 3.4 % (full-frame sheets where a quad is found instead of the inset), beach-day 38.5 %.
- **Candidates** (`opencv_segmenter_test.dart`): 15 of 17 reach the actor count; birthday-table (4 for 5 actors) and
  beach-day (4 for 7) merge figures: known gaps.
- **Acceptable A and B** (`opencv_figure_cutter_test.dart`): the 57 (A) and 53 (B) actors below 0.6 are the test's
  `gapsA` and `gapsB`, each with its measured IoU.
- **Whole figure** (`cut_out_quality_eval_test.dart`): floors 21 (fallback working mask), 22 (its sprite), 30 (model
  path working mask) and 31 (its sprite). The model path misses 43 actors; what the check found missing:
  - knights-and-dragon-sideways/tall knight (lower)
  - sea-animals-in-tanks/striped fish (top)
  - sea-animals-in-tanks/starfish (top, 1.8 % foreign)
  - sea-animals-in-tanks/crab (top)
  - sea-animals-in-tanks/blue fish (top)
  - sea-animals-in-tanks/green fish (head, top)
  - boy-in-the-kitchen/cat (top)
  - tadpole-family/big blue one (lower)
  - tadpole-family/purple one (lower)
  - tadpole-family/many-legged animal (top)
  - birthday-table/girl with plaits (head)
  - birthday-table/boy with teeth (head)
  - birthday-table/dog under the table (top)
  - snail-garden-watercolour/snail (head, top)
  - snail-garden-watercolour/butterfly (head, top)
  - snail-garden-watercolour/ladybird (no figure)
  - finger-paint-caterpillar-sideways/ladybird (bottom)
  - pony-under-a-rainbow/child with an apple (top)
  - boats-on-the-lake/rowing boat with a rower (head, top)
  - boats-on-the-lake/steamship (top)
  - boats-on-the-lake/jumping fish (lower, bottom)
  - boats-on-the-lake/gull (bottom)
  - street-with-cars-sideways/yellow bus (head, top, 5.0 % foreign)
  - street-with-cars-sideways/child on a bike (head, lower, top)
  - street-with-cars-sideways/woman with a dog (no figure)
  - kite-over-the-meadow/child with the kite string (top)
  - kite-over-the-meadow/kite (no figure)
  - kite-over-the-meadow/bird (top)
  - kite-over-the-meadow/yellow butterfly (head, top)
  - kite-over-the-meadow/pink butterfly (head, top)
  - kite-over-the-meadow/rabbit (head, top)
  - beach-day/child with a bucket (no figure)
  - beach-day/crab (no figure)
  - beach-day/dolphin (no figure)
  - beach-day/child with a swim ring (no figure)
  - beach-day/sailing boat (no figure)
  - beach-day/gull left (no figure)
  - beach-day/gull right (no figure)
  - road-by-the-river-sideways/angler (no figure)
  - road-by-the-river-sideways/canoe with two paddlers (head, top)
  - road-by-the-river-sideways/duck family (head, middle, top)
  - road-by-the-river-sideways/fish (no figure)
  - road-by-the-river-sideways/heron (bottom)
- **Cut assist** (`ai_cut_assist_eval_test.dart`, the recorded default answers): actors acceptable 20 → 42 of 73
  (presort alone → with the assist), items 18 → 38 of 92 on macOS; on the Linux CI runner actors 21 → 43 and items
  18 → 37 (OpenCV gives slightly different numbers per platform); floors 42 and 37, the lower of the two. The join loses
  no photo an actor or item.
  Three actors acceptable with the presort alone fall below 0.6 with the assist (known gaps, skipped by name):
  boats-on-the-lake/rowing boat with a rower (0.58), kite-over-the-meadow/kite (0.50), road-by-the-river-sideways/duck
  family (0.39).
- On the device copies (1000 px, `integration_test/cut_out_model_test.dart`) at least 11 of the six photos' 18 actors
  pass the whole-figure check with the model (11 on the host at full size).

## Items
Items are measured and reported only. Acceptable after the taps: 21 of 92 (A) and 17 of 92 (B); with the cut
assist 38 of 92. Items an actor's figure holds (default answers): the elephant holds the brown ground with the
fallback and the model path (and the green bush with the fallback); the kitchen boy holds the table (and the chair
with the fallback); birthday-table's boy singing holds the two cups with the fallback; the pony holds the rainbow with
the fallback.

## The real set, locally
The owner's real drawings are not in the repository. They live only in the owner's checkout, in the git-ignored
`samples/real-set/` (the six photos, `expected.json`, `lights.json`, `mouths.json`, the README, `scan-answers/` and
`model-masks/`, the layout of this folder). Every test and eval harness that reads test photos takes its folder from
`KRITZEL_PHOTOS_DIR`:

```sh
KRITZEL_PHOTOS_DIR=samples/real-set flutter test test/features/drawings/review/cut_out_quality_eval_test.dart
```

From another worktree, give the main checkout's folder as an absolute path. Tests whose numbers are tuned to this set
skip their floors and known gaps on another folder, and every harness then writes its records to
`build/eval/photos-dir/` instead of `docs/evaluations/`. Nothing from the real set is ever committed, pushed or uploaded
(CLAUDE.md, "Kids' privacy").

The same checkout keeps the first sample pack, built on the real drawings, as `samples/demo_pack/`: demo stories for
the owner's test devices. `python3 scripts/push_test_pack.py --demo --android <serial>` (or `--ios-simulator`,
`--ios-device`) pushes it, and Settings → Developer → Load demo pack installs it in a developer build
(`scripts/dev_build.py`); `samples/test_pack/` holds the old test stories on it. `samples/README.md` there lists every
folder.

## How the tests use these files
- **Automatic:** the capture and segmentation code runs on every file without errors and within its time bound;
  candidate counts stay in a plausible range (at least the number of actors listed above, at most 24); the measured
  criteria above; the outline images per file are saved as CI artifacts.
- **Device tests** (`integration_test/`) use six of the photos as base64 copies (`integration_test/fixtures/`):
  knights-and-dragon-sideways, dog-on-a-rug-sideways, painted-elephant-with-balloons, pencil-robots-sideways,
  sea-animals-in-tanks and boy-in-the-kitchen.
