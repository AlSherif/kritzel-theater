#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Estimate how large the app is to download, show where the size comes from, and compare it with the marks in
scripts/app_size_limits.json (plan app-size).

    python3 scripts/check_app_size.py --store play build/app/outputs/flutter-apk/app-play-release.apk
    python3 scripts/check_app_size.py --store play build/app/outputs/bundle/playRelease/app-play-release.aab
    python3 scripts/check_app_size.py --store ios build/ios/iphoneos/Runner.app      # or build/ios/ipa/*.ipa
    python3 scripts/check_app_size.py --store fdroid build/app/outputs/flutter-apk/app-fdroid-release.apk
    python3 scripts/check_app_size.py --self-test

It prints a Markdown table (MB are 10^6 bytes): each model pack, the samples, the other assets, the native libraries,
the code and the rest, unpacked and packed. "Packed" is every file by itself with gzip level 6, the closest local
estimate of what a store sends. The real number is only in the Play Console and App Store Connect.

- Android: one sum per processor type the app is built for (a `lib/<type>/libapp.so`), because Play sends a phone only
  its own type's libraries. Libraries of other types (the ONNX Runtime brings them along) and a bundle's
  `BUNDLE-METADATA` don't count.
- iOS: two sums, one with everything packed and one with the code unpacked: Apple encrypts an app's code, which then
  packs badly. The marks apply to the first.

Exit 1 when a sum reaches the store's `fail` mark; at `warn` it only warns. Raising a mark is the owner's decision.
Python 3, standard library only.
"""
import argparse
import json
import os
import re
import sys
import tempfile
import zipfile
import zlib
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fetch_assets  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
LIMITS = ROOT / "scripts" / "app_size_limits.json"
# The folders with one folder per model pack, e.g. `assets/voices`.
PACK_ROOTS = [lock.parent.relative_to(ROOT).as_posix() for lock in fetch_assets.LOCKS]
CHUNK = 1 << 20
MACH_O = (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe")
ABI_LIB = re.compile(r"(?:^|/)lib/([^/]+)/([^/]+)$")
LIBRARIES, CODE, SAMPLES, ASSETS, REST = "Native libraries", "Code", "Samples", "Other assets", "Rest"


def measure(stream):
    """(size, packed size, first bytes) of [stream]."""
    packer = zlib.compressobj(6)
    size = packed = 0
    head = b""
    for block in iter(lambda: stream.read(CHUNK), b""):
        head = head or block[:4]
        size += len(block)
        packed += len(packer.compress(block))
    return size, packed + len(packer.flush()), head


def files(bundle):
    """(path, size, packed size, first bytes) of every file in [bundle]: a ZIP (APK, AAB, IPA) or a Runner.app."""
    if bundle.is_dir():
        for path in sorted(bundle.rglob("*")):
            if path.is_file() and not path.is_symlink():
                with path.open("rb") as stream:
                    yield path.relative_to(bundle).as_posix(), *measure(stream)
        return
    with zipfile.ZipFile(bundle) as archive:
        for info in archive.infolist():
            if not info.is_dir():
                with archive.open(info) as stream:
                    yield info.filename, *measure(stream)


def group(path, head, ios):
    """(group, processor type or None) of one file; None when no device downloads it."""
    if path.startswith("BUNDLE-METADATA/"):
        return None
    if "flutter_assets/" in path:
        asset = path.split("flutter_assets/", 1)[1]
        for root in PACK_ROOTS:
            rest = asset[len(root) + 1:] if asset.startswith(root + "/") else ""
            if "/" in rest:
                return f"Model pack {rest.split('/')[0]}", None
        return (SAMPLES if asset.startswith("assets/samples/") else ASSETS), None
    if ios:
        if head not in MACH_O:
            return REST, None
        own = path.endswith("App.framework/App") or path.split("/")[-1] == "Runner"
        return (CODE if own else LIBRARIES), None
    library = ABI_LIB.search(path)
    if library:
        return (CODE if library[2] == "libapp.so" else LIBRARIES), library[1]
    return (CODE if path.endswith(".dex") else REST), None


def table(bundle, ios):
    """The download per device type: {type: {group: [size, packed]}}; iOS has the one type `iOS`."""
    shared = defaultdict(lambda: [0, 0])
    by_type = defaultdict(lambda: defaultdict(lambda: [0, 0]))
    built_for = set()
    for path, size, packed, head in files(bundle):
        found = group(path, head, ios)
        if found is None:
            continue
        name, abi = found
        row = by_type[abi][name] if abi else shared[name]
        row[0] += size
        row[1] += packed
        if abi and name == CODE:
            built_for.add(abi)
    out = {}
    for kind in ["iOS"] if ios else sorted(built_for):
        rows = {name: list(values) for name, values in shared.items()}
        for name, (size, packed) in (by_type[kind] if not ios else {}).items():
            row = rows.setdefault(name, [0, 0])
            row[0] += size
            row[1] += packed
        out[kind] = rows
    return out


def order(name):
    known = [SAMPLES, ASSETS, LIBRARIES, CODE, REST]
    return (known.index(name) + 1 if name in known else 0, name)


def report(kind, rows):
    """The Markdown table of one device type, and its sum packed in bytes."""
    size, packed = (sum(row[i] for row in rows.values()) for i in (0, 1))
    lines = [f"| {kind} | MB | Packed |", "| --- | ---: | ---: |"]
    lines += [f"| {name} | {rows[name][0] / 1e6:.1f} | {rows[name][1] / 1e6:.1f} |" for name in sorted(rows, key=order)]
    lines.append(f"| **Together** | **{size / 1e6:.1f}** | **{packed / 1e6:.1f}** |")
    return lines, packed


def verdict(store, kind, packed, limits):
    """(line, whether the check fails) for a download of [packed] bytes."""
    size = f"{kind}: about {packed / 1e6:.0f} MB to download"
    marks = limits[store]
    if not marks:
        return f"{size} (no mark for {store})", False
    named = f"marks for {store}: warn at {marks['warn']} MB, fail at {marks['fail']} MB"
    if packed >= marks["fail"] * 1e6:
        return f"FAIL {size} ({named}); raising a mark is the owner's decision", True
    if packed >= marks["warn"] * 1e6:
        return f"WARNING {size} ({named})", False
    return f"OK {size} ({named})", False


def run(bundle, store, limits, say=print):
    ios = store == "ios"
    tables = table(Path(bundle), ios)
    if not tables:
        say(f"{bundle}: no lib/<processor type>/libapp.so: not a release or profile build for Android")
        return 2
    if ios and CODE not in tables["iOS"]:
        say(f"{bundle}: no App.framework/App: not a built iOS app")
        return 2
    failed = False
    for kind, rows in tables.items():
        lines, packed = report(kind, rows)
        for line in lines:
            say(line)
        say("")
        line, over = verdict(store, kind, packed, limits)
        failed |= over
        say(line)
        if line.startswith("WARNING") and os.environ.get("GITHUB_ACTIONS"):
            print(f"::warning::{line}", file=sys.stderr)
        if ios:
            code = sum(rows[name][0] - rows[name][1] for name in (CODE, LIBRARIES) if name in rows)
            say(f"With the code unpacked (the worst case): about {(packed + code) / 1e6:.0f} MB")
        say("")
    return 1 if failed else 0


def self_test():
    """Synthetic bundles, whose random bytes don't pack, against small marks (in 10^6 bytes)."""
    limits = {"play": {"warn": 0.3, "fail": 0.5}, "ios": {"warn": 0.3, "fail": 0.5}, "fdroid": {}}
    ok = True

    def expect(name, got, wanted):
        nonlocal ok
        ok &= got == wanted
        print(f"self-test {name}: {got!r} {'ok' if got == wanted else f'WRONG, expected {wanted!r}'}")

    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)

        def bundle(name, entries):
            with zipfile.ZipFile(tmp / name, "w") as archive:
                for entry, data in entries.items():
                    archive.writestr(entry, data)
            return tmp / name

        def noise(kb):
            return os.urandom(kb * 1000)

        fa = "assets/flutter_assets/"

        def apk(kb, prefix=""):
            return {prefix + fa + "assets/voices/de/model.onnx": noise(kb),
                    prefix + fa + "assets/voices/voices.lock.json": b"{}",
                    prefix + fa + "assets/samples/drawings/a.png": noise(10),
                    prefix + "lib/arm64-v8a/libapp.so": noise(20), prefix + "lib/arm64-v8a/libonnx.so": noise(30),
                    prefix + "lib/x86/libonnx.so": noise(900), prefix + "classes.dex": noise(5)}

        small = bundle("small.apk", apk(100))
        expect("small.apk", run(small, "play", limits, lambda *_: None), 0)
        rows = table(small, False)
        expect("only the built type", sorted(rows), ["arm64-v8a"])
        expect("the groups", {k: round(v[0] / 1000) for k, v in rows["arm64-v8a"].items()},
               {"Model pack de": 100, ASSETS: 0, SAMPLES: 10, CODE: 25, LIBRARIES: 30})
        said = []
        expect("warn.apk", run(bundle("warn.apk", apk(300)), "play", limits, said.append), 0)
        expect("warn.apk warns", any(line.startswith("WARNING") for line in said), True)
        large = bundle("large.apk", apk(600))
        expect("large.apk", run(large, "play", limits, lambda *_: None), 1)
        expect("large.apk for F-Droid", run(large, "fdroid", limits, lambda *_: None), 0)
        expect("small.aab", run(bundle("small.aab", {**apk(100, "base/"), "BUNDLE-METADATA/symbols": noise(900)}),
                                "play", limits, lambda *_: None), 0)
        expect("debug.apk", run(bundle("debug.apk", {"classes.dex": b"x"}), "play", limits, lambda *_: None), 2)
        app = "Payload/Runner.app/"
        ipa = {app + "Frameworks/App.framework/App": MACH_O[0] + b"\0" * 400_000, app + "Runner": MACH_O[0] + noise(10),
               app + "Frameworks/opencv.framework/opencv": MACH_O[0] + noise(20), app + "Info.plist": b"plist",
               app + "Frameworks/App.framework/flutter_assets/assets/cut_out/sam/encoder.onnx": noise(100)}
        said = []
        expect("small.ipa", run(bundle("small.ipa", ipa), "ios", limits, said.append), 0)
        expect("the worst case", any("unpacked" in line and "about 1 MB" in line for line in said), True)
        expect("no-code.ipa", run(bundle("no-code.ipa", {app + "Info.plist": b"x"}), "ios", limits, lambda *_: None), 2)
    real = json.loads(LIMITS.read_text(encoding="utf-8"))
    expect("the marks", all(not real[s] or real[s]["warn"] < real[s]["fail"] for s in ("play", "ios", "fdroid")), True)
    print("self-test passed" if ok else "self-test FAILED")
    return 0 if ok else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("bundle", nargs="?", help="an .apk, .aab, .ipa or a Runner.app folder")
    parser.add_argument("--store", choices=["play", "ios", "fdroid"], help="whose marks apply")
    parser.add_argument("--self-test", action="store_true", help="check the checker on synthetic bundles")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.bundle or not args.store:
        parser.error("name a bundle and its --store, or use --self-test")
    if not Path(args.bundle).exists():
        parser.error(f"{args.bundle}: no such file or folder")
    return run(args.bundle, args.store, json.loads(LIMITS.read_text(encoding="utf-8")))


if __name__ == "__main__":
    sys.exit(main())
