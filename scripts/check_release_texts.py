#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fail a store release while a legal text still holds a placeholder (plan privacy-and-store-texts).

The Impressum (assets/legal/impressum.json: the app's "About and legal", the website's imprint and
privacy policy) holds `<<…>>` placeholders until the owner fills in the postal address, the phone
(or ""), the VAT ID (or "") and the data protection authority (§ 5 DDG, the DSA trader details;
`TASKS.md`, "Owner steps before the beta"). The store texts in fastlane/metadata are checked too.

The repository is public (owner, 2026-12-26: option B): the private fields (name, street, postal
code, city, phone) stay placeholders in the committed file, and their values come from the
git-ignored assets/legal/impressum.local.json (scripts/write_impressum_local.py writes it from the
repository secrets in CI, or the owner writes it by hand), merged over the committed file here as in
every other reader (scripts/impressum.py).

Without --strict every placeholder is reported as a warning (a GitHub Actions annotation in CI) and
the exit status is 0: CI runs it like this on every change. With --strict (CI on a release tag, and
before the website is published) a placeholder fails. Either way it fails when the committed
Impressum holds a real value in a private field, or when the local file is tracked or not
git-ignored (the guard against committing the owner's details).

Run: python3 scripts/check_release_texts.py [--strict]
Self-test: python3 scripts/check_release_texts.py --self-test
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import impressum as impressum_files  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
PLACEHOLDER = impressum_files.PLACEHOLDER


def placeholders(root: Path) -> list:
    """(file, where, placeholder) for every placeholder left, the Impressum's local override merged in."""
    found = []
    impressum = root / "assets" / "legal" / "impressum.json"
    data = impressum_files.load(impressum)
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
        (root / "fastlane" / "metadata" / "ios" / "de-DE" / "name.txt").unlink()

        # The local override (git-ignored) fills the committed file's private placeholders.
        committed = {"name": "<<OWNER_NAME>>", "street": "<<STREET_AND_NUMBER>>", "postalCode": "<<POSTAL_CODE>>",
                     "city": "<<CITY>>", "phone": "<<PHONE_OR_EMPTY>>", "vatId": "<<VAT_ID_OR_EMPTY>>",
                     "email": "hello@kritzeltheater.app"}
        legal.write_text(json.dumps(committed), encoding="utf-8")
        local = root / "assets" / "legal" / "impressum.local.json"
        local.write_text(json.dumps({"_comment": "<<x>>", "name": "Erika Mustermann", "street": "Musterstraße 1",
                                     "postalCode": "12345", "city": "Musterstadt", "phone": ""}), encoding="utf-8")
        found = placeholders(root)
        expect("the local override fills the private fields; the rest is still checked",
               [f[1] for f in found] == ["vatId"])
        local.write_text(json.dumps({"name": "Erika Mustermann", "postalCode": 12345}), encoding="utf-8")
        try:
            placeholders(root)
            expect("a field of the override that is not text fails", False)
        except ValueError as error:
            expect("a field of the override that is not text fails",
                   "postalCode" in str(error) and "12345" not in str(error))
        local.write_text(json.dumps({"name": "Erika Mustermann"}), encoding="utf-8")
        expect("a field the override leaves out keeps its placeholder",
               sorted(f[1] for f in placeholders(root)) == ["city", "phone", "postalCode", "street", "vatId"])

        # The guard: the committed file keeps its placeholders, the local file stays git-ignored.
        expect("a committed file with placeholders passes the guard", impressum_files.tracked_problems(root) == [])
        legal.write_text(json.dumps({**committed, "street": "Musterstraße 1"}), encoding="utf-8")
        problems = impressum_files.tracked_problems(root)
        expect("a real value in a private field of the committed file fails",
               len(problems) == 1 and '"street"' in problems[0])
        expect("the guard never repeats the value", not any("Muster" in p for p in problems))
        legal.write_text(json.dumps({**committed, "phone": ""}), encoding="utf-8")
        expect("an empty phone in the committed file fails too (the value belongs in the local file)",
               len(impressum_files.tracked_problems(root)) == 1)
        legal.write_text(json.dumps({**committed, "vatId": "DE123456789"}), encoding="utf-8")
        expect("the VAT ID and the other public fields may be committed",
               impressum_files.tracked_problems(root) == [])
        git = ["git", "-C", str(root), "-c", "user.name=t", "-c", "user.email=t@t"]
        if subprocess.run([*git, "init", "-q"], capture_output=True).returncode == 0:
            problems = impressum_files.tracked_problems(root)
            expect("a local file that is not git-ignored fails",
                   len(problems) == 1 and "not git-ignored" in problems[0])
            (root / ".gitignore").write_text("/assets/legal/impressum.local.json\n", encoding="utf-8")
            expect("a git-ignored local file passes", impressum_files.tracked_problems(root) == [])
            subprocess.run([*git, "add", "-f", "assets/legal/impressum.local.json"], capture_output=True)
            problems = impressum_files.tracked_problems(root)
            expect("a tracked local file fails", len(problems) == 1 and "tracked" in problems[0])
        else:
            print("skip git checks (no git)")
    print("self-test " + ("passed" if not failures else f"failed: {len(failures)}"))
    return 1 if failures else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--strict", action="store_true", help="fail while a placeholder is left (release)")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    annotate = os.environ.get("GITHUB_ACTIONS") == "true"
    leaks = impressum_files.tracked_problems(ROOT)
    for problem in leaks:
        print(f"::error file=assets/legal/impressum.json::{problem}" if annotate else f"release texts: {problem}")
    try:
        found = placeholders(ROOT)
    except ValueError as error:  # a broken local file: named, never its values
        print(f"::error file=assets/legal/impressum.json::{error}" if annotate else f"release texts: {error}")
        return 1
    level = "error" if args.strict else "warning"
    for file, where, placeholder in found:
        how = ("in assets/legal/impressum.local.json or its repository secret (never in the committed file)"
               if where in impressum_files.PRIVATE_FIELDS and file.endswith("impressum.json") else "")
        message = f"{file} ({where}): placeholder {placeholder} left; the owner fills it {how + ' ' if how else ''}before a store release"
        print(f"::{level} file={file}::{message}" if annotate else f"release texts: {message}")
    print(f"release texts: {len(found)} placeholders left" + (" (not ready for a release)" if found else ""))
    return 1 if leaks or (found and args.strict) else 0


if __name__ == "__main__":
    sys.exit(main())
