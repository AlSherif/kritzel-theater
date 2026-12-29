#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fetches the image check spike's candidate models (plan image-check-spike,
docs/evaluations/image-check.md) into the git-ignored cache build/image_check_models/<id>/.

Reads test/eval/image_check/image_check_models.json; every file is pinned to a revision in its
URL and checked against its SHA-256. Nothing here ships: the models are measured on the host
only. No account, no key, no payment.

  python3 tool/fetch_image_check_models.py               # every model
  python3 tool/fetch_image_check_models.py --only open-nsfw,marqo-vit-tiny-384
  python3 tool/fetch_image_check_models.py --check       # verify the cache only, no network
  python3 tool/fetch_image_check_models.py --remove      # delete the cache (about 470 MB)
"""

import argparse
import hashlib
import json
import shutil
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MODELS_JSON = ROOT / "test/eval/image_check/image_check_models.json"
CACHE = ROOT / "build/image_check_models"


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_models(only: set[str] | None) -> list[dict]:
    models = json.loads(MODELS_JSON.read_text())["models"]
    if only:
        unknown = only - {m["id"] for m in models}
        if unknown:
            sys.exit(f"unknown model ids: {', '.join(sorted(unknown))}")
        models = [m for m in models if m["id"] in only]
    return models


def fetch(url: str, target: Path) -> None:
    partial = target.with_suffix(target.suffix + ".part")
    request = urllib.request.Request(url, headers={"User-Agent": "image-check-spike"})
    with urllib.request.urlopen(request) as response, partial.open("wb") as out:
        shutil.copyfileobj(response, out, 1 << 20)
    partial.replace(target)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--only", help="comma-separated model ids")
    parser.add_argument("--check", action="store_true", help="verify the cache, no network")
    parser.add_argument("--remove", action="store_true", help="delete the cache")
    args = parser.parse_args()

    if args.remove:
        shutil.rmtree(CACHE, ignore_errors=True)
        print(f"removed {CACHE.relative_to(ROOT)}")
        return 0

    only = {i.strip() for i in args.only.split(",")} if args.only else None
    failures = 0
    for model in load_models(only):
        folder = CACHE / model["id"]
        folder.mkdir(parents=True, exist_ok=True)
        for file in model["files"]:
            target = folder / file["name"]
            if not target.exists() and not args.check:
                print(f"{model['id']}: downloading {file['name']} ({file['bytes'] / 1e6:.1f} MB)")
                fetch(file["url"], target)
            if not target.exists():
                print(f"{model['id']}: {file['name']} missing")
                failures += 1
                continue
            actual = sha256_of(target)
            if actual != file["sha256"]:
                print(f"{model['id']}: {file['name']} SHA-256 {actual} != pinned {file['sha256']}")
                failures += 1
                continue
            print(f"{model['id']}: {file['name']} ok")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
