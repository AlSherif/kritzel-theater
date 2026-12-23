# SPDX-License-Identifier: AGPL-3.0-or-later
# Things children draw, the way they draw them. All coordinates in sheet units.
import math


def face(pen, cx, cy, r, mouth='smile', eyes='dot', nose=False, w=None):
    rg = pen.s.rng
    ex, ey = r * rg.uniform(0.32, 0.42), r * rg.uniform(0.12, 0.25)
    for sgn in (-1, 1):
        x, y = cx + sgn * ex + rg.normal() * r * 0.04, cy - ey + rg.normal() * r * 0.05
        if eyes == 'dot':
            pen.dot(x, y, max(2.5, r * 0.09), rec=True)
        elif eyes == 'ring':
            pen.oval(x, y, r * 0.13, r * 0.15, solid=False, over=0.2, n=6, wob=0.3)
            pen.dot(x + r * 0.02, y + r * 0.02, 2.5)
        elif eyes == 'line':
            pen.line(x - r * 0.1, y, x + r * 0.1, y - r * 0.02, bend=-0.3, wob=0.3)
    if nose:
        pen.line(cx, cy - r * 0.05, cx + r * 0.06, cy + r * 0.14, bend=0.4, wob=0.3)
    my = cy + r * rg.uniform(0.3, 0.42)
    mw = r * rg.uniform(0.38, 0.5)
    if mouth == 'smile':
        pen.path([(cx - mw, my - r * 0.12), (cx - mw * 0.4, my + r * 0.1), (cx + mw * 0.4, my + r * 0.1), (cx + mw, my - r * 0.14)], wob=0.4)
    elif mouth == 'line':
        pen.line(cx - mw * 0.8, my, cx + mw * 0.8, my + r * 0.03, wob=0.4)
    elif mouth == 'open':
        pen.oval(cx, my, mw * 0.55, r * 0.17, solid=False, over=0.15, n=7, wob=0.3)
    elif mouth == 'sad':
        pen.path([(cx - mw, my + r * 0.1), (cx, my - r * 0.06), (cx + mw, my + r * 0.1)], wob=0.4)
    elif mouth == 'teeth':
        pen.path([(cx - mw, my - r * 0.1), (cx, my + r * 0.16), (cx + mw, my - r * 0.1)], wob=0.4)
        pen.line(cx - mw, my - r * 0.1, cx + mw, my - r * 0.1, wob=0.3)
        for t in (-0.4, 0, 0.4):
            pen.line(cx + mw * t, my - r * 0.1, cx + mw * t, my + r * 0.07, wob=0.2)


def hand(pen, x, y, ang, n=4, ln=14, spread=1.6):
    rg = pen.s.rng
    for i in range(n):
        a = ang + spread * ((i + 0.5) / n - 0.5) + rg.normal() * 0.08
        l = ln * rg.uniform(0.75, 1.15)
        pen.line(x, y, x + l * math.cos(a), y + l * math.sin(a), wob=0.3)


def star(pen, cx, cy, r, rot=None, solid=True, **kw):
    """The five-pointed star drawn in one go, lines crossing."""
    rg = pen.s.rng
    rot = rg.uniform(-0.3, 0.3) if rot is None else rot
    pts = []
    for i in range(6):
        a = -math.pi / 2 + rot + i * 4 * math.pi / 5
        rr = r * rg.uniform(0.85, 1.15)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    P = pen.path(pts, smooth=False, **kw)
    if solid and pen.s.cur is not None:
        import cv2
        import numpy as np
        k = pen.s.k
        hull = [(cx + r * 0.95 * math.cos(-math.pi / 2 + rot + i * 2 * math.pi / 5), cy + r * 0.95 * math.sin(-math.pi / 2 + rot + i * 2 * math.pi / 5)) for i in range(5)]
        inner = [(cx + r * 0.42 * math.cos(-math.pi / 2 + rot + (i + 0.5) * 2 * math.pi / 5), cy + r * 0.42 * math.sin(-math.pi / 2 + rot + (i + 0.5) * 2 * math.pi / 5)) for i in range(5)]
        poly = [p for pair in zip(hull, inner) for p in pair]
        cv2.fillPoly(pen.s.cur.solid, [np.round(np.array(poly) * k).astype(np.int32)], 255)
    return P


def sun(pen, cx, cy, r, rays=11, fill=None, a0=0.0, a1=2 * math.pi, ray=(1.25, 1.9), face_pen=None):
    pen.oval(cx, cy, r, r * 0.95, over=0.15)
    if fill is not None:
        fill.fill(circle_pts(cx, cy, r * 0.92), over=r * 0.12, gaps=0.05)
    pen.rays(cx, cy, r * ray[0], r * ray[1], rays, a0, a1)
    if face_pen is not None:
        face(face_pen, cx, cy, r * 0.8)


def circle_pts(cx, cy, rx, ry=None, n=18, a0=0.0, a1=2 * math.pi):
    ry = rx if ry is None else ry
    return [(cx + rx * math.cos(a0 + (a1 - a0) * i / n), cy + ry * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n)]


def cloud(pen, cx, cy, w, h, n=6):
    rg = pen.s.rng
    pts = []
    m = n * 4
    for i in range(m + 1):
        a = 2 * math.pi * i / m
        bump = 1 + 0.2 * abs(math.sin(a * n / 2))
        pts.append((cx + w / 2 * bump * math.cos(a), cy + h / 2 * bump * math.sin(a) + rg.normal() * 1.5))
    return pen.path(pts, solid=True)


def grass(pen, x0, x1, y, n, h=22):
    rg = pen.s.rng
    for i in range(n):
        x = x0 + (x1 - x0) * (i + rg.random()) / n
        hh = h * rg.uniform(0.6, 1.3)
        pen.line(x, y + rg.normal() * 3, x + rg.normal() * 6, y - hh, wob=0.3)


def flower(stem, petal, centre, x, y, h, r=14, petals=5):
    rg = stem.s.rng
    stem.line(x, y, x + rg.normal() * 6, y - h, bend=rg.normal() * 0.1)
    tx, ty = x, y - h
    for i in range(petals):
        a = 2 * math.pi * i / petals + rg.normal() * 0.15
        petal.oval(tx + r * 0.95 * math.cos(a), ty + r * 0.95 * math.sin(a), r * 0.6, r * 0.5, rot=a, over=0.1, n=6, wob=0.4)
    centre.dot(tx, ty, r * 0.5)
    if rg.random() < 0.7:
        stem.oval(x + 10, y - h * 0.45, 11, 5, rot=-0.6, n=6, over=0.05, wob=0.4)


def lumpy(pts, rng, amt=0.07):
    """A blob outline that is not a clean ellipse."""
    import numpy as np
    p = np.asarray(pts, float)
    c = p.mean(0)
    n = len(p)
    ph1, ph2 = rng.uniform(0, 6.28, 2)
    out = []
    for i, q in enumerate(p):
        a = 2 * math.pi * i / n
        f = 1 + amt * math.sin(2 * a + ph1) + amt * 0.7 * math.sin(3 * a + ph2) + rng.normal() * amt * 0.25
        out.append(tuple(c + (q - c) * f))
    return out


def shape(o, f, pts, round_=False, over=4, **fk):
    """Colour a shape in, then outline it."""
    if f is not None:
        f.fill(pts, round_=round_, over=over, **fk)
    return o.poly(pts, round_=round_)


def wheel(o, f, x, y, r):
    if f is not None:
        f.fill(circle_pts(x, y, r * 0.9, r * 0.9, 12), over=2)
    o.oval(x, y, r, r)
    o.dot(x, y, max(3, r * 0.15))


def person(o, x, base, h, fill=None, legfill=None, mouth='smile', hair=None, dress=False, arms=((-0.28, 0.12), (0.28, 0.12))):
    """A school-age child's person: round head, box or dress, stick arms and legs. Returns the hand points."""
    rg = o.s.rng
    r = h * 0.15
    hy = base - h + r
    o.oval(x, hy, r, r * 1.05)
    face(o, x, hy + 2, r * 0.85, mouth=mouth)
    if hair is not None:
        if dress:
            for sgn in (-1, 1):
                hair.path([(x + sgn * r * 0.6, hy - r * 0.8), (x + sgn * (r + 7), hy), (x + sgn * (r + 3), hy + r)])
        hair.zig(x - r * 0.75, hy - r * 0.8, x + r * 0.75, hy - r * 0.85, r * 0.16, 7, smooth=dress)
    top, bot = hy + r, base - h * 0.3
    bw = h * 0.11
    body = [(x - bw * (0.5 if dress else 1), top + 2), (x + bw * (0.5 if dress else 1), top), (x + bw * (1.5 if dress else 1.1), bot), (x - bw * (1.5 if dress else 1.1), bot)]
    shape(o, fill, body)
    for sgn in (-1, 1):
        lx = x + sgn * bw * 0.55
        if legfill is not None and not dress:
            shape(o, legfill, [(lx - bw * 0.4, bot), (lx + bw * 0.4, bot), (lx + bw * 0.4, base - 6), (lx - bw * 0.4, base - 6)], over=3)
        else:
            o.line(lx, bot, lx + sgn * 2, base - 6, wob=0.4)
        o.oval(lx + sgn * h * 0.03, base - 3, h * 0.055, h * 0.025, n=6)
    hands = []
    for i, (ax, ay) in enumerate(arms):
        sgn = -1 if ax < 0 else 1
        hx, hy2 = x + ax * h, top + h * 0.1 + ay * h
        o.line(x + sgn * bw * 0.8, top + h * 0.07, hx, hy2, bend=0.08 * sgn)
        hands.append((hx, hy2))
    return hands
