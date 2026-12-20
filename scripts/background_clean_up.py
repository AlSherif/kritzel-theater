#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Background clean-up spike (plan background-clean-up-spike): the local methods on the holes
that `test/eval/background_clean_up_eval_test.dart` wrote, metrics, and side-by-side sheets.

Local only, never run in CI. Needs numpy and opencv-contrib-python (a throwaway venv outside
the repository); run it with `python -I`:

    python -I scripts/background_clean_up.py build/eval/background [--sheets <dir>] \
        [--skip-methods] [--compact docs/evaluations/background-clean-up] \
        [--learned-compact docs/evaluations/inpainting-models]

Per case folder (`drawing.png`, `hole.png` dilated as the app's remover sees it, `app.png` the
app's fill, `telea.png`, `truth.png` for the synthetic cases, `ai-<model>[-pasted].png` from the
AI run, `learned-<model>.png` from `scripts/inpainting_models.py`) it writes the classical methods (`ns.png`, `fsr-fast.png`, `shiftmap.png`), the paler
fades of the app's fill (`fade-25.png`, `fade-15.png`, `fade-0.png`), `metrics.json` (with the
guard for every raw AI answer of a photo case: `guard()`, `flagged()`) and a sheet
`<sheets>/<case>.jpg`. `--learned-compact` writes the inpainting spike's small sheets: the app's
fill, each learned model, GPT Image 2.6 flare and Nano Banana 3.
"""

import argparse
import json
import pathlib
import sys
import time

import cv2
import numpy as np

KEPT_APP = 0.35  # keptFillTexture in lib/features/drawings/library/data/imaging/pale_fill.dart


def fade(filled, holes, kept):
    """The app's fade (`fadeFillTexture`, variant E) with another share of the texture kept.

    Applied to the app's fill (already faded to 35 %): its detail is 35 % of the exemplar
    fill's, so keeping kept / 0.35 of it gives `kept` of the original texture deep in the hole.
    """
    h, w = holes.shape
    long = max(w, h)
    ramp = max(6.0, 0.012 * long)
    sigma = max(2.0, 0.004 * long)
    sw, sh = max(1, w * 256 // long), max(1, h * 256 // long)
    small = cv2.resize(filled, (sw, sh), interpolation=cv2.INTER_AREA)
    small_holes = cv2.resize(holes, (sw, sh), interpolation=cv2.INTER_AREA)
    small_holes = np.where(small_holes > 0, 255, 0).astype(np.uint8)
    small_holes = cv2.dilate(small_holes, np.ones((3, 3), np.uint8))
    soft = cv2.GaussianBlur(cv2.inpaint(small, small_holes, 9, cv2.INPAINT_TELEA), (0, 0), 2.5)
    base = cv2.resize(soft, (w, h), interpolation=cv2.INTER_CUBIC).astype(np.float32)
    f = filled.astype(np.float32)
    detail = f - cv2.GaussianBlur(f, (0, 0), sigma)
    dist = cv2.distanceTransform(holes, cv2.DIST_L2, 5)
    rim = np.minimum(1.0, dist / ramp)[..., None]
    inner = base + (kept / KEPT_APP) * detail
    out = rim * inner + (1 - rim) * f
    return np.where(holes[..., None] > 0, np.clip(np.round(out), 0, 255), f).astype(np.uint8)


def crop_box(holes, margin):
    ys, xs = np.nonzero(holes)
    h, w = holes.shape
    return (max(0, xs.min() - margin), max(0, ys.min() - margin),
            min(w, xs.max() + 1 + margin), min(h, ys.max() + 1 + margin))


def xphoto(drawing, holes, method, margin=48):
    """An xphoto inpainting on the holes' box (plus margin); known = not a hole."""
    x0, y0, x1, y1 = crop_box(holes, margin)
    src = drawing[y0:y1, x0:x1].copy()
    known = np.where(holes[y0:y1, x0:x1] > 0, 0, 255).astype(np.uint8)
    if method == cv2.xphoto.INPAINT_SHIFTMAP:
        lab = cv2.cvtColor(src, cv2.COLOR_BGR2Lab)
        dst = np.zeros_like(lab)
        cv2.xphoto.inpaint(lab, known, dst, method)
        dst = cv2.cvtColor(dst, cv2.COLOR_Lab2BGR)
    else:
        dst = np.zeros_like(src)
        cv2.xphoto.inpaint(src, known, dst, method)
    out = drawing.copy()
    region = out[y0:y1, x0:x1]
    region[known == 0] = dst[known == 0]
    return out


def matched_paste(drawing, answer, holes, feather=4.0):
    """An AI answer pasted into the holes after matching its tone to the drawing: the smooth
    difference between drawing and answer around the holes (Gaussian, 1 % of the long side) is
    carried into the holes (Telea on a 256 px copy, as the app's fade does) and added to the
    answer, so its paper is as bright and tinted as the drawing's next to it; blended over
    `feather` px at the rim."""
    h, w = holes.shape
    long = max(w, h)
    diff = drawing.astype(np.float32) - answer.astype(np.float32)
    known = (holes == 0).astype(np.float32)
    sigma = max(2.0, 0.01 * long)
    # Normalized blur: the mean difference of the known pixels nearby.
    num = cv2.GaussianBlur(diff * known[..., None], (0, 0), sigma)
    den = cv2.GaussianBlur(known, (0, 0), sigma)[..., None]
    smooth = num / np.maximum(den, 1e-3)
    sw, sh = max(1, w * 256 // long), max(1, h * 256 // long)
    small = cv2.resize(smooth, (sw, sh), interpolation=cv2.INTER_AREA)
    small_holes = cv2.resize(holes, (sw, sh), interpolation=cv2.INTER_AREA)
    small_holes = cv2.dilate(np.where(small_holes > 0, 255, 0).astype(np.uint8), np.ones((3, 3), np.uint8))
    # Telea works on 8 bit: shift the difference into 0..255.
    shifted = np.clip(small + 128, 0, 255).astype(np.uint8)
    filled = cv2.inpaint(shifted, small_holes, 9, cv2.INPAINT_TELEA).astype(np.float32) - 128
    correction = cv2.resize(cv2.GaussianBlur(filled, (0, 0), 2.5), (w, h), interpolation=cv2.INTER_CUBIC)
    corrected = np.clip(answer.astype(np.float32) + correction, 0, 255)
    return blend_paste(drawing, corrected, holes, feather)


def blend_paste(drawing, filled, holes, feather=4.0):
    """[filled] pasted into the holes of [drawing], blended over `feather` px at the rim
    (the paste of the AI answers; the inpainting spike pastes the learned fills with it)."""
    dist = cv2.distanceTransform(holes, cv2.DIST_L2, 5)
    a = np.minimum(1.0, dist / feather)[..., None]
    out = a * filled.astype(np.float32) + (1 - a) * drawing.astype(np.float32)
    return np.where(holes[..., None] > 0, np.round(out), drawing).astype(np.uint8)


def align(drawing, answer, work=800):
    """The affine warp that lays [answer] (already scaled to the drawing's size) onto the
    drawing (ECC on a grey copy with a long side of `work`), as a 2 x 3 matrix at full size, and
    whether ECC converged (the identity otherwise). Image models re-render the sheet a little
    shifted."""
    h, w = drawing.shape[:2]
    f = work / max(w, h)
    small = lambda img: cv2.GaussianBlur(cv2.cvtColor(
        cv2.resize(img, (int(w * f), int(h * f)), interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2GRAY), (0, 0), 1.5)
    warp = np.eye(2, 3, dtype=np.float32)
    converged = True
    try:
        _, warp = cv2.findTransformECC(small(drawing), small(answer), warp, cv2.MOTION_AFFINE,
                                       (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6), None, 5)
    except cv2.error:
        warp = np.eye(2, 3, dtype=np.float32)
        converged = False
    warp = warp.copy()
    warp[:, 2] /= f
    return warp, converged


def guard(drawing, answer, holes):
    """How much a whole-sheet answer removed or added outside the holes (the guard for a raw
    answer): the answer aligned to the drawing (`align`), the strokes of both (`ink`, on a
    slightly blurred copy), then outside the holes grown by 1.5 % of the long side: strokes
    of the drawing with no stroke of the answer within 7 px (lost) and the reverse (added),
    specks below 3 x 3 px dropped. Returns the shares of the drawing's strokes lost and added,
    the largest lost and added piece as a share of the sheet in % (a removed hut is one piece),
    the largest lost piece apart from the holes (`largestLostApart`: not a leftover of a removed
    figure, so something the answer removed unasked), the share of the removed things' strokes
    still unchanged inside the holes (`edgesLeft`: a figure the answer kept) and the
    alignment's shift and scale."""
    h, w = holes.shape
    warp, converged = align(drawing, answer)
    aligned = cv2.warpAffine(answer, warp, (w, h), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP,
                             borderMode=cv2.BORDER_REPLICATE)
    long = max(w, h)
    grow = int(0.015 * long)
    outside = cv2.dilate(holes, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * grow + 1, 2 * grow + 1))) == 0
    # A border strip is left out (the warp replicates the edge there).
    margin = int(0.01 * long)
    outside[:margin, :] = outside[-margin:, :] = False
    outside[:, :margin] = outside[:, -margin:] = False
    paper = float(np.percentile(drawing.mean(axis=2), 90))
    blur = lambda img: cv2.GaussianBlur(img, (0, 0), 1.5)
    ink_d = ink(blur(drawing), paper) & outside
    ink_a = ink(blur(aligned), paper) & outside
    near = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15))
    opening = np.ones((3, 3), np.uint8)
    lost = cv2.morphologyEx((ink_d & (cv2.dilate(ink_a.astype(np.uint8), near) == 0)).astype(np.uint8),
                            cv2.MORPH_OPEN, opening)
    added = cv2.morphologyEx((ink_a & (cv2.dilate(ink_d.astype(np.uint8), near) == 0)).astype(np.uint8),
                             cv2.MORPH_OPEN, opening)

    # The rim of the left-out zone: a piece touching it continues a removed figure's strokes past
    # its mask (feet, a held rope) and is a wanted removal; a piece apart from it is not.
    grown = ~outside
    grown[:margin, :] = grown[-margin:, :] = False
    grown[:, :margin] = grown[:, -margin:] = False
    grown |= cv2.dilate(holes, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * grow + 1, 2 * grow + 1))) > 0
    rim = cv2.dilate(grown.astype(np.uint8), np.ones((7, 7), np.uint8)).astype(bool) & outside

    def largest(mask, apart=False):
        # Pieces closer than 15 px count as one (a hut's strokes).
        joined = cv2.dilate(mask, near)
        n, labels, stats, _ = cv2.connectedComponentsWithStats(joined, connectivity=8)
        best = 0
        for label in range(1, n):
            piece = labels == label
            if apart and (piece & rim).any():
                continue
            best = max(best, int(mask[piece].sum()))
        return best / (w * h)

    # Inside the holes: the removed thing's edges the answer still shows (a wing or a person it
    # left). The drawing's strongest edges in the holes (top 10 % of the gradient), kept where
    # the answer has an edge at least half as strong within 2 px; then the share of them and
    # the largest such piece in % of the sheet. A continued background scribble meets the
    # figure's edges only in specks, which the opening drops.
    inside = cv2.erode(holes, np.ones((9, 9), np.uint8)) > 0

    def edges(img):
        grey = cv2.GaussianBlur(cv2.cvtColor(img, cv2.COLOR_BGR2GRAY), (0, 0), 1.5).astype(np.float32)
        return cv2.magnitude(cv2.Sobel(grey, cv2.CV_32F, 1, 0), cv2.Sobel(grey, cv2.CV_32F, 0, 1))

    edge_d, edge_a = edges(drawing), cv2.dilate(edges(aligned), np.ones((5, 5), np.uint8))
    if inside.any():
        # At least a visible edge (a flat paper or paint area has none).
        strong = inside & (edge_d >= max(8.0, float(np.percentile(edge_d[inside], 90))))
    else:
        strong = inside
    kept = cv2.morphologyEx((strong & (edge_a >= 0.5 * edge_d)).astype(np.uint8),
                            cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    figure_left = float(kept.sum()) / max(1, int(strong.sum()))
    strokes = max(1, int(ink_d.sum()))
    scale = float(np.sqrt(abs(np.linalg.det(warp[:, :2]))))
    return {
        'lostShare': round(float(lost.sum()) / strokes, 3),
        'addedShare': round(float(added.sum()) / strokes, 3),
        'largestLost': round(100 * largest(lost), 3),
        'largestLostApart': round(100 * largest(lost, apart=True), 3),
        'edgesLeft': round(figure_left, 3),
        'largestLeft': round(100 * largest(kept), 3),
        'largestAdded': round(100 * largest(added), 3),
        'shift': [round(float(warp[0, 2]), 1), round(float(warp[1, 2]), 1)],
        'scale': round(scale, 4),
        'aligned': bool(converged and abs(warp[0, 2]) <= 40 and abs(warp[1, 2]) <= 40
                        and abs(scale - 1) <= 0.03),
    }


def flagged(g):
    """The proposed guard (calibrated by eye on this spike's 49 photo answers): an answer removed
    something it wasn't asked to when a lost piece apart from the holes covers at least 0.015 %
    of the sheet (a small heart) or at least 3 % of the drawing's strokes outside the holes are
    gone; it left a thing it should remove when at least 8 % of the strongest edges in the
    holes are still there and their largest piece covers at least 0.03 % of the sheet. Added
    strokes are not checked: the ones seen were a continued scribble or a re-rendered shadow.
    The app then tries the other model and, if that is flagged too, keeps the local fill.
    Returns 'ok', 'removed', 'left' or 'unaligned' (ECC didn't converge, or a shift over 40 px or
    a scale off by over 3 %: the answer can't be checked, and as a raw plate it would move the
    drawing; the app treats it like a flag)."""
    if not g['aligned']:
        return 'unaligned'
    if g['largestLostApart'] >= 0.015 or g['lostShare'] >= 0.03:
        return 'removed'
    if g['edgesLeft'] >= 0.08 and g['largestLeft'] >= 0.03:
        return 'left'
    return 'ok'


def ink(img, paper_level):
    """Drawn strokes: clearly darker than the paper or clearly coloured."""
    b, g, r = [img[..., i].astype(np.int16) for i in range(3)]
    grey = (b + g + r) // 3
    chroma = np.maximum(np.maximum(b, g), r) - np.minimum(np.minimum(b, g), r)
    return (grey < paper_level - 45) | (chroma > 45)


def warm(img):
    """Sun colours: yellow to orange, saturated."""
    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
    return (hsv[..., 0] >= 8) & (hsv[..., 0] <= 38) & (hsv[..., 1] > 70) & (hsv[..., 2] > 120)


def rim_step(img, holes):
    """Mean absolute step from a hole pixel on the rim to its neighbours outside."""
    inside = holes > 0
    rim = inside & ~cv2.erode(holes, np.ones((3, 3), np.uint8)).astype(bool)
    f = img.astype(np.int16)
    steps = []
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        shifted_in = np.roll(inside, (dy, dx), axis=(0, 1))
        shifted = np.roll(f, (dy, dx), axis=(0, 1))
        sel = rim & ~shifted_in
        if sel.any():
            steps.append(np.abs(f[sel] - shifted[sel]).mean())
    return float(np.mean(steps)) if steps else 0.0


def metrics(img, drawing, holes, truth, group):
    inside = holes > 0
    ring = cv2.dilate(holes, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (41, 41))) > 0
    ring &= ~inside
    grey = drawing.mean(axis=2)
    paper = float(np.percentile(grey[ring] if ring.any() else grey, 90))
    ink_img = ink(img, paper)
    m = {
        'inkInHole': round(float(ink_img[inside].mean()), 3),
        'inkInRing': round(float(ink(drawing, paper)[ring].mean()), 3) if ring.any() else None,
        'rimStep': round(rim_step(img, holes), 1),
        'rimStepDrawing': round(rim_step(drawing, cv2.erode(holes, np.ones((9, 9), np.uint8))), 1),
    }
    if truth is not None:
        m['errorToTruth'] = round(float(np.abs(img.astype(np.int16) - truth.astype(np.int16))[inside].mean()), 1)
    if group == 'light':
        m['warmInHole'] = round(float(warm(img)[inside].mean()), 3)
    return m


def outline(img, holes, colour=(255, 0, 255)):
    out = img.copy()
    edge = cv2.morphologyEx(holes, cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8)) > 0
    edge = cv2.dilate(edge.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    out[edge] = colour
    return out


def label(tile, text):
    cv2.rectangle(tile, (0, 0), (tile.shape[1], 22), (255, 255, 255), -1)
    cv2.putText(tile, text, (4, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (20, 20, 20), 1, cv2.LINE_AA)
    return tile


def sheet(tiles, holes, path, tile_width=360, columns=4, quality=78):
    """The tiles side by side, each cropped to the holes' box with a margin of 15 % of the
    drawing's long side (a hole fills most of a tile), labelled."""
    x0, y0, x1, y1 = crop_box(holes, int(0.15 * max(holes.shape)))
    cells = []
    for name, img in tiles:
        crop = img[y0:y1, x0:x1]
        scale = tile_width / crop.shape[1]
        cell = cv2.resize(crop, (tile_width, max(1, int(crop.shape[0] * scale))),
                          interpolation=cv2.INTER_AREA)
        cells.append(label(np.ascontiguousarray(cell), name))
    height = max(c.shape[0] for c in cells)
    blank = np.full((height, tile_width, 3), 255, np.uint8)
    rows = []
    for i in range(0, len(cells), columns):
        row = [np.vstack([c, np.full((height - c.shape[0], tile_width, 3), 255, np.uint8)])
               for c in cells[i:i + columns]]
        row += [blank] * (columns - len(row))
        rows.append(np.hstack(row))
    cv2.imwrite(str(path), np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, quality])


# The learned models' order on the inpainting spike's sheets: the recommended one first.
LEARNED_ORDER = ['lama-fp16w', 'lama', 'lama-manga-fp16w', 'lama-manga', 'aot-gan', 'mi-gan-512', 'mi-gan-256',
                 'lama-int8', 'lama-dilated-celebahq']
# Left off the small sheets: equal by eye to their files with fp16 weights (mean difference in the
# holes below 0.2 of 255), which the sheets show.
LEARNED_COMPACT_SKIP = {'lama', 'lama-manga'}


def learned_sheet(tiles, results, holes, group, path):
    """The inpainting spike's committed sheet (plan inpainting-models-spike, Decision 6): the
    hole, the app's fill at 35 % (the owner's baseline), each learned model (one of each pair that
    differs only in fp16 weights), and the owner's two
    AI favourites from the clean-up spike: GPT Image 2.6 flare raw and pasted (instruction v2
    where it ran, else v1) and Nano Banana 3 raw (v2 where it ran, else run 2, else v1)."""
    small = [(n, img) for n, img in tiles if n in {'before', 'truth', 'app 35 %'}]
    learned = sorted((n for n in results if n.startswith('learned ') and n[8:] not in LEARNED_COMPACT_SKIP),
                     key=lambda n: (LEARNED_ORDER.index(n[8:]) if n[8:] in LEARNED_ORDER else 99, n))
    small += [(n[8:], results[n]) for n in learned]
    gpt = 'openai-gpt-image-2.6-flare'
    for stem in (f'{gpt}-v2', gpt):
        if f'AI {stem} raw' in results:
            tag = ' v2' if stem.endswith('-v2') else ''
            small.append((f'GPT Image 2.6{tag} raw', results[f'AI {stem} raw']))
            small.append((f'GPT Image 2.6{tag} pasted', results[f'AI {stem} pasted']))
            break
    nb = 'google-gemini-nano-banana-3'
    for stem, tag in ((f'{nb}-v2', ' v2'), (f'{nb}-run2', ' run 2'), (nb, '')):
        if f'AI {stem} raw' in results:
            small.append((f'Nano Banana 3{tag} raw', results[f'AI {stem} raw']))
            break
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet(small, holes, path, tile_width=300, columns=4, quality=70)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('root')
    parser.add_argument('--sheets')
    parser.add_argument('--skip-methods', action='store_true')
    parser.add_argument('--compact', help='also write small sheets (to commit) to this folder')
    parser.add_argument('--learned-compact',
                        help="also write the inpainting spike's small sheets (to commit) to this folder")
    args = parser.parse_args()
    root = pathlib.Path(args.root)
    sheets = pathlib.Path(args.sheets) if args.sheets else root / 'sheets'
    sheets.mkdir(parents=True, exist_ok=True)
    summary = {}
    for folder in sorted(p for p in root.iterdir() if (p / 'case.json').exists()):
        info = json.loads((folder / 'case.json').read_text())
        group = info['group']
        drawing = cv2.imread(str(folder / 'drawing.png'), cv2.IMREAD_COLOR)
        holes = cv2.imread(str(folder / 'hole.png'), cv2.IMREAD_GRAYSCALE)
        holes = np.where(holes > 0, 255, 0).astype(np.uint8)
        truth_path = folder / 'truth.png'
        truth = cv2.imread(str(truth_path), cv2.IMREAD_COLOR) if truth_path.exists() else None
        app = cv2.imread(str(folder / 'app.png'), cv2.IMREAD_COLOR)
        times = dict(info.get('ms', {}))
        results = {'app 35 %': app, 'telea': cv2.imread(str(folder / 'telea.png'))}
        methods = [
            ('fade 25 %', 'fade-25', lambda: fade(app, holes, 0.25)),
            ('fade 15 %', 'fade-15', lambda: fade(app, holes, 0.15)),
            ('fade 0 %', 'fade-0', lambda: fade(app, holes, 0.0)),
            ('ns', 'ns', lambda: cv2.inpaint(drawing, holes, 5, cv2.INPAINT_NS)),
            ('fsr fast', 'fsr-fast', lambda: xphoto(drawing, holes, cv2.xphoto.INPAINT_FSR_FAST)),
            ('shift-map', 'shiftmap', lambda: xphoto(drawing, holes, cv2.xphoto.INPAINT_SHIFTMAP)),
        ]
        for name, file, run in methods:
            target = folder / f'{file}.png'
            if args.skip_methods and target.exists():
                results[name] = cv2.imread(str(target))
                continue
            start = time.perf_counter()
            results[name] = run()
            times[name] = int(1000 * (time.perf_counter() - start))
            cv2.imwrite(str(target), results[name])
        for p in sorted(folder.glob('learned-*.png')):
            results['learned ' + p.stem[len('learned-'):]] = cv2.imread(str(p))
        for p in sorted(folder.glob('ai-*.png')):
            stem = p.stem[3:]
            name = ('AI ' + stem.replace('-pasted', '') + (' pasted' if stem.endswith('-pasted') else ' raw'))
            results[name] = cv2.imread(str(p))
            if not stem.endswith('-pasted'):
                start = time.perf_counter()
                results[f'AI {stem} matched'] = matched_paste(drawing, results[name], holes)
                times[f'AI {stem} matched'] = int(1000 * (time.perf_counter() - start))
        case_metrics = {name: metrics(img, drawing, holes, truth, group) for name, img in results.items()}
        case_metrics['drawing (before)'] = metrics(drawing, drawing, holes, truth, group)
        if group != 'synthetic':
            for name, img in results.items():
                if name.startswith('AI ') and name.endswith(' raw'):
                    g = guard(drawing, img, holes)
                    g['verdict'] = flagged(g)
                    case_metrics[name]['guard'] = g
        summary[info['name']] = {'group': group, 'holeShare': round(info['holeShare'], 4),
                                 'maskSource': info['maskSource'], 'ms': times, 'metrics': case_metrics}
        (folder / 'metrics.json').write_text(json.dumps(summary[info['name']], indent=2))
        order = ['before', 'app 35 %', 'fade 25 %', 'fade 15 %', 'fade 0 %', 'telea', 'ns', 'fsr fast',
                 'shift-map']
        tiles = [('before', outline(drawing, holes))]
        if truth is not None:
            tiles.append(('truth', truth))
        tiles += [(n, results[n]) for n in order[1:2] if n in results]
        tiles += [(n, img) for n, img in results.items() if n.startswith('learned ')]
        tiles += [(n, results[n]) for n in order[2:] if n in results]
        tiles += [(n, img) for n, img in results.items() if n.startswith('AI ') and n.endswith(' raw')]
        tiles += [(n, img) for n, img in results.items() if n.startswith('AI ') and n.endswith(' pasted')]
        tiles += [(n, img) for n, img in results.items() if n.startswith('AI ') and n.endswith(' matched')]
        sheet(tiles, holes, sheets / f"{info['name']}.jpg")
        if args.compact:
            # The committed sheet (after the owner's review of 2026-12-20, who judged the raw
            # answers): the app's fill and the raw answers of GPT Image 2.6 and Nano Banana 3, the
            # refined instruction's (v2) first; the guard's verdict in the label.
            order = ['openai-gpt-image-2.6-flare-v2', 'google-gemini-nano-banana-3-v2',
                     'openai-gpt-image-2.6-flare', 'google-gemini-nano-banana-3-run2',
                     'google-gemini-nano-banana-3']
            small = [(n, img) for n, img in tiles if n in {'before', 'truth', 'app 35 %'}]
            for stem in order:
                name = f'AI {stem} raw'
                if name not in results:
                    continue
                label = (stem.replace('openai-gpt-image-2.6-flare', 'GPT Image 2.6')
                         .replace('google-gemini-nano-banana-3', 'Nano Banana 3')
                         .replace('-v2', ' v2').replace('-run2', ' run 2'))
                g = case_metrics[name].get('guard')
                if g is not None:
                    label += ' - guard: ' + g['verdict']
                small.append((label, results[name]))
            if group == 'synthetic':
                small += [(n.replace('AI black-forest-labs-flux-3-image-klein', 'AI FLUX klein')
                           .replace('AI google-gemini-nano-banana-3', 'AI Nano Banana 3'), img)
                          for n, img in tiles if n.startswith('AI ') and n.endswith(' raw')
                          and 'flux' in n]
            pathlib.Path(args.compact).mkdir(parents=True, exist_ok=True)
            sheet(small, holes, pathlib.Path(args.compact) / f"{info['name']}.jpg",
                  tile_width=300, columns=4, quality=70)
        if args.learned_compact:
            learned_sheet(tiles, results, holes, group, pathlib.Path(args.learned_compact) / f"{info['name']}.jpg")
        print(info['name'], 'done', file=sys.stderr)
    (root / 'metrics.json').write_text(json.dumps(summary, indent=2))


if __name__ == '__main__':
    main()
