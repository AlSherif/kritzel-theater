#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Make the pen fonts' stroke data (plan themes-module, T3; design system sections 5 and 13): fetches each single-line
SVG font at a pinned revision (not committed), flattens its glyphs into polylines and writes
assets/themes/strokes/<id>.json beside <id>.LICENSE.txt and <id>.credits.txt.

    python3 tool/themes/strokes/convert.py

The ids are ours (`hsans`, `tech`, `osmo`, `relief`): the data is a changed form of the fonts, and OFL-1.1 forbids a
changed font from carrying a reserved font name (Decision 7); the credits name the original fonts as sources. Data made
from an OFL font stays under OFL-1.1 and says so; Hershey Sans keeps the Hershey fonts' terms with their credit lines
(Decision 8, owner 2026-12-25). Cleaned up from the design work's fontconv.py (rounds 3 and 4).

A stroke file:
    {"format": "kritzel-theater.themes.strokes", "version": 1, "id": "tech", "licence": "OFL-1.1",
     "source": "...", "unitsPerEm": 1000, "ascent": 800, "descent": -200, "scale": 1.42, "advance": 378,
     "glyphs": {"A": [advance, "x,y x,y …;x,y …"], …}}
Each glyph is its advance and its strokes, separated by ";", each a list of "x,y" points in font units with y down
(the baseline at 0). "scale" is how much larger than its units the font is drawn to match the others (the look check's
factor).
"""
import html
import json
import math
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets" / "themes" / "strokes"

EMS = "https://gitlab.com/oskay/svg-fonts/-/raw/8c71f2d9e1a5292047bb88e5595a766241b82cc6/fonts"  # 2024-07-12
RELIEF = "https://raw.githubusercontent.com/isdat-type/Relief-SingleLine/01dfc5779ec1e9e4b288d96c6c96c23bfccbaf9d"
GOOGLE = "https://raw.githubusercontent.com/google/fonts/d50d12f162efc7bde4ce60f64b03949c56c9f317"

# The characters kept: printable ASCII, the German letters and a few common marks.
KEEP = set(chr(c) for c in range(32, 127)) | set("äöüÄÖÜßéèêàáçñíóú’‘‚„“”–—…·")

FONTS = {
    "hsans": {
        "svg": f"{EMS}/Hershey/HersheySans1.svg",
        "name": "Hershey Sans 1-stroke",
        "licence": "Hershey",
        "scale": 1.42,
        "credits": [
            "Hershey Sans 1-stroke, as distributed in the SVG fonts collection of Evil Mad Scientist Laboratories",
            "(https://gitlab.com/oskay/svg-fonts, fonts/Hershey/HersheySans1.svg). Converted to SVG fonts in 2019 by",
            "Windell H. Oskay, adapted from emergent.unpythonic.net/software/hershey by way of \"Hershey Fonts in SVG\"",
            "by Marty McGuire.",
            "",
            "The Hershey Fonts were originally created by Dr. A. V. Hershey while working at the U. S. National",
            "Bureau of Standards.",
            "The format of the Font data in this distribution was originally created by James Hurt, Cognition, Inc.,",
            "900 Technology Park Drive, Billerica, MA 01821.",
        ],
        # The terms are the SVG file's own metadata (see licence_of).
        "licence_text": None,
    },
    "tech": {
        "svg": f"{EMS}/EMS/EMSTech.svg",
        "name": "EMS Tech",
        "licence": "OFL-1.1",
        "scale": 1.42,
        "original": ("Architects Daughter", f"{GOOGLE}/ofl/architectsdaughter/OFL.txt"),
        "credits": [
            "EMS Tech, a single-line font by Sheldon B. Michaels, SVG font conversion by Windell H. Oskay, from the SVG",
            "fonts collection of Evil Mad Scientist Laboratories (https://gitlab.com/oskay/svg-fonts,",
            "fonts/EMS/EMSTech.svg), licensed under the SIL Open Font License 1.1.",
            "EMS Tech is a derivative of Architects Daughter by Kimberly Geswein, Kimberly Geswein Fonts",
            "(http://www.kimberlygeswein.com/; https://fonts.google.com/specimen/Architects+Daughter).",
        ],
    },
    "osmo": {
        "svg": f"{EMS}/EMS/EMSOsmotron.svg",
        "name": "EMS Osmotron",
        "licence": "OFL-1.1",
        "scale": 1.42,
        "original": ("Orbitron", f"{GOOGLE}/ofl/orbitron/OFL.txt"),
        "credits": [
            "EMS Osmotron, a single-line font by Sheldon B. Michaels, SVG font conversion by Windell H. Oskay, from the",
            "SVG fonts collection of Evil Mad Scientist Laboratories (https://gitlab.com/oskay/svg-fonts,",
            "fonts/EMS/EMSOsmotron.svg), licensed under the SIL Open Font License 1.1.",
            "EMS Osmotron is a derivative of Orbitron (Regular) by Matt McInerney, the League of Moveable Type",
            "(https://www.theleagueofmoveabletype.com; https://fonts.google.com/specimen/Orbitron).",
        ],
    },
    "relief": {
        "svg": f"{RELIEF}/fonts/open_svg/ReliefSingleLineSVG-Regular.svg",
        "name": "Relief SingleLine",
        "licence": "OFL-1.1",
        "scale": 1.0,
        "original": ("Relief SingleLine", f"{RELIEF}/OFL.txt"),
        "credits": [
            "Relief SingleLine by Tanguy Vanlaeys and the Relief SingleLine Project Authors",
            "(https://github.com/isdat-type/Relief-SingleLine, fonts/open_svg/ReliefSingleLineSVG-Regular.svg),",
            "licensed under the SIL Open Font License 1.1.",
        ],
    },
}


def fetch(url):
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read().decode("utf-8")


NUMBER = r"-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?"


def flatten(d):
    """The subpaths of an SVG path as polylines (curves cut into pieces of about 28 font units)."""
    toks = re.findall(r"[MmLlHhVvCcSsQqTtZz]|" + NUMBER, d)
    i, subs, cur = 0, [], None
    x = y = sx = sy = 0.0
    cmd, last = None, None

    def num():
        nonlocal i
        v = float(toks[i])
        i += 1
        return v

    def bezier(pts):
        length = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts, pts[1:]))
        n = max(2, int(math.ceil(length / 28)))
        out = []
        for k in range(1, n + 1):
            t, q = k / n, pts[:]
            while len(q) > 1:
                q = [(q[j][0] + (q[j + 1][0] - q[j][0]) * t, q[j][1] + (q[j + 1][1] - q[j][1]) * t)
                     for j in range(len(q) - 1)]
            out.append(q[0])
        return out

    while i < len(toks):
        if re.match(r"[A-Za-z]", toks[i]):
            cmd = toks[i]
            i += 1
        rel, c = cmd.islower(), cmd.upper()
        if c == "Z":
            if cur:
                cur.append((sx, sy))
            x, y, last = sx, sy, None
            continue
        if c == "M":
            nx, ny = num(), num()
            if rel:
                nx, ny = nx + x, ny + y
            x, y = sx, sy = nx, ny
            cur = [(x, y)]
            subs.append(cur)
            cmd, last = ("l" if rel else "L"), None
            continue
        if c in "LHV":
            if c == "L":
                nx, ny = num(), num()
                if rel:
                    nx, ny = nx + x, ny + y
            elif c == "H":
                nx, ny = num() + (x if rel else 0), y
            else:
                nx, ny = x, num() + (y if rel else 0)
            x, y, last = nx, ny, None
            cur.append((x, y))
            continue
        if c in "CSQT":
            count = {"C": 6, "S": 4, "Q": 4, "T": 2}[c]
            p = [num() for _ in range(count)]
            if rel:
                p = [v + (x if k % 2 == 0 else y) for k, v in enumerate(p)]
            if c == "C":
                pts, last = [(x, y), (p[0], p[1]), (p[2], p[3]), (p[4], p[5])], ("C", p[2], p[3])
            elif c == "S":
                c1 = (2 * x - last[1], 2 * y - last[2]) if last and last[0] == "C" else (x, y)
                pts, last = [(x, y), c1, (p[0], p[1]), (p[2], p[3])], ("C", p[0], p[1])
            elif c == "Q":
                pts, last = [(x, y), (p[0], p[1]), (p[2], p[3])], ("Q", p[0], p[1])
            else:
                c1 = (2 * x - last[1], 2 * y - last[2]) if last and last[0] == "Q" else (x, y)
                pts, last = [(x, y), c1, (p[0], p[1])], ("Q", c1[0], c1[1])
            cur.extend(bezier(pts))
            x, y = pts[-1]
            continue
        raise ValueError(f"path command {cmd} is not supported")
    return subs


def attr(text, name, default=None):
    m = re.search(rf'\s{name}="([^"]*)"', " " + text)
    return m.group(1) if m else default


def convert(svg):
    font = re.search(r"<font\s([^>]*)>", svg, re.S).group(1)
    face = re.search(r"<font-face\s([^>]*?)/?>", svg, re.S).group(1)
    advance0 = float(attr(font, "horiz-adv-x"))
    glyphs = {}
    for m in re.finditer(r"<glyph\s([^>]*?)/?>", svg, re.S):
        a = m.group(1)
        u = attr(a, "unicode")
        if u is None:
            continue
        ch = html.unescape(u)
        if len(ch) != 1 or ch not in KEEP or ch in glyphs:
            continue
        advance = float(attr(a, "horiz-adv-x", advance0))
        d = attr(a, "d", "")
        subs = flatten(d) if d.strip() else []
        strokes = ";".join(" ".join(f"{round(px)},{round(-py)}" for px, py in sub) for sub in subs if len(sub) > 1)
        glyphs[ch] = [round(advance), strokes]
    return {
        "unitsPerEm": round(float(attr(face, "units-per-em", "1000"))),
        "ascent": round(float(attr(face, "ascent", "800"))),
        "descent": round(float(attr(face, "descent", "-200"))),
        "advance": round(advance0),
        "glyphs": dict(sorted(glyphs.items())),
    }


def licence_of(font_id, spec, svg):
    if spec["licence"] == "Hershey":
        meta = re.search(r"<metadata>(.*?)</metadata>", svg, re.S).group(1)
        terms = meta[meta.index("The Hershey Fonts are"):].rstrip()
        if "may be used by anyone" not in terms:
            sys.exit(f"{font_id}: the Hershey terms were not found in the SVG's metadata; stop")
        return ("The stroke data in hsans.json is made from Hershey Sans 1-stroke and is distributed under the\n"
                "Hershey fonts' terms, quoted from the SVG font it was made from:\n\n" + terms.strip("\n") + "\n")
    name, url = spec["original"]
    ofl = fetch(url)
    if "SIL OPEN FONT LICENSE VERSION 1.1" not in ofl.upper():
        sys.exit(f"{font_id}: {url} is not the SIL Open Font License 1.1; stop")
    meta = re.search(r"<metadata>(.*?)</metadata>", svg, re.S)
    if meta and "Open Font License" not in meta.group(1) and "Copyright" not in meta.group(1):
        sys.exit(f"{font_id}: the SVG font names no licence; stop")
    lead = (f"The stroke data in {font_id}.json is made from {spec['name']} and stays under the SIL Open Font License,\n"
            f"Version 1.1. It carries none of the fonts' names: the app calls it \"{font_id}\" and shows no font name.\n")
    if name != spec["name"]:
        lead += f"{spec['name']} is a derivative of {name}; the licence notice of {name} follows.\n"
    if meta:
        lead += "\nThe SVG font's own notice:\n" + "\n".join(
            "    " + line.strip() for line in meta.group(1).strip().splitlines() if line.strip()) + "\n"
    return lead + "\n" + ofl


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for font_id, spec in FONTS.items():
        svg = fetch(spec["svg"])
        data = convert(svg)
        doc = {
            "format": "kritzel-theater.themes.strokes",
            "version": 1,
            "id": font_id,
            "licence": spec["licence"],
            "source": f"{spec['name']}: {spec['svg']}",
            "unitsPerEm": data["unitsPerEm"],
            "ascent": data["ascent"],
            "descent": data["descent"],
            "scale": spec["scale"],
            "advance": data["advance"],
            "glyphs": data["glyphs"],
        }
        (OUT / f"{font_id}.json").write_text(json.dumps(doc, ensure_ascii=False, separators=(",", ":")) + "\n")
        (OUT / f"{font_id}.LICENSE.txt").write_text(licence_of(font_id, spec, svg))
        (OUT / f"{font_id}.credits.txt").write_text("\n".join(
            spec["credits"] + ["", f"Stroke data made by tool/themes/strokes/convert.py from {spec['svg']}.",
                               f"Licence: {'the Hershey fonts’ terms' if spec['licence'] == 'Hershey' else 'OFL-1.1'}"
                               f" (the text is in {font_id}.LICENSE.txt beside this file)."]) + "\n")
        print(f"{font_id}: {len(data['glyphs'])} glyphs, {(OUT / f'{font_id}.json').stat().st_size:,} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
