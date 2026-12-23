# SPDX-License-Identifier: AGPL-3.0-or-later
# The camera: paper, relief, table, light, lens, sensor, JPEG; and the ground truth that follows from the geometry.
import json
import math
import os

import cv2
import numpy as np

from engine import noise2, hexc
from semantics import SEM


def _relief(sheet, spec, rng):
    H, W = sheet.H, sheet.W
    S = np.zeros((H, W), np.float32)
    la = math.radians(spec.get('light_angle', 220))
    lx, ly = math.cos(la), math.sin(la)
    cr = spec.get('crumple', 0)
    if cr:
        n = spec.get('crumple_cells', 60)
        seeds = np.full((H, W), 255, np.uint8)
        pts = np.stack([rng.integers(0, W, n), rng.integers(0, H, n)], 1)
        for x, y in pts:
            seeds[y, x] = 0
        _, lab = cv2.distanceTransformWithLabels(seeds, cv2.DIST_L2, 3, labelType=cv2.DIST_LABEL_PIXEL)
        hv = rng.normal(size=lab.max() + 1).astype(np.float32)
        hgt = hv[lab]
        vary = np.clip(noise2(H, W, 220, rng, 2) * 2.4 - 0.55, 0.06, 1.5)
        for sig, amp, wgt in ((2.6, 1.0, 0.45), (9.0, 2.2, 1.0), (30.0, 5.0, 1.0)):
            hb = cv2.GaussianBlur(hgt, (0, 0), sig)
            d = cv2.Sobel(hb, cv2.CV_32F, 1, 0, ksize=3) * lx + cv2.Sobel(hb, cv2.CV_32F, 0, 1, ksize=3) * ly
            t_ = np.tanh(d * amp * 1.2)
            S += np.where(t_ > 0, t_ * 0.55, t_) * wgt * cr * 0.045 * vary
    wv = spec.get('wave', 0)
    if wv:
        hgt = noise2(H, W, spec.get('wave_scale', 320), rng, 2)
        gx = cv2.Sobel(hgt, cv2.CV_32F, 1, 0, ksize=5)
        gy = cv2.Sobel(hgt, cv2.CV_32F, 0, 1, ksize=5)
        sh = gx * lx + gy * ly
        S += sh / (np.abs(sh).max() + 1e-6) * wv * 0.09
    for f in spec.get('folds', []):  # (orientation 'h'|'v', position 0..1, strength)
        o, p, st = f
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        d = (yy - p * H) if o == 'h' else (xx - p * W)
        d += (noise2(H, W, 400, rng, 1) - 0.5) * 6
        side = lx if o == 'v' else ly
        S += st * 0.045 * np.tanh(d / 30.0) * side * np.exp(-np.abs(d) / 220.0)
        wig = 0.5 + noise2(H, W, 120, rng, 1)
        S -= st * 0.05 * wig * np.exp(-(d / 1.8) ** 2)
        S += st * 0.03 * wig * np.exp(-((d - 4.0) / 2.2) ** 2)
    return S


def _curl(sheet, img, alpha, spec, rng):
    c = spec.get('curl')
    if not c:
        return img, alpha
    corner, d1, d2 = c  # 'br', leg along x, leg along y (units)
    k, W, H = sheet.k, sheet.W, sheet.H
    cx = W if 'r' in corner else 0
    cy = H if 'b' in corner else 0
    sx = -1 if 'r' in corner else 1
    sy = -1 if 'b' in corner else 1
    A = np.array([cx + sx * d1 * k, cy], np.float32)
    B = np.array([cx, cy + sy * d2 * k], np.float32)
    C = np.array([cx, cy], np.float32)
    ab = B - A
    t = np.dot(C - A, ab) / np.dot(ab, ab)
    foot = A + ab * t
    tip = foot + (foot - C) * 0.62
    tri = np.array([A, B, C], np.int32)
    cv2.fillPoly(alpha, [tri], 0)
    mid = (A + B) / 2
    bulge = mid + (foot - C) * 0.06
    flap_pts = np.array([A, A + (tip - A) * 0.5 + (A - B) * 0.04, tip, B + (tip - B) * 0.5 + (B - A) * 0.04, B, bulge], np.float32)
    flap = np.zeros((H, W), np.uint8)
    cv2.fillPoly(flap, [flap_pts.astype(np.int32)], 255, cv2.LINE_AA)
    flapf = flap.astype(np.float32) / 255
    # shadow of the lifted flap on the sheet
    la = math.radians(spec.get('light_angle', 220))
    off = np.float32([[1, 0, -math.cos(la) * 16], [0, 1, -math.sin(la) * 16]])
    sh = cv2.warpAffine(cv2.GaussianBlur(flapf, (0, 0), 12), off, (W, H))
    img *= (1 - 0.42 * sh * (1 - flapf))[..., None]
    # the paper's back: plain, shaded like a bent surface
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    n = (foot - C) / (np.linalg.norm(foot - C) + 1e-6)
    dist = ((xx - foot[0]) * n[0] + (yy - foot[1]) * n[1]) / (np.linalg.norm(tip - foot) + 1e-6)
    back = sheet.paper[None, None, :] * (0.80 + 0.2 * np.clip(dist, 0, 1)[..., None] - 0.1 * np.exp(-(dist[..., None] / 0.12) ** 2))
    img[:] = img * (1 - flapf[..., None]) + back * flapf[..., None]
    alpha[:] = np.maximum(alpha, flap)
    return img, alpha


def _table(kind, pw, ph, rng):
    if kind == 'wood' or kind == 'darkwood' or kind == 'pine':
        base = {'wood': '#a47148', 'darkwood': '#5b3a26', 'pine': '#d2b183'}[kind]
        base = hexc(base)
        big = max(pw, ph) * 2
        g = np.zeros((big, big), np.float32)
        for sc, amp in ((2.2, 0.5), (6, 0.3), (18, 0.2)):
            small = rng.random((int(big / sc) + 2, 8)).astype(np.float32)
            g += cv2.resize(small, (big, big), interpolation=cv2.INTER_CUBIC) * amp
        rings = cv2.resize(noise2(big // 6 + 1, big, 200, rng, 2), (big, big), interpolation=cv2.INTER_CUBIC).T if False else cv2.resize(noise2(big, big // 6 + 1, 60, rng, 2), (big, big), interpolation=cv2.INTER_CUBIC)
        g = 0.75 * g + 0.25 * (0.5 + 0.5 * np.sin(rings * 40 + g * 4))
        plank = int(rng.uniform(0.2, 0.34) * big / 2)
        tint = np.ones((big, big), np.float32)
        for y in range(0, big, plank):
            tint[y:y + plank] *= rng.uniform(0.86, 1.08)
            g[y:y + plank] = np.roll(g[y:y + plank], int(rng.integers(0, big)), axis=1)
            tint[max(0, y - 1):y + 2] *= 0.55
        t = base[None, None, :] * (0.72 + 0.5 * g[..., None]) * tint[..., None]
        t[..., 2] *= (0.92 + 0.1 * g)
        M = cv2.getRotationMatrix2D((big / 2, big / 2), rng.uniform(-8, 8) + (90 if rng.random() < 0.5 else 0), 1)
        t = cv2.warpAffine(t, M, (big, big), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
        y0, x0 = (big - ph) // 2, (big - pw) // 2
        return np.ascontiguousarray(t[y0:y0 + ph, x0:x0 + pw])
    if kind == 'white':  # white laminate with faint specks
        t = np.ones((ph, pw, 3), np.float32) * hexc('#e4e2dc')
        t *= (0.97 + 0.06 * noise2(ph, pw, 300, rng, 2))[..., None]
        sp = (rng.random((ph, pw)) > 0.9985).astype(np.float32)
        t *= (1 - 0.25 * cv2.GaussianBlur(sp, (0, 0), 0.9) * 6)[..., None]
        return t
    if kind == 'carpet':
        t = np.ones((ph, pw, 3), np.float32) * hexc('#7d7f86')
        n = cv2.GaussianBlur(rng.random((ph, pw)).astype(np.float32), (0, 0), 1.2)
        n2 = noise2(ph, pw, 9, rng, 2)
        t *= (0.55 + 0.6 * (n - 0.5) * 5 * 0.2 + 0.5 * n2)[..., None]
        return t
    if kind == 'cloth':  # a plain blue-grey tablecloth with a weave and soft folds
        t = np.ones((ph, pw, 3), np.float32) * hexc('#5f7f95')
        yy, xx = np.mgrid[0:ph, 0:pw].astype(np.float32)
        weave = 0.5 + 0.25 * np.sin(xx * 1.9) + 0.25 * np.sin(yy * 1.9)
        t *= (0.82 + 0.1 * weave + 0.22 * noise2(ph, pw, 220, rng, 2))[..., None]
        return t
    raise ValueError(kind)


def photograph(sheet, spec, seed):
    rng = np.random.default_rng(seed + 9000)
    H, W = sheet.H, sheet.W
    # ---- the sheet as an object
    fib = cv2.GaussianBlur(rng.random((H, W)).astype(np.float32), (0, 0), 1.3)
    fib = (fib - fib.mean()) / fib.std()
    paper = sheet.paper[None, None, :] * (1 + 0.012 * fib[..., None]) * (0.985 + 0.03 * noise2(H, W, 500, rng, 2)[..., None])
    if spec.get('speckle'):  # recycled paper
        sp = (rng.random((H, W)) > 0.9975).astype(np.float32)
        paper *= (1 - cv2.GaussianBlur(sp, (0, 0), 1.0) * 2.2 * spec['speckle'])[..., None]
    img = paper * sheet.C
    if sheet.smudge.max() > 0:
        sm = cv2.GaussianBlur(np.clip(sheet.smudge, 0, 2), (0, 0), 14) * noise2(H, W, 90, rng, 2)
        img *= (1 - np.clip(sm * spec.get('smudge', 0.5), 0, 0.2))[..., None]
    rel = _relief(sheet, spec, rng)
    img *= np.clip(1 + rel, 0.6, 1.15)[..., None]
    alpha = np.full((H, W), 255, np.uint8)
    for (hx, hy, hr) in spec.get('holes', []):  # punched holes (units)
        cv2.circle(alpha, (int(hx * sheet.k), int(hy * sheet.k)), int(hr * sheet.k), 0, -1, cv2.LINE_AA)
    img, alpha = _curl(sheet, img, alpha, spec, rng)
    img = cv2.GaussianBlur(img, (0, 0), 0.6)

    # ---- where the sheet lies in the frame
    pw, ph = spec['size']
    up = spec.get('up', 'top')
    sw, sh_ = (W, H) if up == 'top' else (H, W)  # the sheet's extent in the frame
    sc = spec.get('fit', 0.9) * min(pw / sw, ph / sh_) if not spec.get('full') else spec.get('fit', 1.06) * max(pw / sw, ph / sh_)
    cx, cy = pw / 2 + spec.get('dx', 0) * pw, ph / 2 + spec.get('dy', 0) * ph
    rot = math.radians(spec.get('rot', 1.5))
    hw, hh = sw * sc / 2, sh_ * sc / 2
    quad = np.array([[-hw, -hh], [hw, -hh], [hw, hh], [-hw, hh]], np.float32)  # frame TL, TR, BR, BL
    quad += rng.normal(size=(4, 2)).astype(np.float32) * spec.get('persp', 0.012) * min(pw, ph)
    kx = spec.get('keystone', 0.0)  # looking at the sheet at an angle
    quad[0, 0] += kx * hw
    quad[1, 0] -= kx * hw
    R = np.array([[math.cos(rot), -math.sin(rot)], [math.sin(rot), math.cos(rot)]], np.float32)
    quad = quad @ R.T + (cx, cy)
    src = np.array([[0, 0], [W, 0], [W, H], [0, H]], np.float32)  # sheet TL, TR, BR, BL
    order = {'top': [0, 1, 2, 3], 'right': [1, 2, 3, 0], 'left': [3, 0, 1, 2]}[up]
    dst = np.zeros((4, 2), np.float32)
    for i in range(4):
        dst[i] = quad[order[i]]  # sheet corner i lands on frame corner order[i]
    Hm = cv2.getPerspectiveTransform(src, dst)
    warped = cv2.warpPerspective(img, Hm, (pw, ph), flags=cv2.INTER_AREA if sc < 0.7 else cv2.INTER_LINEAR, borderValue=0)
    a = cv2.warpPerspective(alpha, Hm, (pw, ph), flags=cv2.INTER_LINEAR).astype(np.float32) / 255
    a = cv2.GaussianBlur(a, (0, 0), 0.7)

    # ---- table, shadow under the sheet
    table = _table(spec.get('table', 'wood'), pw, ph, rng)
    la = math.radians(spec.get('light_angle', 220))
    lift = spec.get('lift', 5)
    off = np.float32([[1, 0, -math.cos(la) * lift], [0, 1, -math.sin(la) * lift]])
    shd = cv2.warpAffine(cv2.GaussianBlur(a, (0, 0), lift * 0.9 + 1), off, (pw, ph))
    shd2 = cv2.GaussianBlur(a, (0, 0), 26)
    table *= (1 - 0.5 * shd * (0.6 + 0.4 * noise2(ph, pw, 200, rng, 1)) - 0.12 * shd2)[..., None]
    out = table * (1 - a[..., None]) + warped * a[..., None]
    # the cut edge of the sheet catches light or shade
    edge = np.clip(a - cv2.GaussianBlur(a, (0, 0), 1.6), 0, 1)
    out *= (1 - 0.25 * edge)[..., None]

    # ---- light
    yy, xx = np.mgrid[0:ph, 0:pw].astype(np.float32)
    u = ((xx - pw / 2) * math.cos(la) + (yy - ph / 2) * math.sin(la)) / max(pw, ph)
    g = spec.get('gradient', 0.2)
    light = 1 + g * u * 2 + (noise2(ph, pw, 500, rng, 2) - 0.5) * 0.08
    warm = spec.get('warm', 0.03)
    out *= light[..., None]
    out[..., 0] *= 1 + warm * (0.5 - u)
    out[..., 2] *= 1 - warm * (0.5 - u)
    for shs in spec.get('shadows', []):  # (cx, cy, rx, ry, rot, strength), frame fractions: an arm, a head, a window bar
        sx, sy, rx, ry, rr, st = shs
        m = np.zeros((ph, pw), np.uint8)
        cv2.ellipse(m, (int(sx * pw), int(sy * ph)), (int(rx * pw), int(ry * ph)), rr, 0, 360, 255, -1)
        mf = cv2.GaussianBlur(m.astype(np.float32) / 255, (0, 0), spec.get('shadow_blur', 45))
        out *= (1 - st * mf)[..., None] * np.array([1 - 0.04 * st, 1.0, 1 + 0.05 * st], np.float32)[None, None, :] ** mf[..., None]
    rr2 = ((xx - pw / 2) / pw) ** 2 + ((yy - ph / 2) / ph) ** 2
    out *= (1 - spec.get('vignette', 0.22) * rr2)[..., None]

    # ---- camera
    out *= spec.get('exposure', 0.9)
    out *= hexc(spec.get('wb', '#fff8ee'))[None, None, :]
    out = np.clip(out, 0, 1.2)
    out = out / (1 + 0.18 * out) * 1.18  # soft shoulder
    out = np.clip(out, 0, 1) ** spec.get('gamma', 1.05)
    out = cv2.GaussianBlur(out, (0, 0), spec.get('blur', 0.8))
    nz = spec.get('noise', 0.012)
    lum = cv2.GaussianBlur(rng.normal(size=(ph, pw)).astype(np.float32), (0, 0), 0.6) * nz * 1.6
    chroma = cv2.GaussianBlur(rng.normal(size=(ph, pw, 3)).astype(np.float32), (0, 0), 1.4) * nz * 1.5
    out = out + (lum[..., None] + chroma) * (0.5 + 0.9 * (1 - out))
    usm = cv2.GaussianBlur(out, (0, 0), 1.3)
    out = out + spec.get('sharpen', 0.55) * (out - usm)
    out8 = (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)[..., ::-1]
    return np.ascontiguousarray(out8), Hm, dst


def _visible_corners(q, pw, ph):
    """A corner outside the photo moves to where the sheet's edge meets the photo border (README: corners)."""
    out = q.copy()
    for i in range(4):
        c = q[i]
        ox = c[0] < 0 or c[0] > pw
        oy = c[1] < 0 or c[1] > ph
        if not (ox or oy):
            continue
        if ox and oy:
            out[i] = (min(max(c[0], 0), pw), min(max(c[1], 0), ph))
            continue
        nb = [q[(i - 1) % 4], q[(i + 1) % 4]]
        if oy:  # follow the edge that runs most vertically back to the border
            n = max(nb, key=lambda p: abs(p[1] - c[1]) / (np.linalg.norm(p - c) + 1e-9))
            yb = 0.0 if c[1] < 0 else float(ph)
            t = (yb - c[1]) / (n[1] - c[1])
            out[i] = (c[0] + (n[0] - c[0]) * t, yb)
        else:
            n = max(nb, key=lambda p: abs(p[0] - c[0]) / (np.linalg.norm(p - c) + 1e-9))
            xb = 0.0 if c[0] < 0 else float(pw)
            t = (xb - c[0]) / (n[0] - c[0])
            out[i] = (xb, c[1] + (n[1] - c[1]) * t)
        out[i] = (min(max(out[i][0], 0), pw), min(max(out[i][1], 0), ph))
    return out


def _clip_unit(poly):
    """Sutherland-Hodgman: a polygon clipped to the unit square."""
    pts = [tuple(p) for p in poly]
    for axis, bound, keep_less in ((0, 0.0, False), (0, 1.0, True), (1, 0.0, False), (1, 1.0, True)):
        out = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            ina = a[axis] <= bound if keep_less else a[axis] >= bound
            inb = b[axis] <= bound if keep_less else b[axis] >= bound
            if ina != inb:
                t = (bound - a[axis]) / (b[axis] - a[axis])
                x = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                if ina:
                    out += [a, x]
                else:
                    out.append(x)
            elif ina:
                out.append(a)
        pts = out
        if not pts:
            break
    return np.array(pts, np.float64) if pts else np.zeros((0, 2))


def _rot_mat(qt, w, h):
    """Counter-clockwise quarter turns of a w x h picture; returns matrix and new size."""
    if qt == 0:
        return np.eye(3), (w, h)
    if qt == 1:
        return np.array([[0, 1, 0], [-1, 0, w], [0, 0, 1]], np.float64), (h, w)
    if qt == 3:
        return np.array([[0, -1, h], [1, 0, 0], [0, 0, 1]], np.float64), (h, w)
    raise ValueError(qt)


def _apply(M, pts):
    p = np.hstack([np.asarray(pts, np.float64), np.ones((len(pts), 1))]) @ M.T
    return p[:, :2] / p[:, 2:3]


def _r(v):
    return [round(float(x), 3) for x in v]


def export(name, sheet, spec, meta, outdir, seed):
    photo, Hm, dst = photograph(sheet, spec, seed)
    ph, pw = photo.shape[:2]
    os.makedirs(f'{outdir}/{name}/masks', exist_ok=True)
    cv2.imwrite(f'{outdir}/{name}.jpg', photo, [cv2.IMWRITE_JPEG_QUALITY, 92])
    up = spec.get('up', 'top')
    qt = {'top': 0, 'right': 1, 'left': 3}[up]
    full = bool(spec.get('full'))
    # the sheet's corners as the photo shows them, in the photo's own order (TL, TR, BR, BL)
    inv = {'top': [0, 1, 2, 3], 'right': [3, 0, 1, 2], 'left': [1, 2, 3, 0]}[up]
    q = np.array([dst[i] for i in inv], np.float64)
    q = _visible_corners(q, pw, ph)
    if full:
        q = np.array([[0, 0], [pw, 0], [pw, ph], [0, ph]], np.float64)
    wq = (np.linalg.norm(q[1] - q[0]) + np.linalg.norm(q[2] - q[3])) / 2
    hq = (np.linalg.norm(q[3] - q[0]) + np.linalg.norm(q[2] - q[1])) / 2
    Hq = cv2.getPerspectiveTransform(q.astype(np.float32), np.array([[0, 0], [wq, 0], [wq, hq], [0, hq]], np.float32))
    Rm, (uw, uh) = _rot_mat(qt, wq, hq)
    s = 1024.0 / max(uw, uh)
    mw, mh = int(round(uw * s)), int(round(uh * s))
    M = np.diag([s, s, 1.0]) @ Rm @ Hq @ Hm  # sheet pixels -> straightened upright sheet, long side 1024

    def warp(m):
        return cv2.warpPerspective(m, M, (mw, mh), flags=cv2.INTER_LINEAR)

    straight = cv2.warpPerspective(photo, np.diag([s, s, 1.0]) @ Rm @ Hq, (mw, mh), flags=cv2.INTER_AREA)
    actors = [f for f in sheet.figs if f.kind == 'actor']
    items = [f for f in sheet.figs if f.kind in ('prop', 'scenery')]
    recs = []
    for f in actors + items:
        m = (warp(f.mask()) > 127).astype(np.uint8) * 255
        ink = (warp(f.ink) > 60).astype(np.uint8) * 255
        if ink.max() == 0:
            ink = m
        ys, xs = np.nonzero(m)
        if len(xs) == 0:
            raise RuntimeError(f'{name}: {f.name} has an empty mask')
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        box = [max(0, x0 / mw - 0.01), max(0, y0 / mh - 0.01), min(1, x1 / mw + 0.01), min(1, y1 / mh + 0.01)]
        dt = cv2.distanceTransform(m, cv2.DIST_L2, 3)
        iy, ix = np.nonzero(ink)

        def snap(px, py, to_ink=True):
            if to_ink:
                j = np.argmin((ix - px) ** 2 + (iy - py) ** 2)
                return [ix[j] / mw, iy[j] / mh]
            return [px / mw, py / mh]

        if 'seed' in f.anchors:
            sx, sy = _apply(M, [f.anchors['seed']])[0]
            if not (0 <= int(sy) < mh and 0 <= int(sx) < mw and m[int(sy), int(sx)]):
                j = np.argmin((xs - sx) ** 2 + (ys - sy) ** 2)
                sx, sy = xs[j], ys[j]
        else:
            # the most interior point near the figure's middle
            cyc, cxc = (y0 + y1) / 2, (x0 + x1) / 2
            yy, xx = np.mgrid[0:mh, 0:mw]
            score = dt - 0.04 * np.hypot(xx - cxc, yy - cyc)
            score[m == 0] = -1e9
            sy, sx = np.unravel_index(np.argmax(score), score.shape)
        rec = dict(fig=f, mask=m, box=box, seed=[sx / mw, sy / mh])
        if f.kind == 'actor':
            reg = {}
            hgt = y1 - y0
            for key, (a0, a1) in (('head', (0.0, 0.2)), ('middle', (0.42, 0.6)), ('lower', (0.93, 1.0))):
                if key in f.anchors:
                    px, py = _apply(M, [f.anchors[key]])[0]
                else:
                    sel = (iy >= y0 + a0 * hgt) & (iy <= y0 + a1 * hgt)
                    if not sel.any():
                        sel = np.ones(len(iy), bool)
                    px, py = ix[sel].mean(), iy[sel].mean()
                reg[key] = snap(px, py)
            rec['regions'] = reg
        recs.append(rec)
    # -- files
    for i, rc in enumerate(recs):
        cv2.imwrite(f'{outdir}/{name}/masks/{i}.png', rc['mask'])
    exp = dict(quarterTurns=qt, fullFrame=full, corners=[_r(c) for c in (q / (pw, ph))], actors=[], background=[], items=[])
    for rc in recs:
        f = rc['fig']
        if f.kind == 'actor':
            exp['actors'].append(dict(name=f.name, box=_r(rc['box']), seed=_r(rc['seed']), regions={k: _r(v) for k, v in rc['regions'].items()}))
        else:
            exp['items'].append(dict(name=f.name, kind=f.kind, box=_r(rc['box']), seed=_r(rc['seed'])))
    for (bn, bx, by) in getattr(sheet, 'bgseeds', []):
        p = _apply(M, [(bx * sheet.k, by * sheet.k)])[0]
        exp['background'].append(dict(name=bn, seed=_r([p[0] / mw, p[1] / mh])))
    lights = dict(lights=[], optional=[])
    for rc in recs:
        f = rc['fig']
        if f.light:
            if f.light.get('optional'):
                lights['optional'].append(dict(name=f.light.get('name', f.name), box=_r(rc['box'])))
            else:
                lights['lights'].append(dict(name=f.light.get('name', f.name), kind=f.light['kind'], shining=bool(f.light.get('shining', False)), box=_r(rc['box'])))
    for (ln, lk, lsh, bx) in getattr(sheet, 'lightboxes', []):  # a light that is part of another figure (units box)
        p = _apply(M, [(bx[0] * sheet.k, bx[1] * sheet.k), (bx[2] * sheet.k, bx[3] * sheet.k)])
        b = [min(p[0][0], p[1][0]) / mw, min(p[0][1], p[1][1]) / mh, max(p[0][0], p[1][0]) / mw, max(p[0][1], p[1][1]) / mh]
        b = [float(np.clip(v, 0, 1)) for v in b]
        if lk is None:
            lights['optional'].append(dict(name=ln, box=_r(b)))
        else:
            lights['lights'].append(dict(name=ln, kind=lk, shining=bool(lsh), box=_r(b)))
    mouths = []
    for i, f in enumerate(actors):
        if f.note is not None:
            mouths.append(dict(actor=i, mouth=f.mouth, note=f.note))
    # -- self-check: the whole-figure check's "clean" rule
    problems = []
    for i, rc in enumerate(recs):
        if rc['fig'].kind != 'actor':
            continue
        for j, o in enumerate(recs):
            if i == j or o['fig'].kind != 'actor':
                continue
            for pt in [o['seed']] + list(o['regions'].values()):
                x, y = int(pt[0] * mw), int(pt[1] * mh)
                if rc['mask'][min(y, mh - 1), min(x, mw - 1)]:
                    problems.append(f"{rc['fig'].name} holds a point of {o['fig'].name}")
    # -- what each figure is, how it moves, and where figures may move (stage zones)
    sem = SEM[name]
    figures = []
    for i, rc in enumerate(recs):
        f = rc['fig']
        if f.name not in sem['figs']:
            raise RuntimeError(f'{name}: no semantics for {f.name}')
        what, hm, mv = sem['figs'][f.name]
        d = dict(index=i, name=f.name, kind=f.kind, what=what, typical_height_m=hm, moves=mv)
        if hm is None and what in ('sun', 'moon', 'star', 'planet', 'cloud', 'rainbow'):
            d['sky_body'] = True
        figures.append(d)
    k_ = sheet.k
    horizon = None
    if sem['horizon'] is not None:
        hp = _apply(M, [(sheet.uw * k_ * t, sem['horizon'] * k_) for t in (0.1, 0.5, 0.9)])
        horizon = round(float(np.clip(hp[:, 1].mean() / mh, 0, 1)), 3)
    zones = []
    for kind, label, geo in sem['zones']:
        poly = [(geo[0], geo[1]), (geo[2], geo[1]), (geo[2], geo[3]), (geo[0], geo[3])] if not isinstance(geo[0], (tuple, list)) else geo
        pp = _apply(M, [(x * k_, y * k_) for x, y in poly]) / (mw, mh)
        pp = _clip_unit(pp)
        if len(pp) >= 3:
            zones.append(dict(kind=kind, label=label, polygon=[_r(q_) for q_ in pp]))
    zv = straight.astype(np.float32)
    zcol = dict(sky=(235, 190, 120), ground=(90, 170, 90), water=(220, 120, 60), road=(110, 110, 120), surface=(60, 150, 220))
    for z in zones:
        lay = np.zeros((mh, mw), np.uint8)
        pts_ = np.round(np.array(z['polygon']) * (mw, mh)).astype(np.int32)
        cv2.fillPoly(lay, [pts_], 255)
        mk = lay > 0
        zv[mk] = zv[mk] * 0.62 + np.array(zcol[z['kind']], np.float32) * 0.38
    zv = np.ascontiguousarray(np.clip(zv, 0, 255).astype(np.uint8))
    for z in zones:
        pts_ = np.round(np.array(z['polygon']) * (mw, mh)).astype(np.int32)
        cv2.polylines(zv, [pts_], True, tuple(int(c * 0.55) for c in zcol[z['kind']]), 2, cv2.LINE_AA)
        tx_, ty_ = int(pts_[:, 0].min()) + 8, int(pts_[:, 1].min()) + 22
        lab = f"{z['kind']}: {z['label']}"
        cv2.putText(zv, lab, (tx_, min(mh - 6, ty_)), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 3, cv2.LINE_AA)
        cv2.putText(zv, lab, (tx_, min(mh - 6, ty_)), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (20, 20, 20), 1, cv2.LINE_AA)
    if horizon is not None:
        yh = int(horizon * mh)
        for x_ in range(0, mw, 24):
            cv2.line(zv, (x_, yh), (min(mw, x_ + 14), yh), (0, 0, 230), 2, cv2.LINE_AA)
        cv2.putText(zv, 'horizon', (mw - 84, max(14, yh - 6)), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 0, 230), 1, cv2.LINE_AA)
    mvcol = dict(walks=(40, 140, 40), flies=(200, 120, 20), swims=(200, 60, 60), floats=(180, 60, 160), drives=(60, 60, 60), fixed=(140, 140, 140))
    for d, rc in zip(figures, recs):
        b = rc['box']
        if d['moves'] == 'fixed':
            continue
        c_ = mvcol[d['moves']]
        cv2.rectangle(zv, (int(b[0] * mw), int(b[1] * mh)), (int(b[2] * mw) - 1, int(b[3] * mh) - 1), c_, 2)
        cv2.putText(zv, d['moves'], (int(b[0] * mw) + 3, int(b[1] * mh) + 15), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (255, 255, 255), 3, cv2.LINE_AA)
        cv2.putText(zv, d['moves'], (int(b[0] * mw) + 3, int(b[1] * mh) + 15), cv2.FONT_HERSHEY_SIMPLEX, 0.45, c_, 1, cv2.LINE_AA)
    cv2.imwrite(f'{outdir}/{name}/zones.jpg', zv, [cv2.IMWRITE_JPEG_QUALITY, 86])
    truth = dict(photo=dict(file=f'{name}.jpg', width=pw, height=ph), sheet=dict(width=mw, height=mh), figures=figures, horizon_y=horizon, zones=zones,
                 masks=[dict(file=f'masks/{i}.png', name=rc['fig'].name, kind=rc['fig'].kind) for i, rc in enumerate(recs)],
                 expected=exp, lights=lights, mouths=mouths, profile=meta['profile'], media=meta['media'], age=meta['age'], seed=seed)
    with open(f'{outdir}/{name}/truth.json', 'w') as fh:
        json.dump(truth, fh, indent=1)
    # -- overlay for the contact sheet
    ov = straight.astype(np.float32)
    pal = [(60, 60, 235), (60, 170, 60), (235, 130, 40), (200, 60, 200), (40, 200, 220), (130, 90, 250), (90, 220, 150), (250, 200, 60)]
    for i, rc in enumerate(recs):
        col = np.array(pal[i % len(pal)], np.float32)
        isact = rc['fig'].kind == 'actor'
        mf = (rc['mask'] > 0)
        ov[mf] = ov[mf] * (0.5 if isact else 0.72) + col * (0.5 if isact else 0.28)
        cnts, _ = cv2.findContours(rc['mask'], cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        ov = cv2.drawContours(np.ascontiguousarray(ov), cnts, -1, tuple(float(c) for c in col * 0.7), 2 if isact else 1, cv2.LINE_AA)
    ov = np.ascontiguousarray(np.clip(ov, 0, 255).astype(np.uint8))
    for i, rc in enumerate(recs):
        col = tuple(int(c * 0.6) for c in pal[i % len(pal)])
        b = rc['box']
        if rc['fig'].kind == 'actor':
            cv2.rectangle(ov, (int(b[0] * mw), int(b[1] * mh)), (int(b[2] * mw) - 1, int(b[3] * mh) - 1), col, 2)
            for key, p in rc['regions'].items():
                cv2.circle(ov, (int(p[0] * mw), int(p[1] * mh)), 5, (255, 255, 255), -1, cv2.LINE_AA)
                cv2.circle(ov, (int(p[0] * mw), int(p[1] * mh)), 5, (0, 0, 0), 1, cv2.LINE_AA)
        p = rc['seed']
        cv2.drawMarker(ov, (int(p[0] * mw), int(p[1] * mh)), (0, 0, 0), cv2.MARKER_CROSS, 13, 3, cv2.LINE_AA)
        cv2.drawMarker(ov, (int(p[0] * mw), int(p[1] * mh)), (255, 255, 255), cv2.MARKER_CROSS, 11, 1, cv2.LINE_AA)
        cv2.putText(ov, str(i), (int(b[0] * mw) + 3, int(b[1] * mh) + 17), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 3, cv2.LINE_AA)
        cv2.putText(ov, str(i), (int(b[0] * mw) + 3, int(b[1] * mh) + 17), cv2.FONT_HERSHEY_SIMPLEX, 0.5, col, 1, cv2.LINE_AA)
    for lt in lights['lights'] + lights['optional']:
        b = lt['box']
        cv2.rectangle(ov, (int(b[0] * mw), int(b[1] * mh)), (int(b[2] * mw) - 1, int(b[3] * mh) - 1), (0, 215, 255), 2 if 'kind' in lt else 1)
    for bg in exp['background']:
        p = bg['seed']
        cv2.drawMarker(ov, (int(p[0] * mw), int(p[1] * mh)), (255, 255, 255), cv2.MARKER_TILTED_CROSS, 12, 3, cv2.LINE_AA)
        cv2.drawMarker(ov, (int(p[0] * mw), int(p[1] * mh)), (160, 0, 0), cv2.MARKER_TILTED_CROSS, 10, 1, cv2.LINE_AA)
    cv2.imwrite(f'{outdir}/{name}/overlay.jpg', np.clip(ov, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 86])
    return truth, problems
