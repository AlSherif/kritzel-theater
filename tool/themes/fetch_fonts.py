#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fetch the look's five reading fonts (plan themes-module, T3; design system section 13) from github.com/google/fonts
at one pinned commit into assets/themes/fonts/<family>/: the font file, its licence text as LICENSE.txt and a
credits.txt made from the font's METADATA.pb. Writes assets/themes/fonts/sources.json with every file's URL and SHA-256.

The fonts are committed (they are small and the app needs them in every build); this script is how they got there and
how a later update is made. A second run rewrites the same bytes.

    python3 tool/themes/fetch_fonts.py           # fetch and write
    python3 tool/themes/fetch_fonts.py --check   # no network: every file matches sources.json (exit 1 if not)

Every licence must be Apache-2.0 or OFL-1.1 (the owner's rule for fonts, 2026-12-22); the script stops otherwise.
"""
import argparse
import hashlib
import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "themes" / "fonts"
COMMIT = "d50d12f162efc7bde4ce60f64b03949c56c9f317"  # google/fonts main, 2026-12-28
RAW = f"https://raw.githubusercontent.com/google/fonts/{COMMIT}"

# family (as pubspec.yaml and presets.json name it) -> (folder in google/fonts, font file, licence file, licence); a
# font file with brackets in its name is kept under a plain name (LOCAL_NAMES)
LOCAL_NAMES = {"PlaypenSans[wght].ttf": "PlaypenSans-Variable.ttf"}
FONTS = {
    "Chewy": ("apache/chewy", "Chewy-Regular.ttf", "LICENSE.txt", "Apache-2.0"),
    "Schoolbell": ("apache/schoolbell", "Schoolbell-Regular.ttf", "LICENSE.txt", "Apache-2.0"),
    "PermanentMarker": ("apache/permanentmarker", "PermanentMarker-Regular.ttf", "LICENSE.txt", "Apache-2.0"),
    "ComingSoon": ("apache/comingsoon", "ComingSoon-Regular.ttf", "LICENSE.txt", "Apache-2.0"),
    "PlaypenSans": ("ofl/playpensans", "PlaypenSans[wght].ttf", "OFL.txt", "OFL-1.1"),
}


def fetch(url):
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read()


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def check_licence(family, licence, text):
    if licence == "Apache-2.0" and "Apache License" in text and "Version 2.0" in text:
        return
    if licence == "OFL-1.1" and "SIL OPEN FONT LICENSE VERSION 1.1" in text.upper():
        return
    sys.exit(f"{family}: the licence text is not {licence}; stop (only Apache-2.0 and OFL-1.1 are allowed for fonts)")


def credits(family, folder, file, licence, metadata):
    name = re.search(r'^name:\s*"([^"]+)"', metadata, re.M)
    designer = re.search(r'^designer:\s*"([^"]+)"', metadata, re.M)
    copyright_ = re.search(r'copyright:\s*"([^"]+)"', metadata)
    lines = [
        f"{name.group(1) if name else family}",
        f"Designer: {designer.group(1) if designer else 'see the licence'}",
    ]
    if copyright_:
        lines.append(copyright_.group(1))
    local = LOCAL_NAMES.get(file)
    lines += [
        f"Licence: {licence} (the full text is in LICENSE.txt beside this file)",
        f"Source: https://github.com/google/fonts/tree/{COMMIT}/{folder} ({file}, unchanged"
        + (f", kept as {local})" if local else ")"),
        "Used in Kritzel-Theater as a reading font (design system section 13).",
    ]
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="verify the files against sources.json, no network")
    args = parser.parse_args()
    sources_path = OUT / "sources.json"
    if args.check:
        sources = json.loads(sources_path.read_text())
        bad = [f["path"] for f in sources["files"] if not (ROOT / f["path"]).exists()
               or sha256((ROOT / f["path"]).read_bytes()) != f["sha256"]]
        for path in bad:
            print(f"differs or missing: {path}")
        return 1 if bad else 0
    files = []
    for family, (folder, file, licence_file, licence) in FONTS.items():
        target = OUT / family
        target.mkdir(parents=True, exist_ok=True)
        font = fetch(f"{RAW}/{folder}/{file}")
        licence_text = fetch(f"{RAW}/{folder}/{licence_file}").decode("utf-8")
        check_licence(family, licence, licence_text)
        metadata = fetch(f"{RAW}/{folder}/METADATA.pb").decode("utf-8")
        local = LOCAL_NAMES.get(file, file)
        (target / local).write_bytes(font)
        (target / "LICENSE.txt").write_text(licence_text)
        (target / "credits.txt").write_text(credits(family, folder, file, licence, metadata))
        for name, url in [(local, f"{RAW}/{folder}/{file}"), ("LICENSE.txt", f"{RAW}/{folder}/{licence_file}")]:
            data = (target / name).read_bytes()
            files.append({"family": family, "path": (target / name).relative_to(ROOT).as_posix(), "url": url,
                          "sha256": sha256(data), "size": len(data), "licence": licence})
        print(f"{family}: {len(font):,} bytes, {licence}")
    sources_path.write_text(json.dumps({
        "description": "The reading fonts as fetched by tool/themes/fetch_fonts.py from google/fonts at one commit "
                       "(plan themes-module, T3). credits.txt beside each font is made by the script.",
        "repository": "https://github.com/google/fonts",
        "commit": COMMIT,
        "files": files,
    }, indent=2) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
