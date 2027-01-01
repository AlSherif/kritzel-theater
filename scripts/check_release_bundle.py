#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check a release (or profile) build for developer code and test material (plan ai-wishes-and-test-stories,
ADR-0029): the third layer of the store-build guard.

    python3 scripts/check_release_bundle.py build/app/outputs/flutter-apk/app-play-release.apk
    python3 scripts/check_release_bundle.py build/app/outputs/bundle/playRelease/app-play-release.aab
    python3 scripts/check_release_bundle.py --fdroid build/app/outputs/flutter-apk/app-fdroid-release.apk
    python3 scripts/check_release_bundle.py --without-impressum build/app/outputs/flutter-apk/app-play-release.apk
    python3 scripts/check_release_bundle.py build/ios/ipa/kritzel_theater.ipa
    python3 scripts/check_release_bundle.py build/ios/iphoneos/Runner.app
    python3 scripts/check_release_bundle.py --self-test

It reads an APK, an AAB or an IPA (ZIP files) or a built Runner.app folder and fails (exit 1) when
- a Flutter asset path (`.../flutter_assets/...`) contains `test_pack`, `demo_pack`, `test_stories`, `fixtures` or `build/`;
- any file has the SHA-256 of a file in `test/fixtures/drawings/photos/` or `test/fixtures/test_stories/`;
- an AOT binary (`libapp.so` on Android, `App.framework/App` on iOS) holds the developer marker (`developerMarker`
  in lib/app/developer/test_pack_install.dart), which only a build with the developer switch keeps;
- a store build lacks the owner's private Impressum details: the git-ignored `assets/legal/impressum.local.json`
  must be bundled and, merged over `impressum.json`, leave no `<<…>>` placeholder (owner, 2026-12-26: option B; write
  it with scripts/write_impressum_local.py before building). An F-Droid build, made from the public tree without it,
  passes `--fdroid` to skip this; CI's release APK (platform.yml, `android-release`), which never goes to a store and
  gets no secrets, the same as `--without-impressum`.
A build without an AOT binary (a debug build) is "not a release or profile build" (exit 2): its kernel file keeps
unreached code, so it can't be checked this way. Python 3, standard library only.
"""
import argparse
import hashlib
import json
import re
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import impressum as impressum_files  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
LEGAL = "assets/legal/"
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


def impressum_findings(legal):
    """Why the bundled Impressum ([legal]: file name in assets/legal/ -> bytes) isn't filled; never names a value."""
    if "impressum.json" not in legal:
        return ["the bundle has no assets/legal/impressum.json"]
    if impressum_files.LOCAL_NAME not in legal:
        return [f"the bundle lacks assets/legal/{impressum_files.LOCAL_NAME} (the owner's Impressum details): write it "
                "with scripts/write_impressum_local.py and build again (an F-Droid build: --fdroid)"]
    try:
        merged = impressum_files.merge(json.loads(legal["impressum.json"]), json.loads(legal[impressum_files.LOCAL_NAME]))
    except ValueError as error:  # JSONDecodeError included
        return [f"the bundled Impressum doesn't read: {error}"]
    left = impressum_files.placeholder_fields(merged)
    return [f"the bundled Impressum still holds placeholders in: {', '.join(left)}"] if left else []


def check(bundle, fixtures, marker, store=True):
    """The findings for [bundle] and what was checked; (None, counts) when it has no AOT binary."""
    hashes = fixture_hashes(fixtures)
    needles = [marker.encode("utf-8"), marker.encode("utf-16-le")]
    findings = []
    legal = {}
    counts = {"files": 0, "assets": 0, "aot": 0, "fixtures": len(hashes)}
    for path, data in entries(bundle):
        counts["files"] += 1
        if "flutter_assets/" in path:
            counts["assets"] += 1
            asset = path.split("flutter_assets/", 1)[1]
            if asset.startswith(LEGAL) and "/" not in asset[len(LEGAL):]:
                legal[asset[len(LEGAL):]] = data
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
    if store:
        findings += impressum_findings(legal)
    return findings, counts


def run(bundle, fixtures=FIXTURES, marker=None, quiet=False, store=True):
    marker = marker or developer_marker()
    findings, counts = check(Path(bundle), fixtures, marker, store)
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
    say("OK: no developer code, no test material" + (", the Impressum filled" if store else " (the Impressum not checked)"))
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
        committed = json.dumps({"name": "<<OWNER_NAME>>", "city": "<<CITY>>", "email": "a@b", "_comment": "<<x>>"})
        local = json.dumps({"name": "Erika Mustermann", "city": "Musterstadt"})
        apk_legal = "assets/flutter_assets/assets/legal/"
        ios_legal = "Payload/Runner.app/Frameworks/App.framework/flutter_assets/assets/legal/"
        legal = {apk_legal + "impressum.json": committed, apk_legal + "impressum.local.json": local}
        clean = {"assets/flutter_assets/assets/samples/manifest.json": b"{}", "lib/arm64-v8a/libapp.so": aot}
        cases = [
            ("clean.apk", {**clean, **legal}, 0, True),
            ("asset.apk", {"assets/flutter_assets/test_pack/manifest.json": b"{}",
                           "lib/arm64-v8a/libapp.so": aot, **legal}, 1, True),
            ("fixture.aab", {"base/assets/flutter_assets/assets/samples/x.jpg": b"a real photo, synthetic",
                             "base/lib/arm64-v8a/libapp.so": aot,
                             **{"base/" + k: v for k, v in legal.items()}}, 1, True),
            ("marker.ipa", {"Payload/Runner.app/Frameworks/App.framework/App": aot + marker.encode() + b"\0",
                            "Payload/Runner.app/Frameworks/App.framework/flutter_assets/AssetManifest.bin": b"",
                            ios_legal + "impressum.json": committed, ios_legal + "impressum.local.json": local}, 1, True),
            ("debug.apk", {"assets/flutter_assets/kernel_blob.bin": marker.encode()}, 2, True),
            ("no-local-impressum.apk", {**clean, apk_legal + "impressum.json": committed}, 1, True),
            ("placeholder-left.apk", {**clean, **legal,
                                      apk_legal + "impressum.local.json": json.dumps({"name": "Erika Mustermann"})},
             1, True),
            ("number-in-local.apk", {**clean, **legal, apk_legal + "impressum.local.json":
                                     json.dumps({"name": "Erika Mustermann", "city": 12345})}, 1, True),
            ("fdroid.apk", {**clean, apk_legal + "impressum.json": committed}, 0, False),
            ("clean.ipa", {"Payload/Runner.app/Frameworks/App.framework/App": aot,
                           ios_legal + "impressum.json": committed, ios_legal + "impressum.local.json": local}, 0, True),
        ]
        ok = True
        for name, files, expected, store in cases:
            got = run(bundle(name, files), fixtures=[fixture_dir], marker=marker, quiet=True, store=store)
            status = "ok" if got == expected else "WRONG"
            ok &= got == expected
            print(f"self-test {name}: exit {got} (expected {expected}) {status}")
        app = tmp / "Runner.app"
        (app / "Frameworks" / "App.framework").mkdir(parents=True)
        (app / "Frameworks" / "App.framework" / "App").write_bytes(aot + marker.encode("utf-16-le"))
        got = run(app, fixtures=[fixture_dir], marker=marker, quiet=True, store=False)
        ok &= got == 1
        print(f"self-test Runner.app: exit {got} (expected 1) {'ok' if got == 1 else 'WRONG'}")
    print("self-test passed" if ok else "self-test FAILED")
    return 0 if ok else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("bundle", nargs="?", help="an .apk, .aab, .ipa or a Runner.app folder")
    parser.add_argument("--self-test", action="store_true", help="check the checker on synthetic bundles")
    parser.add_argument("--fdroid", "--without-impressum", dest="public_tree", action="store_true",
                        help="a build from the public tree (F-Droid's, or CI's, which goes to no store): don't require "
                             "the owner's Impressum details")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.bundle:
        parser.error("name a bundle or use --self-test")
    if not Path(args.bundle).exists():
        parser.error(f"{args.bundle}: no such file or folder")
    return run(args.bundle, store=not args.public_tree)


if __name__ == "__main__":
    sys.exit(main())
