#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Photograph the stage's light with other ways to add the lights up (docs/evaluations/light-overlap-research.md).

  python3 test/eval/looks/light_variants/light_variants.py <folder> [now soft a b c d] [--only one-,room]

For each variant the lights' part of `shaders/stage_grade.frag` (from the first limit comment to
`void main`) is replaced by `<variant>.glsl`, `light_pictures_test.dart` writes its pictures to
`<folder>/<variant>/`, and the shader is put back. `d` also swaps the glow sprites' drawing in `light_glow.dart`, put back too. `soft` is
the shader as it is. Needs flutter on the PATH.
"""
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
SHADER = ROOT / "shaders" / "stage_grade.frag"
GLOW = ROOT / "lib/features/theater/effects/presentation/light_glow.dart"
START, END = "// The soft limit of lights that overlap", "void main() {"
LIT = "  rgb = clamp(rgb * light, 0.0, 1.0);\n"

# Variant d also caps the glow sprites drawn above the shader (`LightGlow`), all but the sun's and
# the stars': (old, new) texts.
GLOW_EDITS = {
    "d": [
        (
            """    final soft = (
      key: key,
      halo: circle([""",
            """    // The moon's colour is nearly white already.
    final m = look.kind == LightSourceKind.moon ? 0.55 : 1.0;
    final soft = _capped
        ? (
            key: key,
            halo: circle([
              for (final a in const [0.50, 0.40, 0.23, 0.10, 0.03, 0.0])
                colour.withValues(alpha: a),
            ], const [0, 0.14, 0.34, 0.55, 0.78, 1]),
            core: circle([
              ui.Color.lerp(_deep(colour), const ui.Color(0xFFFFFFFF),
                      look.kind == LightSourceKind.window ? 0 : 0.4)!
                  .withValues(alpha: 0.9 * m),
              _deep(colour).withValues(alpha: 0.8 * m),
              _deep(colour).withValues(alpha: 0.35 * m),
              _deep(colour).withValues(alpha: 0),
            ], const [0, 0.24, 0.6, 1]),
          )
        : (
      key: key,
      halo: circle([""",
        ),
        (
            """    canvas
      ..drawImageRect(soft.halo, _softSource,
          ui.Rect.fromCircle(center: c, radius: r), paint)
""",
            """    // By day the glow is weak: its halo shows 1.8 times as strong, at most in full.
    final haloPaint = ui.Paint()
      ..color = ui.Color.fromRGBO(
          0, 0, 0, (_capped ? 1.8 * s : s).clamp(0.0, 1.0))
      ..filterQuality = ui.FilterQuality.low;
    canvas
      ..drawImageRect(soft.halo, _softSource,
          ui.Rect.fromCircle(center: c, radius: r), haloPaint)
""",
        ),
        (
            """          paint..blendMode = ui.BlendMode.plus);
  }
""",
            """          paint
            ..blendMode = _capped ? ui.BlendMode.screen : ui.BlendMode.plus);
  }

  /// [c] with its weaker channels weaker still: a screen of it warms more than it whitens.
  static ui.Color _deep(ui.Color c) =>
      ui.Color.from(alpha: 1, red: c.r * c.r, green: c.g * c.g, blue: c.b * c.b);

  bool get _capped =>
      look.kind != LightSourceKind.sun && look.kind != LightSourceKind.star;
""",
        ),
        (
            """    // Line art has little ink to grow from: the halo is drawn three times over.
""",
            """    if (_capped) {
      // The halo, then the art itself over it, lit in the glow's colour, then a small core.
      layer(reach, 0.95 * s, ui.BlendMode.srcOver);
      layer(reach * 0.5, 0.9 * s, ui.BlendMode.srcOver);
      canvas.drawImageRect(
          image,
          ui.Offset.zero &
              ui.Size(image.width.toDouble(), image.height.toDouble()),
          box,
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, s.clamp(0.0, 1.0))
            ..colorFilter = ui.ColorFilter.mode(colour, ui.BlendMode.modulate)
            ..filterQuality = ui.FilterQuality.medium);
      final r = sourceRadius * 0.9;
      canvas.saveLayer(box, ui.Paint()..blendMode = ui.BlendMode.screen);
      canvas.drawCircle(
          box.center,
          r,
          ui.Paint()
            ..shader = ui.Gradient.radial(box.center, r, [
              ui.Color.lerp(colour, const ui.Color(0xFFFFFFFF), 0.5)!
                  .withValues(alpha: 0.75 * s),
              colour.withValues(alpha: 0.5 * s),
              colour.withValues(alpha: 0.3 * s),
            ], const [0, 0.4, 1]));
      canvas.drawImageRect(
          image,
          ui.Offset.zero &
              ui.Size(image.width.toDouble(), image.height.toDouble()),
          box,
          ui.Paint()..blendMode = ui.BlendMode.dstIn);
      canvas.restore();
      if (mirrored) canvas.restore();
      return;
    }
    // Line art has little ink to grow from: the halo is drawn three times over.
""",
        ),
    ],
}


def glow(source: str, name: str) -> str:
    for old, new in GLOW_EDITS.get(name, []):
        assert source.count(old) == 1, old
        source = source.replace(old, new)
    return source


def variant(source: str, name: str) -> str:
    if name == "soft":
        return source
    part = (HERE / f"{name}.glsl").read_text()
    begin, end = source.index(START), source.index(END)
    made = source[:begin] + part + "\n" + source[end:]
    if "overPicture" in part:
        assert LIT in made
        made = made.replace(LIT, LIT + "  rgb = overPicture(rgb);\n")
    return made


def main() -> int:
    args = sys.argv[1:]
    only = ""
    if "--only" in args:
        at = args.index("--only")
        only = args[at + 1]
        del args[at:at + 2]
    if not args:
        print(__doc__)
        return 2
    out, names = Path(args[0]).resolve(), args[1:] or ["now", "soft", "a", "b", "c", "d"]
    source, glows = SHADER.read_text(), GLOW.read_text()
    try:
        for name in names:
            SHADER.write_text(variant(source, name))
            GLOW.write_text(glow(glows, name))
            env = dict(os.environ, KRITZEL_LIGHT_PICTURES=str(out / name))
            if only:
                env["KRITZEL_LIGHT_ONLY"] = only
            run = subprocess.run(["flutter", "test", "--enable-impeller", "test/eval/looks/light_pictures_test.dart"],
                                 cwd=ROOT, env=env, capture_output=True, text=True)
            print(name, run.stdout.strip().splitlines()[-1])
            if run.returncode:
                print(run.stdout[-3000:], run.stderr[-1000:])
                return run.returncode
    finally:
        SHADER.write_text(source)
        GLOW.write_text(glows)
    return 0


if __name__ == "__main__":
    sys.exit(main())
