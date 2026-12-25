#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check a release (or profile) build for developer code and test material (plan ai-wishes-and-test-stories,
ADR-0029): the third layer of the store-build guard.

    python3 scripts/check_release_bundle.py build/app/outputs/flutter-apk/app-play-release.apk
    python3 scripts/check_release_bundle.py build/app/outputs/bundle/playRelease/app-play-release.aab
    python3 scripts/check_release_bundle.py build/app/outputs/flutter-apk/app-fdroid-release.apk
    python3 scripts/check_release_bundle.py build/ios/ipa/kritzel_theater.ipa
    python3 scripts/check_release_bundle.py build/ios/iphoneos/Runner.app
    python3 scripts/check_release_bundle.py --self-test

It reads an APK, an AAB or an IPA (ZIP files) or a built Runner.app folder and fails (exit 1) when
- a Flutter asset path (`.../flutter_assets/...`) contains `test_pack`, `demo_pack`, `test_stories`, `fixtures` or `build/`;
- any file has the SHA-256 of a file in `test/fixtures/drawings/photos/` or `test/fixtures/test_stories/`;
- an AOT binary (`libapp.so` on Android, `App.framework/App` on iOS) holds the developer marker (`developerMarker`
  in lib/app/developer/test_pack_install.dart), which only a build with the developer switch keeps.
A build without an AOT binary (a debug build) is "not a release or profile build" (exit 2): its kernel file keeps
unreached code, so it can't be checked this way. Python 3, standard library only.
"""
import argparse
import hashlib
import re
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURES = [ROOT / "test" / "fixtures" / "drawings" / "photos", ROOT / "test" / "fixtures" / "test_stories"]
MARKER_SOURCE = ROOT / "lib" / "app" / "developer" / "test_pack_install.dart"
ASSET_WORDS = ("test_pack", "demo_pack", "test_stories", "fixtures", "build/")
EMPTY_SHA = hashlib.sha256(b"").hexdigest()


def developer_marker():
    """The marker as the app's code names it (one source of truth)."""
    text = MARKER_SOURCE.read_text(encoding="utf-8")
    match = re.search(r"const developerMarker = '([^']+)';", text)
    if not match:
        sys.exit(f"no developerMarker in {MARKER_SOURCE.relative_to(ROOT)}")
    return match.group(1)


def fixture_hashes(folders):
    """SHA-256 of every non-empty file in [folders] (missing folders count as empty), by hash → path."""
    out = {}
    for folder in folders:
        if not folder.is_dir():
            continue
        for path in sorted(folder.rglob("*")):
            if path.is_file():
                sha = hashlib.sha256(path.read_bytes()).hexdigest()
                if sha != EMPTY_SHA:
                    out[sha] = str(path.relative_to(ROOT) if path.is_relative_to(ROOT) else path)
    return out


def entries(bundle):
    """(path, bytes) of every file in [bundle]: a ZIP (APK, AAB, IPA) or a folder (Runner.app)."""
    if bundle.is_dir():
        for path in sorted(bundle.rglob("*")):
            if path.is_file() and not path.is_symlink():
                yield path.relative_to(bundle).as_posix(), path.read_bytes()
        return
    with zipfile.ZipFile(bundle) as archive:
        for info in archive.infolist():
            if not info.is_dir():
                yield info.filename, archive.read(info)


def is_aot(path):
    return path.endswith("/libapp.so") or path == "libapp.so" or path.endswith("App.framework/App")


def check(bundle, fixtures, marker):
    """The findings for [bundle] and what was checked; (None, counts) when it has no AOT binary."""
    hashes = fixture_hashes(fixtures)
    needles = [marker.encode("utf-8"), marker.encode("utf-16-le")]
    findings = []
    counts = {"files": 0, "assets": 0, "aot": 0, "fixtures": len(hashes)}
    for path, data in entries(bundle):
        counts["files"] += 1
        if "flutter_assets/" in path:
            counts["assets"] += 1
            asset = path.split("flutter_assets/", 1)[1]
            for word in ASSET_WORDS:
                if word in asset:
                    findings.append(f"asset path with {word!r}: {path}")
        sha = hashlib.sha256(data).hexdigest()
        if sha in hashes:
            findings.append(f"{path} is the fixture {hashes[sha]}")
        if is_aot(path):
            counts["aot"] += 1
            if any(n in data for n in needles):
                findings.append(f"the AOT binary {path} holds the developer marker (a KRITZEL_DEV build)")
    if counts["aot"] == 0:
        return None, counts
    return findings, counts


def run(bundle, fixtures=FIXTURES, marker=None, quiet=False):
    marker = marker or developer_marker()
    findings, counts = check(Path(bundle), fixtures, marker)
    say = (lambda *_: None) if quiet else print
    if findings is None:
        say(f"{bundle}: no AOT binary (libapp.so or App.framework/App): not a release or profile build")
        return 2
    say(f"{bundle}: {counts['files']} files, {counts['assets']} Flutter assets, {counts['aot']} AOT binaries, "
        f"{counts['fixtures']} fixture hashes, marker {marker!r}")
    if findings:
        for finding in findings:
            say(f"FAIL {finding}")
        return 1
    say("OK: no developer code, no test material")
    return 0


def self_test():
    """Synthetic bundles, one failure each, plus a clean one and one without an AOT binary."""
    marker = "kritzel-self-test-marker"
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        fixture_dir = tmp / "fixtures"
        fixture_dir.mkdir()
        (fixture_dir / "photo.jpg").write_bytes(b"a real photo, synthetic")

        def bundle(name, files):
            path = tmp / name
            with zipfile.ZipFile(path, "w") as archive:
                for entry, data in files.items():
                    archive.writestr(entry, data)
            return path

        aot = b"\x7fELF ... dart code without the marker ..."
        cases = [
            ("clean.apk", {"assets/flutter_assets/assets/samples/manifest.json": b"{}",
                           "lib/arm64-v8a/libapp.so": aot}, 0),
            ("asset.apk", {"assets/flutter_assets/test_pack/manifest.json": b"{}",
                           "lib/arm64-v8a/libapp.so": aot}, 1),
            ("fixture.aab", {"base/assets/flutter_assets/assets/samples/x.jpg": b"a real photo, synthetic",
                             "base/lib/arm64-v8a/libapp.so": aot}, 1),
            ("marker.ipa", {"Payload/Runner.app/Frameworks/App.framework/App": aot + marker.encode() + b"\0",
                            "Payload/Runner.app/Frameworks/App.framework/flutter_assets/AssetManifest.bin": b""}, 1),
            ("debug.apk", {"assets/flutter_assets/kernel_blob.bin": marker.encode()}, 2),
        ]
        ok = True
        for name, files, expected in cases:
            got = run(bundle(name, files), fixtures=[fixture_dir], marker=marker, quiet=True)
            status = "ok" if got == expected else "WRONG"
            ok &= got == expected
            print(f"self-test {name}: exit {got} (expected {expected}) {status}")
        app = tmp / "Runner.app"
        (app / "Frameworks" / "App.framework").mkdir(parents=True)
        (app / "Frameworks" / "App.framework" / "App").write_bytes(aot + marker.encode("utf-16-le"))
        got = run(app, fixtures=[fixture_dir], marker=marker, quiet=True)
        ok &= got == 1
        print(f"self-test Runner.app: exit {got} (expected 1) {'ok' if got == 1 else 'WRONG'}")
    print("self-test passed" if ok else "self-test FAILED")
    return 0 if ok else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("bundle", nargs="?", help="an .apk, .aab, .ipa or a Runner.app folder")
    parser.add_argument("--self-test", action="store_true", help="check the checker on synthetic bundles")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.bundle:
        parser.error("name a bundle or use --self-test")
    if not Path(args.bundle).exists():
        parser.error(f"{args.bundle}: no such file or folder")
    return run(args.bundle)


if __name__ == "__main__":
    sys.exit(main())
