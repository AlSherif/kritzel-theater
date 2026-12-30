#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fetch the app's pinned asset files: the own voices into assets/voices/<pack>/ (plan own-neural-voice, ADR-0021),
the cut-out model into assets/cut_out/<pack>/ (plan cut-out-fix, ADR-0025) and the image check's model into
assets/image_check/<pack>/ (plan image-check).

The files are not committed (about 160 MB of voices, 106 MB of cut-out model, 22.5 MB of image check model); each lock file (schema version 1, the fixed
list LOCKS below) pins every file by URL (a fixed Hugging Face revision, a GitHub commit or a GitHub release asset
that is never replaced), SHA-256 and size. This script downloads what is missing or differs and verifies every file;
a file whose hash doesn't match its lock fails the run (and is not kept). A second run with all files in place
downloads nothing. The download happens on the developer's or CI's machine, never in the app.

    python3 scripts/fetch_assets.py            # download what is missing, verify everything
    python3 scripts/fetch_assets.py --check    # verify only (no network): exit 1 when a file is missing or differs

A build without the files still works: the app reads a voice pack as missing and speaks with the system voice, the
cut assist cuts without the model, and the image check reads as not available.
"""
import argparse
import hashlib
import json
import os
import sys
import tempfile
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Every lock file, next to the folder holding one folder per pack.
LOCKS = [
    ROOT / "assets" / "voices" / "voices.lock.json",
    ROOT / "assets" / "cut_out" / "cut_out.lock.json",
    ROOT / "assets" / "image_check" / "image_check.lock.json",
]
CHUNK = 1 << 20


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        for block in iter(lambda: fh.read(CHUNK), b""):
            digest.update(block)
    return digest.hexdigest()


def entries(lock: dict):
    for pack, spec in sorted(lock["packs"].items()):
        for entry in spec["files"]:
            yield pack, entry


def problem(path: Path, entry: dict) -> str | None:
    """Why the file at [path] doesn't match its lock [entry]; None when it does."""
    if not path.is_file():
        return "missing"
    if path.stat().st_size != entry["size"]:
        return f"size {path.stat().st_size}, expected {entry['size']}"
    actual = sha256(path)
    if actual != entry["sha256"]:
        return f"SHA-256 {actual}, expected {entry['sha256']}"
    return None


def download(entry: dict, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, temp = tempfile.mkstemp(prefix=".fetch-", dir=target.parent)
    try:
        request = urllib.request.Request(entry["url"], headers={"User-Agent": "fetch_assets/1"})
        with urllib.request.urlopen(request, timeout=120) as response, os.fdopen(fd, "wb") as out:
            for block in iter(lambda: response.read(CHUNK), b""):
                out.write(block)
        reason = problem(Path(temp), entry)
        if reason is not None:
            raise RuntimeError(f"{target.relative_to(ROOT)}: downloaded file does not match the lock ({reason})")
        os.replace(temp, target)
    finally:
        if os.path.exists(temp):
            os.remove(temp)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="verify only, download nothing")
    args = parser.parse_args()
    failures = 0
    fetched = 0
    total = 0
    for lock_path in LOCKS:
        lock = json.loads(lock_path.read_text(encoding="utf-8"))
        if lock.get("version") != 1:
            print(f"{lock_path.relative_to(ROOT)}: unknown version {lock.get('version')}")
            failures += 1
            continue
        for pack, entry in entries(lock):
            total += 1
            target = lock_path.parent / pack / entry["path"]
            reason = problem(target, entry)
            if reason is None:
                continue
            if args.check:
                print(f"{target.relative_to(ROOT)}: {reason}")
                failures += 1
                continue
            print(f"fetching {target.relative_to(ROOT)} ({entry['size'] / 1e6:.1f} MB)", flush=True)
            try:
                download(entry, target)
                fetched += 1
            except Exception as error:  # noqa: BLE001 - report every file, then fail
                print(f"FAILED {error}")
                failures += 1
    locks = ", ".join(str(p.relative_to(ROOT)) for p in LOCKS)
    if failures:
        print(f"{failures} of {total} pinned file(s) missing or not matching their lock ({locks})")
        return 1
    print(f"{total} pinned file(s) verified, {fetched} fetched ({locks})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
