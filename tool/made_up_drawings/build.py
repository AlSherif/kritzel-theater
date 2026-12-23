# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds the made-up photos of children's drawings (plan replace-real-drawings).

Usage: python build.py [--out <folder>] [scene name parts...]
Default folder: build/made_up_drawings at the repository root. Writes per scene the photo, its masks, truth.json,
meta.json, overlay.jpg and zones.jpg; then run finalize.py with the same --out for the combined files.
"""
import argparse
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from photo import export
from scenes import SCENES

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
parser = argparse.ArgumentParser()
parser.add_argument('--out', default=os.path.join(ROOT, 'build', 'made_up_drawings'))
parser.add_argument('only', nargs='*')
args = parser.parse_args()
OUT = args.out
os.makedirs(OUT, exist_ok=True)
for name, fn in SCENES.items():
    if args.only and not any(o in name for o in args.only):
        continue
    t = time.time()
    S, spec, meta = fn()
    truth, problems = export(name, S, spec, meta, OUT, S.rng.bit_generator.seed_seq.entropy)
    json.dump(meta, open(f'{OUT}/{name}/meta.json', 'w'), indent=1)
    print(f'{name}: {time.time() - t:.1f}s, {len(truth["masks"])} masks', problems or '')
