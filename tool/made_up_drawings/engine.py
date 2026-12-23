# SPDX-License-Identifier: AGPL-3.0-or-later
# Procedural "phone photos of children's drawings" with exact ground truth.
# Everything is drawn here, stroke by stroke; no image is loaded, traced or embedded.
# Media statistics (tooth coverage, grain size, stroke bundles) follow the measurements of the
# design rounds (their refstats.json and kz-core.js, not in this repository), re-implemented in numpy/OpenCV.
import math

import cv2
import numpy as np

SH = 4  # sub-pixel bits for cv2 drawing
SHF = 1 << SH


# ---------------------------------------------------------------- noise
def noise2(h, w, scale, rng, octaves=3):
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        s = max(1.0, scale / (2 ** o))
        gh, gw = int(h / s) + 3, int(w / s) + 3
        g = rng.random((gh, gw)).astype(np.float32)
        big = cv2.resize(g, (int(gw * s) + 1, int(gh * s) + 1), interpolation=cv2.INTER_CUBIC)
        oy, ox = int(rng.integers(0, max(1, int(s)))), int(rng.integers(0, max(1, int(s))))
        out += big[oy:oy + h, ox:ox + w] * amp
        tot += amp
        amp *= 0.5
    return out / tot


def noise1(n, wl, rng):
    """Smooth 1D noise in 0..1, n samples, wavelength wl samples."""
    m = int(n / max(wl, 1e-3)) + 4
    g = rng.random(m)
    x = np.linspace(0, m - 3, n) + rng.random()
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    i = np.clip(i, 0, m - 2)
    return g[i] * (1 - f) + g[i + 1] * f


# ---------------------------------------------------------------- paths
def resample(pts, step):
    pts = np.asarray(pts, np.float64)
    if len(pts) < 2:
        return pts
    d = np.hypot(*np.diff(pts, axis=0).T)
    L = np.concatenate([[0], np.cumsum(d)])
    if L[-1] < 1e-6:
        return pts[:1]
    n = max(2, int(L[-1] / step) + 1)
    t = np.linspace(0, L[-1], n)
    return np.stack([np.interp(t, L, pts[:, 0]), np.interp(t, L, pts[:, 1])], 1)


def spline(pts, closed=False, per=12):
    """Catmull-Rom through the control points."""
    p = np.asarray(pts, np.float64)
    if len(p) < 3:
        return p
    if closed:
        q = np.vstack([p[-1], p, p[0], p[1]])
    else:
        q = np.vstack([p[0], p, p[-1]])
    out = []
    t = np.linspace(0, 1, per, endpoint=False)[:, None]
    for i in range(len(q) - 3):
        a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
        out.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (-a + 3 * b - 3 * c + d) * t ** 3))
    out.append(q[-2][None])
    return np.vstack(out)


def hexc(c):
    if isinstance(c, str):
        c = c.lstrip('#')
        return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
    return np.asarray(c, np.float32)


# ---------------------------------------------------------------- media
MEDIA = {
    # bundle width, lines, alpha, thin-line width range, tooth strength, wobble, pressure swing, opacity
    'graphite': dict(kind='dry', w=4.0, n=6, a=0.42, bw=(1, 1), g=0.62, wob=0.6, press=0.6, opac=0.0, cv=0.05),
    'pencil': dict(kind='dry', w=4.4, n=7, a=0.5, bw=(1, 1), g=0.6, wob=0.7, press=0.5, opac=0.0, cv=0.07),
    'crayon': dict(kind='dry', w=14, n=16, a=0.5, bw=(1, 3), g=0.95, wob=1.2, press=0.5, opac=0.35, cv=0.08),
    'felt': dict(kind='felt', w=8, a=0.86, g=0.07, wob=0.5),
    'paint': dict(kind='paint', w=26, a=0.93, g=0.25, wob=1.6),
}


class Figure:
    def __init__(self, name, kind, shape):
        self.name, self.kind = name, kind
        self.ink = np.zeros(shape, np.uint8)
        self.solid = np.zeros(shape, np.uint8)
        self.cut = None
        self.anchors = {}
        self.light = None
        self.mouth = None
        self.note = None

    def mask(self):
        m = cv2.bitwise_or(self.ink, self.solid)
        m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        if self.cut is not None:
            m = cv2.bitwise_and(m, cv2.bitwise_not(self.cut))
        return m


class Sheet:
    """An upright sheet. Units: 1000 along the short side; `k` pixels per unit."""

    def __init__(self, landscape, seed, k=1.5, paper='#f6f4ee', ratio=1.4142, tooth=1.0):
        self.k = k
        self.rng = np.random.default_rng(seed)
        self.uw, self.uh = (1000 * ratio, 1000) if landscape else (1000, 1000 * ratio)
        self.W, self.H = int(self.uw * k), int(self.uh * k)
        self.paper = hexc(paper)
        self.C = np.ones((self.H, self.W, 3), np.float32)  # pigment transmission over the paper
        r = self.rng
        fine = cv2.GaussianBlur(r.random((self.H, self.W)).astype(np.float32), (0, 0), 0.9)
        fine = (fine - fine.mean()) / (fine.std() + 1e-6)
        mid = noise2(self.H, self.W, 5, r, 2) - 0.5
        self.T = np.clip(0.5 + 0.2 * fine * tooth + 0.5 * mid * tooth, 0, 1).astype(np.float32)
        self.figs = []
        self.cur = None
        self.xf = None
        self.textures = Figure('textures', 'texture', (self.H, self.W))
        self.smudge = np.zeros((self.H, self.W), np.float32)

    # -- figures
    def fig(self, name, kind='actor', light=None, mouth=None, note=None):
        f = Figure(name, kind, (self.H, self.W))
        f.light, f.mouth, f.note = light, mouth, note
        self.figs.append(f)
        self.cur = f
        return f

    def texture(self):
        """Following strokes belong to no figure (sky, ground and floor scribbles)."""
        self.cur = self.textures

    def tx(self, pts):
        p = np.asarray(pts, np.float64)
        if self.xf is None:
            return p
        sc, ox, oy = self.xf
        return (p - (ox, oy)) * sc + (ox, oy)

    def anchor(self, key, x, y):
        x, y = self.tx([(x, y)])[0]
        self.cur.anchors[key] = (x * self.k, y * self.k)

    def tool(self, medium, colour, w=None, **kw):
        return Tool(self, medium, hexc(colour), w, kw)

    # -- low-level painters (pixel coordinates)
    def _roi(self, P, pad):
        x0 = int(max(0, math.floor(P[:, 0].min() - pad)))
        y0 = int(max(0, math.floor(P[:, 1].min() - pad)))
        x1 = int(min(self.W, math.ceil(P[:, 0].max() + pad)))
        y1 = int(min(self.H, math.ceil(P[:, 1].max() + pad)))
        return x0, y0, x1, y1

    def _record(self, P, w, solid=None):
        f = self.cur
        if f is None:
            return
        cv2.polylines(f.ink, [np.round(P * SHF).astype(np.int32)], False, 255, max(1, int(round(w))), cv2.LINE_8, SH)
        if solid is not None:
            cv2.fillPoly(f.solid, [np.round(solid * SHF).astype(np.int32)], 255, cv2.LINE_8, SH)

    def dry(self, P, col, m, w, a, pressure=1.0, taper=True):
        r = self.rng
        P = resample(P, 2.0)
        n = len(P)
        if n < 2:
            return
        x0, y0, x1, y1 = self._roi(P, w + 4)
        if x1 <= x0 or y1 <= y0:
            return
        Q = P - (x0, y0)
        t = np.linspace(0, 1, n)
        tap = np.minimum(1, 0.5 + t * n / 6) * np.minimum(1, 0.45 + (1 - t) * n / 8) if taper else np.ones(n)
        pr = tap * (1 - m['press'] + m['press'] * 2 * noise1(n, 28, r)) * pressure
        d = np.gradient(Q, axis=0)
        L = np.hypot(d[:, 0], d[:, 1]) + 1e-6
        N = np.stack([-d[:, 1] / L, d[:, 0] / L], 1)
        acc = np.zeros((y1 - y0, x1 - x0), np.float32)
        tmp = np.zeros((y1 - y0, x1 - x0), np.uint8)
        nb = max(2, int(round(m['n'] * (w / m['w']) ** 0.7)))
        CH = 6
        for _ in range(nb):
            off = r.normal() * w * 0.27
            bw = int(r.integers(m['bw'][0], m['bw'][1] + 1))
            ak = r.uniform(0.45, 1.0)
            jit = (noise1(n, 9, r) - 0.5) * 1.4
            ph = noise1(n, 60, r)  # each thin line fades in and out
            Qk = Q + N * (off * (0.8 + 0.4 * pr) + jit)[:, None]
            Qi = np.round(Qk * SHF).astype(np.int32)
            tmp[:] = 0
            for i0 in range(0, n - 1, CH):
                i1 = min(n - 1, i0 + CH)
                im = (i0 + i1) // 2
                if ph[im] < 0.28 - 0.25 * pr[im]:
                    continue
                v = int(255 * min(1.0, pr[im] * ak))
                if v <= 2:
                    continue
                cv2.polylines(tmp, [Qi[i0:i1 + 1]], False, v, bw, cv2.LINE_AA, SH)
            acc += tmp.astype(np.float32) * (1 / 255.0)
        acc = cv2.GaussianBlur(acc, (0, 0), 0.55) * a
        T = self.T[y0:y1, x0:x1]
        g = m['g']
        dep = np.clip((acc - g * T * (1.15 - 0.45 * np.minimum(acc, 1.5))) / (1 - 0.45 * g), 0, 1)
        colv = col * (1 + r.normal() * m['cv'])
        colv = np.clip(colv, 0, 1)
        roi = self.C[y0:y1, x0:x1]
        if m['opac'] > 0:
            o = dep * m['opac']
            roi *= (1 - (dep * (1 - m['opac']))[..., None] * (1 - colv))
            roi[:] = roi * (1 - o[..., None]) + colv * o[..., None]
        else:
            roi *= 1 - dep[..., None] * (1 - colv)
        if m is MEDIA['graphite']:
            self.smudge[y0:y1, x0:x1] += dep

    def felt(self, P, col, m, w, a, pressure=1.0):
        r = self.rng
        P = resample(P, 2.0)
        n = len(P)
        if n < 2:
            return
        x0, y0, x1, y1 = self._roi(P, w + 5)
        if x1 <= x0 or y1 <= y0:
            return
        Qi = np.round((P - (x0, y0)) * SHF).astype(np.int32)
        body = np.zeros((y1 - y0, x1 - x0), np.uint8)
        wn = noise1(n, 40, r)
        vn = noise1(n, 50, r)
        CH = 8
        for i0 in range(0, n - 1, CH):
            i1 = min(n - 1, i0 + CH)
            im = (i0 + i1) // 2
            th = max(1, int(round(w * (0.82 + 0.36 * wn[im]))))
            cv2.polylines(body, [Qi[i0:i1 + 1]], False, int(255 * (0.8 + 0.2 * vn[im])), th, cv2.LINE_AA, SH)
        b = body.astype(np.float32) / 255
        # ink pools where the tip rests: start, end
        pool = np.zeros_like(body)
        for e in (0, n - 1):
            if r.random() < 0.8:
                cv2.circle(pool, tuple(Qi[e]), int(w * 0.5 * SHF), 255, -1, cv2.LINE_AA, SH)
        b = cv2.GaussianBlur(b, (0, 0), 0.7)
        edge = np.clip(b - cv2.GaussianBlur(b, (0, 0), max(1.2, w * 0.35)), 0, 1)
        dep = np.clip(b * a * pressure + edge * 0.25 + cv2.GaussianBlur(pool.astype(np.float32) / 255, (0, 0), 1.0) * 0.16, 0, 1)
        dep *= 1 - m['g'] * self.T[y0:y1, x0:x1] * 1.2
        if m.get('dryout'):
            # a marker running dry: streaky, pale
            tt = noise2(y1 - y0, x1 - x0, 3, r, 1)
            dep *= np.clip(1.25 - m['dryout'] * tt * 1.6, 0.15, 1)
        self.C[y0:y1, x0:x1] *= 1 - dep[..., None] * (1 - col)

    def paint(self, P, col, m, w, a, load=1.0, wet=False):
        r = self.rng
        P = resample(P, 2.5)
        n = len(P)
        if n < 2:
            P = np.vstack([P, P + (1.0, 0.5)])
            n = 2
        x0, y0, x1, y1 = self._roi(P, w * 0.8 + 6)
        if x1 <= x0 or y1 <= y0:
            return
        Q = P - (x0, y0)
        d = np.gradient(Q, axis=0)
        L = np.hypot(d[:, 0], d[:, 1]) + 1e-6
        N = np.stack([-d[:, 1] / L, d[:, 0] / L], 1)
        t = np.linspace(0, 1, n)
        tp = np.minimum(1, 0.7 + t * n / 6) * np.minimum(1, 0.6 + (1 - t) * n / 9) * (0.85 + 0.3 * noise1(n, 30, r))
        shp = (y1 - y0, x1 - x0)
        body = np.zeros(shp, np.uint8)
        Qi = np.round(Q * SHF).astype(np.int32)
        CH = 5
        for i0 in range(0, n - 1, CH):
            i1 = min(n - 1, i0 + CH)
            cv2.polylines(body, [Qi[max(0, i0 - 1):i1 + 1]], False, 255, max(2, int(round(w * tp[(i0 + i1) // 2]))), cv2.LINE_AA, SH)
        tone = np.full(shp, 128, np.uint8)
        gap = np.zeros(shp, np.uint8)
        nb = max(4, int(w / 2.6))
        for kk in range(nb):
            u = (kk + 0.5) / nb - 0.5 + r.normal() * 0.02
            bw = max(1, int(round(w / nb * r.uniform(0.8, 1.7))))
            tv = int(np.clip(128 + r.normal() * 13, 90, 170))
            jit = (noise1(n, 12, r) - 0.5) * 2.0
            Qk = np.round((Q + N * (u * w * 0.92 * tp + jit)[:, None]) * SHF).astype(np.int32)
            cv2.polylines(tone, [Qk], False, tv, bw, cv2.LINE_AA, SH)
            lk = r.uniform(0.95, 1.9) * load
            dn = noise1(n, 14, r)
            for i0 in range(0, n - 1, CH):
                i1 = min(n - 1, i0 + CH)
                left = lk - t[i0] * 0.8 + (dn[i0] - 0.5) * 0.7
                if left < 0.2:
                    cv2.polylines(gap, [Qk[i0:i1 + 1]], False, int(255 * min(1, 0.45 + (0.2 - left) * 2.5)), bw + 1, cv2.LINE_AA, SH)
        b = cv2.GaussianBlur(body.astype(np.float32) / 255, (0, 0), 0.9)
        tonef = cv2.GaussianBlur(tone.astype(np.float32), (0, 0), 0.8) / 128.0
        gapf = cv2.GaussianBlur(gap.astype(np.float32) / 255, (0, 0), 0.8)
        T = self.T[y0:y1, x0:x1]
        thin = noise2(shp[0], shp[1], 26, r, 2)
        al = b * a * (1 - gapf * (0.55 + 0.6 * T)) * (0.88 + 0.12 * thin) * (1 - m['g'] * T * (0.1 + gapf))
        if wet:
            al *= 0.62
        rim = np.clip(b - cv2.GaussianBlur(b, (0, 0), 3.0), 0, 1)
        colf = col[None, None, :] * (0.97 + 0.2 * (tonef[..., None] - 1) * 1.6) * (1 - 0.12 * rim[..., None])
        colf = np.clip(colf, 0, 1)
        al = np.clip(al, 0, 1)[..., None]
        roi = self.C[y0:y1, x0:x1]
        roi[:] = roi * (1 - al) + colf * al

    def wash(self, maskf, col, a, x0, y0):
        """Watercolour: maskf is a float region (0..1) placed at x0,y0."""
        r = self.rng
        h, w = maskf.shape
        n = noise2(h, w, 14, r, 3)
        M = cv2.GaussianBlur(maskf, (0, 0), 3.0) + (n - 0.5) * 0.35
        M = np.clip((M - 0.5) * 6 + 0.5, 0, 1)
        M = cv2.GaussianBlur(M, (0, 0), 1.1)
        rim = np.clip(M - cv2.GaussianBlur(M, (0, 0), 5.0), 0, 1)
        blot = noise2(h, w, 60, r, 3)
        T = self.T[y0:y0 + h, x0:x0 + w]
        dens = M * a * (0.5 + 0.75 * blot) + rim * a * 1.5 + M * (T - 0.5) * 0.3 * a
        dens = np.clip(dens, 0, 1)[..., None]
        self.C[y0:y0 + h, x0:x0 + w] *= 1 - dens * (1 - col)
        return M

    def daub(self, poly, col, a, angle):
        """An area painted full with poster paint: opaque, streaked along the brush, thin in places, lumpy at the edge."""
        r = self.rng
        pad = 16
        x0, y0 = int(max(0, poly[:, 0].min() - pad)), int(max(0, poly[:, 1].min() - pad))
        x1, y1 = int(min(self.W, poly[:, 0].max() + pad)), int(min(self.H, poly[:, 1].max() + pad))
        h, w = y1 - y0, x1 - x0
        if h < 4 or w < 4:
            return None
        M = np.zeros((h, w), np.uint8)
        cv2.fillPoly(M, [np.round(poly - (x0, y0)).astype(np.int32)], 255)
        Mf = cv2.GaussianBlur(M.astype(np.float32) / 255, (0, 0), 3.5) + (noise2(h, w, 11, r, 2) - 0.5) * 0.55
        Mf = cv2.GaussianBlur(np.clip((Mf - 0.5) * 8 + 0.5, 0, 1), (0, 0), 1.0)
        big = int(math.hypot(h, w)) + 8
        wn = r.random((big, big)).astype(np.float32)
        st = cv2.GaussianBlur(wn, (0, 0), sigmaX=22, sigmaY=1.3)
        st2 = cv2.GaussianBlur(wn, (0, 0), sigmaX=60, sigmaY=5)
        st = (st - st.mean()) / (st.std() + 1e-6) * 0.6 + (st2 - st2.mean()) / (st2.std() + 1e-6) * 0.6
        R = cv2.getRotationMatrix2D((big / 2, big / 2), -math.degrees(angle), 1)
        R[0, 2] += w / 2 - big / 2
        R[1, 2] += h / 2 - big / 2
        st = cv2.warpAffine(st, R, (w, h), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
        thin = noise2(h, w, 50, r, 2)
        T = self.T[y0:y1, x0:x1]
        dry = np.clip((-st - 1.0) * 0.8, 0, 1) * np.clip((0.62 - thin) * 4, 0, 1)
        al = Mf * a * (0.9 + 0.1 * thin) * (1 - dry * (0.4 + 0.6 * T))
        rim = np.clip(Mf - cv2.GaussianBlur(Mf, (0, 0), 4.0), 0, 1)
        colf = np.clip(col[None, None, :] * (1 + 0.07 * st[..., None] + 0.1 * (thin[..., None] - 0.5)) * (1 - 0.14 * rim[..., None]), 0, 1)
        al = np.clip(al, 0, 1)[..., None]
        roi = self.C[y0:y1, x0:x1]
        roi[:] = roi * (1 - al) + colf * al
        return (Mf > 0.5).astype(np.uint8) * 255, x0, y0

    def blob(self, x, y, rx, ry, rot, col, a=0.95):
        """A finger-paint dab: paint pushed out to a thick rim, thin in the middle, ridges along the push."""
        r = self.rng
        pad = int(max(rx, ry) * 1.5 + 6)
        x0, y0 = int(x - pad), int(y - pad)
        x1, y1 = x0 + 2 * pad, y0 + 2 * pad
        cx0, cy0, cx1, cy1 = max(0, x0), max(0, y0), min(self.W, x1), min(self.H, y1)
        if cx1 <= cx0 or cy1 <= cy0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        c, s = math.cos(rot), math.sin(rot)
        u = ((xx - x) * c + (yy - y) * s) / rx
        v = (-(xx - x) * s + (yy - y) * c) / ry
        ang = np.arctan2(v, u)
        nz = noise2(2 * pad, 2 * pad, max(4, pad / 3), r, 2)
        nz2 = noise2(2 * pad, 2 * pad, 5, r, 2)
        rad = np.sqrt(u * u + v * v) * (1 + 0.34 * (nz - 0.5) + 0.12 * (nz2 - 0.5)) + 0.07 * np.sin(ang * 3 + r.random() * 6)
        body = np.clip((1 - rad) * max(rx, ry) * 0.5, 0, 1)
        ridge = 0.5 + 0.5 * np.sin((v * ry) * 0.85 + 7 * nz + 2.5 * u + r.random() * 6)
        ring = np.exp(-((rad - 0.78) / 0.2) ** 2)
        thick = np.clip(0.42 + 0.58 * ring + 0.6 * (ridge - 0.5) * (1 - 0.6 * ring) + 0.4 * (nz - 0.5), 0, 1)
        al = body * a * (0.4 + 0.6 * thick) * (1 - 0.35 * self.T[np.clip(yy.astype(int), 0, self.H - 1), np.clip(xx.astype(int), 0, self.W - 1)] * (1 - thick))
        tone = 0.72 + 0.45 * thick + 0.16 * (ridge - 0.5)
        # light from the top left on the piled-up rim
        hl = np.clip(-(u * 0.7 + v * 0.7) * ring, 0, 1) * 0.16
        colf = np.clip(col[None, None, :] * (1.12 - 0.3 * (tone[..., None] - 0.8)) + hl[..., None], 0, 1)
        sl = (slice(cy0 - y0, cy1 - y0), slice(cx0 - x0, cx1 - x0))
        roi = self.C[cy0:cy1, cx0:cx1]
        al = al[sl][..., None]
        roi[:] = roi * (1 - al) + colf[sl] * al
        f = self.cur
        if f is not None:
            cv2.ellipse(f.solid, (int(x), int(y)), (int(rx * 0.95), int(ry * 0.95)), math.degrees(rot), 0, 360, 255, -1)


class Tool:
    def __init__(self, sheet, medium, col, w, kw):
        self.s, self.col = sheet, col
        self.m = dict(MEDIA[medium])
        self.m.update(kw)
        self.kind = self.m['kind']
        self.w = (w if w is not None else self.m['w'])
        self.a = self.m['a']
        self.medium = medium

    # -- core: a hand-drawn path through control points (sheet units)
    def path(self, pts, closed=False, smooth=True, wob=1.0, solid=False, pressure=1.0, rec=True, w=None, per=12):
        s, r, k = self.s, self.s.rng, self.s.k
        w = (w or self.w) * k / 1.5
        P = s.tx(pts) * k
        if smooth and len(P) > 2:
            P = spline(P, closed, per)
        elif closed:
            P = np.vstack([P, P[:1]])
        P = resample(P, 3.0)
        n = len(P)
        if n < 2:
            return
        amp = self.m['wob'] * wob * k
        if amp > 0:
            P = P + np.stack([(noise1(n, 9, r) - 0.5), (noise1(n, 9, r) - 0.5)], 1) * 3.0 * amp \
                + np.stack([(noise1(n, 45, r) - 0.5), (noise1(n, 45, r) - 0.5)], 1) * 9.0 * amp
        if self.kind == 'dry':
            s.dry(P, self.col, self.m, w, self.a, pressure)
            if self.m.get('twice') and r.random() < self.m['twice']:
                s.dry(P + r.normal(size=2) * 1.6, self.col, self.m, w, self.a * 0.8, pressure)
        elif self.kind == 'felt':
            s.felt(P, self.col, self.m, w, self.a, pressure)
        else:
            s.paint(P, self.col, self.m, w, self.a, load=self.m.get('load', 1.0) * r.uniform(0.7, 1.3), wet=self.m.get('wet', False))
        if rec:
            s._record(P, w + 2, P if solid else None)
        return P

    def line(self, x0, y0, x1, y1, bend=0.0, **kw):
        r = self.s.rng
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        dx, dy = x1 - x0, y1 - y0
        b = bend + r.normal() * 0.03
        return self.path([(x0, y0), (mx - dy * b, my + dx * b), (x1, y1)], **kw)

    def oval(self, cx, cy, rx, ry=None, rot=0.0, over=0.12, lumpy=0.08, start=None, solid=True, n=9, **kw):
        """A child's circle: one stroke, lumpy, ends past (over>0) or short of (over<0) its start."""
        r = self.s.rng
        ry = rx if ry is None else ry
        a0 = r.uniform(0, 2 * math.pi) if start is None else start
        sweep = 2 * math.pi * (1 + over)
        dirn = 1 if r.random() < 0.7 else -1
        m = int(n * (1 + max(over, 0))) + 1
        pts = []
        c, s_ = math.cos(rot), math.sin(rot)
        drift = r.normal() * 0.05
        for i in range(m + 1):
            t = i / m
            a = a0 + dirn * sweep * t
            rr = 1 + r.normal() * lumpy + drift * t
            x, y = rx * rr * math.cos(a), ry * rr * math.sin(a)
            pts.append((cx + x * c - y * s_, cy + x * s_ + y * c))
        P = self.path(pts, **kw)
        if solid and self.s.cur is not None and P is not None:
            cv2.fillPoly(self.s.cur.solid, [np.round(P * SHF).astype(np.int32)], 255, cv2.LINE_8, SH)
        return P

    def poly(self, pts, solid=True, round_=False, over=3.0, open_=False, **kw):
        """A closed shape drawn corner to corner; corners overshoot or stay a little open."""
        r = self.s.rng
        pts = [tuple(p) for p in pts]
        if round_:
            P = self.path(pts + [pts[0]], smooth=True, **kw)
        else:
            q = []
            m = len(pts)
            for i in range(m + 1):
                x, y = pts[i % m]
                q.append((x + r.normal() * over * 0.5, y + r.normal() * over * 0.5))
            dense = []
            for i in range(m):
                a, b = np.array(q[i]), np.array(q[i + 1])
                bw_ = r.normal() * 0.025
                nrm = np.array([-(b - a)[1], (b - a)[0]])
                for t in np.linspace(0, 1, 5, endpoint=False):
                    dense.append(tuple(a + (b - a) * t + nrm * bw_ * math.sin(math.pi * t)))
            if open_:
                dense = dense[:-2]
            else:
                dense.append(q[m])
            P = self.path(dense, smooth=False, **kw)
        if solid and self.s.cur is not None:
            cv2.fillPoly(self.s.cur.solid, [np.round(self.s.tx(pts) * self.s.k * SHF).astype(np.int32)], 255, cv2.LINE_8, SH)
        return P

    def dot(self, x, y, rad=3.0, **kw):
        r = self.s.rng
        pts = [(x + rad * 0.5 * math.cos(a * 2.1) * (0.4 + 0.2 * a), y + rad * 0.5 * math.sin(a * 2.1) * (0.4 + 0.2 * a)) for a in range(5)]
        return self.path(pts, wob=0.2, w=max(self.w, rad), **kw)

    def zig(self, x0, y0, x1, y1, amp, n, **kw):
        pts = []
        for i in range(n + 1):
            t = i / n
            s = (1 if i % 2 else -1) * amp * (0.7 + 0.6 * self.s.rng.random())
            dx, dy = x1 - x0, y1 - y0
            L = math.hypot(dx, dy) + 1e-6
            pts.append((x0 + dx * t - dy / L * s, y0 + dy * t + dx / L * s))
        return self.path(pts, smooth=kw.pop('smooth', False), **kw)

    def spiral(self, cx, cy, rad, turns=2.5, a0=0.0, **kw):
        pts = []
        m = int(turns * 10)
        for i in range(m + 1):
            t = i / m
            a = a0 + turns * 2 * math.pi * t
            pts.append((cx + rad * t * math.cos(a), cy + rad * t * math.sin(a)))
        return self.path(pts, **kw)

    def rays(self, cx, cy, r1, r2, n, a0=0.0, a1=2 * math.pi, **kw):
        r = self.s.rng
        for i in range(n):
            a = a0 + (a1 - a0) * (i + 0.5 + r.normal() * 0.18) / n
            q1, q2 = r1 * r.uniform(0.9, 1.15), r2 * r.uniform(0.75, 1.2)
            self.line(cx + q1 * math.cos(a), cy + q1 * math.sin(a), cx + q2 * math.cos(a), cy + q2 * math.sin(a), **kw)

    def fill(self, pts, angle=None, sp=None, over=4.0, gaps=0.06, patches=1, pressure=1.0, round_=False, rec=True, solid=True, reach=None, w=None):
        """Colour a region in: patches of back-and-forth strokes as long as the wrist reaches, drifting,
        leaving gaps and running over the outline."""
        s, r, k = self.s, self.s.rng, self.s.k
        poly = s.tx(pts)
        xf, s.xf = s.xf, None
        try:
            self._fill(poly, angle, sp, over, gaps, patches, pressure, round_, rec, solid, reach, w)
        finally:
            s.xf = xf

    def _fill(self, poly, angle, sp, over, gaps, patches, pressure, round_, rec, solid, reach, w):
        s, r, k = self.s, self.s.rng, self.s.k
        if round_:
            poly = spline(poly, True, 6)
        if self.kind == 'paint':
            res = s.daub(poly * k, np.clip(self.col * (1 + r.normal() * 0.03), 0, 1), self.a, r.uniform(-0.6, 0.6) if angle is None else angle)
            if res is not None and rec and s.cur is not None:
                Mb, qx, qy = res
                tgt = s.cur.solid[qy:qy + Mb.shape[0], qx:qx + Mb.shape[1]]
                tgt[:] = np.maximum(tgt, Mb)
            return
        w = w or (self.w * (1.7 if self.kind == 'dry' and self.medium != 'crayon' else 1.0))
        sp = sp or w * (0.8 if self.kind != 'paint' else 0.7)
        reach = reach or (110 if self.kind != 'paint' else 260)
        x0, y0 = poly.min(0) - 2
        x1, y1 = poly.max(0) + 2
        mw, mh = int(x1 - x0) + 2, int(y1 - y0) + 2
        M = np.zeros((mh, mw), np.uint8)
        cv2.fillPoly(M, [np.round(poly - (x0, y0)).astype(np.int32)], 1)
        if rec and solid and s.cur is not None:
            cv2.fillPoly(s.cur.solid, [np.round(poly * k * SHF).astype(np.int32)], 255, cv2.LINE_8, SH)
        base = r.uniform(-0.9, 0.9) if angle is None else angle
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        R = math.hypot(x1 - x0, y1 - y0) / 2 + 2
        rr = rec and not solid

        def inside(X, Y):
            xi, yi = (X - x0).astype(int), (Y - y0).astype(int)
            ok = (xi >= 0) & (xi < mw) & (yi >= 0) & (yi < mh)
            ins = np.zeros(len(X), bool)
            ins[ok] = M[yi[ok], xi[ok]] > 0
            return ins

        for pi in range(patches):
            th0 = base + (0 if pi == 0 else r.uniform(0.4, 1.2) * (1 if r.random() < 0.5 else -1))
            ua = -R
            while ua < R:
                ub = ua + reach * r.uniform(0.7, 1.25)
                th = th0 + r.normal() * 0.07
                ca, sa = math.cos(th), math.sin(th)
                us = np.arange(ua - reach * 0.12, ub + reach * 0.12, 1.0)
                v = -R + r.uniform(0, sp)
                if patches > 1:
                    span = 2 * R / patches
                    v, vend = -R + span * pi - span * 0.15, -R + span * (pi + 1) + span * 0.15
                else:
                    vend = R
                run, side = [], 1
                bow = r.normal() * 0.05
                while v < vend:
                    ins = inside(cx + us * ca - v * sa, cy + us * sa + v * ca)
                    if ins.any() and r.random() > gaps:
                        idx = np.flatnonzero(ins)
                        br = np.flatnonzero(np.diff(idx) > 1)
                        st = np.concatenate([[0], br + 1])
                        en = np.concatenate([br, [len(idx) - 1]])
                        j = int(np.argmax(en - st))
                        a_, b_ = us[idx[st[j]]], us[idx[en[j]]]
                        # run over the outline where the stroke ends at it, not where the wrist ends
                        if idx[st[j]] > 0:
                            a_ -= over * r.uniform(-0.7, 1.0)
                        else:
                            a_ += reach * r.uniform(-0.1, 0.1)
                        if idx[en[j]] < len(us) - 1:
                            b_ += over * r.uniform(-0.7, 1.0) + (over * 2 if r.random() < 0.05 else 0)
                        else:
                            b_ += reach * r.uniform(-0.1, 0.1)
                        if b_ - a_ > 1.5:
                            um = (a_ + b_) / 2
                            vm = v + bow * (b_ - a_) + sp * 0.3 * side
                            seg = [(a_, v), (um, vm), (b_, v + sp * 0.5)]
                            if side < 0:
                                seg = [(b_, v), (um, vm), (a_, v + sp * 0.5)]
                            run += [(cx + u_ * ca - v_ * sa, cy + u_ * sa + v_ * ca) for u_, v_ in seg]
                            side = -side
                    elif len(run) >= 3:
                        self._fill_run(run, pressure, rr, w)
                        run = []
                    if len(run) >= 3 * int(r.integers(5, 16)):
                        self._fill_run(run, pressure, rr, w)
                        run = run[-1:]
                    v += sp * r.uniform(0.55, 1.45)
                if len(run) >= 3:
                    self._fill_run(run, pressure, rr, w)
                ua = ub

    def _fill_run(self, run, pressure, rec, w):
        r = self.s.rng
        self.path(run, smooth=True, wob=0.35, pressure=pressure * r.uniform(0.55, 1.15), rec=rec, w=w, per=4)

    def blobs(self, pts, rad, jitter=0.25):
        """Finger-paint dabs."""
        s, r, k = self.s, self.s.rng, self.s.k
        for (x, y) in pts:
            s.blob(x * k, y * k, rad * k * r.uniform(1 - jitter, 1 + jitter), rad * k * r.uniform(1 - jitter, 1 + jitter) * 0.9,
                   r.uniform(0, 3.14), np.clip(self.col * (1 + r.normal() * 0.05), 0, 1))

    def wash(self, pts, a=0.5, round_=True, solid=True):
        s, k = self.s, self.s.k
        poly = np.asarray(pts, np.float64) * k
        if round_:
            poly = spline(poly, True, 6)
        pad = 14
        x0, y0 = int(max(0, poly[:, 0].min() - pad)), int(max(0, poly[:, 1].min() - pad))
        x1, y1 = int(min(s.W, poly[:, 0].max() + pad)), int(min(s.H, poly[:, 1].max() + pad))
        M = np.zeros((y1 - y0, x1 - x0), np.uint8)
        cv2.fillPoly(M, [np.round(poly - (x0, y0)).astype(np.int32)], 255)
        M2 = s.wash(M.astype(np.float32) / 255, self.col, a, x0, y0)
        if solid and s.cur is not None:
            s.cur.solid[y0:y1, x0:x1] = np.maximum(s.cur.solid[y0:y1, x0:x1], (M2 > 0.5).astype(np.uint8) * 255)

    def washline(self, pts, w, a=0.5, solid=True):
        """A watercolour brush stroke."""
        s, k = self.s, self.s.k
        P = spline(np.asarray(pts, np.float64) * k, False) if len(pts) > 2 else np.asarray(pts, np.float64) * k
        pad = int(w * k + 14)
        x0, y0 = int(max(0, P[:, 0].min() - pad)), int(max(0, P[:, 1].min() - pad))
        x1, y1 = int(min(s.W, P[:, 0].max() + pad)), int(min(s.H, P[:, 1].max() + pad))
        M = np.zeros((y1 - y0, x1 - x0), np.uint8)
        cv2.polylines(M, [np.round(P - (x0, y0)).astype(np.int32)], False, 255, max(2, int(w * k)), cv2.LINE_AA)
        M2 = s.wash(M.astype(np.float32) / 255, self.col, a, x0, y0)
        if solid and s.cur is not None:
            s.cur.solid[y0:y1, x0:x1] = np.maximum(s.cur.solid[y0:y1, x0:x1], (M2 > 0.5).astype(np.uint8) * 255)
