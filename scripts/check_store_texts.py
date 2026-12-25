#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check the store texts in fastlane/metadata (plan privacy-and-store-texts, T4).

The layout fastlane (supply, deliver) and F-Droid read: android/<locale>/ title.txt,
short_description.txt, full_description.txt, changelogs/<versionCode>.txt; ios/<locale>/ name.txt,
subtitle.txt, description.txt, keywords.txt, privacy_url.txt, support_url.txt, marketing_url.txt,
release_notes.txt. Both locales (de-DE, en-US) have every file; each text fits the stores' limit
(characters, as the stores count them); the URLs are https pages of the website that exist in
website/. No text says or implies that the app is "for kids" (Apple 2.3.8: an app for families,
not a Kids Category app; owner, 2026-12-21), in English or German.

Run: python3 scripts/check_store_texts.py
Self-test: python3 scripts/check_store_texts.py --self-test
"""
import argparse
import re
import sys
import tempfile
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent.parent
LOCALES = ["de-DE", "en-US"]
WEBSITE_HOST = "kritzeltheater.app"
# File → (limit in characters, required).
ANDROID = {
    "title.txt": (30, True),
    "short_description.txt": (80, True),
    "full_description.txt": (4000, True),
}
CHANGELOG_LIMIT = 500
IOS = {
    "name.txt": (30, True),
    "subtitle.txt": (30, True),
    "description.txt": (4000, True),
    "keywords.txt": (100, True),
    "release_notes.txt": (4000, False),
    "promotional_text.txt": (170, False),
}
IOS_URLS = ["privacy_url.txt", "support_url.txt", "marketing_url.txt"]
# Phrases that make children the main audience (Apple 2.3.8; the Kids Category is out, rules
# research, question 6). "with their children" stays allowed: parents are the audience.
FORBIDDEN = [
    r"\bfor (?:kids|children|toddlers|preschoolers)\b",
    r"\bkids?(?:'|’)? ?app\b",
    r"\bchildren(?:'|’)s app\b",
    r"\bmade for kids\b",
    r"\bkids category\b",
    r"\bfür (?:kinder|kids|kleinkinder)\b",
    r"\bkinder-?app\b",
    r"\bkinderkategorie\b",
]


def _text(path: Path) -> str:
    return path.read_text(encoding="utf-8").strip()


def check(meta: Path, website: Path) -> list:
    problems = []

    def limit(path: Path, max_chars: int):
        text = _text(path)
        if not text:
            problems.append(f"{path.relative_to(meta)}: empty")
        if len(text) > max_chars:
            problems.append(f"{path.relative_to(meta)}: {len(text)} characters, the limit is {max_chars}")
        lowered = text.lower()
        for pattern in FORBIDDEN:
            m = re.search(pattern, lowered)
            if m:
                problems.append(f"{path.relative_to(meta)}: \"{m.group(0)}\" implies an app for kids (Apple 2.3.8)")

    for locale in LOCALES:
        android = meta / "android" / locale
        for name, (max_chars, required) in ANDROID.items():
            path = android / name
            if path.exists():
                limit(path, max_chars)
            elif required:
                problems.append(f"android/{locale}/{name} is missing")
        changelogs = sorted((android / "changelogs").glob("*.txt"))
        if not changelogs:
            problems.append(f"android/{locale}/changelogs/ has no <versionCode>.txt")
        for path in changelogs:
            if not path.stem.isdigit():
                problems.append(f"{path.relative_to(meta)}: the name must be the versionCode")
            limit(path, CHANGELOG_LIMIT)
        ios = meta / "ios" / locale
        for name, (max_chars, required) in IOS.items():
            path = ios / name
            if path.exists():
                limit(path, max_chars)
            elif required:
                problems.append(f"ios/{locale}/{name} is missing")
        for name in IOS_URLS:
            path = ios / name
            if not path.exists():
                problems.append(f"ios/{locale}/{name} is missing")
                continue
            url = urlparse(_text(path))
            if url.scheme != "https" or url.hostname != WEBSITE_HOST:
                problems.append(f"ios/{locale}/{name}: not an https page of {WEBSITE_HOST}")
            elif not (website / url.path.lstrip("/")).is_file():
                problems.append(f"ios/{locale}/{name}: website{url.path} doesn't exist")
            elif not url.path.startswith(f"/{locale[:2]}/"):
                problems.append(f"ios/{locale}/{name}: not a {locale[:2]} page")
    return problems


def self_test() -> int:
    failures = []

    def expect(name, ok):
        print(("ok   " if ok else "FAIL ") + name)
        if not ok:
            failures.append(name)

    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        meta, site = tmp / "metadata", tmp / "website"
        for lang in ("de", "en"):
            (site / lang).mkdir(parents=True)
            (site / lang / "p.html").write_text("x", encoding="utf-8")
        for locale in LOCALES:
            a, i = meta / "android" / locale, meta / "ios" / locale
            (a / "changelogs").mkdir(parents=True)
            i.mkdir(parents=True)
            for name in ANDROID:
                (a / name).write_text("Kritzel-Theater\n", encoding="utf-8")
            (a / "changelogs" / "1.txt").write_text("First beta.\n", encoding="utf-8")
            for name, (_, required) in IOS.items():
                if required:
                    (i / name).write_text("Kritzel-Theater\n", encoding="utf-8")
            for name in IOS_URLS:
                (i / name).write_text(f"https://{WEBSITE_HOST}/{locale[:2]}/p.html\n", encoding="utf-8")
        expect("clean texts pass", check(meta, site) == [])
        title = meta / "android" / "en-US" / "title.txt"
        title.write_text("K" * 31, encoding="utf-8")
        expect("a title over 30 characters fails", any("limit is 30" in p for p in check(meta, site)))
        title.write_text("Ü" * 30, encoding="utf-8")
        expect("30 characters with umlauts pass (characters, not bytes)", check(meta, site) == [])
        desc = meta / "android" / "en-US" / "full_description.txt"
        for phrase in ["A puppet theater for kids.", "The best kids app!", "Ein Theater für Kinder."]:
            desc.write_text(phrase, encoding="utf-8")
            expect(f"\"{phrase}\" fails", any("Apple 2.3.8" in p for p in check(meta, site)))
        desc.write_text("For parents to make and watch with their children.", encoding="utf-8")
        expect("\"with their children\" passes", check(meta, site) == [])
        url = meta / "ios" / "de-DE" / "privacy_url.txt"
        url.write_text(f"https://{WEBSITE_HOST}/de/missing.html", encoding="utf-8")
        expect("a missing website page fails", any("doesn't exist" in p for p in check(meta, site)))
        url.write_text("http://example.org/de/p.html", encoding="utf-8")
        expect("another host fails", any("not an https page" in p for p in check(meta, site)))
        url.write_text(f"https://{WEBSITE_HOST}/en/p.html", encoding="utf-8")
        expect("the other language's page fails", any("not a de page" in p for p in check(meta, site)))
        url.unlink()
        expect("a missing file fails", any("is missing" in p for p in check(meta, site)))
    print("self-test " + ("passed" if not failures else f"failed: {len(failures)}"))
    return 1 if failures else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    problems = check(ROOT / "fastlane" / "metadata", ROOT / "website")
    for p in problems:
        print(f"store texts: {p}")
    print(f"store texts: {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
