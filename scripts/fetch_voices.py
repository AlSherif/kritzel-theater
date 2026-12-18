#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fetch the app's own voices into assets/voices/<pack>/ (plan own-neural-voice, ADR-0021).

The voice and phonemizer files are not committed (about 160 MB); assets/voices/voices.lock.json pins each one by URL
(a fixed Hugging Face or GitHub revision), SHA-256 and size. This script downloads what is missing or differs and
verifies every file; a file whose hash doesn't match the lock fails the run (and is not kept). A second run with all
files in place downloads nothing. The download happens on the developer's or CI's machine, never in the app.

    python3 scripts/fetch_voices.py            # download what is missing, verify everything
    python3 scripts/fetch_voices.py --check    # verify only (no network): exit 1 when a file is missing or differs

A build without the files still works: the app reads the pack as missing and speaks with the system voice.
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
VOICES = ROOT / "assets" / "voices"
LOCK = VOICES / "voices.lock.json"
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
        request = urllib.request.Request(entry["url"], headers={"User-Agent": "fetch_voices/1"})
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
    lock = json.loads(LOCK.read_text(encoding="utf-8"))
    if lock.get("version") != 1:
        print(f"{LOCK.relative_to(ROOT)}: unknown version {lock.get('version')}")
        return 1
    failures = 0
    fetched = 0
    for pack, entry in entries(lock):
        target = VOICES / pack / entry["path"]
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
    total = sum(1 for _ in entries(lock))
    if failures:
        print(f"{failures} of {total} voice file(s) missing or not matching {LOCK.relative_to(ROOT)}")
        return 1
    print(f"{total} voice file(s) verified, {fetched} fetched")
    return 0


if __name__ == "__main__":
    sys.exit(main())
