#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Compares every verbatim reference text with the source it was taken from (plan quality-harness,
Decision 6: "compared letter by letter with the named edition").

For each entry of `sources.json` the source is fetched again (Project Gutenberg's plain text, or
Wikisource's rendered page, or Zeno's page, or an openly licensed book's page file), both sides are reduced to their letters, digits and
punctuation with single spaces (line breaks, indentation, italics marks, page and line numbers
and "[Illustration]" marks are layout of a transcription, not text of the work), and every part
of the committed text (the parts between its `[…]` cut marks) must stand in the source, in
order. Run by hand, from the repository root; it needs the network and is not part of CI (the
offline guard `references_guard_test.dart` checks each text's SHA-256 against `sources.json`,
so a text can't change unnoticed):

    python3 test/eval/story_quality/references/verify_sources.py [id ...]

Exit code 1 if any text differs from its source or a source can't be read.
"""
import hashlib
import html
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

HERE = Path(__file__).resolve().parent
AGENT = {"User-Agent": "story-reference-check/1.0 (public-domain text comparison)"}
CUT = "[…]"


_fetched = {}


def get(url, encoding="utf-8"):
    """The body at `url`, politely (a pause before every request, a longer one after a 429);
    each address is fetched once per run."""
    if url not in _fetched:
        _fetched[url] = _get(url, encoding)
    return _fetched[url]


def _get(url, encoding):
    for attempt in range(5):
        time.sleep(3)
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=60) as r:
                return r.read().decode(encoding, errors="replace")
        except urllib.error.HTTPError as error:
            if error.code != 429:
                raise
            time.sleep(20 * (attempt + 1))
    raise RuntimeError(f"rate limited: {url}")


class _PageText(HTMLParser):
    """The text of a rendered page without what a transcription puts between the work's words:
    page numbers, line numbers, footnote marks, hidden notes. What stands around the work (the
    navigation, the edition box) stays: the comparison looks for the committed text inside."""

    SKIP_CLASSES = ("PageNumber", "pr1pn", "zeilennummer", "ws-noexport", "noprint", "reference",
                    "AndereVersion", "mw-editsection", "pagenum", "ws-pagenum", "zenoTXKonk")
    VOID = {"br", "img", "hr", "meta", "link", "input", "wbr", "area", "col", "source"}
    BLOCK = {"p", "div", "li", "tr", "td", "th", "h1", "h2", "h3", "h4", "h5", "dd", "dt", "table"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.out = []
        self.stack = []  # True where the element (and everything in it) is skipped

    def handle_starttag(self, tag, attrs):
        if tag == "br":
            self.out.append("\n")
        if tag in self.VOID:
            return
        classes = dict(attrs).get("class") or ""
        style = (dict(attrs).get("style") or "").replace(" ", "")
        skip = (bool(self.stack) and self.stack[-1]) or tag in ("sup", "style", "script") \
            or any(c in classes.split() for c in self.SKIP_CLASSES) or "display:none" in style
        self.stack.append(skip)

    def handle_endtag(self, tag):
        if tag in self.VOID:
            return
        if self.stack:
            self.stack.pop()
        if tag in self.BLOCK:
            self.out.append("\n")

    def handle_data(self, data):
        if not (self.stack and self.stack[-1]):
            self.out.append(data)


def page_text(markup):
    parser = _PageText()
    parser.feed(markup)
    return "".join(parser.out)


def source_text(fetch):
    """The plain text of the source `fetch` names."""
    kind = fetch["kind"]
    if kind == "gutenberg":
        return get(f"https://www.gutenberg.org/cache/epub/{fetch['ebook']}/pg{fetch['ebook']}.txt")
    if kind == "wikisource":
        query = urllib.parse.urlencode({"action": "parse", "page": fetch["page"], "prop": "text",
                                        "redirects": 1, "format": "json"})
        data = json.loads(get(f"https://{fetch['lang']}.wikisource.org/w/api.php?{query}"))
        return page_text(data["parse"]["text"]["*"])
    if kind == "zeno":
        # Zeno serves its pages in Windows-1252.
        return page_text(get(fetch["url"], encoding="cp1252"))
    if kind == "markdown":
        # A picture book's page file in a public repository (an openly licensed text): its front
        # matter and layout marks are not text; a picture's description is (the book's own
        # words for what the page shows), so `![description](file)` counts as its description.
        text = re.sub(r"(?s)\A---\n.*?\n---\n", "", get(fetch["url"]))
        text = re.sub(r"!\[([^\]]*)\]\([^)]*\)", r"\1", text)
        text = re.sub(r"\{:[^}]*\}", " ", text)
        return re.sub(r"(?m)^#+\s*", "", text)
    raise ValueError(f"unknown source kind: {kind}")


def letters(text):
    """`text` as compared: its characters with layout removed."""
    text = html.unescape(text).replace(" ", " ").replace(" ", " ").replace("­", "")
    text = re.sub(r"\[Illustration[^\]]*\]|\[Picture[^\]]*\]", " ", text)
    text = re.sub(r"(?m)^\s*(\*\s*){3,}$", " ", text)          # a row of asterisks
    text = re.sub(r"(?m)^\s*[IVX]+\.\s*$", " ", text)          # a stanza's number
    text = text.replace("_", "")                                # italics marks
    return re.sub(r"\s+", " ", text).strip()


def parts_of(committed):
    return [letters(part) for part in committed.split(CUT) if part.strip()]


def differs(committed, source):
    """None when every part of `committed` stands in `source`, in order; else the part that
    doesn't, cut to its start."""
    haystack = letters(source)
    at = 0
    for part in parts_of(committed):
        found = haystack.find(part, at)
        if found < 0:
            # Say where it stops matching.
            low, high = 0, len(part)
            while low < high:
                mid = (low + high + 1) // 2
                if haystack.find(part[:mid], at) >= 0:
                    low = mid
                else:
                    high = mid - 1
            return f"…{part[max(0, low - 40):low]}⟦{part[low:low + 40]}⟧…"
        at = found + len(part)
    return None


def sha256_of(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main(argv):
    sources = json.loads((HERE / "sources.json").read_text(encoding="utf-8"))["sources"]
    only = set(argv)
    failed = 0
    for entry in sources:
        if only and entry["id"] not in only:
            continue
        path = HERE / entry.get("folder", "public_domain") / f"{entry['id']}.txt"
        try:
            problem = differs(path.read_text(encoding="utf-8"), source_text(entry["fetch"]))
        except Exception as error:  # a source that can't be read is a failed check, said as such
            problem = f"source not read: {error}"
        if problem is None and sha256_of(path) != entry["sha256"]:
            problem = "the file's SHA-256 is not the one in sources.json"
        print(f"{'ok  ' if problem is None else 'FAIL'} {entry['id']}" + (f": {problem}" if problem else ""))
        failed += problem is not None
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
