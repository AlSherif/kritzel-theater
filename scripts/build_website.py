#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Build the static website (stage 1, plan privacy-and-store-texts) from website/ into a folder.

The pages are plain HTML and CSS. The Impressum's fields come from assets/legal/impressum.json,
the one source the app reads too, with the git-ignored assets/legal/impressum.local.json merged over
it when it exists (the owner's private details, never committed; scripts/impressum.py): `{{name}}`, `{{street}}`, `{{postalCode}}`, `{{city}}`,
`{{email}}`, `{{phone}}`, `{{vatId}}`, `{{supervisoryAuthority}}`, `{{ukRepresentative}}` are
replaced, and a block `<!--if:FIELD-->…<!--end:FIELD-->` is kept only when FIELD is not empty.
Every other file is copied as it is; README.md stays out.

Run: python3 scripts/build_website.py [--out build/website]
Self-test: python3 scripts/build_website.py --self-test
"""
import argparse
import html
import json
import re
import shutil
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import impressum as impressum_files  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "website"
IMPRESSUM = impressum_files.IMPRESSUM
FIELDS = ["name", "street", "postalCode", "city", "email", "phone", "vatId",
          "supervisoryAuthority", "ukRepresentative"]
SKIP = {"README.md"}


def fill(text: str, values: dict) -> str:
    """The page with its blocks resolved and its fields replaced (HTML-escaped)."""
    def block(match):
        field, body = match.group(1), match.group(2)
        return body if str(values.get(field, "")).strip() else ""
    text = re.sub(r"<!--if:(\w+)-->(.*?)<!--end:\1-->", block, text, flags=re.S)

    def field(match):
        key = match.group(1)
        if key not in values:
            raise KeyError(f"unknown field {{{{{key}}}}}")
        return html.escape(str(values[key]).strip())
    return re.sub(r"\{\{(\w+)\}\}", field, text)


def build(source: Path, impressum: Path, out: Path) -> list:
    """Builds source into out, the Impressum's local override merged over it; returns the pages written."""
    data = impressum_files.load(impressum)
    values = {key: data.get(key, "") or "" for key in FIELDS}
    if out.exists():
        shutil.rmtree(out)
    pages = []
    for path in sorted(source.rglob("*")):
        rel = path.relative_to(source)
        if path.is_dir() or rel.name in SKIP:
            continue
        target = out / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        if path.suffix == ".html":
            target.write_text(fill(path.read_text(encoding="utf-8"), values), encoding="utf-8")
            pages.append(rel.as_posix())
        else:
            shutil.copyfile(path, target)
    return pages


def self_test() -> int:
    failures = []

    def expect(name, ok):
        print(("ok   " if ok else "FAIL ") + name)
        if not ok:
            failures.append(name)

    values = {"name": "A & B", "phone": "", "vatId": "DE1"}
    expect("fields are escaped", fill("<p>{{name}}</p>", values) == "<p>A &amp; B</p>")
    expect("an empty field drops its block",
           fill("x<!--if:phone--><p>{{phone}}</p><!--end:phone-->y", values) == "xy")
    expect("a filled field keeps its block",
           fill("<!--if:vatId--><p>{{vatId}}</p><!--end:vatId-->", values) == "<p>DE1</p>")
    try:
        fill("{{nope}}", values)
        expect("an unknown field fails", False)
    except KeyError:
        expect("an unknown field fails", True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        (tmp / "src" / "de").mkdir(parents=True)
        (tmp / "src" / "de" / "a.html").write_text("<p>{{city}}</p>", encoding="utf-8")
        (tmp / "src" / "style.css").write_text("p{}", encoding="utf-8")
        (tmp / "src" / "README.md").write_text("owner steps", encoding="utf-8")
        (tmp / "i.json").write_text(json.dumps({"city": "Köln"}), encoding="utf-8")
        pages = build(tmp / "src", tmp / "i.json", tmp / "out")
        expect("pages are listed", pages == ["de/a.html"])
        expect("a page is filled", (tmp / "out" / "de" / "a.html").read_text(encoding="utf-8") == "<p>Köln</p>")
        expect("other files are copied", (tmp / "out" / "style.css").exists())
        expect("the README stays out", not (tmp / "out" / "README.md").exists())
        (tmp / "i.json").write_text(json.dumps({"city": "<<CITY>>", "email": "a@b"}), encoding="utf-8")
        (tmp / "impressum.local.json").write_text(json.dumps({"city": "Musterstadt"}), encoding="utf-8")
        (tmp / "src" / "de" / "a.html").write_text("<p>{{city}} {{email}}</p>", encoding="utf-8")
        build(tmp / "src", tmp / "i.json", tmp / "out")
        expect("the local override fills the private fields over the committed file",
               (tmp / "out" / "de" / "a.html").read_text(encoding="utf-8") == "<p>Musterstadt a@b</p>")
    print("self-test " + ("passed" if not failures else f"failed: {len(failures)}"))
    return 1 if failures else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", default=str(ROOT / "build" / "website"))
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    pages = build(SOURCE, IMPRESSUM, Path(args.out))
    print(f"website: {len(pages)} pages in {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
