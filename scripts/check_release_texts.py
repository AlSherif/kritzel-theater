#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fail a store release while a legal text still holds a placeholder (plan privacy-and-store-texts).

The Impressum (assets/legal/impressum.json: the app's "About and legal", the website's imprint and
privacy policy) holds `<<…>>` placeholders until the owner fills in the postal address, the phone
(or ""), the VAT ID (or "") and the data protection authority (§ 5 DDG, the DSA trader details;
`TASKS.md`, "Owner steps before the beta"). The store texts in fastlane/metadata are checked too.

Without --strict every placeholder is reported as a warning (a GitHub Actions annotation in CI) and
the exit status is 0: CI runs it like this on every change. With --strict (CI on a release tag, and
before the website is published) a placeholder fails.

Run: python3 scripts/check_release_texts.py [--strict]
Self-test: python3 scripts/check_release_texts.py --self-test
"""
import argparse
import json
import os
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLACEHOLDER = re.compile(r"<<[^>]*>>")


def placeholders(root: Path) -> list:
    """(file, where, placeholder) for every placeholder left."""
    found = []
    impressum = root / "assets" / "legal" / "impressum.json"
    data = json.loads(impressum.read_text(encoding="utf-8"))
    for key, value in data.items():
        if key.startswith("_") or not isinstance(value, str):
            continue
        for m in PLACEHOLDER.finditer(value):
            found.append((impressum.relative_to(root).as_posix(), key, m.group(0)))
    meta = root / "fastlane" / "metadata"
    if meta.exists():
        for path in sorted(meta.rglob("*.txt")):
            for m in PLACEHOLDER.finditer(path.read_text(encoding="utf-8")):
                found.append((path.relative_to(root).as_posix(), "text", m.group(0)))
    return found


def self_test() -> int:
    failures = []

    def expect(name, ok):
        print(("ok   " if ok else "FAIL ") + name)
        if not ok:
            failures.append(name)

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "assets" / "legal").mkdir(parents=True)
        (root / "fastlane" / "metadata" / "ios" / "de-DE").mkdir(parents=True)
        legal = root / "assets" / "legal" / "impressum.json"
        legal.write_text(json.dumps({"_comment": "fill every <<…>>", "name": "<<OWNER_NAME>>",
                                     "phone": "", "city": "Köln"}), encoding="utf-8")
        found = placeholders(root)
        expect("a placeholder in the Impressum is found", [f[1] for f in found] == ["name"])
        expect("the comment and empty fields are ignored", len(found) == 1)
        legal.write_text(json.dumps({"name": "Erika Mustermann", "phone": ""}), encoding="utf-8")
        expect("a filled Impressum passes", placeholders(root) == [])
        (root / "fastlane" / "metadata" / "ios" / "de-DE" / "name.txt").write_text("<<NAME>>", encoding="utf-8")
        expect("a placeholder in a store text is found", len(placeholders(root)) == 1)
    print("self-test " + ("passed" if not failures else f"failed: {len(failures)}"))
    return 1 if failures else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--strict", action="store_true", help="fail while a placeholder is left (release)")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    found = placeholders(ROOT)
    annotate = os.environ.get("GITHUB_ACTIONS") == "true"
    level = "error" if args.strict else "warning"
    for file, where, placeholder in found:
        message = f"{file} ({where}): placeholder {placeholder} left; the owner fills it before a store release"
        print(f"::{level} file={file}::{message}" if annotate else f"release texts: {message}")
    print(f"release texts: {len(found)} placeholders left" + (" (not ready for a release)" if found else ""))
    return 1 if found and args.strict else 0


if __name__ == "__main__":
    sys.exit(main())
