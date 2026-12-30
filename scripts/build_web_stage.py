#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Build the web stage (plan web-stage-spike): the player and the ratings page as one static site.

  python3 scripts/build_web_stage.py --publish     # build/web_stage/publish/site + publish.json
  python3 scripts/build_web_stage.py --local [--writers]   # build/web_stage/local/site
  python3 scripts/build_web_stage.py --check       # the script's self-test

Steps: copy the app's look definitions, shaders and reading font into `webplayer/webstage` under
the app's asset keys (git-ignored there); build the bundle with the opt-in test
`test/eval/web_stage/web_stage_bundle_test.dart` (`--reuse-bundle` keeps the last one); build
the player with `flutter build web` (dart2js with CanvasKit; `--wasm` for WebAssembly); put
the site together: the ratings page as `index.html`, the player under `player/` with the bundle
in `player/bundle/`; prune what the player never loads (the app package's own assets, the
renderers of the other build kind, debug symbols); check the site.

The publish build holds made-up drawings only (Decision 9): the bundle builder refuses anything
else, and this script checks the index once more (every pack is a made-up drawing's, no writer
named anywhere) and writes `publish.json` (`[{"as": ..., "path": ...}]`) only there. The local
build may hold the owner's real drawings (`KRITZEL_REAL_DRAWINGS`): it stays in the git-ignored
`build/` and is served on 127.0.0.1 only (`scripts/serve_web_stage.py`). Fit for an artifact
(Decision 11): under 200 files, each under 32 MiB, under 60 MiB in all, the host's search line
in `index.html`, relative addresses only.

Environment: `KRITZEL_EVALDATA` (default ../kritzel-theater-evaldata), `KRITZEL_REAL_DRAWINGS`
(local only). Needs flutter on the PATH and at least 10.5 GB free on the disk.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKAGE = ROOT / "webplayer" / "webstage"
PHOTOS = ROOT / "test" / "fixtures" / "drawings" / "photos"

# What the stage loads from the app's assets, copied into the package under the same keys.
COPIED = [
    "assets/theater/looks",
    "assets/themes/fonts/PlaypenSans",
    "shaders/filter_probe.frag",
    "shaders/stage_grade.frag",
    "shaders/stage_transition.frag",
]

MAX_FILES = 200
MAX_FILE = 32 * 1024 * 1024
MAX_TOTAL = 60 * 1024 * 1024
MIN_FREE_GB = 10.5
SEARCH_META = '<meta name="claude:search" content="Kritzel-Theater web stage: five stories per input, played on the stage">'

# Words that would name a writer (the five-way page is blind, Decision 8). The judge (Claude Fable,
# named in the page's own labels) is not a writer.
WRITER_WORDS = re.compile(
    r"writers-[A-Z]|DeepSeek|Gemini|Claude(?! Fable)|Sonnet|Haiku|OpenRouter|Anthropic", re.IGNORECASE
)


def free_gb(path: Path) -> float:
    usage = shutil.disk_usage(path)
    return usage.free / 1e9


def made_up_drawings() -> set:
    return {p.name for p in PHOTOS.iterdir() if p.is_dir() and (PHOTOS / f"{p.name}.jpg").exists()}


def prepare_package():
    """Copies the stage's assets into the package under the app's keys."""
    for rel in COPIED:
        source, target = ROOT / rel, PACKAGE / rel
        if target.exists():
            shutil.rmtree(target) if target.is_dir() else target.unlink()
        target.parent.mkdir(parents=True, exist_ok=True)
        if source.is_dir():
            shutil.copytree(source, target)
        else:
            shutil.copy2(source, target)


def build_bundle(mode: str, out: Path, writers: bool):
    env = dict(os.environ, KRITZEL_WEB_STAGE_BUNDLE=mode, KRITZEL_WEB_STAGE_OUT=str(out))
    if writers:
        env["KRITZEL_WEB_STAGE_WRITERS"] = "1"
    if mode == "publish":
        # The made-up set only: no real-drawing pack, no other photo folder (Decision 9).
        env.pop("KRITZEL_REAL_DRAWINGS", None)
        env.pop("KRITZEL_PHOTOS_DIR", None)
    subprocess.run(
        ["flutter", "test", "test/eval/web_stage/web_stage_bundle_test.dart", "--plain-name", "by hand"],
        cwd=ROOT, env=env, check=True,
    )


def build_player(wasm: bool):
    command = ["flutter", "build", "web", "--release", "--no-web-resources-cdn", "--pwa-strategy=none"]
    if wasm:
        command.append("--wasm")
    subprocess.run(command, cwd=PACKAGE, check=True)


def prune(player: Path, wasm: bool):
    """Removes what the player never loads."""
    shutil.rmtree(player / "assets" / "packages" / "kritzel_theater", ignore_errors=True)
    for name in ["flutter_service_worker.js", "flutter.js.map"]:
        (player / name).unlink(missing_ok=True)
    kit = player / "canvaskit"
    for file in list(kit.rglob("*.symbols")):
        file.unlink()
    if not wasm:
        # A dart2js build renders with CanvasKit only.
        for stem in ["skwasm", "skwasm_heavy", "wimp"]:
            for ext in [".js", ".wasm"]:
                (kit / f"{stem}{ext}").unlink(missing_ok=True)
    # The text-cluster CanvasKit loads only when the page asks for it (`preferWebParagraph`),
    # which this one does not.
    shutil.rmtree(kit / "webparagraph", ignore_errors=True)
    # Font manifest entries of fonts the app package declares but the player never shows.
    manifest = player / "assets" / "FontManifest.json"
    if manifest.exists():
        fonts = json.loads(manifest.read_text())
        kept = [f for f in fonts if not f["family"].startswith("packages/kritzel_theater/")]
        manifest.write_text(json.dumps(kept, separators=(",", ":")))


def relative_base(index: Path):
    text = index.read_text()
    text = re.sub(r'<base href="[^"]*">', '<base href="./">', text)
    if '<base href="./">' not in text:
        raise SystemExit(f"{index}: no relative base address")
    index.write_text(text)


def with_search_meta(html: str) -> str:
    if 'name="claude:search"' in html:
        return html
    return html.replace("</head>", f"{SEARCH_META}\n</head>", 1)


def assemble(out: Path, wasm: bool) -> Path:
    site = out / "site"
    if site.exists():
        shutil.rmtree(site)
    player = site / "player"
    shutil.copytree(PACKAGE / "build" / "web", player)
    shutil.copytree(out / "bundle", player / "bundle")
    relative_base(player / "index.html")
    prune(player, wasm)
    (player / "index.html").write_text(with_search_meta((player / "index.html").read_text()))
    (site / "index.html").write_text(with_search_meta((out / "ratings.html").read_text()))
    return site


def check_site(site: Path, publish: bool, made_up: set) -> list:
    """The site's problems (Decision 9 and 11); empty when it is fit."""
    problems = []
    files = [p for p in site.rglob("*") if p.is_file()]
    total = sum(p.stat().st_size for p in files)
    if len(files) >= MAX_FILES:
        problems.append(f"{len(files)} files (limit {MAX_FILES})")
    for p in files:
        if p.stat().st_size >= MAX_FILE:
            problems.append(f"{p.relative_to(site)}: {p.stat().st_size} bytes (limit {MAX_FILE})")
    if total >= MAX_TOTAL:
        problems.append(f"{total} bytes in all (limit {MAX_TOTAL})")
    index_html = site / "index.html"
    if not index_html.exists() or 'name="claude:search"' not in index_html.read_text():
        problems.append("index.html: no claude:search line")
    for page in [index_html, site / "player" / "index.html"]:
        if page.exists() and re.search(r'(src|href)="(https?:)?//', page.read_text()):
            problems.append(f"{page.relative_to(site)}: loads from another origin")
    bundle_index = site / "player" / "bundle" / "index.json"
    if not bundle_index.exists():
        problems.append("player/bundle/index.json missing")
        return problems
    index = json.loads(bundle_index.read_text())
    if publish:
        if index.get("mode") != "publish":
            problems.append("the bundle is not a publish bundle")
        for story in index.get("stories", []):
            if "writer" in story or story.get("group"):
                problems.append(f"{story.get('id')}: names a writer or a group")
            for pack in story.get("packs", []):
                name = Path(pack).stem
                if not any(name == f"{d}-de" or name == f"{d}-en" for d in made_up):
                    problems.append(f"{story.get('id')}: pack {pack} is not a made-up drawing's")
        bundle = site / "player" / "bundle"
        for p in [bundle_index, *(bundle / "stories").glob("*.json")]:
            found = WRITER_WORDS.search(p.read_text())
            if found:
                problems.append(f"{p.relative_to(site)}: names a writer ({found.group(0)})")
        # The ratings page (its search line aside) and the packs' names and aliases.
        if index_html.exists():
            page = index_html.read_text().replace(SEARCH_META, "")
            found = WRITER_WORDS.search(page)
            if found:
                problems.append(f"index.html: names a writer ({found.group(0)})")
        for p in (bundle / "packs").glob("*.json"):
            pack = json.loads(p.read_text())
            names = " ".join([str(pack.get("name", "")), *map(str, (pack.get("aliases") or {}).keys()),
                              *map(str, (pack.get("aliases") or {}).values()), *map(str, (pack.get("figures") or {}).keys())])
            found = WRITER_WORDS.search(names)
            if found:
                problems.append(f"{p.relative_to(site)}: names a writer ({found.group(0)})")
        for p in (bundle / "packs").glob("*.json"):
            if not any(p.stem in (f"{d}-de", f"{d}-en") for d in made_up):
                problems.append(f"{p.relative_to(site)}: not a made-up drawing's pack")
    return problems


def write_publish_json(site: Path, out: Path):
    entries = [
        {"as": str(p.relative_to(site)), "path": str(p.resolve())}
        for p in sorted(site.rglob("*")) if p.is_file()
    ]
    (out / "publish.json").write_text(json.dumps(entries, indent=1) + "\n")


def build(args):
    mode = "publish" if args.publish else "local"
    out = ROOT / "build" / "web_stage" / mode
    if free_gb(ROOT) < MIN_FREE_GB:
        raise SystemExit(f"Only {free_gb(ROOT):.1f} GB free; clean build/ first (plan web-stage-spike, S4)")
    prepare_package()
    if not (args.reuse_bundle and (out / "bundle" / "index.json").exists()):
        build_bundle(mode, out, writers=args.writers and mode == "local")
    build_player(args.wasm)
    site = assemble(out, args.wasm)
    problems = check_site(site, publish=mode == "publish", made_up=made_up_drawings())
    files = [p for p in site.rglob("*") if p.is_file()]
    total = sum(p.stat().st_size for p in files)
    print(f"{site}: {len(files)} files, {total / 1024 / 1024:.1f} MiB")
    if problems:
        for p in problems:
            print(f"PROBLEM: {p}", file=sys.stderr)
        raise SystemExit(1)
    if mode == "publish":
        write_publish_json(site, out)
        print(f"{out / 'publish.json'} written")
    else:
        (out / "publish.json").unlink(missing_ok=True)


def self_test():
    made_up = {"knights", "beach"}
    with tempfile.TemporaryDirectory() as tmp:
        site = Path(tmp) / "site"
        bundle = site / "player" / "bundle"
        (bundle / "stories").mkdir(parents=True)
        (bundle / "packs").mkdir()
        (site / "index.html").write_text(with_search_meta("<html><head></head><body></body></html>"))
        (site / "player" / "index.html").write_text('<html><head><base href="./"></head></html>')
        story = {"id": "a-b", "input": "a", "letter": "B", "packs": ["packs/knights-de.json"]}
        index = {"mode": "publish", "stories": [story]}
        (bundle / "index.json").write_text(json.dumps(index))
        (bundle / "stories" / "a-b.json").write_text('{"title": "Fox"}')
        (bundle / "packs" / "knights-de.json").write_text("{}")
        assert check_site(site, True, made_up) == [], check_site(site, True, made_up)

        # A writer named anywhere, a pack of another drawing, a search line missing: refused.
        (bundle / "index.json").write_text(json.dumps({**index, "stories": [{**story, "writer": "writers-S"}]}))
        assert any("names a writer" in p for p in check_site(site, True, made_up))
        (bundle / "index.json").write_text(json.dumps(index))
        (bundle / "stories" / "a-b.json").write_text('{"title": "by Claude"}')
        assert any("names a writer (Claude)" in p for p in check_site(site, True, made_up))
        (bundle / "stories" / "a-b.json").write_text('{"title": "Fox"}')
        (bundle / "packs" / "other-drawing-de.json").write_text("{}")
        assert any("not a made-up drawing's pack" in p for p in check_site(site, True, made_up))
        # The local build may hold other drawings.
        assert check_site(site, False, made_up) == []
        (bundle / "packs" / "other-drawing-de.json").unlink()
        (site / "index.html").write_text(with_search_meta("<html><head></head><body>writers-G</body></html>"))
        assert any("index.html: names a writer" in p for p in check_site(site, True, made_up))
        (site / "index.html").write_text(with_search_meta("<html><head></head><body>Claude Fable 5.2's ranking</body></html>"))
        assert check_site(site, True, made_up) == [], check_site(site, True, made_up)
        (site / "index.html").write_text("<html><head></head></html>")
        assert any("claude:search" in p for p in check_site(site, True, made_up))
        (site / "index.html").write_text(with_search_meta('<html><head><script src="https://x/y.js"></script></head></html>'))
        assert any("another origin" in p for p in check_site(site, True, made_up))
        (site / "index.html").write_text(with_search_meta("<html><head></head></html>"))
        # Too many files.
        for i in range(MAX_FILES):
            (site / f"f{i}.txt").write_text("x")
        assert any("files (limit" in p for p in check_site(site, True, made_up))
        for i in range(MAX_FILES):
            (site / f"f{i}.txt").unlink()

        # The base address is made relative; the publish list names every file.
        page = Path(tmp) / "index.html"
        page.write_text('<html><head><base href="/"></head></html>')
        relative_base(page)
        assert '<base href="./">' in page.read_text()
        write_publish_json(site, Path(tmp))
        listed = json.loads((Path(tmp) / "publish.json").read_text())
        assert {e["as"] for e in listed} == {
            "index.html", "player/index.html", "player/bundle/index.json",
            "player/bundle/stories/a-b.json", "player/bundle/packs/knights-de.json",
        }, listed
        assert all(Path(e["path"]).is_absolute() for e in listed)
    assert "knights-and-dragon-sideways" in made_up_drawings()
    print("build_web_stage.py self-test passed")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    kind = parser.add_mutually_exclusive_group(required=True)
    kind.add_argument("--publish", action="store_true", help="made-up drawings only; writes publish.json")
    kind.add_argument("--local", action="store_true", help="for 127.0.0.1 on this computer only")
    kind.add_argument("--check", action="store_true", help="the script's self-test")
    parser.add_argument("--writers", action="store_true", help="local only: show the writers")
    parser.add_argument("--wasm", action="store_true", help="build the player for WebAssembly")
    parser.add_argument("--reuse-bundle", action="store_true", help="keep the last bundle")
    args = parser.parse_args()
    if args.check:
        self_test()
        return
    if args.writers and args.publish:
        parser.error("--writers is for the local build only (the published pages are blind)")
    build(args)


if __name__ == "__main__":
    main()
