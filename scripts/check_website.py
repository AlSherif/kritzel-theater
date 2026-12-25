#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check the static website (plan privacy-and-store-texts, T3): built as scripts/build_website.py
builds it, every page must be well-formed HTML and make no outside request.

Per page: a doctype, `<html lang>`, `<meta charset>`, a viewport, a `<title>`, balanced tags, no
duplicate ids, no leftover `{{field}}`. No request to another server: no `<script>`, `<iframe>`,
`<object>`, `<embed>`, `on…` handlers or inline styles; `src`, `<link href>` and CSS `url()` /
`@import` only to files of the site. Links (`<a href>`) to other servers only to the allowlist
(the repository, the stores and their help pages, OpenRouter's privacy page, GitHub's privacy
statement): a link is a navigation the visitor chooses, not a request the page makes. Links inside
the site must point at a file that exists. German and English have the same pages.

Run: python3 scripts/check_website.py
Self-test: python3 scripts/check_website.py --self-test
"""
import argparse
import re
import sys
import tempfile
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlparse

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_website  # noqa: E402

VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source",
        "track", "wbr"}
FORBIDDEN_TAGS = {"script", "iframe", "object", "embed", "frame", "frameset", "applet"}
# Host → allowed path prefix of outside links.
LINK_ALLOWLIST = {
    "github.com": "/AlSherif/kritzel-theater",
    "docs.github.com": "/en/site-policy/",
    "openrouter.ai": "/privacy",
    "apps.apple.com": "/",
    "play.google.com": "/",
    "f-droid.org": "/",
    "support.apple.com": "/",
    "support.google.com": "/googleplay/",
}
PAGE_PAIRS = {
    "index.html": "index.html",
    "datenschutz.html": "privacy.html",
    "bedingungen.html": "terms.html",
    "hilfe.html": "support.html",
    "impressum.html": "imprint.html",
}


class _Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.stack = []
        self.problems = []
        self.ids = set()
        self.doctype = False
        self.lang = None
        self.charset = False
        self.viewport = False
        self.title = False
        self.refs = []  # (kind, url): kind 'resource' or 'link'

    def handle_decl(self, decl):
        if decl.lower() == "doctype html":
            self.doctype = True

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        line = self.getpos()[0]
        if tag in FORBIDDEN_TAGS:
            self.problems.append(f"line {line}: <{tag}> is not allowed")
        for name, value in attrs:
            if name.startswith("on"):
                self.problems.append(f"line {line}: event handler {name}")
            if name == "style":
                self.problems.append(f"line {line}: inline style")
            if name == "id":
                if value in self.ids:
                    self.problems.append(f"line {line}: duplicate id {value}")
                self.ids.add(value)
            if name == "src" and value is not None:
                self.refs.append(("resource", value, line))
        if tag == "html":
            self.lang = a.get("lang")
        if tag == "meta" and "charset" in a:
            self.charset = (a["charset"] or "").lower() == "utf-8"
        if tag == "meta" and a.get("name") == "viewport":
            self.viewport = True
        if tag == "title":
            self.title = True
        if tag == "link" and a.get("href"):
            kind = "link" if a.get("rel") == "alternate" else "resource"
            self.refs.append((kind, a["href"], line))
        if tag == "a" and a.get("href") is not None:
            self.refs.append(("link", a["href"], line))
        if tag not in VOID:
            self.stack.append((tag, line))

    def handle_startendtag(self, tag, attrs):
        self.handle_starttag(tag, attrs)
        if tag not in VOID and self.stack and self.stack[-1][0] == tag:
            self.stack.pop()

    def handle_endtag(self, tag):
        line = self.getpos()[0]
        if tag in VOID:
            return
        if not self.stack:
            self.problems.append(f"line {line}: </{tag}> without an opening tag")
            return
        open_tag, open_line = self.stack.pop()
        if open_tag != tag:
            self.problems.append(f"line {line}: </{tag}> closes <{open_tag}> of line {open_line}")


def _check_ref(site: Path, page: Path, kind: str, url: str, line: int) -> list:
    parsed = urlparse(url)
    where = f"line {line}: {url}"
    if parsed.scheme in ("http", "https") or url.startswith("//"):
        if kind == "resource":
            return [f"{where}: loads from another server"]
        if parsed.scheme != "https":
            return [f"{where}: not https"]
        prefix = LINK_ALLOWLIST.get(parsed.hostname or "")
        if prefix is None or not parsed.path.startswith(prefix):
            return [f"{where}: outside link not in the allowlist"]
        return []
    if parsed.scheme == "mailto":
        return []
    if parsed.scheme:
        return [f"{where}: scheme {parsed.scheme} not allowed"]
    if not parsed.path:
        return []  # a fragment on the same page
    target = (page.parent / parsed.path).resolve()
    if site.resolve() not in target.parents and target != site.resolve():
        return [f"{where}: points outside the site"]
    if target.is_dir():
        target = target / "index.html"
    if not target.exists():
        return [f"{where}: no such file"]
    return []


def check_site(site: Path) -> list:
    problems = []
    for css in site.rglob("*.css"):
        text = css.read_text(encoding="utf-8")
        for m in re.finditer(r"url\(\s*['\"]?([^)'\"]+)|@import\s+['\"]?([^'\";\s]+)", text):
            ref = m.group(1) or m.group(2)
            if re.search(r"(https?:)?//", ref):
                problems.append(f"{css.relative_to(site)}: loads {ref} from another server")
    pages = sorted(site.rglob("*.html"))
    for page in pages:
        rel = page.relative_to(site).as_posix()
        text = page.read_text(encoding="utf-8")
        if "{{" in text or "<!--if:" in text:
            problems.append(f"{rel}: an unfilled field or block is left")
        parser = _Page()
        parser.feed(text)
        parser.close()
        found = list(parser.problems)
        if not parser.doctype:
            found.append("no <!DOCTYPE html>")
        if parser.lang not in ("de", "en"):
            found.append(f"<html lang> is {parser.lang!r}")
        if not parser.charset:
            found.append("no <meta charset=\"utf-8\">")
        if not parser.viewport:
            found.append("no viewport")
        if not parser.title:
            found.append("no <title>")
        for tag, line in parser.stack:
            found.append(f"line {line}: <{tag}> is never closed")
        for kind, url, line in parser.refs:
            found.extend(_check_ref(site, page, kind, url, line))
        problems.extend(f"{rel}: {p}" for p in found)
    for de, en in PAGE_PAIRS.items():
        for lang, name in (("de", de), ("en", en)):
            if not (site / lang / name).exists():
                problems.append(f"{lang}/{name} is missing")
    return problems


def self_test() -> int:
    failures = []

    def expect(name, ok):
        print(("ok   " if ok else "FAIL ") + name)
        if not ok:
            failures.append(name)

    good = ('<!DOCTYPE html><html lang="de"><head><meta charset="utf-8">'
            '<meta name="viewport" content="x"><title>t</title>'
            '<link rel="stylesheet" href="../style.css"></head><body>{body}</body></html>')
    with tempfile.TemporaryDirectory() as tmp:
        site = Path(tmp)
        (site / "style.css").write_text("body{}", encoding="utf-8")
        for lang in ("de", "en"):
            (site / lang).mkdir()
        for de, en in PAGE_PAIRS.items():
            (site / "de" / de).write_text(good.format(body="<p>x</p>"), encoding="utf-8")
            (site / "en" / en).write_text(good.format(body="<p>x</p>").replace('lang="de"', 'lang="en"'),
                                          encoding="utf-8")
        expect("a clean site passes", check_site(site) == [])

        def with_body(body):
            (site / "de" / "hilfe.html").write_text(good.format(body=body), encoding="utf-8")
            return check_site(site)

        expect("a script fails", any("<script>" in p for p in with_body("<script>x</script>")))
        expect("an outside image fails",
               any("another server" in p for p in with_body('<img src="https://cdn.example/x.png" alt="">')))
        expect("an outside link not in the allowlist fails",
               any("allowlist" in p for p in with_body('<a href="https://tracker.example/">x</a>')))
        expect("a link to the repository passes",
               with_body('<a href="https://github.com/AlSherif/kritzel-theater">x</a>') == [])
        expect("another GitHub repository fails",
               any("allowlist" in p for p in with_body('<a href="https://github.com/other/repo">x</a>')))
        expect("a broken site link fails", any("no such file" in p for p in with_body('<a href="nope.html">x</a>')))
        expect("an unclosed tag fails", any("never closed" in p or "closes" in p for p in with_body("<div><p>x</p>")))
        expect("a leftover field fails", any("unfilled" in p for p in with_body("{{name}}")))
        expect("an inline style fails", any("inline style" in p for p in with_body('<p style="color:red">x</p>')))
        with_body("<p>x</p>")
        (site / "style.css").write_text("@import url(https://fonts.example/x.css);", encoding="utf-8")
        expect("an outside font in the CSS fails", any("another server" in p for p in check_site(site)))
    print("self-test " + ("passed" if not failures else f"failed: {len(failures)}"))
    return 1 if failures else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "site"
        pages = build_website.build(build_website.SOURCE, build_website.IMPRESSUM, out)
        problems = check_site(out)
    for p in problems:
        print(f"website: {p}")
    print(f"website: {len(pages)} pages, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
