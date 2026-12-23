# SPDX-License-Identifier: AGPL-3.0-or-later
# Writes the combined expected/lights/mouths/zones files, README.md, sources.json, LICENSE-images.md and the contact sheet
# into the --out folder (default build/made_up_drawings), after build.py.
import argparse
import glob
import json
import os
import shutil
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scenes import SCENES

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
parser = argparse.ArgumentParser()
parser.add_argument('--out', default=os.path.join(ROOT, 'build', 'made_up_drawings'))
OUT = parser.parse_args().out
names = list(SCENES.keys())
T = {n: json.load(open(f'{OUT}/{n}/truth.json')) for n in names}
M = {n: json.load(open(f'{OUT}/{n}/meta.json')) for n in names}

# ---- combined files in the repository's shapes
expected = dict(version=2, description="Ground truth for the made-up sample photos, see README.md. Same shape as the real set's expected.json (version 2, kept locally in samples/real-set): corners in normalized photo coordinates (top left, top right, bottom right, bottom left of the photo as stored); boxes [x0, y0, x1, y1], seeds and region points [x, y] normalized to the straightened sheet after quarterTurns counter-clockwise turns. Exact by construction: every figure was drawn by the generator, its mask is known.",
                photos={n: T[n]['expected'] for n in names})
lights = dict(version=1, description="Light sources on the made-up sample photos, same shape as the real set's lights.json. Boxes [x0, y0, x1, y1] normalized (0..1) to the straightened, upright sheet. 'lights' must be marked with this kind; 'shining' is true where the drawing shows it giving light (rays, glow lines, flames). 'optional' entries are judgement calls. Kinds: sun, moon, star, lamp, candle, fire, window, other_light.",
              photos={n: T[n]['lights'] for n in names})
mouths = dict(version=1, description="Per made-up sample photo, per expected actor (its index in expected.json): whether the figure shows a drawn mouth (a mouth, a beak, a snout's mouth); null = too small or faint to tell (not counted). Like the real set's file, only actors whose cut-out is at least 200 px on its long side (DrawingAnalysis.minPartsLongSide) and that the model path cuts are listed; the filter is applied by plan replace-real-drawings, not by this script, which lists every actor.",
              photos={n: T[n]['mouths'] for n in names})
zones = dict(version=1, description="Figure size classes and stage zones for the made-up sample photos (drafted 2026-12-22 for the size-and-zones spike). Per photo: 'figures' (index = mask number and position in expected.json, actors first, then items; 'what' a plain noun; 'typical_height_m' a sensible real-world height in metres, null for sky bodies, which carry 'sky_body': true, and for ground strokes; 'moves' one of walks, flies, swims, floats (on a water surface), drives (on a road), fixed), 'horizon_y' (0..1 from the top of the straightened, upright sheet, null without a horizon) and 'zones' (kind sky, ground, water, road or surface; a label; a polygon of [x, y] points normalized to the straightened, upright sheet like the boxes in expected.json): the areas where figures may fly, walk, swim, float or drive.",
             photos={n: dict(figures=T[n]['figures'], horizon_y=T[n]['horizon_y'], zones=T[n]['zones']) for n in names})
for fn, d in (('expected.json', expected), ('lights.json', lights), ('mouths.json', mouths), ('zones.json', zones)):
    json.dump(d, open(f'{OUT}/{fn}', 'w'), indent=1)

# ---- README
L = ["# Made-up sample drawings: test cases and expected results", "",
     f"{len(names)} made-up \"phone photos of children's drawings\", generated on 2026-12-22 to replace the six real photos",
     "(sample pack, test fixtures, evaluation pictures). **No child drew these:** every stroke, the paper, the table, the light",
     "and the camera are computed by the scripts in `tool/made_up_drawings/` (Python, numpy, OpenCV), from fixed seeds. No image was loaded,",
     "traced or embedded, and no AI image service was used (`sources.json`), so no third-party pixels are in any image. The files are JPEG (quality 92) without metadata.", "",
     "\"Up\" below means the drawing's own up. Six photos are sideways (three with up at the photo's right side, three at its left).",
     "The last five photos are the movement set (owner, 2026-12-22): water with boats, a street with vehicles, a sky full of",
     "flying things, a beach and a road by a river, so that every kind of movement has scenery to happen in.",
     "The images are published under CC0 1.0 (`LICENSE-images.md`); the generator scripts follow the repository's licence.",
     "Kinds follow the app: **actor**, **prop**, **background element** (`scenery` in `expected.json`).", "",
     "## Files", "- `<name>.jpg`: the photo.",
     "- `<name>/truth.json`: `expected`, `lights` and `mouths` entries for the photo in the shapes of the repository's",
     "  `expected.json`, `lights.json` and `mouths.json`, the list of masks, the profile, medium, assumed age and seed.",
     "- `<name>/masks/<n>.png`: one mask per figure, 8-bit greyscale (0 or 255) at the straightened, upright sheet with its",
     "  long side at 1024 px, the format of `model-masks/<name>/<n>.png`. `n` counts the actors first, then the items, in the",
     "  order of `expected.json`. These are the figures' true pixels (outline figures filled, parts hidden behind another",
     "  figure left out), not a model's answer and not indexed by scan finding; recorded model masks have to be made again.",
     "- `<name>/overlay.jpg`: the straightened sheet with masks, boxes, seeds (crosses), region points (dots), light boxes",
     "  (yellow) and background seeds (tilted crosses), for checking by eye.",
     "- `<name>/zones.jpg`: the straightened sheet with the stage zones, the horizon (dashed) and each moving figure's box and way of moving.",
     "- `expected.json`, `lights.json`, `mouths.json`: the same entries for all photos, in the repository's file shapes.",
     "- `zones.json`: figure size classes and stage zones for all photos (see \"Size classes and stage zones\").",
     "- `LICENSE-images.md`, `sources.json`: the images' licence (CC0 1.0) and the record that no third-party pixels are in them.",
     "- `contact-sheet.jpg`: all photos on one sheet.", "",
     "Boxes enclose the whole figure with a margin of 1 % of the sheet. Seeds lie inside the figure; region points (`head`,",
     "`middle`, `lower`) lie on the figure's own strokes. No actor's mask holds another actor's seed or region point (checked by",
     "the generator). Corners of a sheet that leaves the frame are where its edge meets the photo border; for `fullFrame`",
     "photos they are the photo's corners and the truth is normalized to the photo.", "",
     "## Size classes and stage zones", "",
     "Drafted for the spike on figure sizes and stage zones; in `truth.json` per photo and combined in `zones.json`:",
     "- `figures`: one entry per figure, `index` being its mask number (actors first, then items): `name`, `kind`, `what` (a plain",
     "  noun, e.g. \"sailing boat\"), `typical_height_m` (a sensible real-world height in metres; `null` for sky bodies, which",
     "  also carry `sky_body: true`, and for the elephant's ground strokes) and `moves`: `walks`, `flies`, `swims`, `floats` (on a",
     "  water surface), `drives` (on a road) or `fixed`.",
     "- `horizon_y`: where ground or water meets the sky, 0..1 from the top of the straightened, upright sheet; `null` for",
     "  pictures without a horizon (interiors, the tanks, the dog on its rug).",
     "- `zones`: a list of `{kind, label, polygon}`; `kind` is `sky`, `ground`, `water`, `road` or `surface` (a rug, a table",
     "  top); `polygon` is a list of `[x, y]` points normalized like the boxes (0..1 of the straightened, upright sheet), clipped",
     "  to the sheet. A zone is the area figures may move in: fly in `sky`, walk on `ground` and `surface`, swim in and float on",
     "  `water`, drive on `road`. Zones are bands drawn by hand from the scene's layout, not pixel-exact masks of the scribbles.",
     "- Judgement calls: the heights are typical values (a knight 1.8 m, a dragon 4 m, a toy castle 0.15 m); a rocket and",
     "  balloons count as `flies`, a starfish and a crab as `walks`, a ladybird as `walks` or `flies` as drawn; a boat with its",
     "  rower is one figure with the boat's height.", "",
     "## Coverage of the difficulty profile", "",
     "| Profile of the real set | Made-up photos |", "| --- | --- |"]
cov = [
    ("sideways photos", "knights-and-dragon-sideways, pencil-robots-sideways, street-with-cars-sideways (up = right); dog-on-a-rug-sideways, finger-paint-caterpillar-sideways, road-by-the-river-sideways (up = left)"),
    ("movement: floats and swims (water)", "boats-on-the-lake (sailing boat, rowing boat, steamship, duck, fish), beach-day (boat, dolphin, swimmer), road-by-the-river-sideways (canoe, ducks, fish), sea-animals-in-tanks"),
    ("movement: drives (road)", "street-with-cars-sideways (car, bus, bike), road-by-the-river-sideways (tractor, lorry)"),
    ("movement: flies (sky)", "kite-over-the-meadow (kite, plane, birds, butterflies, hot-air balloon), boats-on-the-lake (gull), beach-day (gulls), road-by-the-river-sideways (heron)"),
    ("movement: walks (meadow, sand, pavement)", "all outdoor scenes; beach-day (sand), street-with-cars-sideways (pavement), kite-over-the-meadow and road-by-the-river-sideways (meadow)"),
    ("scenery mixes", "beach-day (sea, sand, sky), road-by-the-river-sideways (sky, meadow, road, bank, river), boats-on-the-lake (lake, far shore, sky)"),
    ("light, low-contrast graphite; figure on a grey pencil ground", "dog-on-a-rug-sideways"),
    ("outlines touch a sky scribble, a hill line or a rainbow", "knights-and-dragon-sideways (sky, hill), night-camp-with-moon (night sky, grass), pony-under-a-rainbow (rainbow, grass)"),
    ("painted figure with filled areas, wrinkled sheet, curled corner, table (crop case)", "painted-elephant-with-balloons; also finger-paint-caterpillar-sideways, snail-garden-watercolour"),
    ("thin crossing pencil lines, open outlines, figures close together, sheet partly outside", "pencil-robots-sideways"),
    ("interior with furniture next to a person", "boy-in-the-kitchen, birthday-table"),
    ("many figures in separate areas", "sea-animals-in-tanks"),
    ("light sources", "sun: knights, elephant, tadpole-family, snail, caterpillar, pony; moon, stars, fire, lantern: night-camp; lamp, candle: kitchen; lamp: tanks; candles: birthday; stars: robots"),
    ("faces with clear mouths", "tadpole-family, birthday-table, night-camp-with-moon, knights-and-dragon-sideways"),
    ("paper-crop cases (table visible)", "elephant, robots, night-camp (all four sides), tanks, snail, caterpillar, pony (carpet, punched holes)"),
]
for a, b in cov:
    L.append(f"| {a} | {b} |")
L.append("")
for n in names:
    m, t = M[n], T[n]
    e = t['expected']
    L += [f"## {n}.jpg", f"- **Photo:** {m['photo']} ({t['photo']['width']} x {t['photo']['height']} px; drawn as a child of {m['age']} would, in {m['media']}.)",
          f"- {m['actors']}", f"- {m['background']}", f"- **Hard parts:** {m['hard']}", f"- **Ideal (prose):** {m['ideal']}", f"- **Acceptable (prose):** {m['acceptable']}",
          f"- **Truth:** {len(e['actors'])} actors, {len(e['items'])} items, {len(e['background'])} background seeds, {len(t['lights']['lights'])} lights"
          f" ({len(t['lights']['optional'])} optional), {len(t['mouths'])} mouth entries; `quarterTurns` {e['quarterTurns']}, `fullFrame` {str(e['fullFrame']).lower()}.", ""]
L += ["## Not measured yet", "The tables of the real set's README (corner error, ideal, acceptable A and B, known gaps) come from running the app's",
      "pipeline; the plan that integrates this set measures them anew and records the known gaps per actor.", ""]
open(f'{OUT}/README.md', 'w').write("\n".join(L))

# ---- sources
import numpy
src = dict(
    note="No picture was loaded, traced, embedded or used as a reference for these images. Every pixel is computed by tool/made_up_drawings/*.py from fixed seeds.",
    third_party_pixels="none: no image file is read by the generator (it calls no image loader on anything but its own output), so no image contains pixels from any other work",
    licence="CC0 1.0 Universal for all images, masks and overlays (LICENSE-images.md; owner, 2026-12-22)",
    images=[dict(file=f"{n}.jpg", made_by="tool/made_up_drawings/scenes.py", third_party_sources=[]) for n in names],
    measurements=[dict(file="refstats.json of the design rounds (not in this repository)", use="the design rounds' numbers for paper tooth coverage and grain size per medium, looked at for orientation only; the media here were tuned by eye, not fitted to them (their reference pictures were not opened here)"),
                  dict(file="kz-core.js of the design rounds (not in this repository)", use="read for the idea of a stroke as a bundle of thin lines bitten by a tooth mask; re-implemented in numpy/OpenCV, no code copied")],
    real_drawings="The six real photos were not opened. Only their README, expected.json, lights.json, mouths.json and the mask files' format were read, for the difficulty profile and the file shapes.",
    services="none (no image-generation API, no AI service, no network access)",
    software=[dict(name="numpy", version=numpy.__version__, licence="BSD-3-Clause"), dict(name="opencv-python-headless", version=cv2.__version__, licence="Apache-2.0 (OpenCV), MIT (packaging)"),
              dict(name="Pillow", licence="MIT-CMU (HPND)", note="installed in .venv, not used")])
json.dump(src, open(f'{OUT}/sources.json', 'w'), indent=1)
LIC = """# Licence of the sample images: CC0 1.0 Universal

All images in this folder (the photos `*.jpg`, the contact sheet, the masks `*/masks/*.png` and the overlays
`*/overlay.jpg` and `*/zones.jpg`) are dedicated to the public domain under
[CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/) (owner's decision, 2026-12-22).

To the extent possible under law, the copyright holder of Kritzel-Theater has waived all copyright and related or
neighbouring rights to these images. You can copy, modify, distribute and use them, even for commercial purposes,
without asking permission. They are provided as they are, without warranties of any kind.

The images are computed by the scripts in `tool/made_up_drawings/`. They contain no third-party pixels: no picture was loaded, traced
or embedded to make them (see `sources.json`). No child drew them.

This licence covers the images only. The generator scripts and the JSON and Markdown files follow the repository's
licence (AGPL-3.0-or-later).

Full legal text: https://creativecommons.org/publicdomain/zero/1.0/legalcode
"""
open(f'{OUT}/LICENSE-images.md', 'w').write(LIC)

# ---- contact sheet
cell, pad, cols = 360, 14, 5
rows = (len(names) + cols - 1) // cols
sheet = np.full((rows * (cell + 34 + pad) + pad, cols * (cell + pad) + pad, 3), 245, np.uint8)
for i, n in enumerate(names):
    im = cv2.imread(f'{OUT}/{n}.jpg')
    s = cell / max(im.shape[:2])
    th = cv2.resize(im, (int(im.shape[1] * s), int(im.shape[0] * s)), interpolation=cv2.INTER_AREA)
    r, c = divmod(i, cols)
    x = pad + c * (cell + pad) + (cell - th.shape[1]) // 2
    y = pad + r * (cell + 34 + pad) + (cell - th.shape[0]) // 2
    sheet[y:y + th.shape[0], x:x + th.shape[1]] = th
    cv2.putText(sheet, n, (pad + c * (cell + pad), pad + r * (cell + 34 + pad) + cell + 22), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (40, 40, 40), 1, cv2.LINE_AA)
cv2.imwrite(f'{OUT}/contact-sheet.jpg', sheet, [cv2.IMWRITE_JPEG_QUALITY, 88])
print('ok', len(names))
