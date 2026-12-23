# SPDX-License-Identifier: AGPL-3.0-or-later
# The compositions. Every one is made up for this set; none follows a real drawing.
import math

from engine import Sheet
from kit import *

SCENES = {}


def scene(fn):
    SCENES[fn.__name__.replace('_', '-')] = fn
    return fn


# ------------------------------------------------------------------------------------------------
@scene
def knights_and_dragon_sideways(seed=11):
    S = Sheet(True, seed, paper='#f7f5ef')
    S.bgseeds = []
    blue = S.tool('pencil', '#3f7fd0', 4, a=0.3, twice=0)
    green = S.tool('pencil', '#4c9a3f', 4, a=0.36)
    out = S.tool('pencil', '#4a4a52', 4.4, a=0.6, twice=0.5)
    red = S.tool('pencil', '#cf3b2f', 4.5, a=0.6)
    yel = S.tool('pencil', '#e9b720', 5, a=0.62)
    brown = S.tool('pencil', '#8a5a33', 4, a=0.6)
    gy = lambda x: 800 - 50 * math.sin((x - 100) / 1250 * math.pi) + 12 * math.sin(x / 90)

    # knights (white inside), feet on the hill line
    def knight(name, x, h, mouth, plume, shield):
        f = S.fig(name, 'actor', mouth=True, note=f'{mouth} mouth' if mouth != 'smile' else 'a smile')
        base = gy(x) + 4
        r = h * 0.17
        hy = base - h + r
        out.oval(x, hy, r, r * 1.05)
        # helmet: a cap over the head with a plume
        out.path([(x - r * 1.05, hy - r * 0.1), (x - r * 0.8, hy - r * 0.95), (x, hy - r * 1.3), (x + r * 0.8, hy - r * 0.95), (x + r * 1.05, hy - r * 0.1)])
        plume.zig(x - r * 0.2, hy - r * 1.3, x + r * 0.5, hy - r * 2.1, r * 0.25, 7)
        face(out, x, hy + r * 0.1, r * 0.85, mouth=mouth)
        top, bot = hy + r, base - h * 0.3
        bw = h * 0.15
        out.poly([(x - bw, top + 4), (x + bw, top + 2), (x + bw * 1.15, bot), (x - bw * 1.1, bot + 3)])
        out.line(x, top + 8, x, bot - 6, wob=0.4)
        out.line(x - bw * 0.7, (top + bot) / 2, x + bw * 0.7, (top + bot) / 2 - 3, wob=0.4)
        for sgn in (-1, 1):  # legs and feet
            lx = x + sgn * bw * 0.55
            out.line(lx, bot, lx + sgn * 4, base - 8)
            out.oval(lx + sgn * 12, base - 6, 15, 7, n=6, over=0.1)
        # sword arm up, shield arm down
        sx, sy = x + bw + h * 0.16, top - h * 0.05
        out.line(x + bw, top + 16, sx, sy, bend=0.1)
        out.line(sx, sy + 6, sx + h * 0.05, sy - h * 0.3, wob=0.3)
        out.line(sx - 12, sy - 8, sx + 14, sy - 14, wob=0.3)
        ax, ay = x - bw - h * 0.1, top + h * 0.2
        out.line(x - bw, top + 18, ax, ay, bend=-0.1)
        out.poly([(ax - h * 0.11, ay - h * 0.1), (ax + h * 0.06, ay - h * 0.1), (ax + h * 0.05, ay + h * 0.06), (ax - h * 0.03, ay + h * 0.14), (ax - h * 0.11, ay + h * 0.05)], round_=True)
        shield.fill([(ax - h * 0.1, ay - h * 0.09), (ax + h * 0.05, ay - h * 0.09), (ax + h * 0.04, ay + h * 0.05), (ax - h * 0.03, ay + h * 0.12), (ax - h * 0.1, ay + h * 0.04)], over=5, solid=False)
        return f

    knight('tall knight', 300, 400, 'smile', red, red)
    knight('knight with the yellow shield', 560, 350, 'teeth', blue.__class__(S, 'pencil', blue.col * 0 + (0.55, 0.2, 0.6), 4.5, {'a': 0.6}), yel)
    knight('small knight', 790, 270, 'open', green, green)

    # dragon, lightly scribbled green, standing on the hill
    S.fig('dragon', 'actor', mouth=True, note='an open jaw with teeth')
    dx, dyb = 1150, gy(1150)
    body = [(dx - 130, dyb - 60), (dx - 110, dyb - 150), (dx - 10, dyb - 185), (dx + 100, dyb - 150), (dx + 130, dyb - 70), (dx + 60, dyb - 25), (dx - 60, dyb - 22)]
    S.tool('pencil', '#57a84a', 4, a=0.28).fill(body, round_=True, over=8)
    dgo = S.tool('pencil', '#2f7a35', 4.6, a=0.7, twice=0.4)
    dgo.path(body + [body[0]], solid=True)
    # neck and head
    dgo.path([(dx - 110, dyb - 140), (dx - 150, dyb - 230), (dx - 140, dyb - 300)])
    dgo.path([(dx - 50, dyb - 180), (dx - 85, dyb - 240), (dx - 80, dyb - 290)])
    head = [(dx - 80, dyb - 290), (dx - 90, dyb - 350), (dx - 170, dyb - 370), (dx - 245, dyb - 345), (dx - 250, dyb - 315), (dx - 180, dyb - 300), (dx - 240, dyb - 285), (dx - 200, dyb - 265), (dx - 140, dyb - 290)]
    dgo.path(head, solid=True)
    S.anchor('head', dx - 150, dyb - 350)
    dgo.oval(dx - 135, dyb - 338, 9, 9, n=6)
    out.dot(dx - 136, dyb - 337, 4)
    for i in range(4):
        dgo.zig(dx - 240 + i * 14, dyb - 315, dx - 228 + i * 14, dyb - 315, 6, 2)
    # flames
    red.zig(dx - 258, dyb - 322, dx - 300, dyb - 345, 12, 6, smooth=True)
    yel.zig(dx - 256, dyb - 312, dx - 292, dyb - 330, 8, 5, smooth=True)
    # spikes, tail, wing, legs
    for i in range(5):
        bx = dx - 80 + i * 42
        by = dyb - 178 + abs(i - 1.5) * 10
        dgo.path([(bx - 14, by + 4), (bx + 2, by - 28), (bx + 16, by + 4)], smooth=False)
    dgo.path([(dx + 125, dyb - 90), (dx + 190, dyb - 110), (dx + 235, dyb - 160), (dx + 262, dyb - 215)])
    dgo.path([(dx + 245, dyb - 222), (dx + 268, dyb - 245), (dx + 280, dyb - 208), (dx + 250, dyb - 215)], smooth=False)
    dgo.path([(dx - 10, dyb - 150), (dx + 30, dyb - 250), (dx + 110, dyb - 270), (dx + 85, dyb - 225), (dx + 120, dyb - 215), (dx + 80, dyb - 180), (dx + 40, dyb - 140)], smooth=False, solid=True)
    for lx in (dx - 70, dx + 60):
        dgo.poly([(lx - 18, dyb - 30), (lx + 18, dyb - 30), (lx + 22, dyb + 14), (lx - 24, dyb + 14)], round_=True)
        for t in (-14, 0, 14):
            dgo.line(lx + t, dyb + 14, lx + t - 2, dyb + 22, wob=0.2)
    S.anchor('lower', dx - 70, dyb + 14)

    # tower on the left edge
    S.fig('tower with a flag', 'scenery')
    tb = gy(95)
    out.poly([(45, tb - 330), (150, tb - 335), (155, tb + 2), (40, tb)])
    out.path([(30, tb - 330), (32, tb - 365), (58, tb - 366), (59, tb - 340), (85, tb - 342), (86, tb - 368), (112, tb - 368), (112, tb - 342), (138, tb - 343), (140, tb - 370), (166, tb - 368), (165, tb - 332)], smooth=False)
    out.poly([(80, tb - 70), (82, tb - 120), (100, tb - 138), (118, tb - 118), (118, tb - 70)], round_=True)
    out.poly([(82, tb - 250), (115, tb - 252), (114, tb - 210), (83, tb - 208)])
    S.tool('pencil', '#9a9aa2', 4, a=0.25).fill([(48, tb - 326), (148, tb - 330), (152, tb - 4), (44, tb - 4)], angle=0.5, over=4)
    out.line(98, tb - 368, 100, tb - 450, wob=0.3)
    red.fill([(102, tb - 450), (160, tb - 435), (103, tb - 415)], over=3, solid=True)

    # sun in the corner with rays
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='sun in the corner with rays'))
    sun(S.tool('pencil', '#e6a514', 4, a=0.75, twice=0.4), 1320, 95, 75, rays=10, fill=yel)

    # textures: hill, sky patches around the figures
    S.texture()
    brown.path([(0, gy(0))] + [(x, gy(x)) for x in range(60, 1415, 90)] + [(1414, gy(1414))], pressure=1.1)
    green.fill([(0, gy(0) + 10)] + [(x, gy(x) + 12) for x in range(100, 1415, 100)] + [(1414, 1000), (0, 1000)], angle=0.9, over=6, reach=170)
    sky = [
        [(165, 60), (240, 50), (232, 330), (222, 560), (170, 600)],
        [(385, 40), (470, 60), (478, 430), (400, 470), (378, 300)],
        [(640, 50), (735, 70), (722, 520), (655, 500), (648, 260)],
        [(840, 60), (930, 50), (905, 300), (860, 560), (845, 330)],
        [(240, 30), (1180, 40), (1170, 130), (250, 135)],
        [(960, 140), (1230, 150), (1215, 380), (1080, 330), (965, 300)],
    ]
    for p in sky:
        blue.fill(p, angle=S.rng.uniform(-0.25, 0.25), over=12, round_=True, pressure=S.rng.uniform(0.8, 1.1), reach=150)
    S.bgseeds += [('sky scribble between the knights', 430, 250), ('sky scribble top', 700, 85), ('hill line', 440, gy(440)), ('hill line under the dragon', 1000, gy(1000))]
    spec = dict(size=(1160, 1680), up='right', full=True, fit=1.03, rot=-1.2, table='pine', light_angle=200, gradient=0.22, wave=0.5,
                shadows=[(0.1, 0.95, 0.5, 0.2, 20, 0.16)], wb='#fff6ea', exposure=0.92, noise=0.012)
    meta = dict(
        age='about 6', media='coloured pencil',
        profile=['sideways (up is the photo\'s right side)', 'figures touch a sky scribble', 'figures stand on a hill line', 'white-inside figures', 'light source: sun'],
        photo="sideways (the drawing's up is the photo's right side); the sheet fills the frame; a soft arm shadow at the bottom left.",
        actors="**Actors (4):** three knights with helmet, sword and shield standing on the hill line, tallest to smallest, and the green dragon breathing fire.",
        background="**Background elements:** the grey tower with its flag, the sun with rays; the hill line with the green scribble below and the blue sky scribble are textures, not items.",
        hard="the blue sky scribble touches the knights' outlines and their swords; the knights are white inside, so their inside and the paper must not merge with the sky; the hill line runs under every foot; the dragon's flames reach towards the small knight.",
        ideal="each knight is one clean cut-out with helmet plume, sword and shield, without sky scribble; the dragon with its tail, wing and flames is one figure; the actor-free backdrop keeps sky, hill and tower without knight-shaped smears.",
        acceptable="sky scribble fragments stuck to an outline or a sword, removable with one \"refine edge\" or a brush stroke; the flames cut off the dragon.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def dog_on_a_rug_sideways(seed=22):
    S = Sheet(True, seed, paper='#f3f2ee')
    g = S.tool('graphite', '#63636a', 4.2, a=0.46, twice=0.4)
    gl = S.tool('graphite', '#707078', 4.5, a=0.26)
    red = S.tool('pencil', '#d0483e', 3.5, a=0.5)
    S.fig('dog', 'actor', mouth=True, note='a small curved mouth under the nose')
    g.oval(720, 500, 200, 92, over=0.08, lumpy=0.06, n=11)
    g.oval(500, 385, 82, 76, over=0.1)
    g.oval(432, 425, 48, 33, over=0.12, n=7)
    g.dot(392, 415, 7)
    g.path([(405, 438), (425, 450), (447, 441)], wob=0.3)
    g.dot(480, 365, 4.5)
    g.dot(522, 358, 4.5)
    g.oval(455, 330, 26, 55, rot=0.5, n=7, over=0.05)   # floppy ears
    g.oval(566, 345, 27, 58, rot=-0.35, n=7, over=0.05)
    gl.fill(circle_pts(455, 330, 22, 48, 10), over=3, solid=False)
    for lx, sh in ((575, -6), (640, 4), (800, -4), (865, 6)):
        g.line(lx - 13, 575, lx - 15 + sh, 662, wob=0.6)
        g.line(lx + 13, 578, lx + 12 + sh, 660, wob=0.6)
        g.oval(lx + sh - 6, 668, 24, 11, n=6, over=0.1)
    g.path([(912, 470), (960, 440), (985, 390), (970, 345), (945, 355), (958, 380)])
    for (sx, sy, sr) in ((690, 470, 30), (790, 520, 24), (640, 530, 18)):
        g.oval(sx, sy, sr, sr * 0.8, n=6, solid=False)
        gl.fill(circle_pts(sx, sy, sr * 0.85, sr * 0.7, 9), over=2, solid=False)
    red.path([(545, 430), (560, 452), (585, 462)], wob=0.4)
    red.oval(566, 470, 8, 8, n=5, solid=False)
    S.anchor('head', 500, 320)
    S.anchor('middle', 720, 500)
    S.anchor('lower', 634, 668)
    S.fig('ball', 'prop')
    g.oval(1215, 640, 46, 44)
    g.path([(1175, 625), (1215, 648), (1257, 628)], wob=0.4)
    gl.fill([(1178, 632), (1215, 654), (1254, 634), (1245, 668), (1215, 682), (1185, 668)], over=2, solid=False)
    S.fig('bone', 'prop')
    bx, by = 235, 330
    g.path([(bx - 60, by - 8), (bx - 78, by - 24), (bx - 92, by - 8), (bx - 80, by + 2), (bx - 92, by + 14), (bx - 76, by + 28), (bx - 60, by + 12),
            (bx + 60, by + 10), (bx + 76, by + 28), (bx + 92, by + 12), (bx + 80, by + 2), (bx + 92, by - 10), (bx + 76, by - 24), (bx + 60, by - 8), (bx - 56, by - 9)], solid=True)
    S.fig('bowl', 'prop')
    g.poly([(1040, 820), (1190, 818), (1165, 880), (1065, 882)])
    g.oval(1115, 820, 76, 12, n=8, solid=False)
    for i in range(4):
        g.oval(1085 + i * 20 + S.rng.normal() * 3, 812 - (i % 2) * 7, 8, 7, n=5)
    S.texture()
    S.bgseeds = [('rug scribble', 420, 700)]
    gl.fill([(330, 650), (1010, 640), (1040, 735), (300, 745)], angle=0.08, over=10, reach=200, pressure=0.9, w=9)
    gl.fill([(330, 650), (1010, 640), (1040, 735), (300, 745)], angle=-0.5, over=8, reach=150, pressure=0.6, w=9)
    for x in range(310, 1040, 34):
        g.line(x, 742, x - 6 + S.rng.normal() * 3, 772, wob=0.3, pressure=0.6)
    spec = dict(size=(1280, 1680), up='left', full=True, fit=1.05, rot=1.8, table='white', light_angle=40, gradient=0.42, wave=0.7, wave_scale=420,
                shadows=[(0.85, 0.12, 0.45, 0.22, -30, 0.15), (0.2, 0.9, 0.3, 0.2, 10, 0.08)], wb='#f6f3ee', exposure=0.9, noise=0.014, smudge=0.6, warm=0.05)
    meta = dict(
        age='about 5', media='graphite pencil, a little red coloured pencil',
        profile=["sideways (up is the photo's left side)", 'light, low-contrast graphite', 'the figure stands on a grey pencil ground', 'uneven light, soft shadows'],
        photo="sideways (the drawing's up is the photo's left side); the sheet fills the frame; a strong light gradient and two soft shadows on the paper.",
        actors="**Actor (1):** the dog (floppy ears, spots, curled tail, red collar).",
        background="**Background element:** the grey pencil rug with its fringe (a texture, not an item). **Props:** the ball, the bone, the food bowl.",
        hard="all four paws stand in the grey rug scribble; the graphite is light and low in contrast; the light falls off across the sheet, so one threshold does not fit both ends; the ears and spots are shaded in the same grey as the rug.",
        ideal="the dog is one figure with ears, tail, paws and collar, without the rug; ball, bone and bowl are three small elements; the rug stays in the backdrop.",
        acceptable="the paws lose a few pixels at the rug or carry a strip of it, fixed with one \"refine edge\"; the bowl's kibble dropped as specks.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def painted_elephant_with_balloons(seed=33):
    S = Sheet(False, seed, paper='#f4f1e8', tooth=1.2)
    P = lambda c, w=30, **kw: S.tool('paint', c, w, **kw)
    grey, ear, red, yel, brown, green, black, blue = P('#7f93b0'), P('#a9b6cf', 26, load=0.7), P('#d8362b'), P('#f0bf1d'), P('#7a4a26', 24), P('#3f9c46', 22), P('#232326', 7), P('#2c63c7', 24)
    bal = S.fig('red balloon', 'prop')
    red.fill(lumpy(circle_pts(850, 300, 92, 112), S.rng), angle=1.1)
    red.path([(850, 410), (842, 428), (862, 428), (852, 412)], w=10)
    S.fig('yellow balloon', 'prop')
    yel.fill(lumpy(circle_pts(190, 330, 80, 98), S.rng), angle=0.4)
    black.path([(192, 428), (180, 520), (205, 600), (185, 690)], w=5)
    S.fig('blue balloon', 'prop')
    blue.fill(lumpy(circle_pts(420, 215, 70, 86), S.rng), angle=-0.6)
    black.path([(420, 300), (432, 380), (415, 450)], w=5)
    gr = S.fig('brown ground', 'scenery')
    brown.path([(60, 1168), (300, 1150), (620, 1166), (940, 1150)], w=26)
    brown.path([(120, 1190), (480, 1182), (900, 1180)], w=20)
    bush = S.fig('green bush', 'scenery')
    for (x, y, a) in ((120, 1080, -1.2), (165, 1040, -1.5), (215, 1075, -1.9), (150, 1110, -1.4), (95, 1030, -1.0), (190, 1000, -1.6)):
        green.path([(x, y + 50), (x + 30 * math.cos(a), y + 30 * math.sin(a)), (x + 70 * math.cos(a), y + 60 * math.sin(a))], w=24)
    el = S.fig('elephant', 'actor', mouth=True, note='a red painted smile under the trunk')
    grey.fill(lumpy(circle_pts(470, 830, 265, 185), S.rng, 0.05), angle=0.15)
    for lx in (270, 375, 560, 665):
        grey.path([(lx, 950), (lx + 4, 1050), (lx - 3, 1150)], w=58)
    grey.fill(lumpy(circle_pts(705, 640, 128, 120), S.rng), angle=-0.5)
    # the ear: loose strokes with paper between them
    for i in range(6):
        a = 2.2 + i * 0.42
        ear.path([(585, 630), (585 + 90 * math.cos(a), 630 + 100 * math.sin(a)), (585 + 165 * math.cos(a), 630 + 175 * math.sin(a))], w=22)
    grey.path([(800, 660), (870, 640), (905, 560), (890, 470), (860, 420)], w=44)   # trunk up to the balloon
    grey.path([(230, 770), (175, 800), (150, 870)], w=12)
    black.dot(735, 605, 9)
    black.dot(736, 607, 7)
    red.path([(745, 705), (775, 722), (805, 708)], w=9)
    S.anchor('head', 705, 600)
    S.anchor('middle', 470, 830)
    S.anchor('lower', 375, 1140)
    S.anchor('seed', 470, 830)
    black.path([(852, 428), (860, 470)], w=5)
    bal.cut = el.mask()
    gr.cut = el.mask()
    yel2 = P('#f4c70f', 26)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='painted yellow sun with short rays'))
    yel2.fill(lumpy(circle_pts(700, 130, 62, 60), S.rng), over=3)
    for i in range(7):
        a = i * 0.9 + 0.2
        yel2.path([(700 + 85 * math.cos(a), 130 + 85 * math.sin(a)), (700 + 135 * math.cos(a), 130 + 135 * math.sin(a))], w=14)
    S.fig('bird', 'prop')
    black.path([(90, 150), (120, 120), (150, 150), (182, 118), (212, 152)], w=7)
    spec = dict(size=(1190, 1290), up='top', full=False, fit=1.07, dx=0.035, dy=-0.03, rot=-2.2, table='wood', light_angle=235, gradient=0.2, crumple=1.0, crumple_cells=45, wave=0.6,
                curl=('bl', 150, 120), lift=7, wb='#fff3e2', exposure=0.9, noise=0.013, persp=0.01)
    meta = dict(
        age='about 5', media='poster paint',
        profile=['painted figure with filled areas, no outlines', 'wrinkled sheet with a curled corner', 'table visible: paper-crop case', 'light source: sun', 'a prop overlaps the figure'],
        photo="upright; wrinkled sheet with a curled bottom-left corner, wooden table visible on the left and at the bottom, the sheet's top and right edges leave the frame: a paper-crop case.",
        actors="**Actor (1):** the painted grey-blue elephant with its ear, raised trunk, four legs and tail.",
        background="**Background elements:** the brown ground strokes, the green bush, the sun with short rays; **props or decoration:** three balloons (red, yellow, blue) with strings, the black bird.",
        hard="paint without outlines (the ear is loose brush strokes with white gaps); the trunk overlaps the red balloon; the back leg touches the bush; the feet stand in the ground strokes; dry-brush streaks let paper show inside the body.",
        ideal="the elephant with ear, trunk and tail as one figure, without the balloon, bush or ground; the white gaps inside the ear filled (part of the elephant); the red balloon separate from the trunk.",
        acceptable="the trunk–balloon edge needs one cut line or \"refine edge\"; the feet may lose a few pixels at the ground; the balloon strings are dropped.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def pencil_robots_sideways(seed=44):
    S = Sheet(True, seed, paper='#f5f4f0')
    g = S.tool('graphite', '#5e5e66', 3.8, a=0.42, twice=0.35)
    gy = 800
    S.fig('big robot', 'actor', mouth=True, note='a grid mouth with teeth')
    x = 250
    g.poly([(x - 75, 215), (x + 80, 210), (x + 78, 345), (x - 72, 350)])
    face(g, x, 275, 75, mouth='teeth', eyes='ring')
    g.line(x, 212, x + 6, 150, wob=0.3)
    g.oval(x + 7, 138, 12, 12, n=5)
    g.poly([(x - 100, 362), (x + 105, 358), (x + 110, 610), (x - 104, 614)], open_=True)
    for i, (bx, by) in enumerate(((x - 50, 420), (x, 418), (x + 50, 422))):
        g.oval(bx, by, 15, 15, n=6, solid=False)
    g.poly([(x - 60, 480), (x + 62, 478), (x + 60, 560), (x - 62, 562)], solid=False)
    g.line(x - 40, 545, x + 30, 495, wob=0.3)
    g.zig(x - 102, 400, x - 190, 470, 16, 9)
    g.path([(x - 205, 455), (x - 188, 468), (x - 196, 495), (x - 215, 492)], wob=0.4)
    g.zig(x + 108, 400, x + 215, 455, 16, 10)   # this arm reaches the next robot
    g.path([(x + 232, 440), (x + 214, 452), (x + 220, 478), (x + 240, 480)], wob=0.4)
    for sgn in (-1, 1):
        g.poly([(x + sgn * 55 - 24, 616), (x + sgn * 55 + 24, 614), (x + sgn * 55 + 26, 740), (x + sgn * 55 - 26, 742)], open_=sgn > 0)
        g.oval(x + sgn * 55, 770, 30, 30, over=-0.06)
        g.dot(x + sgn * 55, 770, 4)
    S.anchor('head', x, 212)
    S.anchor('middle', x + 60, 520)
    S.anchor('lower', x - 55, 800)
    S.fig('round robot', 'actor', mouth=True, note='a straight line mouth')
    x = 560
    g.oval(x, 370, 62, 58, over=-0.07)
    face(g, x, 372, 58, mouth='line', eyes='ring')
    for sgn in (-1, 1):
        g.line(x + sgn * 25, 318, x + sgn * 48, 262, wob=0.3)
        g.dot(x + sgn * 50, 258, 6)
    g.poly([(x - 48, 432), (x + 50, 430), (x + 88, 650), (x - 84, 654)])
    g.spiral(x, 540, 44, 2.6)
    g.line(x - 60, 480, x - 120, 520, bend=0.15)   # arm crosses the big robot's claw
    hand(g, x - 120, 520, 2.6, 3, 20)
    g.line(x + 62, 480, x + 150, 430, bend=-0.1)
    hand(g, x + 150, 430, -0.5, 3, 20)
    for sgn in (-1, 1):
        g.line(x + sgn * 38, 654, x + sgn * 44, 775)
        g.oval(x + sgn * 52, 786, 30, 13, n=6)
    S.anchor('middle', x + 20, 540)
    S.fig('alien', 'actor', mouth=True, note='a wide smile')
    x = 835
    g.oval(x, 420, 98, 76, over=0.1, lumpy=0.06, n=11)
    for ex in (-48, 0, 48):
        g.oval(x + ex, 400 - abs(ex) * 0.15, 15, 19, n=6, solid=False)
        g.dot(x + ex + 2, 404 - abs(ex) * 0.15, 5)
    g.path([(x - 50, 448), (x - 20, 472), (x + 22, 472), (x + 52, 446)], wob=0.4)
    for sgn in (-1, 1):
        g.path([(x + sgn * 40, 350), (x + sgn * 62, 300), (x + sgn * 52, 262)])
        g.oval(x + sgn * 52, 252, 10, 10, n=5)
    g.oval(x, 575, 50, 82, over=-0.05)
    for i in range(4):
        lx = x - 42 + i * 28
        g.path([(lx, 650), (lx - 10, 700), (lx + 9, 745), (lx - 6, 795)])
    g.path([(x - 48, 545), (x - 105, 575), (x - 128, 548), (x - 118, 600)])
    g.path([(x + 48, 545), (x + 100, 520), (x + 130, 545)])
    S.anchor('middle', x + 30, 620)
    S.fig('robot dog', 'actor', mouth=False, note='two eyes and an ear, no mouth drawn')
    x = 1050
    g.poly([(x - 70, 660), (x + 60, 656), (x + 62, 730), (x - 68, 734)])
    g.poly([(x + 45, 590), (x + 120, 588), (x + 122, 652), (x + 48, 654)])
    g.dot(x + 72, 615, 4)
    g.dot(x + 100, 613, 4)
    g.path([(x + 55, 590), (x + 50, 556), (x + 72, 588)], smooth=False)
    g.zig(x - 70, 680, x - 120, 630, 8, 6)
    for lx in (x - 50, x - 22, x + 20, x + 46):
        g.line(lx, 732, lx - 2, 792, wob=0.4)
    S.anchor('head', x + 85, 590)
    S.anchor('middle', x, 660)
    S.fig('rocket', 'scenery')
    x = 1280
    g.poly([(x - 48, 330), (x + 50, 328), (x + 52, 640), (x - 50, 642)])
    g.path([(x - 50, 332), (x, 205), (x + 52, 330)], smooth=False)
    g.oval(x, 420, 26, 26, solid=False)
    g.oval(x, 500, 18, 18, solid=False)
    g.path([(x - 50, 560), (x - 105, 660), (x - 50, 640)], smooth=False, solid=True)
    g.path([(x + 52, 560), (x + 104, 662), (x + 52, 640)], smooth=False, solid=True)
    g.zig(x - 40, 650, x + 40, 652, 55, 9)
    S.fig('planet with a ring', 'scenery')
    g.oval(620, 130, 62, 60)
    g.oval(620, 132, 110, 22, rot=-0.25, solid=False, over=0.05)
    S.fig('star left', 'prop', light=dict(kind='star', shining=False, name='pencil star, top left'))
    star(g, 120, 110, 48)
    S.fig('star middle', 'prop', light=dict(kind='star', shining=False, name='pencil star by the alien'))
    star(g, 960, 150, 40)
    S.fig('star right', 'prop', light=dict(kind='star', shining=False, name='small pencil star by the rocket'))
    star(g, 1120, 300, 30)
    S.fig('flag', 'prop')
    g.line(430, 800, 428, 690, wob=0.3)
    g.path([(428, 690), (470, 705), (430, 722)], smooth=False, solid=True)
    S.texture()
    S.bgseeds = []
    g.path([(20, gy + 6), (300, gy - 4), (700, gy + 8), (1100, gy - 6), (1400, gy + 4)], pressure=0.9)   # the ground line runs through every foot
    g.path([(880, 250), (700, 330), (625, 365)], wob=0.5, pressure=0.7)   # a ray from the alien's antenna across the round robot
    for cx_, cy_, r_ in ((180, 900, 40), (640, 910, 55), (1180, 905, 46)):
        g.oval(cx_, cy_, r_, r_ * 0.45, solid=False, over=-0.05)
    spec = dict(size=(1150, 1290), up='right', full=False, fit=1.09, dx=0.045, dy=-0.03, rot=2.5, table='darkwood', light_angle=160, gradient=0.25, crumple=1.5, crumple_cells=90,
                lift=4, wb='#fbf4e8', exposure=0.88, noise=0.015, smudge=0.7, persp=0.012)
    meta = dict(
        age='about 7', media='graphite pencil, outlines only',
        profile=["sideways (up is the photo's right side)", 'thin crossing pencil lines', 'open outlines', 'several figures close together', 'crumpled sheet, table at two edges, one paper corner outside the photo', 'optional lights: stars'],
        photo="sideways (the drawing's up is the photo's right side); crumpled sheet, dark wooden table visible at the left and bottom, the sheet's top-right corner lies outside the photo: the crop must handle a partly cut-off sheet.",
        actors="**Actors (4):** the big robot with spring arms and wheels, the round robot with a spiral on its belly, the alien with three eyes and tentacle legs, the small robot dog.",
        background="**Props or background elements:** the rocket, the planet with a ring, three stars, the small flag; the ground line, the antenna ray and the craters are textures.",
        hard="pencil outlines only, no fill (holes must be filled to get solid figures); several outlines stay open (the big robot's body and one leg, the round robot's head, the alien's body); the big robot's spring arm crosses the round robot's hand; the ground line runs through every foot and the antenna ray crosses the round robot's antenna; crumpling creates grey shading.",
        ideal="each robot, the alien and the robot dog as one solid figure; gaps in the outlines bridged; the rocket, planet, stars and flag separate.",
        acceptable="the two robots come out as one candidate and need one cut line where the arms cross; an open outline needs one lasso or brush fix; stars dropped as specks.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def sea_animals_in_tanks(seed=55):
    S = Sheet(True, seed, paper='#f8f7f3')
    k = S.tool('felt', '#26262b', 6)
    tank = S.tool('felt', '#2b5fb8', 8)
    wat = S.tool('pencil', '#6db4e6', 4.5, a=0.26)
    sand = S.tool('pencil', '#e2b23a', 4.5, a=0.4)
    R = S.rng
    big = S.fig('big tank', 'scenery')
    tank.poly([(50, 335), (900, 325), (912, 925), (42, 935)], solid=False)
    small = S.fig('small tank', 'scenery')
    tank.poly([(990, 480), (1365, 472), (1372, 900), (984, 905)], solid=False)
    S.fig('lamp over the tank', 'scenery', light=dict(kind='lamp', shining=True, name='lamp over the big tank with yellow rays'))
    k.line(470, 20, 472, 110, wob=0.3)
    k.path([(400, 190), (425, 115), (520, 112), (548, 188), (400, 190)], smooth=False, solid=True)
    S.tool('felt', '#f2c21a', 7).rays(474, 200, 22, 95, 6, 0.35, 2.8)
    S.tool('felt', '#f2c21a', 8).fill(circle_pts(474, 205, 26, 22), solid=True, sp=6)

    S.fig('octopus', 'actor', mouth=True, note='a smile')
    of = S.tool('felt', '#e2552c', 9)
    ox, oy = 215, 560
    S.tool('felt', '#f08a4b', 10, a=0.7).fill(circle_pts(ox, oy, 100, 86), angle=0.3, sp=9, over=3)
    of.oval(ox, oy, 108, 92, n=10)
    face(k, ox, oy - 5, 80, mouth='smile', eyes='ring')
    for i in range(7):
        lx = ox - 96 + i * 32
        ex = lx + (i - 3) * 12
        of.path([(lx, oy + 80), (lx + 12, oy + 135), (ex - 12, oy + 190), (ex + 10, oy + 245), (ex, oy + 290 + R.normal() * 12)])
    S.anchor('lower', ox - 96 - 36, oy + 285)
    S.anchor('middle', ox + 60, oy + 60)

    S.fig('striped fish', 'actor', mouth=True, note='a small open mouth at the front')
    fx, fy = 560, 500
    body = [(fx - 110, fy), (fx - 50, fy - 62), (fx + 40, fy - 58), (fx + 105, fy), (fx + 40, fy + 60), (fx - 50, fy + 58)]
    S.tool('pencil', '#f2c230', 4.5, a=0.5).fill(body, round_=True, over=6)
    k.path(body + [body[0]], solid=True)
    k.path([(fx + 100, fy), (fx + 175, fy - 60), (fx + 165, fy + 62), (fx + 102, fy + 4)], smooth=False, solid=True)
    for sx in (-30, 10, 50):
        S.tool('felt', '#e2552c', 7).line(fx + sx, fy - 52, fx + sx + 6, fy + 52, bend=0.1)
    k.dot(fx - 68, fy - 14, 6)
    k.oval(fx - 106, fy + 8, 9, 7, n=5, solid=False)
    k.path([(fx - 20, fy - 60), (fx + 5, fy - 100), (fx + 40, fy - 58)], smooth=False)
    S.anchor('head', fx - 70, fy - 40)
    S.anchor('lower', fx - 10, fy + 60)

    S.fig('sea plant', 'scenery')
    gp = S.tool('felt', '#2f9a48', 8)
    for i, bx in enumerate((650, 680, 710)):
        gp.path([(bx, 925), (bx - 18, 840), (bx + 14, 760), (bx - 12, 680), (bx + 6, 600 - i * 25)])

    # the rock first, then the starfish that looks out over it
    S.fig('rock', 'prop')
    rock = [(380, 925), (395, 815), (470, 770), (555, 800), (585, 925)]
    S.tool('pencil', '#8d8f98', 5, a=0.42).fill(rock, round_=True, over=5, angle=0.7)
    k.path([(375, 928), (395, 815), (470, 770), (555, 800), (588, 928)])
    S.fig('starfish', 'actor', mouth=True, note='a smile')
    so = S.tool('felt', '#e8842a', 8)
    sx_, sy_ = 475, 720
    pts = []
    for i in range(7):
        a = math.pi + i * math.pi / 6 * 1.0
        rr = 88 if i % 2 == 0 else 38
        pts.append((sx_ + rr * math.cos(a) * 1.15, sy_ + 55 + rr * math.sin(a)))
    so.path(pts, smooth=False)
    S.tool('pencil', '#f2a654', 4.5, a=0.45).fill(pts, over=4)
    face(k, sx_, sy_ + 14, 34, mouth='smile')
    S.anchor('lower', sx_ - 95, sy_ + 55)

    S.fig('crab', 'actor', mouth=True, note='a wide smile')
    cx_, cy_ = 770, 800
    cr = S.tool('crayon', '#d8372c', 9, a=0.62)
    cr.fill(circle_pts(cx_, cy_, 78, 50), over=5, sp=8, w=11)
    k.oval(cx_, cy_, 84, 55, n=9)
    for sgn in (-1, 1):
        k.line(cx_ + sgn * 30, cy_ - 50, cx_ + sgn * 38, cy_ - 95, wob=0.3)
        k.oval(cx_ + sgn * 39, cy_ - 106, 12, 12, n=5)
        k.dot(cx_ + sgn * 39, cy_ - 105, 5)
        for j in range(3):
            k.path([(cx_ + sgn * (60 + j * 8), cy_ + 30 + j * 8), (cx_ + sgn * (105 + j * 4), cy_ + 55 + j * 12), (cx_ + sgn * (100 + j * 6), cy_ + 92 + j * 8)], smooth=False)
        k.path([(cx_ + sgn * 78, cy_ - 20), (cx_ + sgn * 118, cy_ - 65)], wob=0.4)
        k.oval(cx_ + sgn * 132, cy_ - 88, 26, 22, over=-0.14, start=(0.6 if sgn > 0 else 2.6), n=7)   # claws, the right one on the tank wall
    k.path([(cx_ - 34, cy_ + 8), (cx_, cy_ + 28), (cx_ + 34, cy_ + 6)], wob=0.4)
    S.anchor('head', cx_ - 39, cy_ - 116)
    S.anchor('middle', cx_ + 50, cy_ + 20)
    S.anchor('lower', cx_ - 100, cy_ + 100)

    S.fig('blue fish', 'actor', mouth=False, note='an eye only, no mouth drawn')
    for nm, fx, fy, col, flip in (('b', 1070, 600, '#3b6fd0', 1), ('g', 1290, 740, '#3aa152', -1)):
        if nm == 'g':
            S.fig('green fish', 'actor', mouth=True, note='a short smile line')
        fo = S.tool('felt', col, 7)
        bd = [(fx - 55 * flip, fy), (fx, fy - 32), (fx + 48 * flip, fy), (fx, fy + 32)]
        fo.path(bd + [bd[0]], solid=True)
        fo.path([(fx + 46 * flip, fy), (fx + 85 * flip, fy - 30), (fx + 82 * flip, fy + 30), (fx + 48 * flip, fy + 2)], smooth=False, solid=True)
        S.tool('pencil', col, 4.5, a=0.35).fill(bd, round_=True, over=4)
        k.dot(fx - 28 * flip, fy - 8, 5)
        if nm == 'g':
            k.line(fx - 46 * flip, fy + 8, fx - 26 * flip, fy + 14, wob=0.2)
    S.fig('castle', 'prop')
    kx, ky = 1180, 895
    k.path([(kx - 55, ky), (kx - 55, ky - 120), (kx - 35, ky - 120), (kx - 35, ky - 98), (kx - 12, ky - 98), (kx - 12, ky - 122), (kx + 12, ky - 122), (kx + 12, ky - 98), (kx + 35, ky - 98),
            (kx + 35, ky - 120), (kx + 55, ky - 120), (kx + 55, ky)], smooth=False, solid=True)
    k.poly([(kx - 16, ky), (kx - 16, ky - 45), (kx, ky - 60), (kx + 16, ky - 45), (kx + 16, ky)], round_=True, solid=False)
    S.tool('pencil', '#b08fd8', 4.5, a=0.4).fill([(kx - 52, ky - 4), (kx - 52, ky - 96), (kx + 52, ky - 96), (kx + 52, ky - 4)], over=4, solid=False)

    S.texture()
    S.bgseeds = [('water scribble in the big tank', 640, 400), ('sand scribble', 600, 905), ('big tank wall by the octopus', 46, 640), ('big tank wall by the crab', 908, 700), ('water scribble in the small tank', 1180, 560)]
    for p in ([(70, 350), (880, 345), (885, 440), (70, 450)], [(330, 460), (440, 455), (450, 660), (335, 640)], [(690, 440), (890, 445), (890, 690), (700, 690)], [(70, 880), (300, 760), (310, 900)],
              [(1005, 495), (1350, 490), (1350, 560), (1005, 560)], [(1120, 620), (1250, 600), (1240, 700), (1130, 720)]):
        wat.fill(p, angle=R.uniform(-0.2, 0.2), over=10, reach=170, round_=True)
    sand.fill([(55, 895), (320, 890), (322, 925), (55, 928)], angle=0.1, over=6)
    sand.fill([(545, 885), (900, 880), (902, 925), (545, 928)], angle=0.1, over=6)
    sand.fill([(1000, 870), (1120, 868), (1120, 898), (1000, 898)], angle=0.1, over=5)
    sand.fill([(1240, 870), (1360, 868), (1360, 898), (1240, 898)], angle=0.1, over=5)
    bub = S.tool('felt', '#2b5fb8', 5)
    for (bx, by, br) in ((500, 390), (530, 420), (870, 560), (1040, 520), (1320, 640), (120, 420)) and ((500, 390, 10), (532, 425, 7), (120, 420, 9), (1325, 640, 8), (1045, 700, 7)):
        bub.oval(bx, by, br, br, n=5, solid=False)
    spec = dict(size=(1220, 910), up='top', full=False, fit=1.035, dy=0.035, dx=0.0, rot=0.8, table='pine', light_angle=250, gradient=0.16, wave=0.9, wave_scale=260,
                lift=5, wb='#fff7ee', exposure=0.93, noise=0.011)
    meta = dict(
        age='about 6', media='felt-tip pens with coloured pencil and wax crayon fills',
        profile=['many figures in separate areas (two tanks)', 'outlines of the areas touch or pass behind figures', 'a figure partly hidden by a prop', 'actors on scribbled ground', 'light source: lamp'],
        photo="upright (landscape); the table shows along the top edge; paper slightly wavy.",
        actors="**Actors (6):** the octopus, the striped fish, the starfish behind the rock and the crab in the big tank; the blue fish and the green fish in the small one.",
        background="**Props:** the rock the starfish looks over (or background element), the small castle between the two fish. **Background elements:** both tanks (blue rectangles), the sea plant, the lamp over the tank; the water and sand scribbles and the bubbles are textures.",
        hard="the big tank's line passes behind the octopus's arms and touches the crab's claw; the starfish is partly hidden by the rock (the cut-out stops at the rock's edge); the crab and the octopus's arms stand in the sand scribble; the sea plant touches the striped fish's tail; small fish close to the castle.",
        ideal="six separate animals without tank lines; the rock separate from the starfish; the tanks as background elements; the actor-free backdrop keeps both tanks intact.",
        acceptable="a piece of the tank line attached to the octopus or the crab, removed with a brush; the starfish and the rock as one candidate split with one cut line.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def boy_in_the_kitchen(seed=66):
    S = Sheet(False, seed, paper='#f7f6f1')
    R = S.rng
    k = S.tool('felt', '#2a2a2f', 5)
    pc = lambda c, a=0.42: S.tool('pencil', c, 4.5, a=a)
    fl = 1185
    S.fig('boy', 'actor', mouth=True, note='an open mouth')
    x, hy, r = 560, 760, 62
    k.oval(x, hy, r, r * 1.04)
    for i in range(7):
        a = -2.7 + i * 0.38
        k.line(x + r * 0.9 * math.cos(a), hy + r * 0.9 * math.sin(a), x + r * 1.45 * math.cos(a), hy + r * 1.45 * math.sin(a), wob=0.3)
    face(k, x, hy + 4, r * 0.85, mouth='open', nose=True)
    shirt = [(x - 62, hy + r + 4), (x + 60, hy + r + 2), (x + 66, hy + r + 150), (x - 66, hy + r + 152)]
    pc('#3aa152', 0.5).fill(shirt, over=6)
    k.poly(shirt)
    for sgn in (-1, 1):
        lg = [(x + sgn * 8, hy + r + 152), (x + sgn * 62, hy + r + 152), (x + sgn * 58, fl - 12), (x + sgn * 14, fl - 12)]
        pc('#3566c4', 0.5).fill(lg, over=5)
        k.poly(lg)
        k.oval(x + sgn * 44, fl - 4, 34, 13, n=6)
    k.line(x - 62, hy + r + 30, x - 150, hy + r + 85, bend=0.1)
    hand(k, x - 150, hy + r + 85, 2.6, 4, 16)
    k.line(x + 60, hy + r + 28, x + 128, hy + r - 28, bend=-0.1)
    k.line(x + 128, hy + r - 28, x + 150, hy + r - 120, wob=0.3)      # the wooden spoon he holds up
    k.oval(x + 153, hy + r - 142, 14, 22, n=6)
    S.anchor('lower', x + 44, fl - 2)

    S.fig('cat', 'actor', mouth=True, note='a small w mouth')
    cx_, cy_ = 800, 1120
    og = S.tool('felt', '#e07a25', 6)
    og.oval(cx_, cy_, 52, 40)
    og.oval(cx_ - 50, cy_ - 52, 32, 28)
    og.path([(cx_ - 76, cy_ - 68), (cx_ - 74, cy_ - 104), (cx_ - 54, cy_ - 80)], smooth=False)
    og.path([(cx_ - 44, cy_ - 80), (cx_ - 26, cy_ - 104), (cx_ - 22, cy_ - 66)], smooth=False)
    og.path([(cx_ + 48, cy_ - 10), (cx_ + 92, cy_ - 40), (cx_ + 88, cy_ - 96)])
    for lx in (-30, -8, 18, 38):
        og.line(cx_ + lx, cy_ + 36, cx_ + lx, cy_ + 64, wob=0.3)
    k.dot(cx_ - 62, cy_ - 56, 4)
    k.dot(cx_ - 40, cy_ - 56, 4)
    k.path([(cx_ - 60, cy_ - 42), (cx_ - 54, cy_ - 36), (cx_ - 50, cy_ - 42), (cx_ - 45, cy_ - 36), (cx_ - 40, cy_ - 42)], smooth=False, wob=0.2)
    pc('#f0a04a', 0.4).fill(circle_pts(cx_, cy_, 46, 34), over=4, solid=False)
    S.anchor('head', cx_ - 50, cy_ - 80)
    S.anchor('middle', cx_, cy_ + 38)
    S.anchor('lower', cx_ + 18, cy_ + 62)

    S.fig('ceiling lamp', 'scenery', light=dict(kind='lamp', shining=True, name='ceiling lamp with yellow rays'))
    k.line(470, 8, 472, 95, wob=0.3)
    k.path([(410, 170), (438, 98), (508, 96), (540, 168), (410, 170)], smooth=False, solid=True)
    yf = S.tool('felt', '#f1c40f', 7)
    yf.fill(circle_pts(474, 188, 24, 20), sp=6)
    yf.rays(474, 190, 34, 80, 5, 0.4, 2.75)
    S.fig('window', 'scenery', light=dict(optional=True, name='window with the moon in it'))
    k.poly([(95, 250), (320, 246), (322, 450), (92, 454)])
    k.line(207, 250, 208, 452, wob=0.3)
    k.line(95, 350, 320, 348, wob=0.3)
    pc('#2d3f8f', 0.5).fill([(100, 256), (203, 254), (203, 344), (100, 346)], over=2, solid=False)
    pc('#2d3f8f', 0.5).fill([(214, 354), (316, 352), (316, 446), (214, 448)], over=2, solid=False)
    yf.path([(270, 270), (250, 290), (258, 320), (285, 330), (268, 305), (270, 270)], w=5)
    S.fig('clock', 'scenery')
    k.oval(560, 330, 58, 58)
    k.line(560, 330, 560, 290, wob=0.2)
    k.line(560, 330, 586, 342, wob=0.2)
    for i in range(4):
        a = i * math.pi / 2
        k.dot(560 + 46 * math.cos(a), 330 + 46 * math.sin(a), 4)
    S.fig('shelf with cups', 'scenery')
    k.poly([(700, 250), (950, 246), (952, 440), (698, 444)], solid=True)
    k.line(700, 345, 950, 342, wob=0.3)
    for i, (ux, uy) in enumerate(((740, 315), (810, 313), (885, 314), (770, 412), (860, 410))):
        cp = [(ux - 20, uy - 30), (ux + 20, uy - 30), (ux + 16, uy + 26), (ux - 16, uy + 26)]
        pc(['#d8372c', '#3566c4', '#e2b23a', '#3aa152', '#9a5fc4'][i], 0.5).fill(cp, over=3, solid=False)
        k.poly(cp, solid=False)
        k.oval(ux + 26, uy - 2, 9, 12, n=5, solid=False, over=-0.2, start=-1.4)
    S.fig('fridge', 'scenery')
    k.poly([(45, 610), (205, 606), (208, fl), (42, fl + 2)])
    k.line(45, 800, 206, 796, wob=0.3)
    k.line(180, 680, 181, 760, wob=0.2)
    k.line(180, 840, 182, 960, wob=0.2)
    pc('#9fd0ea', 0.3).fill([(50, 615), (200, 612), (202, fl - 6), (48, fl - 4)], over=3, solid=False, angle=1.2)
    S.fig('table', 'scenery')
    tb = [(235, 985), (455, 980), (458, 1012), (232, 1016)]
    pc('#a0683a', 0.5).fill(tb, over=4)
    k.poly(tb)
    k.line(255, 1016, 250, fl, wob=0.3)
    k.line(438, 1014, 442, fl - 2, wob=0.3)
    S.fig('cake with a candle', 'prop')
    ck = [(290, 920), (400, 918), (402, 980), (288, 982)]
    pc('#e889b6', 0.5).fill(ck, over=4)
    k.poly(ck)
    k.zig(290, 940, 400, 938, 8, 9, smooth=True)
    k.line(345, 918, 346, 868, wob=0.2)
    S.tool('felt', '#f08a1c', 7).oval(346, 848, 9, 16, n=6)
    S.tool('felt', '#f1c40f', 5).rays(346, 846, 20, 38, 5, 3.4, 6.0)
    S.lightboxes = [('candle on the cake with a flame', 'candle', True, (300, 800, 392, 925))]
    S.fig('chair', 'scenery')
    k.path([(690, 940), (692, fl - 100), (790, fl - 104), (792, fl)], smooth=False)
    k.line(692, fl - 100, 690, fl, wob=0.3)
    k.line(690, 990, 700, 988, wob=0.3)
    k.poly([(680, 930), (704, 930), (706, 1090), (682, 1092)], solid=True)
    S.fig('stove with a pot', 'scenery')
    k.poly([(860, 930), (985, 926), (988, fl), (858, fl + 2)])
    k.poly([(880, 1000), (965, 998), (966, 1120), (880, 1122)], solid=False)
    for i in range(3):
        k.oval(885 + i * 36, 960, 9, 9, n=5, solid=False)
    k.poly([(880, 870), (970, 868), (966, 926), (884, 927)])
    k.line(870, 885, 880, 885, wob=0.2)
    k.line(970, 884, 982, 884, wob=0.2)
    pc('#c9c9d2', 0.4).fill([(884, 872), (966, 870), (964, 924), (886, 925)], over=3, solid=False)
    gs = S.tool('pencil', '#8a8a94', 4, a=0.45)
    for sx_ in (900, 930, 955):
        gs.path([(sx_, 860), (sx_ - 10, 830), (sx_ + 9, 800), (sx_ - 6, 770)])
    S.fig('cat bowl', 'prop')
    bw = [(735, 1225), (820, 1223), (808, 1262), (746, 1263)]
    pc('#d8372c', 0.5).fill(bw, over=3)
    k.poly(bw)
    S.texture()
    S.bgseeds = [('floor scribble', 400, 1215), ('table', 345, 998)]
    pc('#e0a25a', 0.36).fill([(20, fl + 2), (980, fl - 4), (985, 1300), (15, 1305)], angle=0.05, over=10, reach=190)
    k.line(20, fl, 985, fl - 4, wob=0.5)
    spec = dict(size=(1284, 1690), up='top', full=True, fit=1.035, rot=-0.9, table='white', light_angle=300, gradient=0.26, wave=0.5, folds=[('h', 0.5, 1.0)],
                shadows=[(0.5, 1.02, 0.5, 0.16, 0, 0.2)], wb='#fff4e4', exposure=0.9, noise=0.013)
    meta = dict(
        age='about 7', media='black felt-tip pen with coloured pencil fills',
        profile=['interior scene with furniture next to a person', 'many background elements, several touching', 'the person stands on a floor scribble', 'light sources: lamp and candle', 'a face with a clear mouth'],
        photo="upright (portrait); the sheet fills the frame; folded once across the middle; the photographer's shadow along the bottom.",
        actors="**Actors (2):** the boy holding up a wooden spoon; the orange cat by the stove (may be an actor or a prop).",
        background="**Background elements:** the ceiling lamp, the window with the moon, the clock, the shelf with cups, the fridge, the table, the chair, the stove with a pot and steam; **props:** the cake with a candle on the table, the cat's bowl; the floor scribble is a texture.",
        hard="many background elements, several touching each other (table and cake, chair and the boy's foot, stove and pot); the boy's hand reaches the cake's candle rays and his feet stand on the floor scribble; the fold runs through the boy's head; the best case for \"actors removed\" and for the backdrop composer.",
        ideal="the boy as one figure (hair spikes and the spoon included, floor scribble excluded); the cat separate from the stove and the chair; the furniture as separate elements; the actor-free backdrop is the empty kitchen without a boy-shaped smear on the floor.",
        acceptable="touching furniture pieces come out as one element (table with cake, stove with pot); the spoon cut off and added with one brush stroke.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def night_camp_with_moon(seed=77):
    S = Sheet(True, seed, paper='#f2f0ea', tooth=1.25)
    R = S.rng
    C = lambda c, w=12, a=0.6: S.tool('crayon', c, w, a=a)
    k, sky, yel, org, red, grn, brn = C('#2b2b30', 8, 0.75), C('#23357e', 16, 0.5), C('#f1c21b', 11, 0.7), C('#ef8a1d', 11, 0.7), C('#d8372c', 11, 0.65), C('#3d9446', 13, 0.55), C('#7a4e2c', 11, 0.65)
    gy = 800
    S.lightboxes = []
    S.fig('girl with a lantern', 'actor', mouth=True, note='a smile')
    x, hy, r = 300, 470, 58
    k.oval(x, hy, r, r)
    face(k, x, hy, r * 0.85, mouth='smile')
    for sgn in (-1, 1):
        brn.path([(x + sgn * r * 0.9, hy - 20), (x + sgn * (r + 22), hy + 40), (x + sgn * (r + 14), hy + 95)], w=9)
    dress = [(x - 26, hy + r), (x + 26, hy + r), (x + 84, gy - 70), (x - 84, gy - 68)]
    red.fill(dress, over=8, w=12)
    k.poly(dress)
    for sgn in (-1, 1):
        k.line(x + sgn * 30, gy - 68, x + sgn * 34, gy - 4, wob=0.4)
        k.line(x + sgn * 34, gy - 4, x + sgn * 60, gy - 2, wob=0.3)
    k.line(x - 34, hy + r + 40, x - 110, hy + r + 60, bend=0.1)
    k.line(x + 34, hy + r + 40, x + 118, hy + r + 20, bend=-0.1)
    lx, ly = x + 128, hy + r + 62
    k.line(x + 118, hy + r + 20, lx, ly - 30, wob=0.2)
    k.poly([(lx - 22, ly - 28), (lx + 22, ly - 30), (lx + 24, ly + 34), (lx - 24, ly + 36)])
    yel.fill([(lx - 18, ly - 24), (lx + 18, ly - 26), (lx + 20, ly + 30), (lx - 20, ly + 32)], over=3, solid=False, w=9)
    yel.rays(lx, ly, 40, 72, 7, w=7)
    S.lightboxes.append(('lantern in the girl\'s hand with rays', 'lamp', True, (lx - 76, ly - 76, lx + 76, ly + 78)))
    S.anchor('lower', x - 34, gy - 4)

    S.fig('boy with a stick', 'actor', mouth=True, note='an open round mouth')
    x, hy, r = 1010, 500, 54
    k.oval(x, hy, r, r)
    face(k, x, hy, r * 0.85, mouth='open')
    k.zig(x - r * 0.8, hy - r * 0.75, x + r * 0.8, hy - r * 0.8, 10, 8)
    body = [(x - 50, hy + r + 2), (x + 50, hy + r), (x + 52, gy - 100), (x - 52, gy - 98)]
    C('#3566c4', 12, 0.6).fill(body, over=7)
    k.poly(body)
    for sgn in (-1, 1):
        k.line(x + sgn * 28, gy - 98, x + sgn * 30, gy - 4, wob=0.4)
        k.line(x + sgn * 30, gy - 4, x + sgn * 30 - 28, gy - 2, wob=0.3)
    k.line(x + 50, hy + r + 30, x + 110, hy + r + 80, bend=-0.1)
    k.line(x - 50, hy + r + 34, x - 112, hy + r + 62, bend=0.1)
    brn.line(x - 100, hy + r + 50, x - 250, hy + r + 150, w=7, wob=0.3)       # the stick over the fire
    k.oval(x - 258, hy + r + 156, 13, 11, n=5)
    S.anchor('lower', x + 30, gy - 4)

    S.fig('fox', 'actor', mouth=False, note='a nose dot and eyes, no mouth drawn')
    fx, fy = 1250, 720
    fb = [(fx - 55, fy + 76), (fx - 40, fy - 10), (fx + 30, fy - 14), (fx + 50, fy + 76)]
    org.fill(fb, round_=True, over=5)
    k.path(fb + [fb[0]], solid=True)
    hd = [(fx - 52, fy - 72), (fx + 44, fy - 76), (fx - 2, fy + 2)]
    org.fill(hd, over=4)
    k.poly(hd)
    k.path([(fx - 50, fy - 72), (fx - 46, fy - 116), (fx - 22, fy - 76)], smooth=False)
    k.path([(fx + 14, fy - 76), (fx + 40, fy - 118), (fx + 44, fy - 76)], smooth=False)
    k.dot(fx - 20, fy - 52, 5)
    k.dot(fx + 14, fy - 54, 5)
    k.dot(fx - 2, fy - 8, 7)
    org.path([(fx + 48, fy + 60), (fx + 105, fy + 40), (fx + 118, fy - 20), (fx + 95, fy - 50)], w=16)
    S.anchor('head', fx - 46, fy - 114)
    S.anchor('middle', fx + 30, fy - 14)
    S.anchor('lower', fx - 55, fy + 76)

    S.fig('campfire', 'scenery', light=dict(kind='fire', shining=True, name='campfire with flames'))
    cx_ = 690
    brn.line(cx_ - 85, gy - 6, cx_ + 80, gy - 40, w=13, wob=0.3)
    brn.line(cx_ - 80, gy - 42, cx_ + 88, gy - 4, w=13, wob=0.3)
    fl = [(cx_ - 60, gy - 40), (cx_ - 75, gy - 120), (cx_ - 35, gy - 90), (cx_ - 15, gy - 190), (cx_ + 20, gy - 110), (cx_ + 50, gy - 160), (cx_ + 62, gy - 40)]
    org.fill(fl, over=6)
    red.path(fl, smooth=False, w=9)
    yel.fill([(cx_ - 30, gy - 44), (cx_ - 12, gy - 120), (cx_ + 28, gy - 46)], over=4, solid=False)
    S.fig('tent', 'scenery')
    tx = 610
    tent = [(tx - 150, 520), (tx, 260), (tx + 150, 520)]
    C('#e2b23a', 13, 0.5).fill(tent, over=8, angle=1.0)
    k.poly(tent)
    k.path([(tx - 30, 520), (tx, 400), (tx + 30, 520)], smooth=False)
    S.fig('moon', 'scenery', light=dict(kind='moon', shining=False, name='yellow crescent moon'))
    mo = [(160, 70), (115, 110), (112, 170), (150, 215), (205, 220), (165, 185), (150, 140), (160, 70)]
    yel.fill(mo, over=4)
    yel.path(mo, w=8)
    for i, (sx_, sy_, sr) in enumerate(((420, 110, 34), (860, 90, 38), (1120, 190, 30), (1300, 80, 34), (700, 150, 26))):
        S.fig(f'star {i + 1}', 'prop', light=dict(kind='star', shining=False, name=f'yellow star {i + 1}'))
        star(yel.__class__(S, 'crayon', yel.col, 8, {'a': 0.75}), sx_, sy_, sr)
    S.texture()
    S.bgseeds = [('night sky scribble between tent and boy', 860, 330), ('night sky scribble by the girl', 150, 420), ('grass scribble', 500, gy + 60)]
    for p in ([(30, 30), (90, 40), (95, 240), (40, 250)], [(230, 40), (380, 30), (395, 190), (240, 380), (225, 200)], [(470, 40), (640, 30), (600, 240), (450, 470), (430, 250)],
              [(660, 200), (820, 150), (800, 500), (770, 520), (740, 380)], [(900, 150), (1080, 240), (1090, 420), (960, 430), (880, 600), (820, 560), (830, 300)],
              [(1150, 250), (1390, 130), (1395, 560), (1300, 600), (1160, 580), (1090, 640), (1100, 470)], [(30, 280), (210, 430), (190, 640), (130, 700), (30, 690)],
              [(440, 540), (560, 545), (590, 610), (540, 720), (430, 700), (400, 640)], [(790, 540), (880, 620), (850, 720), (800, 700)], [(905, 20), (1260, 20), (1250, 60), (910, 55)]):
        sky.fill(p, angle=R.uniform(0.2, 0.7), over=12, reach=220, round_=True, pressure=R.uniform(0.75, 1.1), w=16)
    grn.fill([(10, gy + 2), (1400, gy - 2), (1404, 985), (8, 990)], angle=0.12, over=10, reach=240, w=14)
    spec = dict(size=(1240, 930), up='top', full=False, fit=0.93, rot=-3.0, dx=0.01, dy=0.0, table='darkwood', light_angle=205, gradient=0.2, wave=0.6,
                lift=5, wb='#fff2dd', exposure=0.9, noise=0.016, blur=0.9)
    meta = dict(
        age='about 6', media='wax crayon',
        profile=['light sources: moon, stars, campfire, lantern', 'figures touch a dark sky scribble', 'figures stand on a ground scribble', 'table visible on all sides: paper-crop case', 'faces with clear mouths'],
        photo="upright (landscape), turned a few degrees; dark wooden table visible on all four sides.",
        actors="**Actors (3):** the girl in the red dress holding a lantern, the boy holding a stick over the fire, the sitting fox.",
        background="**Background elements:** the campfire, the yellow tent, the crescent moon; **props or decoration:** five yellow stars; the dark blue night-sky scribble and the green grass scribble are textures.",
        hard="the dark blue sky scribble touches both children's heads and arms and the tent; the boy's stick reaches into the flames; the lantern's rays belong to the girl; everyone stands on the grass scribble; wax crayon lines are broad and broken by the paper's tooth.",
        ideal="each child as one figure (lantern with the girl, stick with the boy) without sky or grass; the fox with its tail; fire, tent, moon and stars as separate elements, each light marked.",
        acceptable="sky scribble fragments on a head, removed with one \"refine edge\"; the stick's tip left in the fire; small stars merged with the sky scribble.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def tadpole_family(seed=88):
    S = Sheet(False, seed, paper='#f8f6f0', tooth=1.2)
    R = S.rng
    C = lambda c, w=13, a=0.62: S.tool('crayon', c, w, a=a, wob=2.2)

    def tad(name, x, y, r, col, mouth, note, hair=None, eyes='ring'):
        S.fig(name, 'actor', mouth=True, note=note)
        p = C(col)
        p.oval(x, y, r, r * R.uniform(0.9, 1.1), over=0.22, lumpy=0.1)
        face(p, x, y, r * 0.8, mouth=mouth, eyes=eyes)
        for sgn in (-1, 1):
            lx = x + sgn * r * R.uniform(0.3, 0.5)
            ln = r * R.uniform(1.5, 2.1)
            p.line(lx, y + r * 0.9, lx + sgn * R.uniform(0, 20), y + r + ln, bend=R.normal() * 0.05)
            p.line(lx + sgn * 2, y + r + ln, lx + sgn * r * 0.5, y + r + ln + 4, wob=0.4)
            ax, ay = x + sgn * r * 1.9, y + R.uniform(-0.3, 0.3) * r
            p.line(x + sgn * r * 0.95, y, ax, ay, bend=R.normal() * 0.08)
            hand(p, ax, ay, 0 if sgn > 0 else math.pi, n=int(R.integers(3, 6)), ln=r * 0.4, spread=2.4)
        if hair:
            hp = C(hair)
            if R.random() < 0.5:
                hp.zig(x - r * 0.9, y - r * 0.9, x + r * 0.9, y - r * 0.95, r * 0.3, 9)
            else:
                for i in range(6):
                    a = -2.5 + i * 0.4
                    hp.line(x + r * math.cos(a), y + r * math.sin(a), x + r * 1.5 * math.cos(a), y + r * 1.5 * math.sin(a), wob=0.4)
        S.anchor('middle', x, y + r * 0.95)

    tad('big blue one', 290, 480, 135, '#2f55b8', 'smile', 'a wide smile', hair='#7a4e2c')
    tad('red one', 700, 430, 105, '#d8372c', 'open', 'an open round mouth', hair='#2b2b30')
    tad('small green one', 560, 900, 80, '#3d9446', 'smile', 'a smile', eyes='dot')
    tad('purple one', 830, 880, 70, '#8a4fb5', 'line', 'a straight line mouth', hair='#f1c21b', eyes='dot')
    S.fig('many-legged animal', 'actor', mouth=False, note='two eyes, no mouth drawn')
    bp = C('#7a4e2c')
    bp.oval(250, 1130, 120, 60, over=0.25, lumpy=0.1)
    bp.oval(110, 1090, 50, 46, over=0.2)
    bp.dot(96, 1080, 8)
    bp.dot(124, 1078, 8)
    for i in range(7):
        lx = 160 + i * 30
        bp.line(lx, 1185, lx + R.normal() * 8, 1270 + R.normal() * 12, wob=0.5)
    bp.path([(368, 1110), (410, 1060), (395, 1020)])
    S.anchor('head', 110, 1048)
    S.anchor('middle', 250, 1070)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='sun with rays in the corner'))
    yp = C('#f1c21b', 15, 0.7)
    yp.oval(880, 120, 80, 78, over=0.3)
    yp.fill(circle_pts(880, 120, 72), over=8, w=15)
    yp.rays(880, 120, 100, 170, 9)
    S.fig('scribble knot', 'prop')
    op = C('#ef8a1d', 12, 0.6)
    pts = [(700 + 95 * math.cos(i * 1.9) * (0.5 + 0.5 * math.sin(i * 0.7) ** 2), 1215 + 70 * math.sin(i * 2.3) * (0.6 + 0.4 * math.cos(i * 0.9))) for i in range(26)]
    op.path(pts, solid=False)
    S.cur.solid[:] = 0
    S.texture()
    S.bgseeds = []
    gp = C('#3d9446', 13, 0.5)
    gp.path([(30, 1330), (300, 1345), (620, 1320), (980, 1340)], wob=1.5)
    for (dx_, dy_) in ((480, 160), (520, 250), (455, 300), (90, 200), (130, 130), (60, 800), (940, 620)):
        C('#3aa0e0', 11, 0.6).line(dx_, dy_, dx_ + 4, dy_ + 34, wob=0.3)
    spec = dict(size=(1284, 1700), up='top', full=True, fit=1.03, rot=1.4, table='cloth', light_angle=215, gradient=0.24, wave=0.7, crumple=0.5, crumple_cells=25,
                shadows=[(0.0, 0.2, 0.25, 0.5, 15, 0.14)], wb='#fff5e6', exposure=0.92, noise=0.013)
    meta = dict(
        age='about 3 to 4', media='wax crayon',
        profile=['faces with clear mouths', 'tadpole people (head with legs)', 'open, overlapping outlines', 'light source: sun', 'broad crayon lines'],
        photo="upright (portrait); the sheet fills the frame; lightly creased, a soft shadow on the left.",
        actors="**Actors (5):** four tadpole people (a head with a face, legs and arms growing out of it): the big blue one, the red one, the small green one, the purple one; and the brown many-legged animal.",
        background="**Background elements:** the sun with rays; **props or decoration:** the orange scribble knot; the green ground line and the blue rain strokes are textures.",
        hard="figures are outlines of single broad crayon lines whose ends overlap or miss; arms and fingers are thin lines far from the head; the big one's hand nearly reaches the red one's hand; the legs of the small ones end close to the ground line.",
        ideal="each tadpole person as one figure with all its arms, fingers and legs; the animal with all its legs; the sun with its rays as one element.",
        acceptable="fingers or a foot cut off and added with one brush stroke; the scribble knot dropped or cut as one blob.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def birthday_table(seed=99):
    S = Sheet(True, seed, paper='#f9f8f5', tooth=0.8)
    R = S.rng
    F = lambda c, w=7, a=0.86: S.tool('felt', c, w, a=a)
    k = F('#27272c', 5.5)
    ty = 640
    S.lightboxes = []

    def kid(name, x, col, mouth, note, hat, sitting, hair='#6b4423', h=330):
        S.fig(name, 'actor', mouth=True, note=note)
        r = 56
        base = ty - 6 if sitting else 930
        hy = (base - 190) if sitting else (base - h + r)
        k.oval(x, hy, r, r * 1.05)
        hp = F(hair, 7)
        if hair == '#e2b23a':
            for sgn in (-1, 1):
                hp.path([(x + sgn * r * 0.7, hy - r * 0.7), (x + sgn * (r + 16), hy + 10), (x + sgn * (r + 8), hy + 70)])
            hp.zig(x - r * 0.7, hy - r * 0.85, x + r * 0.7, hy - r * 0.9, 7, 6, smooth=True)
        else:
            hp.zig(x - r * 0.85, hy - r * 0.7, x + r * 0.85, hy - r * 0.75, 12, 9)
        face(k, x, hy + 4, r * 0.85, mouth=mouth, nose=R.random() < 0.5)
        if mouth == 'tongue':
            k.path([(x - 22, hy + 22), (x, hy + 34), (x + 22, hy + 20)], wob=0.3)
            F('#e2557a', 7).oval(x + 4, hy + 42, 9, 11, n=5)
        hc = F(hat, 7)
        hpts = [(x - 34, hy - r * 0.92), (x + 6, hy - r - 86), (x + 38, hy - r * 0.9)]
        hc.fill(hpts, sp=6.5, over=2, angle=0.3)
        k.poly(hpts)
        k.oval(x + 6, hy - r - 92, 8, 8, n=5)
        top = hy + r
        bot = base if sitting else base - 120
        body = [(x - 50, top + 2), (x + 50, top), (x + 56, bot), (x - 56, bot)]
        F(col, 9, 0.8).fill(body, sp=8, over=3, angle=R.uniform(-0.2, 0.2))
        k.poly(body, open_=sitting)
        if not sitting:
            for sgn in (-1, 1):
                k.line(x + sgn * 26, bot, x + sgn * 28, base - 6, wob=0.4)
                k.oval(x + sgn * 38, base - 2, 26, 11, n=6)
        return x, top

    x, top = kid('girl with plaits', 130, '#e2557a', 'smile', 'a smile', '#3566c4', False, hair='#e2b23a')
    k.line(x + 50, top + 30, x + 128, top + 70, bend=-0.1)
    hand(k, x + 128, top + 70, 0.4, 4, 15)
    k.line(x - 50, top + 30, x - 95, top + 110, bend=0.1)
    x, top = kid('boy singing', 480, '#3aa152', 'open', 'a wide open round mouth', '#d8372c', True)
    k.line(x - 50, top + 30, x - 120, top - 30, bend=0.1)
    hand(k, x - 120, top - 30, -2.2, 4, 15)
    k.line(x + 50, top + 30, x + 100, top + 96, bend=-0.1)
    x, top = kid('child with the tongue out', 930, '#8a4fb5', 'tongue', 'a mouth line with the tongue out', '#e2b23a', True, hair='#27272c')
    k.line(x - 50, top + 30, x - 104, top + 92, bend=0.1)
    k.line(x + 50, top + 30, x + 118, top - 20, bend=-0.1)
    hand(k, x + 118, top - 20, -0.8, 4, 15)
    x, top = kid('boy with teeth', 1290, '#ef8a1d', 'teeth', 'a grin with teeth', '#3aa152', False, hair='#b5651d')
    k.line(x - 50, top + 30, x - 120, top + 62, bend=0.1)
    hand(k, x - 120, top + 62, 2.9, 4, 15)
    k.line(x + 50, top + 30, x + 86, top + 120, bend=-0.1)

    S.fig('dog under the table', 'actor', mouth=True, note='an open mouth with the tongue')
    dx, dy = 700, 850
    db = F('#8a5a33', 7)
    db.oval(dx, dy, 86, 44, n=9)
    db.oval(dx - 96, dy - 44, 40, 36)
    db.oval(dx - 128, dy - 70, 14, 30, rot=0.5, n=6)
    db.oval(dx - 70, dy - 78, 14, 30, rot=-0.4, n=6)
    F('#c98d55', 9, 0.7).fill(circle_pts(dx, dy, 78, 38), sp=8, over=3, solid=False)
    k.dot(dx - 108, dy - 50, 5)
    k.dot(dx - 86, dy - 52, 5)
    k.dot(dx - 98, dy - 36, 6)
    k.path([(dx - 112, dy - 26), (dx - 98, dy - 18), (dx - 84, dy - 26)], wob=0.3)
    F('#e2557a', 6).oval(dx - 97, dy - 10, 7, 10, n=5)
    for lx in (-60, -30, 30, 62):
        db.line(dx + lx, dy + 40, dx + lx - 2, dy + 82, wob=0.3)
    db.path([(dx + 82, dy - 12), (dx + 120, dy - 46), (dx + 112, dy - 84)])
    S.anchor('head', dx - 96, dy - 80)
    S.anchor('middle', dx + 20, dy + 43)
    S.anchor('lower', dx + 30, dy + 80)

    S.fig('table', 'scenery')
    tb = [(250, ty), (1160, ty - 6), (1164, ty + 50), (248, ty + 56)]
    F('#b9773f', 10, 0.75).fill(tb, sp=9, over=3, angle=0.02, reach=260)
    k.poly(tb)
    for lx in (290, 1120):
        k.poly([(lx - 14, ty + 54), (lx + 14, ty + 54), (lx + 16, 930), (lx - 12, 932)])
    S.fig('cake with five candles', 'prop')
    ck = [(610, ty - 100), (800, ty - 104), (804, ty - 6), (606, ty - 2)]
    F('#f3a6c8', 10, 0.75).fill(ck, sp=9, over=3)
    k.poly(ck)
    k.zig(612, ty - 60, 800, ty - 64, 10, 13, smooth=True)
    for i in range(5):
        cx_ = 630 + i * 38
        F(['#3566c4', '#3aa152', '#d8372c', '#8a4fb5', '#3566c4'][i], 6).line(cx_, ty - 104, cx_ + R.normal() * 3, ty - 150, wob=0.2)
        F('#f1a01b', 7).oval(cx_, ty - 166, 7, 13, n=5)
    S.lightboxes.append(('five lit candles on the cake', 'candle', True, (612, ty - 188, 800, ty - 100)))
    S.fig('present', 'prop')
    pr = [(1010, ty - 72), (1100, ty - 76), (1102, ty - 6), (1008, ty - 4)]
    F('#3566c4', 9, 0.8).fill(pr, sp=8, over=2)
    k.poly(pr)
    F('#f1c40f', 7).line(1055, ty - 74, 1056, ty - 6, wob=0.2)
    F('#f1c40f', 7).path([(1055, ty - 76), (1030, ty - 104), (1024, ty - 82), (1055, ty - 76), (1084, ty - 106), (1088, ty - 82), (1056, ty - 76)])
    S.fig('two cups', 'prop')
    for ux in (330, 390):
        cp = [(ux - 18, ty - 50), (ux + 18, ty - 50), (ux + 14, ty - 4), (ux - 14, ty - 4)]
        F('#e2b23a' if ux < 350 else '#d8372c', 8, 0.8).fill(cp, sp=7, over=2)
        k.poly(cp)
    S.fig('garland', 'scenery')
    gpts = [(40, 60), (350, 150), (707, 175), (1060, 150), (1380, 55)]
    k.path(gpts)
    cols = ['#d8372c', '#f1c40f', '#3566c4', '#3aa152', '#8a4fb5', '#ef8a1d']
    for i in range(11):
        t = (i + 0.5) / 11
        gx = 40 + 1340 * t
        gy_ = 60 + 118 * math.sin(math.pi * t) + 4
        fl = [(gx - 34, gy_), (gx + 34, gy_ + 2), (gx + 2, gy_ + 66)]
        F(cols[i % 6], 8, 0.8).fill(fl, sp=7, over=2)
        k.poly(fl, solid=True)
    for i, (bx, by, col) in enumerate(((260, 330, '#d8372c'), (720, 330, '#f1c40f'), (1130, 320, '#3566c4'))):
        S.fig(['red balloon', 'yellow balloon', 'blue balloon'][i], 'prop')
        F(col, 10, 0.78).fill(circle_pts(bx, by, 52, 64), sp=9, over=3, angle=0.6)
        k.oval(bx, by, 56, 68)
        k.path([(bx, by + 68), (bx - 8, by + 110), (bx + 10, by + 150), (bx + 2, by + 190 if i != 1 else by + 150)])
    S.texture()
    S.bgseeds = [('table', 900, ty + 25)]
    k.path([(20, 940), (500, 930), (1000, 942), (1400, 932)], wob=1.3)
    spec = dict(size=(1250, 925), up='top', full=True, fit=1.04, rot=-1.0, table='white', light_angle=190, gradient=0.2, wave=0.4,
                shadows=[(0.95, 0.0, 0.3, 0.4, 40, 0.14)], wb='#fdf6ea', exposure=0.94, noise=0.011)
    meta = dict(
        age='about 8', media='felt-tip pens',
        profile=['faces with clear mouths (smile, open, tongue, teeth)', 'light source: candles', 'figures touch furniture', 'felt-tip fills in strong colours', 'several figures in a row'],
        photo="upright (landscape); the sheet fills the frame; flat paper, even light with a soft shadow at the top right.",
        actors="**Actors (5):** four children with party hats (the girl with plaits standing at the left, the singing boy and the child with the tongue out sitting behind the table, the grinning boy standing at the right) and the dog under the table.",
        background="**Background elements:** the table, the garland of pennants; **props:** the cake with five candles, the present, two cups, three balloons with strings.",
        hard="the two sitting children end at the table's edge (their outline is open there); the dog stands between the table's legs; the cake, cups and present stand on the table's line; hands reach towards the cake and a balloon string; saturated felt-tip fills in the same colours on figures and props.",
        ideal="each child as one figure with hat, hair and arms, the sitting ones cut at the table's edge; the dog separate from the table's legs; cake, present, cups and balloons as separate elements; the candles marked as lights.",
        acceptable="a sitting child comes with a strip of the table; a balloon string attached to a hand, cut with one line.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def snail_garden_watercolour(seed=101):
    S = Sheet(True, seed, paper='#f6f3ea', tooth=1.5)
    R = S.rng
    W = lambda c: S.tool('paint', c, 20)
    g = S.tool('graphite', '#5f5f66', 3.6, a=0.4, twice=0.2)
    gy = 760
    # pencil first, colour over it
    S.fig('snail', 'actor', mouth=True, note='a pencil smile')
    sx, sy = 560, 600
    body = [(sx - 230, gy - 6), (sx - 250, gy - 60), (sx - 205, gy - 90), (sx - 120, gy - 62), (sx + 170, gy - 50), (sx + 260, gy - 20), (sx + 250, gy)]
    W('#d9b45a').wash(body, a=0.5)
    W('#b5552d').wash(circle_pts(sx + 20, sy, 150, 140), a=0.55)
    g.path(body + [body[0]], solid=True)
    g.oval(sx + 20, sy, 152, 142)
    g.spiral(sx + 20, sy, 120, 3.0, a0=1.0)
    for sgn, ex in ((-1, sx - 262), (1, sx - 205)):
        g.line(ex + 14, gy - 86, ex, gy - 180, bend=0.1 * sgn)
        g.oval(ex, gy - 192, 13, 13, n=6)
        g.dot(ex, gy - 192, 5)
    g.path([(sx - 240, gy - 50), (sx - 222, gy - 36), (sx - 200, gy - 44)], wob=0.3)
    S.anchor('head', sx - 262, gy - 192)
    S.anchor('middle', sx + 20, sy + 60)
    S.anchor('lower', sx, gy - 2)
    S.anchor('seed', sx + 20, sy)

    S.fig('butterfly', 'actor', mouth=False, note='feelers and a body, no face drawn')
    bx, by = 1050, 300
    for (dx, dy, rx, ry, col) in ((-62, -40, 62, 52, '#b565c9'), (62, -42, 62, 52, '#b565c9'), (-48, 46, 46, 40, '#ef86b0'), (50, 46, 46, 40, '#ef86b0')):
        W(col).wash(lumpy(circle_pts(bx + dx, by + dy, rx, ry), R), a=0.55)
        g.oval(bx + dx, by + dy, rx, ry)
    g.oval(bx, by, 12, 62, n=7)
    g.line(bx - 4, by - 60, bx - 30, by - 112, bend=0.2)
    g.line(bx + 4, by - 60, bx + 32, by - 110, bend=-0.2)
    S.anchor('head', bx - 30, by - 110)
    S.anchor('middle', bx, by)
    S.anchor('lower', bx + 50, by + 84)

    S.fig('ladybird', 'actor', mouth=None, note='the face is too small to tell')
    lx, ly = 1215, 640
    W('#d7372b').wash(circle_pts(lx, ly, 46, 38), a=0.7)
    g.oval(lx, ly, 48, 40)
    g.line(lx, ly - 38, lx + 2, ly + 38, wob=0.2)
    bk = S.tool('paint', '#222226', 9)
    for (dx, dy) in ((-22, -12), (-18, 14), (20, -14), (22, 12)):
        bk.dot(lx + dx, ly + dy, 8)
    g.oval(lx - 58, ly, 16, 18, n=6)
    for i in range(3):
        g.line(lx - 24 + i * 24, ly + 36, lx - 30 + i * 26, ly + 62, wob=0.2)
    S.anchor('head', lx - 58, ly - 16)
    S.anchor('middle', lx + 2, ly)
    S.anchor('lower', lx - 4, ly + 60)

    for i, (fx, fh, col) in enumerate(((180, 300, '#e3463a'), (870, 260, '#f0b429'), (1330, 330, '#5a79d6'))):
        S.fig(['red flower', 'yellow flower', 'blue flower'][i], 'scenery')
        top = gy - fh
        S.tool('paint', '#4a9a4f', 14).washline([(fx, gy), (fx + 10, gy - fh / 2), (fx - 4, top + 30)], 11, a=0.6)
        S.tool('paint', '#4a9a4f', 14).wash([(fx + 5, gy - fh * 0.4), (fx + 60, gy - fh * 0.55), (fx + 85, gy - fh * 0.42), (fx + 45, gy - fh * 0.34)], a=0.55)
        for j in range(6):
            a = j * math.pi / 3 + 0.3
            W(col).wash(lumpy(circle_pts(fx - 4 + R.uniform(44, 56) * math.cos(a), top + R.uniform(44, 56) * math.sin(a), R.uniform(24, 34), R.uniform(22, 30), 10), R, 0.1), a=R.uniform(0.45, 0.7))
        W('#f3d23b' if i != 1 else '#b5552d').wash(circle_pts(fx - 4, top, 24, 22, 10), a=0.7)
        g.oval(fx - 4, top, 24, 23, n=7, solid=False)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='watercolour sun with rays'))
    W('#f4c531').wash(lumpy(circle_pts(150, 140, 78, 76), R), a=0.65)
    for i in range(9):
        a = i * 0.7 + 0.2
        S.tool('paint', '#f4c531', 12).washline([(150 + 105 * math.cos(a), 140 + 105 * math.sin(a)), (150 + 165 * math.cos(a), 140 + 165 * math.sin(a))], 10, a=0.55)
    S.fig('cloud', 'scenery')
    W('#9cc3ea').wash(lumpy([(520, 150), (600, 95), (700, 120), (790, 100), (850, 160), (790, 215), (650, 225), (560, 210)], R, 0.04), a=0.45)
    S.texture()
    S.bgseeds = [('grass wash under the snail', 620, gy + 40), ('grass wash under the ladybird', 1215, gy + 30)]
    W('#6fb35a').wash([(x_, gy - 6 + 10 * math.sin(x_ / 210.0) + 5 * math.sin(x_ / 38.0)) for x_ in range(-20, 1441, 40)] + [(1440, 1010), (-20, 1010)], a=0.5, round_=False, solid=False)
    W('#4d9443').wash([(x_, gy + 118 + 26 * math.sin(x_ / 170.0) + 12 * math.sin(x_ / 47.0)) for x_ in range(-20, 1441, 40)] + [(1440, 1010), (-20, 1010)], a=0.3, round_=False, solid=False)
    x = 30
    while x < 1400:
        S.tool('paint', '#3f8a3c', 10).washline([(x, gy + 14 + R.normal() * 8), (x + R.normal() * 14, gy - 22 - R.random() * 50)], R.uniform(4, 8), a=R.uniform(0.35, 0.6), solid=False)
        x += R.uniform(25, 90)
    spec = dict(size=(1260, 920), up='top', full=False, fit=1.0, rot=1.6, dx=0.0, dy=0.0, table='cloth', light_angle=230, gradient=0.2, wave=1.0, wave_scale=210,
                lift=6, wb='#fff6e8', exposure=0.92, noise=0.012, smudge=0.3)
    meta = dict(
        age='about 8', media='pencil outlines with watercolour over them',
        profile=['watercolour washes with soft, uneven edges', 'colour runs over the pencil outline', 'a figure stands in a ground wash', 'cockled paper, table visible at the sides', 'light source: sun'],
        photo="upright (landscape), turned a little; the paper is cockled from the water; a blue tablecloth shows as a narrow strip around the sheet.",
        actors="**Actors (3):** the snail with its spiral shell and eye stalks, the butterfly, the ladybird.",
        background="**Background elements:** three flowers (red, yellow, blue) with leaves, the sun with rays, the blue cloud; the green grass washes and blades are textures.",
        hard="the washes have soft, uneven edges and run past the pencil outlines; the snail's foot lies in the green grass wash and the colours meet; the snail's tail touches the yellow flower's stem; the ladybird's legs reach into the grass; pale washes (cloud, snail body) are low in contrast on cockled paper.",
        ideal="the snail (shell, body, eye stalks) as one figure without grass; the butterfly with all four wings and feelers; the ladybird with its legs; flowers, sun and cloud as separate elements.",
        acceptable="a strip of grass wash on the snail's foot, removed with one \"refine edge\"; the eye stalks cut off and added with a brush stroke.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def finger_paint_caterpillar_sideways(seed=112):
    S = Sheet(True, seed, paper='#f3efe4', tooth=1.6)
    R = S.rng
    P = lambda c, w=26, **kw: S.tool('paint', c, w, **kw)
    S.fig('caterpillar', 'actor', mouth=True, note='a black smile drawn with a fingertip')
    xs = [330 + i * 105 for i in range(7)]
    ys = [640 - 55 * math.sin(i * 1.05) for i in range(7)]
    for i, (x, y) in enumerate(zip(xs, ys)):
        P('#5fae3a' if i % 2 == 0 else '#c9cf2c').blobs([(x, y)], 62)
        for sgn in (-1, 1):
            P('#2f6e2c', 10).path([(x + sgn * 20, y + 52), (x + sgn * 24, y + 92)], w=10)
    hx, hy = 215, 590
    P('#d83a2b').blobs([(hx, hy)], 78, jitter=0.05)
    bk = P('#1f1f22', 9)
    S.tool('paint', '#f4f2ea', 10).blobs([(hx - 28, hy - 18), (hx + 22, hy - 22)], 15, jitter=0.1)
    bk.blobs([(hx - 26, hy - 16), (hx + 24, hy - 20)], 6, jitter=0.1)
    bk.path([(hx - 34, hy + 22), (hx - 8, hy + 44), (hx + 30, hy + 20)], w=8)
    bk.path([(hx - 30, hy - 70), (hx - 55, hy - 135), (hx - 80, hy - 150)], w=8)
    bk.path([(hx + 28, hy - 72), (hx + 50, hy - 140), (hx + 82, hy - 150)], w=8)
    S.anchor('head', hx - 55, hy - 135)
    S.anchor('middle', xs[3], ys[3])
    S.anchor('lower', xs[2] + 24, ys[2] + 90)
    S.anchor('seed', xs[3], ys[3])

    S.fig('ladybird', 'actor', mouth=False, note='two eye dots, no mouth')
    lx, ly = 1190, 330
    P('#d83a2b').blobs([(lx, ly)], 58, jitter=0.05)
    bk.blobs([(lx - 22, ly - 14), (lx + 18, ly - 20), (lx - 6, ly + 22), (lx + 26, ly + 14)], 8)
    P('#1f1f22').blobs([(lx - 62, ly + 4)], 24, jitter=0.05)
    S.tool('paint', '#f4f2ea', 8).blobs([(lx - 70, ly - 4), (lx - 58, ly - 8)], 4, jitter=0.1)
    S.anchor('head', lx - 62, ly + 4)
    S.anchor('middle', lx, ly)
    S.anchor('lower', lx, ly + 50)

    for i, (fx, fy, col) in enumerate(((1130, 660, '#e6569a'), (1310, 700, '#3f6fd0'))):
        S.fig(['pink flower', 'blue flower'][i], 'scenery')
        P('#2f8a35', 16).path([(fx, 900), (fx + 12, 800), (fx, fy + 40)], w=16)
        P(col).blobs([(fx + 52 * math.cos(a), fy + 52 * math.sin(a)) for a in [j * math.pi * 2 / 5 + 0.3 for j in range(5)]], 30)
        P('#f1c21b').blobs([(fx, fy)], 26, jitter=0.05)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='finger-painted sun with smeared rays'))
    P('#f1c21b').blobs([(170, 150), (205, 130), (190, 185), (150, 190), (215, 170)], 48)
    for i in range(7):
        a = i * 0.9
        P('#f1a51b', 20, load=0.55).path([(182 + 95 * math.cos(a), 160 + 95 * math.sin(a)), (182 + 170 * math.cos(a), 160 + 170 * math.sin(a))], w=20)
    S.fig('cloud', 'scenery')
    P('#6f9fe0').blobs([(650, 170), (720, 140), (790, 165), (850, 150), (760, 200), (690, 205)], 50)
    S.texture()
    S.bgseeds = [('green finger strokes under the caterpillar', 600, 850)]
    for x in range(60, 1400, 62):
        P('#3f9a3a', 24, load=0.6).path([(x + R.normal() * 10, 930 + R.normal() * 12), (x + R.normal() * 14, 800 + R.normal() * 30)], w=24)
    for (dx, dy) in ((470, 300), (560, 360), (980, 180), (900, 420), (420, 180)):
        P('#6f9fe0').blobs([(dx, dy)], 20)
    spec = dict(size=(1150, 1560), up='left', full=False, fit=1.06, rot=-1.5, dx=-0.04, dy=0.03, table='pine', light_angle=140, gradient=0.22, wave=1.3, wave_scale=200,
                lift=6, wb='#fff3e0', exposure=0.9, noise=0.014)
    meta = dict(
        age='about 3 to 4', media='finger paint',
        profile=["sideways (up is the photo's left side)", 'a figure made of touching dabs, no outlines', 'thick paint with ridges', 'table at two edges', 'light source: sun'],
        photo="sideways (the drawing's up is the photo's left side); thick paper, wavy from the paint; the table shows at the right and at the top.",
        actors="**Actors (2):** the caterpillar (a red head and seven green and yellow dabs with legs and feelers), the red ladybird with black dots.",
        background="**Background elements:** two flowers made of dabs (pink, blue) on green stems, the sun with smeared rays, the blue cloud of dabs; the green finger strokes at the bottom and the blue rain dabs are textures.",
        hard="the caterpillar is a chain of separate dabs in two colours that only just touch; its legs reach into the green finger strokes; paint ridges and thin middles change brightness inside one dab; the flowers' petals are separate dabs too.",
        ideal="the caterpillar as one figure from head to last dab, with feelers and legs; the ladybird with its head; each flower as one element with its stem.",
        acceptable="the caterpillar comes out in two or three parts, joined with one brush stroke; legs merged with the grass strokes, cut with one line.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def pony_under_a_rainbow(seed=123):
    S = Sheet(False, seed, paper='#f9f8f4')
    R = S.rng
    pc = lambda c, a=0.5, w=4.5: S.tool('pencil', c, w, a=a)
    o = S.tool('pencil', '#3d3d45', 4.2, a=0.7, twice=0.35)
    gy = 1130
    cx, cy = 450, 1130
    S.fig('rainbow', 'scenery', light=dict(optional=True, name='rainbow over the pony (a light since plan glow-tags; optional, the kinds have no rainbow)'))
    for i, col in enumerate(['#d8372c', '#ef8a1d', '#f1c40f', '#3aa152', '#3566c4', '#7a4fb5']):
        r0, r1 = 420 - i * 22, 420 - (i + 1) * 22
        tl = pc(col, 0.5)
        nseg = 9
        for j in range(nseg):
            a0, a1 = math.pi + j * math.pi / nseg, math.pi + (j + 1) * math.pi / nseg + 0.03
            seg = [(cx + r0 * math.cos(a0), cy + r0 * math.sin(a0)), (cx + r0 * math.cos((a0 + a1) / 2), cy + r0 * math.sin((a0 + a1) / 2)), (cx + r0 * math.cos(a1), cy + r0 * math.sin(a1)),
                   (cx + r1 * math.cos(a1), cy + r1 * math.sin(a1)), (cx + r1 * math.cos((a0 + a1) / 2), cy + r1 * math.sin((a0 + a1) / 2)), (cx + r1 * math.cos(a0), cy + r1 * math.sin(a0))]
            tl.fill(seg, angle=(a0 + a1) / 2 + math.pi / 2 + R.normal() * 0.1, over=3, reach=130, w=6)
    S.fig('pony', 'actor', mouth=True, note='a small smile at the muzzle')
    px, py = 500, 900
    S.xf = (0.55, px, gy)
    body = [(px - 150, py - 60), (px - 40, py - 80), (px + 110, py - 70), (px + 160, py - 20), (px + 150, py + 50), (px - 20, py + 66), (px - 150, py + 50), (px - 176, py)]
    pc('#b9773f', 0.5).fill(body, round_=True, over=5, angle=0.3)
    o.path(body + [body[0]], solid=True)
    neck = [(px - 150, py - 50), (px - 215, py - 170), (px - 150, py - 215), (px - 70, py - 75)]
    pc('#b9773f', 0.5).fill(neck, over=4, angle=1.0)
    o.path([(px - 160, py - 20), (px - 220, py - 165)])
    o.path([(px - 70, py - 78), (px - 140, py - 215)])
    head = [(px - 150, py - 215), (px - 190, py - 290), (px - 250, py - 285), (px - 330, py - 205), (px - 322, py - 165), (px - 280, py - 150), (px - 220, py - 165)]
    pc('#b9773f', 0.5).fill(head, round_=True, over=4)
    o.path(head + [head[0]], solid=True)
    o.path([(px - 196, py - 286), (px - 186, py - 338), (px - 164, py - 282)], smooth=False)   # ear reaches the rainbow's inner band
    o.oval(px - 250, py - 238, 11, 12, n=6)
    o.dot(px - 250, py - 236, 5)
    o.dot(px - 318, py - 190, 4)
    o.path([(px - 322, py - 172), (px - 304, py - 160), (px - 284, py - 166)], wob=0.3)
    mane = pc('#e9b720', 0.65, 5)
    for i in range(8):
        t = i / 7
        mx, my = px - 150 + (px - 80 - (px - 150)) * t, py - 222 + 130 * t
        mane.path([(mx, my), (mx + 34, my + 10), (mx + 52, my + 44 + R.normal() * 6)])
    for j in range(6):
        mane.path([(px + 160, py - 20), (px + 215 + j * 6, py + 20 + j * 4), (px + 232 - j * 5, py + 110 + j * 12), (px + 238 - j * 9, py + 170 + R.normal() * 8)])
    for lx in (-120, -60, 70, 125):
        leg = [(px + lx - 20, py + 50), (px + lx + 20, py + 50), (px + lx + 17, gy - 26), (px + lx - 17, gy - 26)]
        pc('#b9773f', 0.5).fill(leg, over=4, angle=1.4)
        o.poly(leg, open_=True)
        hoof = [(px + lx - 22, gy - 26), (px + lx + 22, gy - 26), (px + lx + 24, gy + 2), (px + lx - 24, gy + 2)]
        pc('#4a3524', 0.7).fill(hoof, over=2)
        o.poly(hoof)
    S.anchor('head', px - 250, py - 285)
    S.anchor('middle', px, py + 66)
    S.anchor('lower', px - 60, gy)
    S.anchor('seed', px, py)
    S.xf = None

    S.fig('child with an apple', 'actor', mouth=True, note='a smile')
    x, hy, r = 925, 880, 44
    o.oval(x, hy, r, r * 1.05)
    face(o, x, hy + 2, r * 0.85, mouth='smile')
    hr = pc('#8a4a22', 0.7, 5)
    for sgn in (-1, 1):
        hr.path([(x + sgn * r * 0.6, hy - r * 0.8), (x + sgn * (r + 8), hy), (x + sgn * (r + 4), hy + 50)])
    hr.zig(x - r * 0.7, hy - r * 0.85, x + r * 0.7, hy - r * 0.9, 6, 7, smooth=True)
    dr = [(x - 22, hy + r), (x + 22, hy + r), (x + 60, gy - 60), (x - 58, gy - 58)]
    pc('#7a4fb5', 0.5).fill(dr, over=4)
    o.poly(dr)
    for sgn in (-1, 1):
        o.line(x + sgn * 22, gy - 58, x + sgn * 24, gy - 6, wob=0.4)
        o.oval(x + sgn * 32, gy - 2, 18, 8, n=6)
    o.line(x - 24, hy + r + 26, x - 78, hy + r + 4, bend=0.1)
    pc('#d8372c', 0.7).fill(circle_pts(x - 92, hy + r - 6, 15, 15, 10), over=2)
    o.oval(x - 92, hy + r - 6, 16, 16, n=6)
    o.line(x + 24, hy + r + 26, x + 52, hy + r + 78, bend=-0.1)
    S.anchor('lower', x + 32, gy - 2)

    S.fig('bird on the rainbow', 'actor', mouth=True, note='a small orange beak')
    bx, by = 480, 668
    bb = [(bx - 40, by), (bx - 10, by - 30), (bx + 34, by - 14), (bx + 36, by + 14), (bx - 6, by + 26)]
    pc('#3aa0e0', 0.6).fill(bb, round_=True, over=3)
    o.path(bb + [bb[0]], solid=True)
    o.oval(bx - 46, by - 26, 20, 19)
    o.dot(bx - 52, by - 30, 4)
    pc('#ef8a1d', 0.8, 5).path([(bx - 64, by - 28), (bx - 84, by - 20), (bx - 62, by - 16)], smooth=False)
    o.path([(bx + 30, by - 6), (bx + 70, by - 24), (bx + 64, by + 6), (bx + 34, by + 8)], smooth=False)
    o.line(bx - 8, by + 26, bx - 10, by + 44, wob=0.2)
    o.line(bx + 8, by + 26, bx + 8, by + 44, wob=0.2)
    S.anchor('head', bx - 46, by - 44)
    S.anchor('middle', bx + 36, by + 14)
    S.anchor('lower', bx + 8, by + 42)

    for i, (qx, qy, qw) in enumerate(((250, 330, 250), (640, 210, 200))):
        S.fig(['cloud left', 'cloud right'][i], 'scenery')
        pc('#8cc0ea', 0.35).fill(circle_pts(qx, qy, qw / 2 - 8, 42, 12), over=6, angle=0.1)
        cloud(S.tool('pencil', '#3f7fd0', 4.4, a=0.65), qx, qy, qw, 100, 6)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='sun with rays and a face'))
    sun(S.tool('pencil', '#e6a514', 4.4, a=0.75, twice=0.4), 860, 170, 78, rays=12, fill=pc('#f1c40f', 0.6), face_pen=o)
    for i, (fx, fh) in enumerate(((330, 70), (690, 60))):
        S.fig(['flower left', 'flower right'][i], 'prop')
        flower(pc('#2f7a35', 0.75, 4.4), pc(['#e2557a', '#3566c4'][i], 0.75, 4.4), pc('#f1c40f', 0.8, 5), fx, gy + 150, fh, 15)
    S.texture()
    S.bgseeds = [('grass scribble under the pony', 500, gy + 40), ('rainbow', cx - 40, cy - 385)]
    pc('#4c9a3f', 0.42).fill([(10, gy + 4), (990, gy - 2), (992, gy + 90), (8, gy + 96)], angle=1.25, over=10, reach=70)
    grass(pc('#2f7a35', 0.7, 4.4), 20, 980, gy + 6, 40, 26)
    spec = dict(size=(1200, 1660), up='top', full=False, fit=0.985, rot=0.7, dx=-0.012, dy=-0.012, table='carpet', light_angle=245, gradient=0.2, wave=0.5,
                holes=[(38, 500, 13), (38, 914, 13)], lift=3, wb='#fff8ef', exposure=0.93, noise=0.011)
    meta = dict(
        age='about 9', media='coloured pencil',
        profile=['a figure touches a rainbow', 'careful scribble fills that run over the outlines', 'figures stand on a grass scribble', 'carpet at two edges, punched holes: paper-crop case', 'light source: sun; rainbow as an optional light'],
        photo="upright (portrait); a sheet with two punched holes lying on a grey carpet, the carpet shows at the right and at the bottom.",
        actors="**Actors (3):** the brown pony with a yellow mane and tail standing under the rainbow, the child in a purple dress holding out an apple, the blue bird sitting on the rainbow.",
        background="**Background elements:** the rainbow (six bands), two clouds, the sun with a face and rays; **props:** two small flowers in the grass; the grass scribble and blades are textures.",
        hard="the pony's ear and head reach into the rainbow's inner bands; the bird's feet stand on the rainbow's top band; the child's apple and hand touch the rainbow's right foot; all hooves and feet stand on the grass scribble; fills run over the outlines.",
        ideal="the pony with mane, tail and all four legs as one figure without rainbow or grass; the bird separate from the rainbow; the child with the apple; rainbow, clouds and sun as separate elements.",
        acceptable="a piece of a rainbow band on the pony's ear or tail or under the bird, removed with one \"refine edge\"; the apple cut off and added with a brush stroke.")
    return S, spec, meta


# ================================================================================================
# Movement set (owner, 2026-12-22): water, road, sky and mixes, with scenery a figure can move in.
# ------------------------------------------------------------------------------------------------
@scene
def boats_on_the_lake(seed=134):
    S = Sheet(True, seed, paper='#f8f7f2')
    R = S.rng
    k = S.tool('felt', '#28282d', 5)
    pc = lambda c, a=0.45: S.tool('pencil', c, 4.5, a=a)
    F = lambda c, w=7: S.tool('felt', c, w)
    S.fig('sailing boat', 'actor')
    shape(k, pc('#d8372c', 0.55), [(215, 560), (455, 556), (415, 625), (255, 627)])
    k.line(335, 558, 338, 345, wob=0.3)
    shape(k, pc('#f1c40f', 0.4), [(350, 362), (352, 540), (480, 538)])
    shape(k, pc('#3566c4', 0.5), [(338, 345), (300, 358), (338, 372)], over=2)
    S.anchor('head', 338, 350); S.anchor('middle', 352, 500); S.anchor('lower', 330, 625)
    S.fig('rowing boat with a rower', 'actor', mouth=True, note='a smile')
    shape(k, pc('#9a6233', 0.55), [(630, 765), (900, 760), (858, 822), (668, 824)])
    k.oval(765, 668, 34, 35)
    face(k, 765, 670, 29, mouth='smile')
    F('#27272c', 6).zig(742, 642, 790, 640, 5, 6)
    shape(k, pc('#3aa152', 0.55), [(740, 704), (792, 702), (798, 762), (736, 764)])
    for sgn in (-1, 1):
        k.line(766 + sgn * 26, 722, 766 + sgn * 70, 752, wob=0.3)
        k.line(766 + sgn * 62, 735, 766 + sgn * 150, 850, wob=0.3)
        k.oval(766 + sgn * 158, 862, 12, 22, rot=-0.6 * sgn, n=6)
    S.anchor('head', 765, 640); S.anchor('middle', 766, 762); S.anchor('lower', 760, 822)
    S.fig('steamship', 'actor')
    shape(k, pc('#2d4a9a', 0.6), [(925, 470), (1300, 464), (1255, 540), (962, 543)])
    shape(k, None, [(1005, 405), (1205, 402), (1207, 466), (1003, 469)])
    for i in range(4):
        k.oval(1035 + i * 46, 436, 13, 13, n=6, solid=False)
    for fx in (1060, 1140):
        shape(k, pc('#d8372c', 0.6), [(fx - 18, 340), (fx + 18, 338), (fx + 19, 403), (fx - 19, 404)], over=3)
        S.tool('pencil', '#8a8a94', 5, a=0.4).spiral(fx + 14, 290, 30, 2.2)
        S.tool('pencil', '#8a8a94', 5, a=0.35).spiral(fx + 50, 235, 38, 2.4)
    S.anchor('head', 1060, 338); S.anchor('middle', 1100, 468); S.anchor('lower', 1100, 541)
    S.fig('duck', 'actor', mouth=True, note='an orange beak')
    dx, dy = 470, 870
    db = [(dx - 70, dy), (dx - 40, dy - 34), (dx + 30, dy - 36), (dx + 78, dy - 50), (dx + 60, dy + 6), (dx - 20, dy + 22)]
    pc('#f3d23b', 0.5).fill(db, round_=True, over=3)
    k.path(db + [db[0]], solid=True)
    k.oval(dx - 62, dy - 52, 26, 25)
    k.dot(dx - 68, dy - 58, 4)
    F('#ef8a1d', 6).path([(dx - 86, dy - 52), (dx - 116, dy - 44), (dx - 86, dy - 38)], smooth=False)
    k.path([(dx - 20, dy - 12), (dx + 10, dy + 4), (dx + 40, dy - 14)], wob=0.3)
    S.anchor('head', dx - 62, dy - 76); S.anchor('middle', dx + 10, dy + 4); S.anchor('lower', dx - 20, dy + 22)
    S.fig('jumping fish', 'actor', mouth=False, note='an eye, no mouth drawn')
    fx, fy = 1130, 790
    fb = [(fx - 50, fy + 14), (fx - 14, fy - 28), (fx + 36, fy - 26), (fx + 58, fy + 4), (fx + 10, fy + 22)]
    pc('#ef8a1d', 0.55).fill(fb, round_=True, over=3)
    k.path(fb + [fb[0]], solid=True)
    k.path([(fx + 54, fy + 2), (fx + 92, fy - 22), (fx + 90, fy + 30), (fx + 56, fy + 6)], smooth=False, solid=True)
    k.dot(fx - 28, fy, 4)
    for sx in (-60, -20, 30, 70):
        F('#3b7fd0', 5).line(fx + sx, fy + 50, fx + sx * 1.3, fy + 78, wob=0.3)
    S.anchor('head', fx - 14, fy - 28); S.anchor('middle', fx + 10, fy + 22); S.anchor('lower', fx + 30, fy + 60)
    S.fig('gull', 'actor', mouth=True, note='a small beak')
    gx, gy_ = 650, 150
    k.oval(gx, gy_, 40, 16, n=7)
    k.path([(gx - 10, gy_ - 12), (gx - 50, gy_ - 70), (gx - 100, gy_ - 60)])
    k.path([(gx + 10, gy_ - 12), (gx + 55, gy_ - 72), (gx + 105, gy_ - 56)])
    k.oval(gx - 48, gy_ - 6, 14, 12, n=6)
    F('#ef8a1d', 5).path([(gx - 60, gy_ - 8), (gx - 78, gy_ - 2), (gx - 60, gy_ + 2)], smooth=False)
    S.anchor('head', gx - 50, gy_ - 70); S.anchor('middle', gx, gy_ + 14); S.anchor('lower', gx + 20, gy_ + 15)
    S.fig('lighthouse', 'scenery', light=dict(kind='lamp', shining=True, name='lighthouse lamp with rays'))
    lt = [(95, 300), (110, 120), (165, 118), (182, 298)]
    k.poly(lt)
    for i in range(3):
        y0 = 150 + i * 56
        pc('#d8372c', 0.6).fill([(108, y0), (168, y0 - 2), (170, y0 + 26), (106, y0 + 28)], over=2, solid=False)
    shape(k, pc('#f1c40f', 0.6), [(112, 84), (164, 82), (166, 118), (110, 120)], over=2)
    k.path([(104, 84), (138, 50), (172, 82)], smooth=False)
    F('#f1c40f', 6).rays(138, 100, 44, 100, 4, -0.5, 0.5)
    F('#f1c40f', 6).rays(138, 100, 44, 100, 3, 2.7, 3.6)
    S.fig('buoy', 'prop')
    shape(k, pc('#d8372c', 0.6), [(540, 700), (585, 698), (600, 740), (526, 742)], over=2)
    k.line(562, 698, 563, 660, wob=0.2)
    k.oval(563, 652, 8, 8, n=5)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='sun with rays'))
    sun(F('#f1a51b', 6), 1290, 110, 62, rays=10, fill=pc('#f1c40f', 0.6))
    S.fig('cloud', 'scenery')
    pc('#9cc3ea', 0.3).fill(circle_pts(330, 130, 105, 40, 12), over=5)
    cloud(F('#3b7fd0', 5), 330, 130, 240, 100, 6)
    S.texture()
    S.bgseeds = [('water scribble by the sailing boat', 130, 600), ('water scribble under the rowing boat', 760, 900), ('far shore line', 700, 300)]
    shore = [(0, 300), (350, 268), (700, 300), (1050, 262), (1414, 298)]
    F('#2f9a48', 6).path(shore)
    pc('#7cc06a', 0.4).fill(shore + [(1414, 336), (0, 336)], angle=0.1, over=4, reach=200)
    F('#3b7fd0', 6).path([(0, 340), (400, 344), (900, 338), (1414, 342)])
    for p in ([(10, 350), (900, 350), (890, 450), (480, 455), (470, 350), (200, 360), (190, 660), (10, 660)], [(500, 470), (900, 480), (910, 640), (600, 650)], [(20, 680), (500, 690), (380, 800), (20, 820)],
              [(20, 900), (360, 900), (600, 990), (20, 990)], [(620, 880), (1040, 870), (1400, 900), (1400, 990), (640, 990)], [(940, 560), (1400, 555), (1400, 740), (950, 720)], [(1240, 770), (1400, 770), (1400, 880), (1250, 860)], [(1310, 350), (1400, 350), (1400, 540), (1310, 540)]):
        pc('#5aa6e4', 0.3).fill(p, angle=R.uniform(-0.12, 0.12), over=9, reach=220)
    for (wx, wy) in ((120, 760), (300, 950), (560, 600), (900, 700), (1150, 620), (1300, 950), (980, 930), (700, 480)):
        F('#3b7fd0', 5).zig(wx, wy, wx + 90, wy + 2, 7, 6, smooth=True)
    spec = dict(size=(1240, 920), up='top', full=False, fit=1.03, rot=-1.1, dx=-0.012, dy=-0.014, table='pine', light_angle=215, gradient=0.18, wave=0.6, lift=4, wb='#fff7ec', exposure=0.93, noise=0.012)
    meta = dict(
        age='about 7', media='felt-tip pens with coloured pencil fills',
        profile=['movement: floats and swims on water, flies', 'scenery: lake, far shore, sky', 'figures sit in a water scribble', 'light sources: sun, lighthouse lamp', 'table at two edges'],
        photo="upright (landscape); the table shows at the right and at the bottom.",
        actors="**Actors (6):** the sailing boat, the rowing boat with a rower, the steamship with two funnels and smoke, the duck, the jumping fish, the gull in the sky.",
        background="**Background elements:** the lighthouse on the far shore, the sun, the cloud; **props:** the red buoy; the green far shore, the water line and the blue water scribble with wave lines are textures.",
        hard="every hull sits in the blue water scribble and wave lines touch it; the oars reach far out of the rowing boat into the water; the ship's smoke is pale pencil; the fish's splash lines are water-coloured; the lighthouse stands on the shore line.",
        ideal="each boat as one figure (mast, sail, oars, funnels and smoke included) without water; the duck and the fish separate from the wave lines; lighthouse, sun and cloud as separate elements.",
        acceptable="a strip of water scribble under a hull, removed with one \"refine edge\"; the oars or the smoke cut off and added with a brush stroke.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def street_with_cars_sideways(seed=145):
    S = Sheet(True, seed, paper='#f6f4ee', tooth=1.2)
    R = S.rng
    C = lambda c, w=11, a=0.6: S.tool('crayon', c, w, a=a)
    k = C('#2b2b30', 7, 0.78)
    S.texture()
    road = [(0, 602), (1414, 594), (1414, 852), (0, 860)]
    C('#9a9aa0', 15, 0.4).fill(road, angle=0.03, over=6, reach=260, w=15)
    for x in range(40, 1400, 150):
        C('#f1c21b', 9, 0.7).line(x, 728 + R.normal() * 3, x + 70, 727 + R.normal() * 3, wob=0.3)
    S.fig('house with a red roof', 'scenery')
    shape(k, C('#f0d9a0', 13, 0.45), [(80, 380), (330, 376), (334, 596), (78, 598)])
    shape(k, C('#d8372c', 12, 0.6), [(60, 382), (205, 250), (352, 378)])
    shape(k, C('#7a4e2c', 10, 0.6), [(180, 490), (240, 488), (242, 596), (180, 597)], over=2)
    for wx in (115, 275):
        shape(k, C('#6db4e6', 10, 0.5), [(wx - 25, 420), (wx + 25, 420), (wx + 25, 470), (wx - 25, 470)], over=2)
    S.fig('block of flats', 'scenery')
    shape(k, C('#c9b8e0', 13, 0.4), [(430, 200), (650, 196), (654, 596), (428, 598)])
    for r_ in range(4):
        for c_ in range(3):
            wx, wy = 470 + c_ * 70, 250 + r_ * 85
            k.poly([(wx - 20, wy - 22), (wx + 20, wy - 22), (wx + 20, wy + 22), (wx - 20, wy + 22)], solid=False)
    S.fig('tree', 'scenery')
    shape(k, C('#7a4e2c', 11, 0.6), [(770, 440), (806, 438), (810, 596), (766, 598)], over=3)
    C('#3d9446', 13, 0.55).fill(lumpy(circle_pts(790, 350, 95, 105, 14), R), round_=True, over=7)
    cloud(C('#2f7a35', 7, 0.75), 790, 350, 200, 215, 6)
    S.fig('street lamp', 'scenery', light=dict(kind='lamp', shining=False, name='street lamp, not lit'))
    k.line(930, 596, 932, 330, wob=0.3)
    k.path([(932, 332), (950, 300), (1000, 300)])
    shape(k, C('#f1c21b', 9, 0.6), [(985, 300), (1030, 300), (1022, 332), (992, 332)], over=2)
    S.fig('traffic light', 'scenery', light=dict(optional=True, name='traffic light with three lamps'))
    k.line(1335, 596, 1336, 470, wob=0.3)
    k.poly([(1308, 330), (1364, 328), (1366, 470), (1306, 472)])
    for i, col in enumerate(('#d8372c', '#f1c21b', '#3d9446')):
        C(col, 10, 0.7).fill(circle_pts(1336, 358 + i * 42, 15, 15, 10), over=2, solid=False)

    S.fig('red car', 'actor')
    cb = [(165, 700), (232, 696), (262, 640), (372, 638), (404, 696), (440, 700), (440, 752), (165, 754)]
    shape(k, C('#d8372c', 12, 0.62), cb)
    k.poly([(270, 652), (312, 650), (312, 694), (250, 696)], solid=False)
    k.poly([(326, 650), (364, 650), (388, 694), (326, 694)], solid=False)
    for wx in (225, 385):
        wheel(k, C('#2b2b30', 9, 0.6), wx, 758, 30)
    S.anchor('head', 316, 638); S.anchor('middle', 300, 754); S.anchor('lower', 225, 788)
    S.fig('yellow bus', 'actor', mouth=True, note='two small faces in the windows, one with a smile')
    shape(k, C('#f1c21b', 13, 0.62), [(620, 620), (1005, 614), (1010, 762), (618, 766)])
    for i in range(5):
        wx = 660 + i * 66
        k.poly([(wx - 24, 640), (wx + 24, 640), (wx + 24, 690), (wx - 24, 690)], solid=False)
    k.poly([(955, 640), (992, 640), (994, 760), (956, 760)], solid=False)
    k.dot(718, 660, 4); k.dot(734, 660, 4); k.path([(714, 674), (726, 681), (738, 673)], wob=0.2)
    k.dot(850, 662, 4); k.dot(866, 662, 4)
    for wx in (700, 920):
        wheel(k, C('#2b2b30', 9, 0.6), wx, 770, 32)
    S.anchor('head', 810, 617); S.anchor('middle', 810, 764); S.anchor('lower', 700, 802)
    S.fig('child on a bike', 'actor', mouth=True, note='a smile')
    bx = 1200
    for wx in (bx - 62, bx + 62):
        k.oval(wx, 800, 40, 40, solid=False)
        k.dot(wx, 800, 4)
    bl = C('#3566c4', 8, 0.7)
    bl.path([(bx - 62, 800), (bx - 20, 740), (bx + 40, 742), (bx + 62, 800)], smooth=False)
    bl.path([(bx - 20, 740), (bx + 6, 800), (bx + 40, 742)], smooth=False)
    bl.line(bx + 40, 742, bx + 46, 712, wob=0.2)
    bl.line(bx + 30, 710, bx + 64, 712, wob=0.2)
    k.oval(bx - 12, 630, 30, 31)
    face(k, bx - 12, 632, 26, mouth='smile')
    shape(k, C('#ef8a1d', 10, 0.6), [(bx - 34, 664), (bx + 8, 662), (bx + 4, 738), (bx - 36, 740)], over=3)
    k.line(bx - 4, 680, bx + 44, 712, wob=0.3)
    k.path([(bx - 16, 740), (bx + 14, 770), (bx + 4, 800)], smooth=False)
    S.anchor('head', bx - 12, 600); S.anchor('middle', bx - 14, 740); S.anchor('lower', bx - 62, 839)
    S.fig('woman with a dog', 'actor', mouth=True, note='a smile')
    hs = person(k, 540, 985, 190, fill=C('#8a4fb5', 10, 0.6), mouth='smile', hair=C('#7a4e2c', 7, 0.7), dress=True, arms=((-0.22, 0.14), (0.3, 0.2)))
    k.line(hs[1][0], hs[1][1], 690, 935, wob=0.3)
    bp = C('#7a4e2c', 8, 0.7)
    bp.oval(730, 950, 42, 22)
    bp.oval(690, 925, 19, 17)
    for lx in (-26, -8, 12, 28):
        bp.line(730 + lx, 968, 730 + lx, 990, wob=0.2)
    bp.path([(770, 944), (792, 920)])
    S.anchor('lower', 540 + 6, 982)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='sun with rays'))
    yp = C('#f1c21b', 12, 0.7)
    yp.oval(1180, 110, 62, 60, over=0.2)
    yp.fill(circle_pts(1180, 110, 54), over=6)
    yp.rays(1180, 110, 80, 130, 9)
    S.fig('cloud', 'scenery')
    cloud(C('#3a8ad8', 9, 0.65), 250, 120, 260, 105, 6)
    S.fig('bird', 'prop')
    k.path([(690, 110), (720, 85), (748, 112), (778, 86), (806, 110)])
    S.texture()
    S.bgseeds = [('road scribble under the car', 300, 810), ('road scribble under the bus', 830, 815), ('road edge', 500, 600)]
    k.path([(0, 600), (700, 596), (1414, 592)], wob=1.2)
    k.path([(0, 862), (700, 856), (1414, 852)], wob=1.2)
    C('#3d9446', 12, 0.5).fill([(0, 998), (1414, 996), (1414, 1000), (0, 1000)], over=10, angle=1.3, reach=40)
    spec = dict(size=(1180, 1660), up='right', full=True, fit=1.03, rot=1.3, table='white', light_angle=320, gradient=0.24, wave=0.6, crumple=0.4, crumple_cells=20,
                shadows=[(0.9, 0.9, 0.3, 0.25, -20, 0.15)], wb='#fff4e3', exposure=0.91, noise=0.013)
    meta = dict(
        age='about 5 to 6', media='wax crayon',
        profile=["sideways (up is the photo's right side)", 'movement: drives on a road, walks on a pavement', 'scenery: street with houses, sky', 'vehicles stand in a grey road scribble', 'lights: sun, street lamp, traffic light (optional)'],
        photo="sideways (the drawing's up is the photo's right side); the sheet fills the frame; lightly creased, a soft shadow in one corner.",
        actors="**Actors (4):** the red car, the yellow bus with two faces in its windows, the child on a blue bike, the woman walking a dog on the pavement.",
        background="**Background elements:** the house with a red roof, the block of flats, the tree, the street lamp, the traffic light, the sun, the cloud; **props:** the bird; the grey road with its yellow dashes and the road's edge lines are textures.",
        hard="car, bus and bike stand in the grey road scribble and the yellow dashes run behind their wheels; the bus's roof touches the road's far edge line under the houses; the bike is thin lines with open wheels; the dog hangs on the woman's lead line.",
        ideal="car, bus and the child with the bike as three figures without road; the woman with the lead and the dog as one figure (or two); the houses, tree and lamp as separate elements; the actor-free backdrop is the empty street.",
        acceptable="grey road scribble on a wheel, removed with one \"refine edge\"; the dog cut off the lead and kept as its own figure.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def kite_over_the_meadow(seed=156):
    S = Sheet(False, seed, paper='#f9f8f3')
    R = S.rng
    pc = lambda c, a=0.5, w=4.5: S.tool('pencil', c, w, a=a)
    o = S.tool('pencil', '#3d3d45', 4.2, a=0.7, twice=0.35)
    gy = 1185
    S.fig('child with the kite string', 'actor', mouth=True, note='a smile')
    hs = person(o, 300, gy + 30, 270, fill=pc('#d8372c'), legfill=pc('#3566c4'), mouth='smile', hair=pc('#e9b720', 0.7, 5), arms=((-0.2, 0.16), (0.26, -0.16)))
    hx, hy = hs[1]
    S.fig('kite', 'actor', mouth=True, note='a smiling face drawn on the kite')
    kx, ky = 690, 400
    kd = [(kx, ky - 120), (kx + 85, ky), (kx, ky + 150), (kx - 85, ky)]
    pc('#ef8a1d', 0.5).fill([(kx, ky - 118), (kx + 82, ky), (kx, ky)], over=3)
    pc('#7a4fb5', 0.5).fill([(kx, ky - 118), (kx - 82, ky), (kx, ky)], over=3)
    pc('#3aa152', 0.5).fill([(kx - 82, ky), (kx, ky + 146), (kx, ky)], over=3)
    pc('#f1c40f', 0.5).fill([(kx + 82, ky), (kx, ky + 146), (kx, ky)], over=3)
    o.poly(kd)
    face(o, kx, ky - 10, 40, mouth='smile')
    tail = [(kx, ky + 150), (kx + 40, ky + 220), (kx - 20, ky + 290), (kx + 30, ky + 360), (kx - 10, ky + 420)]
    o.path(tail)
    for i, (tx, ty) in enumerate(tail[1:]):
        shape(o, pc(['#d8372c', '#3566c4', '#f1c40f', '#3aa152'][i], 0.6), [(tx - 22, ty - 12), (tx, ty), (tx - 22, ty + 12)], over=2)
        shape(o, None, [(tx + 22, ty - 12), (tx, ty), (tx + 22, ty + 12)])
    o.path([(kx, ky + 150), (560, 760), (430, 930), (hx, hy)], pressure=0.8)      # the string down to the child's hand
    S.anchor('head', kx, ky - 118); S.anchor('middle', kx + 60, ky + 30); S.anchor('lower', kx - 10, ky + 418); S.anchor('seed', kx + 30, ky + 30)
    S.fig('plane', 'actor')
    px, py = 290, 215
    fus = [(px - 140, py), (px - 100, py - 30), (px + 90, py - 26), (px + 150, py + 2), (px + 90, py + 26), (px - 100, py + 26)]
    pc('#c9c9d2', 0.4).fill(fus, round_=True, over=3)
    o.path(fus + [fus[0]], solid=True)
    shape(o, pc('#d8372c', 0.55), [(px - 20, py + 10), (px + 40, py + 10), (px - 30, py + 100), (px - 70, py + 100)], over=3)
    shape(o, pc('#d8372c', 0.55), [(px - 10, py - 26), (px + 30, py - 26), (px - 30, py - 80), (px - 55, py - 80)], over=3)
    shape(o, pc('#d8372c', 0.55), [(px - 138, py - 2), (px - 100, py - 28), (px - 150, py - 75), (px - 170, py - 72)], over=3)
    for i in range(4):
        o.oval(px - 50 + i * 40, py - 4, 10, 10, n=5, solid=False)
    for i in range(4):
        pc('#8a8a94', 0.5).line(px - 185 - i * 28, py + 4 + i * 5, px - 200 - i * 28, py + 6 + i * 5, wob=0.2)
    S.anchor('head', px - 40, py - 80); S.anchor('middle', px, py + 26); S.anchor('lower', px - 50, py + 100)
    S.fig('bird', 'actor', mouth=True, note='a small beak')
    bx, by = 830, 730
    bb = [(bx - 45, by), (bx - 10, by - 26), (bx + 40, by - 10), (bx + 44, by + 14), (bx - 6, by + 24)]
    pc('#3aa0e0', 0.55).fill(bb, round_=True, over=3)
    o.path(bb + [bb[0]], solid=True)
    o.path([(bx - 5, by - 22), (bx + 20, by - 80), (bx + 60, by - 60), (bx + 30, by - 14)], solid=True)
    o.oval(bx - 52, by - 22, 19, 18)
    o.dot(bx - 58, by - 26, 4)
    pc('#ef8a1d', 0.8, 5).path([(bx - 70, by - 24), (bx - 90, by - 16), (bx - 68, by - 12)], smooth=False)
    o.path([(bx + 40, by - 4), (bx + 80, by - 20), (bx + 78, by + 16), (bx + 42, by + 10)], smooth=False)
    S.anchor('head', bx + 20, by - 78); S.anchor('middle', bx + 40, by - 8); S.anchor('lower', bx - 6, by + 24)
    for nm, (vx, vy) in (('small bird left', (110, 600)), ('small bird right', (215, 530))):
        S.fig(nm, 'prop')
        o.path([(vx - 34, vy + 4), (vx - 16, vy - 16), (vx, vy + 6), (vx + 18, vy - 16), (vx + 36, vy + 2)])
    for nm, (ux, uy), col in (('yellow butterfly', (590, 1050), '#f1c40f'), ('pink butterfly', (870, 985), '#e2557a')):
        S.fig(nm, 'actor', mouth=False, note='feelers and a body, no face')
        for (dx, dy, rx, ry) in ((-22, -14, 22, 18), (22, -14, 22, 18), (-17, 16, 16, 14), (17, 16, 16, 14)):
            pc(col, 0.6).fill(circle_pts(ux + dx, uy + dy, rx * 0.85, ry * 0.85, 9), over=2)
            o.oval(ux + dx, uy + dy, rx, ry, n=6)
        o.oval(ux, uy, 5, 24, n=6)
        o.line(ux - 2, uy - 22, ux - 12, uy - 44, wob=0.2)
        o.line(ux + 2, uy - 22, ux + 13, uy - 43, wob=0.2)
        S.anchor('head', ux - 12, uy - 43); S.anchor('middle', ux, uy); S.anchor('lower', ux + 17, uy + 29)
    S.fig('hot-air balloon', 'actor')
    ax, ay = 150, 830
    env = lumpy(circle_pts(ax, ay, 95, 110, 14), R, 0.03)
    for i, col in enumerate(('#d8372c', '#f1c40f', '#3566c4', '#f1c40f', '#d8372c')):
        x0 = ax - 95 + i * 38
        pc(col, 0.5).fill([(x0, ay - 100 + abs(i - 2) * 30), (x0 + 38, ay - 100 + abs(i - 2) * 30), (x0 + 38, ay + 100 - abs(i - 2) * 30), (x0, ay + 100 - abs(i - 2) * 30)], angle=1.5, over=2, solid=False)
    o.path(env + [env[0]], solid=True)
    o.line(ax - 50, ay + 95, ax - 22, ay + 160, wob=0.2)
    o.line(ax + 50, ay + 95, ax + 22, ay + 160, wob=0.2)
    shape(o, pc('#9a6233', 0.6), [(ax - 26, ay + 160), (ax + 26, ay + 160), (ax + 22, ay + 200), (ax - 22, ay + 200)], over=2)
    S.anchor('head', ax, ay - 108); S.anchor('middle', ax + 94, ay); S.anchor('lower', ax, ay + 200)
    S.fig('rabbit', 'actor', mouth=True, note='a small mouth under the nose')
    rx_, ry_ = 760, gy + 20
    o.oval(rx_, ry_ - 40, 50, 38)
    o.oval(rx_ - 52, ry_ - 80, 26, 24)
    o.oval(rx_ - 62, ry_ - 128, 9, 30, rot=-0.15, n=6)
    o.oval(rx_ - 40, ry_ - 130, 9, 30, rot=0.2, n=6)
    o.dot(rx_ - 60, ry_ - 84, 4)
    o.path([(rx_ - 74, ry_ - 72), (rx_ - 66, ry_ - 66), (rx_ - 58, ry_ - 72)], wob=0.2)
    o.oval(rx_ + 52, ry_ - 46, 12, 12, n=5)
    o.oval(rx_ - 26, ry_ - 4, 20, 8, n=5)
    o.oval(rx_ + 26, ry_ - 4, 22, 9, n=5)
    pc('#b9a58c', 0.4).fill(circle_pts(rx_, ry_ - 40, 44, 32, 10), over=3, solid=False)
    S.anchor('head', rx_ - 62, ry_ - 156); S.anchor('middle', rx_, ry_ - 3); S.anchor('lower', rx_ + 26, ry_ + 4)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='sun with rays'))
    sun(S.tool('pencil', '#e6a514', 4.4, a=0.75, twice=0.4), 880, 120, 70, rays=11, fill=pc('#f1c40f', 0.6))
    for nm, (qx, qy, qw) in (('cloud top', (590, 130, 200)), ('cloud left', (150, 400, 220))):
        S.fig(nm, 'scenery')
        pc('#8cc0ea', 0.33).fill(circle_pts(qx, qy, qw / 2 - 8, 38, 12), over=6, angle=0.1)
        cloud(S.tool('pencil', '#3f7fd0', 4.4, a=0.65), qx, qy, qw, 92, 6)
    S.texture()
    S.bgseeds = [('meadow scribble under the child', 300, gy + 60), ('meadow scribble under the rabbit', 760, gy + 50)]
    pc('#4c9a3f', 0.42).fill([(8, gy + 4), (992, gy - 2), (994, 1405), (6, 1408)], angle=1.25, over=10, reach=80)
    grass(pc('#2f7a35', 0.7, 4.4), 15, 985, gy + 6, 42, 26)
    for (fx, fh, col) in ((120, 60, '#e2557a'), (480, 70, '#3566c4'), (930, 62, '#d8372c'), (640, 56, '#f1c40f')):
        flower(pc('#2f7a35', 0.75, 4.4), pc(col, 0.75, 4.4), pc('#ef8a1d', 0.8, 5), fx, gy + 150 + R.uniform(0, 60), fh, 14)
    spec = dict(size=(1240, 1700), up='top', full=True, fit=1.03, rot=-0.8, table='white', light_angle=250, gradient=0.22, wave=0.5, folds=[('v', 0.5, 0.8)],
                shadows=[(0.1, 0.02, 0.4, 0.15, 10, 0.15)], wb='#fff8ee', exposure=0.93, noise=0.011)
    meta = dict(
        age='about 8', media='coloured pencil',
        profile=['movement: flies (kite, plane, birds, butterflies, balloon), walks on a meadow', 'scenery: wide sky with clouds, meadow', 'a thin string joins two figures', 'small and large flying figures', 'light source: sun'],
        photo="upright (portrait); the sheet fills the frame; folded once lengthwise; a soft shadow at the top left.",
        actors="**Actors (8):** the child holding the kite string, the kite with its tail, the plane, the blue bird, two butterflies, the hot-air balloon, the rabbit in the meadow.",
        background="**Background elements:** the sun, two clouds; **props:** two small V-shaped birds; the meadow scribble, grass blades and flowers are textures.",
        hard="the kite's thin string runs across half the sheet into the child's hand; the kite's tail bows are small separate shapes on a line; the plane's trail dashes are loose; the child and the rabbit stand in the meadow scribble; butterflies are small.",
        ideal="the kite with tail and string as one figure, cut from the child at the hand; the plane with wings and tail fin; each flying animal on its own; the meadow stays in the backdrop.",
        acceptable="the child and the kite come out as one candidate joined by the string, split with one cut line; the string dropped; the V birds dropped as specks.")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def beach_day(seed=167):
    S = Sheet(True, seed, paper='#f3f0e6', tooth=1.2)
    R = S.rng
    P = lambda c, w=26, **kw: S.tool('paint', c, w, **kw)
    bk = P('#222226', 7)
    S.texture()
    P('#a9d4f2').fill([(-10, -10), (1424, -10), (1424, 335), (-10, 330)], angle=0.03)
    P('#2f6fc4').fill([(x_, 322 + 8 * math.sin(x_ / 90.0)) for x_ in range(-10, 1425, 60)] + [(1424, 625), (-10, 620)], angle=0.0)
    P('#ecc866').fill([(x_, 612 + 10 * math.sin(x_ / 130.0)) for x_ in range(-10, 1425, 60)] + [(1424, 1010), (-10, 1010)], angle=0.1)
    for (wx, wy) in ((120, 430), (620, 560), (980, 470), (1250, 380), (420, 380), (760, 590)):
        P('#dfeefa', 8).path([(wx, wy), (wx + 30, wy - 8), (wx + 60, wy), (wx + 90, wy - 8)], w=7)
    S.fig('child with a bucket', 'actor', mouth=True, note='a black painted smile')
    x = 300
    P('#3a9a52', 40).path([(x, 760), (x + 2, 860)], w=70)
    for sgn in (-1, 1):
        P('#f0b89a', 18).path([(x + sgn * 20, 880), (x + sgn * 24, 950)], w=18)
        P('#f0b89a', 16).path([(x + sgn * 34, 775), (x + sgn * 80, 815 if sgn < 0 else 840)], w=16)
    P('#f0b89a').fill(lumpy(circle_pts(x, 700, 46, 46), R))
    P('#7a4a26', 14).path([(x - 40, 680), (x - 10, 650), (x + 34, 664)], w=16)
    bk.blobs([(x - 16, 696), (x + 16, 694)], 5, jitter=0.1)
    bk.path([(x - 18, 716), (x, 728), (x + 20, 714)], w=6)
    P('#d8362b').fill([(x + 70, 840), (x + 118, 838), (x + 110, 892), (x + 78, 892)])
    bk.path([(x + 72, 840), (x + 94, 812), (x + 116, 838)], w=5)
    S.anchor('head', x - 10, 652); S.anchor('middle', x, 810); S.anchor('lower', x - 22, 948); S.anchor('seed', x, 810)
    S.fig('crab', 'actor', mouth=True, note='a black smile')
    cx_, cy_ = 700, 880
    for sgn in (-1, 1):
        for j in range(3):
            P('#c9452a', 9).path([(cx_ + sgn * 40, cy_ + j * 12 - 6), (cx_ + sgn * 86, cy_ + j * 18 + 6)], w=9)
        P('#c9452a', 12).path([(cx_ + sgn * 40, cy_ - 22), (cx_ + sgn * 78, cy_ - 60)], w=11)
        P('#e8552e').blobs([(cx_ + sgn * 84, cy_ - 70)], 16)
    P('#e8552e').fill(lumpy(circle_pts(cx_, cy_, 58, 40), R))
    S.tool('paint', '#f4f2ea', 8).blobs([(cx_ - 18, cy_ - 16), (cx_ + 18, cy_ - 16)], 9, jitter=0.1)
    bk.blobs([(cx_ - 18, cy_ - 15), (cx_ + 18, cy_ - 15)], 4, jitter=0.1)
    bk.path([(cx_ - 20, cy_ + 8), (cx_, cy_ + 18), (cx_ + 20, cy_ + 8)], w=5)
    S.anchor('head', cx_ - 84, cy_ - 72); S.anchor('middle', cx_, cy_ + 30); S.anchor('lower', cx_ + 80, cy_ + 40); S.anchor('seed', cx_, cy_)
    S.fig('dolphin', 'actor', mouth=True, note='a black mouth line')
    dx, dy = 800, 420
    dol = [(dx - 120, dy + 60), (dx - 80, dy - 20), (dx, dy - 62), (dx + 80, dy - 30), (dx + 130, dy + 40), (dx + 100, dy + 46), (dx + 60, dy + 4), (dx, dy - 14), (dx - 60, dy + 20), (dx - 92, dy + 70)]
    P('#6f7f94').fill(dol, round_=True)
    P('#6f7f94', 16).path([(dx - 10, dy - 56), (dx - 2, dy - 100), (dx + 30, dy - 50)], w=16)
    P('#6f7f94', 16).path([(dx - 104, dy + 62), (dx - 150, dy + 60), (dx - 120, dy + 96)], w=16)
    bk.blobs([(dx + 92, dy + 4)], 5, jitter=0.1)
    bk.path([(dx + 104, dy + 26), (dx + 126, dy + 36)], w=5)
    S.anchor('head', dx - 2, dy - 98); S.anchor('middle', dx, dy - 20); S.anchor('lower', dx - 122, dy + 94); S.anchor('seed', dx, dy - 36)
    S.fig('child with a swim ring', 'actor', mouth=True, note='a black smile')
    sx, sy = 1130, 545
    P('#ef8a1d', 22).path([(sx - 60, sy + 20), (sx - 30, sy + 42), (sx + 30, sy + 42), (sx + 62, sy + 18)], w=24)
    P('#f0b89a').fill(lumpy(circle_pts(sx, sy - 20, 38, 38), R))
    P('#f0b89a', 14).path([(sx - 40, sy), (sx - 86, sy - 50)], w=14)
    P('#f0b89a', 14).path([(sx + 40, sy), (sx + 84, sy - 54)], w=14)
    P('#2b2b30', 12).path([(sx - 30, sy - 44), (sx, sy - 60), (sx + 30, sy - 44)], w=13)
    bk.blobs([(sx - 13, sy - 24), (sx + 13, sy - 24)], 4, jitter=0.1)
    bk.path([(sx - 14, sy - 6), (sx, sy + 2), (sx + 14, sy - 6)], w=5)
    S.anchor('head', sx, sy - 58); S.anchor('middle', sx, sy - 2); S.anchor('lower', sx, sy + 44); S.anchor('seed', sx, sy - 20)
    S.fig('sailing boat', 'actor')
    P('#d8362b').fill([(250, 470), (460, 466), (425, 525), (285, 527)])
    bk.path([(350, 468), (352, 250)], w=7)
    S.tool('paint', '#f6f4ec', 20).fill([(365, 265), (367, 452), (480, 450)])
    S.tool('paint', '#f1c21b', 20).fill([(338, 300), (336, 452), (262, 452)])
    S.anchor('head', 352, 254); S.anchor('middle', 400, 420); S.anchor('lower', 350, 524); S.anchor('seed', 350, 495)
    for nm, (gx, gy_) in (('gull left', (560, 150)), ('gull right', (1000, 200))):
        S.fig(nm, 'actor', mouth=False, note='two wing strokes, no face')
        bk.path([(gx - 60, gy_ + 6), (gx - 30, gy_ - 26), (gx, gy_ + 4), (gx + 32, gy_ - 26), (gx + 62, gy_ + 4)], w=8)
        S.anchor('head', gx - 30, gy_ - 24); S.anchor('middle', gx, gy_ + 2); S.anchor('lower', gx + 60, gy_ + 4)
    S.fig('sandcastle', 'scenery')
    sc = P('#b98a3c')
    sc.fill([(960, 770), (1160, 766), (1166, 900), (954, 904)])
    for tx in (975, 1060, 1145):
        sc.fill([(tx - 26, 700), (tx + 26, 700), (tx + 28, 780), (tx - 28, 780)])
    bk.path([(1060, 702), (1061, 640)], w=5)
    P('#d8362b', 12).fill([(1064, 640), (1112, 654), (1064, 672)])
    P('#5a3d1c', 14).fill([(1040, 850), (1082, 848), (1082, 902), (1040, 902)])
    S.fig('parasol', 'scenery')
    bk.path([(1290, 700), (1296, 930)], w=8)
    par = [(1170, 705), (1200, 640), (1290, 600), (1380, 640), (1408, 702)]
    P('#d8362b').fill(par + [(1290, 690)], round_=False)
    for px_ in (1235, 1345):
        S.tool('paint', '#f6f4ec', 14).path([(px_, 700), (px_ + (1290 - px_) * 0.6, 615)], w=18)
    S.fig('ball', 'prop')
    P('#f6f4ec').fill(lumpy(circle_pts(500, 910, 40, 40), R, 0.03))
    P('#2f6fc4', 12).path([(470, 890), (500, 912), (528, 936)], w=13)
    P('#d8362b', 12).path([(474, 930), (500, 910), (522, 882)], w=13)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='painted sun with rays'))
    yel = P('#f6c915')
    yel.fill(lumpy(circle_pts(1270, 120, 64, 62), R))
    for i in range(8):
        a = i * 0.8 + 0.1
        yel.path([(1270 + 88 * math.cos(a), 120 + 88 * math.sin(a)), (1270 + 135 * math.cos(a), 120 + 135 * math.sin(a))], w=13)
    S.fig('cloud', 'scenery')
    S.tool('paint', '#f8f7f2', 30).fill(lumpy([(110, 150), (170, 95), (260, 110), (330, 80), (400, 140), (340, 190), (180, 195)], R, 0.04), round_=True)
    S.bgseeds = [('sea under the sailing boat', 200, 560), ('sea by the dolphin', 640, 520), ('sand under the child', 300, 975), ('sky', 760, 120)]
    spec = dict(size=(1250, 930), up='top', full=False, fit=0.97, rot=2.2, dx=0.0, dy=0.0, table='darkwood', light_angle=200, gradient=0.2, wave=0.9, wave_scale=230, crumple=0.5, crumple_cells=30,
                lift=6, wb='#fff3e0', exposure=0.9, noise=0.014)
    meta = dict(
        age='about 5 to 6', media='poster paint',
        profile=['movement: all kinds (walks on sand, swims, floats, flies)', 'scenery: beach with sea, sand and sky as painted bands', 'painted figures on painted ground, no paper between them', 'table on all sides: paper-crop case', 'light source: sun'],
        photo="upright (landscape), turned a little; dark wooden table visible on all sides; paper wavy from the paint.",
        actors="**Actors (7):** the child with a bucket and the crab on the sand, the dolphin and the child with a swim ring in the sea, the sailing boat, two gulls in the sky.",
        background="**Background elements:** the sandcastle with a flag, the parasol, the sun, the white cloud; **props:** the beach ball; the painted sky, sea and sand bands and the white wave strokes are textures.",
        hard="the whole sheet is painted: every figure lies on a painted band, so there is no paper to separate it; the cloud and the sail are white paint on blue; the dolphin is grey on blue with low contrast; the swimmer's ring and the hull sit in the sea colour; the sandcastle is a darker sand colour on sand.",
        ideal="each figure cut from its band by colour; the sailing boat with mast and both sails; the dolphin with fin and tail; the three bands stay as the backdrop without figure-shaped holes.",
        acceptable="the sandcastle or the dolphin need a lasso; a rim of sea colour around the swimmer, removed with one \"refine edge\".")
    return S, spec, meta


# ------------------------------------------------------------------------------------------------
@scene
def road_by_the_river_sideways(seed=178):
    S = Sheet(True, seed, paper='#f7f6f1')
    R = S.rng
    g = S.tool('graphite', '#4c4c54', 4.2, a=0.62, twice=0.4)
    pc = lambda c, a=0.42: S.tool('pencil', c, 4.5, a=a)
    S.texture()
    pc('#b4b4bc', 0.22).fill([(0, 506), (1414, 502), (1414, 658), (0, 662)], angle=0.02, over=5, reach=240)
    for x in range(30, 1400, 130):
        g.line(x, 582 + R.normal() * 2, x + 60, 581 + R.normal() * 2, wob=0.2, pressure=0.8)
    S.fig('cow', 'actor', mouth=True, note='a mouth line on the muzzle')
    cx_, cy_ = 300, 400
    body = [(cx_ - 110, cy_ - 40), (cx_ + 100, cy_ - 44), (cx_ + 116, cy_ + 30), (cx_ - 112, cy_ + 34)]
    g.poly(body, round_=True)
    for (sx, sy, sr) in ((cx_ - 50, cy_ - 10, 26), (cx_ + 40, cy_ + 5, 30), (cx_ + 80, cy_ - 30, 14)):
        pc('#3a3a40', 0.55).fill(lumpy(circle_pts(sx, sy, sr, sr * 0.75, 10), R, 0.12), over=2, solid=False)
    g.oval(cx_ - 140, cy_ - 50, 36, 32)
    g.oval(cx_ - 156, cy_ - 34, 22, 15, n=6)
    g.dot(cx_ - 150, cy_ - 58, 4); g.dot(cx_ - 128, cy_ - 60, 4)
    g.path([(cx_ - 168, cy_ - 30), (cx_ - 156, cy_ - 26), (cx_ - 144, cy_ - 30)], wob=0.2)
    g.path([(cx_ - 160, cy_ - 78), (cx_ - 172, cy_ - 100)]); g.path([(cx_ - 122, cy_ - 80), (cx_ - 112, cy_ - 102)])
    for lx in (-90, -60, 60, 92):
        g.line(cx_ + lx, cy_ + 32, cx_ + lx - 2, cy_ + 92, wob=0.3)
    pc('#e889b6', 0.5).fill([(cx_ - 10, cy_ + 34), (cx_ + 30, cy_ + 34), (cx_ + 22, cy_ + 56), (cx_ - 2, cy_ + 56)], over=2, solid=False)
    g.path([(cx_ + 114, cy_ - 30), (cx_ + 150, cy_ + 10), (cx_ + 146, cy_ + 50)])
    S.anchor('head', cx_ - 172, cy_ - 100); S.anchor('middle', cx_, cy_ + 33); S.anchor('lower', cx_ - 60, cy_ + 90)
    S.fig('sheep', 'actor', mouth=False, note='two eyes, no mouth drawn')
    sx, sy = 640, 430
    cloud(g, sx, sy, 130, 80, 7)
    g.oval(sx - 72, sy - 14, 22, 20)
    g.dot(sx - 78, sy - 18, 3); g.dot(sx - 66, sy - 18, 3)
    for lx in (-36, -14, 18, 40):
        g.line(sx + lx, sy + 38, sx + lx, sy + 68, wob=0.2)
    S.anchor('head', sx - 72, sy - 32); S.anchor('middle', sx, sy + 40); S.anchor('lower', sx + 18, sy + 66)
    S.fig('tractor', 'actor')
    tx, ty = 430, 560
    shape(g, pc('#3aa152', 0.5), [(tx - 110, ty - 10), (tx + 20, ty - 14), (tx + 24, ty + 50), (tx - 112, ty + 52)])
    shape(g, pc('#3aa152', 0.5), [(tx + 20, ty - 80), (tx + 100, ty - 82), (tx + 104, ty + 50), (tx + 22, ty + 52)])
    g.poly([(tx + 34, ty - 68), (tx + 90, ty - 68), (tx + 90, ty - 20), (tx + 34, ty - 20)], solid=False)
    g.line(tx - 80, ty - 12, tx - 82, ty - 60, wob=0.2)
    wheel(g, pc('#3a3a40', 0.5), tx + 62, ty + 56, 44)
    wheel(g, pc('#3a3a40', 0.5), tx - 78, ty + 72, 27)
    S.anchor('head', tx + 60, ty - 82); S.anchor('middle', tx - 40, ty + 50); S.anchor('lower', tx + 62, ty + 98)
    S.fig('lorry', 'actor')
    lx_, ly_ = 1010, 560
    shape(g, pc('#d8372c', 0.5), [(lx_ - 150, ly_ - 76), (lx_ + 50, ly_ - 80), (lx_ + 54, ly_ + 54), (lx_ - 152, ly_ + 58)])
    shape(g, pc('#3566c4', 0.5), [(lx_ + 54, ly_ - 34), (lx_ + 120, ly_ - 36), (lx_ + 150, ly_ + 6), (lx_ + 152, ly_ + 54), (lx_ + 56, ly_ + 56)])
    g.poly([(lx_ + 66, ly_ - 24), (lx_ + 112, ly_ - 26), (lx_ + 134, ly_ + 6), (lx_ + 66, ly_ + 8)], solid=False)
    for wx in (lx_ - 100, lx_ - 20, lx_ + 104):
        wheel(g, pc('#3a3a40', 0.5), wx, ly_ + 66, 28)
    S.anchor('head', lx_ - 50, ly_ - 78); S.anchor('middle', lx_ - 50, ly_ + 56); S.anchor('lower', lx_ - 20, ly_ + 92)
    S.fig('angler', 'actor', mouth=True, note='a smile')
    hs = person(g, 1230, 742, 170, fill=pc('#8a5a33', 0.5), legfill=pc('#3566c4', 0.5), mouth='smile', hair=g, arms=((-0.3, 0.1), (0.2, 0.2)))
    g.line(hs[0][0], hs[0][1], 1060, 600 + 76, wob=0.3)
    g.path([(1060, 676), (1050, 760), (1046, 840)], pressure=0.7)
    S.anchor('lower', 1236, 738)
    S.fig('canoe with two paddlers', 'actor', mouth=True, note='two smiles')
    kx, ky = 470, 850
    hull = [(kx - 190, ky - 6), (kx - 150, ky + 40), (kx + 150, ky + 38), (kx + 196, ky - 10), (kx, ky + 4)]
    pc('#ef8a1d', 0.5).fill(hull, over=3)
    g.path(hull + [hull[0]], solid=True)
    for i, px_ in enumerate((kx - 70, kx + 70)):
        g.oval(px_, ky - 70, 25, 26)
        face(g, px_, ky - 68, 21, mouth='smile')
        shape(g, pc(['#3aa152', '#7a4fb5'][i], 0.5), [(px_ - 20, ky - 44), (px_ + 20, ky - 44), (px_ + 22, ky), (px_ - 22, ky)], over=2)
        g.line(px_ + 20, ky - 30, px_ + 52, ky - 10, wob=0.2)
        g.line(px_ + 40, ky - 64, px_ + 66, ky + 66, wob=0.2)
        g.oval(px_ + 68, ky + 78, 9, 18, n=5)
    S.anchor('head', kx - 70, ky - 96); S.anchor('middle', kx, ky + 4); S.anchor('lower', kx, ky + 38)
    S.fig('duck family', 'actor', mouth=True, note='orange beaks')
    for i, (dx, dy, sc) in enumerate(((880, 880, 1.0), (970, 900, 0.5), (1020, 895, 0.5), (1068, 902, 0.5))):
        S.xf = (sc, dx, dy)
        db = [(dx - 60, dy), (dx - 34, dy - 30), (dx + 30, dy - 30), (dx + 66, dy - 44), (dx + 50, dy + 6), (dx - 16, dy + 18)]
        pc('#f3d23b' if i else '#9a6233', 0.5).fill(db, round_=True, over=2)
        g.path(db + [db[0]], solid=True)
        g.oval(dx - 54, dy - 46, 22, 21)
        g.dot(dx - 60, dy - 50, 3)
        pc('#ef8a1d', 0.85).path([(dx - 74, dy - 46), (dx - 100, dy - 40), (dx - 74, dy - 34)], smooth=False)
        S.xf = None
    S.anchor('head', 826, 812); S.anchor('middle', 890, 850); S.anchor('lower', 864, 898)
    S.fig('fish', 'actor', mouth=False, note='an eye, no mouth drawn')
    fx, fy = 1250, 930
    fb = [(fx - 50, fy), (fx, fy - 26), (fx + 44, fy), (fx, fy + 26)]
    pc('#d8372c', 0.5).fill(fb, round_=True, over=2)
    g.path(fb + [fb[0]], solid=True)
    g.path([(fx + 42, fy), (fx + 78, fy - 24), (fx + 76, fy + 24), (fx + 44, fy + 2)], smooth=False, solid=True)
    g.dot(fx - 26, fy - 6, 4)
    S.anchor('head', fx, fy - 26); S.anchor('middle', fx + 44, fy); S.anchor('lower', fx, fy + 26)
    S.fig('heron', 'actor', mouth=True, note='a long beak')
    hx, hy = 520, 120
    g.oval(hx, hy, 60, 20, n=8)
    g.path([(hx - 20, hy - 14), (hx - 40, hy - 80), (hx + 60, hy - 60), (hx + 30, hy - 16)], solid=True)
    g.path([(hx - 56, hy - 4), (hx - 110, hy - 26), (hx - 130, hy - 14)])
    g.oval(hx - 140, hy - 14, 12, 10, n=5)
    pc('#ef8a1d', 0.85).path([(hx - 150, hy - 16), (hx - 190, hy - 8), (hx - 150, hy - 8)], smooth=False)
    g.line(hx + 56, hy + 4, hx + 130, hy + 22, wob=0.2); g.line(hx + 56, hy + 8, hx + 128, hy + 32, wob=0.2)
    S.anchor('head', hx - 40, hy - 78); S.anchor('middle', hx, hy + 18); S.anchor('lower', hx + 128, hy + 30)
    S.fig('tree', 'scenery')
    shape(g, pc('#7a4e2c', 0.5), [(905, 330), (940, 328), (946, 480), (900, 482)], over=3)
    pc('#3aa152', 0.45).fill(lumpy(circle_pts(922, 250, 100, 95, 14), R), round_=True, over=6)
    cloud(g, 922, 250, 215, 200, 7)
    S.fig('sun', 'scenery', light=dict(kind='sun', shining=True, name='sun with rays'))
    sun(S.tool('pencil', '#e6a514', 4.4, a=0.75, twice=0.4), 1280, 100, 60, rays=10, fill=pc('#f1c40f', 0.6))
    S.fig('cloud', 'scenery')
    cloud(g, 180, 110, 230, 95, 6)
    S.texture()
    S.bgseeds = [('river scribble under the canoe', 300, 930), ('road scribble under the lorry', 1000, 640), ('meadow scribble under the cow', 300, 480), ('river bank line', 700, 742)]
    g.path([(0, 262), (250, 240), (520, 268), (800, 244), (1100, 266), (1414, 250)])       # hills
    for p in ([(0, 272), (140, 270), (140, 498), (0, 498)], [(470, 272), (552, 270), (552, 498), (470, 498)], [(552, 270), (812, 268), (812, 372), (552, 374)], [(730, 380), (812, 380), (812, 498), (730, 498)],
              [(1040, 266), (1414, 262), (1414, 498), (1040, 498)], [(150, 272), (460, 272), (460, 300), (150, 300)]):
        pc('#7cc06a', 0.3).fill(p, angle=R.uniform(0.0, 0.16), over=6, reach=230)
    g.path([(0, 504), (700, 500), (1414, 500)], wob=0.8); g.path([(0, 662), (700, 660), (1414, 656)], wob=0.8)
    pc('#4c9a3f', 0.45).fill([(0, 668), (1414, 662), (1414, 738), (0, 740)], angle=1.2, over=6, reach=60)
    g.path([(0, 744), (400, 740), (900, 746), (1414, 740)], wob=1.0)
    for p in ([(10, 752), (270, 752), (260, 990), (10, 990)], [(270, 900), (700, 900), (760, 990), (270, 990)], [(680, 752), (1190, 752), (1180, 830), (700, 820)], [(1100, 840), (1400, 830), (1400, 890), (1120, 890)],
              [(760, 930), (1180, 940), (1180, 990), (780, 990)], [(1330, 900), (1400, 900), (1400, 990), (1340, 990)]):
        pc('#5aa6e4', 0.32).fill(p, angle=R.uniform(-0.1, 0.1), over=8, reach=220)
    for (wx, wy) in ((120, 800), (760, 790), (1280, 800), (200, 960), (980, 960)):
        g.zig(wx, wy, wx + 80, wy + 2, 6, 6, smooth=True, pressure=0.7)
    spec = dict(size=(1160, 1560), up='left', full=False, fit=1.07, rot=-2.0, dx=0.04, dy=-0.03, table='wood', light_angle=30, gradient=0.22, wave=0.5, crumple=0.6, crumple_cells=40,
                lift=4, wb='#fbf5ea', exposure=0.9, noise=0.014, smudge=0.5)
    meta = dict(
        age='about 9', media='graphite pencil outlines with coloured pencil fills',
        profile=["sideways (up is the photo's left side)", 'movement: walks, drives, floats, swims, flies in one picture', 'scenery in bands: sky, meadow, road, river bank, river', 'pencil outlines on scribbled ground', 'table at two edges; light source: sun'],
        photo="sideways (the drawing's up is the photo's left side); lightly creased sheet, wooden table at the left and at the bottom.",
        actors="**Actors (9):** the cow and the sheep on the meadow, the tractor and the lorry on the road, the angler on the river bank, the canoe with two paddlers, the duck with three ducklings and the fish in the river, the heron in the sky.",
        background="**Background elements:** the tree, the sun, the cloud; the hill line, meadow, grey road with dashes, river bank and the blue river scribble are textures.",
        hard="grey pencil outlines on coloured scribbles in every band; the vehicles' wheels stand in the grey road scribble (grey on grey); the angler's rod and line cross the bank line into the river; the paddles reach into the water scribble; the ducklings are small and close together; the sheep is an open wool outline.",
        ideal="each animal and vehicle as one figure without its band's scribble; the canoe with both paddlers and paddles; the duck family as one group (or four figures); the angler with rod and line.",
        acceptable="road scribble on the wheels, removed with one \"refine edge\"; the fishing line dropped; the ducklings merged with the duck.")
    return S, spec, meta
