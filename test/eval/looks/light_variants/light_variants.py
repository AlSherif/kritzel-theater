#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Photograph the stage's light with other ways to add the lights up (docs/evaluations/light-overlap-research.md).

  python3 test/eval/looks/light_variants/light_variants.py <folder> [now soft a b c] [--only one-,room]

For each variant the lights' part of `shaders/stage_grade.frag` (from the first limit comment to
`void main`) is replaced by `<variant>.glsl`, `light_pictures_test.dart` writes its pictures to
`<folder>/<variant>/`, and the shader is put back. `soft` is the shader as it is. Needs flutter on
the PATH.
"""
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
SHADER = ROOT / "shaders" / "stage_grade.frag"
START, END = "// The soft limit of lights that overlap", "void main() {"
LIT = "  rgb = clamp(rgb * light, 0.0, 1.0);\n"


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
    out, names = Path(args[0]).resolve(), args[1:] or ["now", "soft", "a", "b", "c"]
    source = SHADER.read_text()
    try:
        for name in names:
            SHADER.write_text(variant(source, name))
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
    return 0


if __name__ == "__main__":
    sys.exit(main())
