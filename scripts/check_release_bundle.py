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
  it with scripts/write_impressum_local.py before building). CI's release APK (platform.yml, `android-release`), which
  never goes to a store and gets no secrets, passes `--without-impressum` to skip this;
- a pinned file (the own voices, the cut-out model, the image check's model: the three locks that
  scripts/fetch_assets.py reads) is missing or differs from its lock in size or SHA-256, or one of the packs' folders
  holds a file no lock names, except `credits.txt` (plan app-size): without this, a build whose models were never
  fetched passes and speaks with the system voice.

An F-Droid build, made from the public tree, passes `--fdroid`: no Impressum details, and a missing pinned file is only
a note. A damaged or unknown one is a finding there too.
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
import fetch_assets  # noqa: E402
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


def pinned_files(locks=None):
    """What a bundle must hold of the packs: asset key -> (size, SHA-256), the lock files themselves included."""
    out = {}
    for lock_path in locks or fetch_assets.LOCKS:
        folder = lock_path.parent.relative_to(ROOT).as_posix()
        data = lock_path.read_bytes()
        out[f"{folder}/{lock_path.name}"] = (len(data), hashlib.sha256(data).hexdigest())
        for pack, entry in fetch_assets.entries(json.loads(data)):
            out[f"{folder}/{pack}/{entry['path']}"] = (entry["size"], entry["sha256"])
    return out


def pinned_findings(pinned, bundled):
    """(findings, missing) for the [pinned] files, given what lies in the packs' folders of the bundle ([bundled]:
    asset key -> (size, SHA-256))."""
    hint = "run `python3 scripts/fetch_assets.py` and build again"
    missing = [f"{asset} is missing: {hint}" for asset in sorted(pinned) if asset not in bundled]
    findings = []
    for asset, (size, sha) in sorted(bundled.items()):
        if asset not in pinned:
            if not asset.endswith("/credits.txt"):
                findings.append(f"{asset} is in no lock: delete it, {hint}")
        elif (size, sha) != pinned[asset]:
            findings.append(f"{asset} differs from its lock ({size} bytes, expected {pinned[asset][0]}): {hint}")
    return findings, missing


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


def check(bundle, fixtures, marker, impressum, pinned, fdroid):
    """(findings, notes, counts) for [bundle]; findings are None when it has no AOT binary. [impressum]: require the
    owner's details; [pinned]: what [pinned_files] gives; [fdroid]: a missing pinned file is a note."""
    hashes = fixture_hashes(fixtures)
    needles = [marker.encode("utf-8"), marker.encode("utf-16-le")]
    findings = []
    legal = {}
    # The folders of the locks, e.g. `assets/voices/`.
    roots = tuple(sorted({"/".join(asset.split("/")[:2]) + "/" for asset in pinned}))
    bundled = {}
    counts = {"files": 0, "assets": 0, "aot": 0, "fixtures": len(hashes), "pinned": len(pinned)}
    for path, data in entries(bundle):
        counts["files"] += 1
        if "flutter_assets/" in path:
            counts["assets"] += 1
            asset = path.split("flutter_assets/", 1)[1]
            if asset.startswith(LEGAL) and "/" not in asset[len(LEGAL):]:
                legal[asset[len(LEGAL):]] = data
            if asset.startswith(roots):
                bundled[asset] = (len(data), hashlib.sha256(data).hexdigest())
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
        return None, [], counts
    if impressum:
        findings += impressum_findings(legal)
    wrong, missing = pinned_findings(pinned, bundled)
    findings += wrong
    if not fdroid:
        findings += missing
    return findings, missing if fdroid else [], counts


def run(bundle, fixtures=FIXTURES, marker=None, quiet=False, impressum=True, pinned=None, fdroid=False):
    marker = marker or developer_marker()
    pinned = pinned_files() if pinned is None else pinned
    findings, notes, counts = check(Path(bundle), fixtures, marker, impressum, pinned, fdroid)
    say = (lambda *_: None) if quiet else print
    if findings is None:
        say(f"{bundle}: no AOT binary (libapp.so or App.framework/App): not a release or profile build")
        return 2
    say(f"{bundle}: {counts['files']} files, {counts['assets']} Flutter assets, {counts['aot']} AOT binaries, "
        f"{counts['fixtures']} fixture hashes, {counts['pinned']} pinned files, marker {marker!r}")
    for note in notes:
        say(f"NOTE {note}")
    if findings:
        for finding in findings:
            say(f"FAIL {finding}")
        return 1
    say("OK: no developer code, no test material, "
        + ("the pinned files as locked" if not notes else f"{len(notes)} pinned files missing (F-Droid)")
        + (", the Impressum filled" if impressum else " (the Impressum not checked)"))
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
        for name, files, expected, impressum in cases:
            got = run(bundle(name, files), fixtures=[fixture_dir], marker=marker, quiet=True, impressum=impressum,
                      pinned={})
            status = "ok" if got == expected else "WRONG"
            ok &= got == expected
            print(f"self-test {name}: exit {got} (expected {expected}) {status}")
        app = tmp / "Runner.app"
        (app / "Frameworks" / "App.framework").mkdir(parents=True)
        (app / "Frameworks" / "App.framework" / "App").write_bytes(aot + marker.encode("utf-16-le"))
        got = run(app, fixtures=[fixture_dir], marker=marker, quiet=True, impressum=False, pinned={})
        ok &= got == 1
        print(f"self-test Runner.app: exit {got} (expected 1) {'ok' if got == 1 else 'WRONG'}")
        # The pinned files: a lock, its model and the credits that no lock names.
        def sized(data):
            return len(data), hashlib.sha256(data).hexdigest()

        folder = "assets/flutter_assets/"
        pinned = {"assets/voices/voices.lock.json": sized(b"{}"), "assets/voices/de/model.onnx": sized(b"the model")}
        packs = {**clean, folder + "assets/voices/voices.lock.json": b"{}",
                 folder + "assets/voices/de/model.onnx": b"the model", folder + "assets/voices/de/credits.txt": b"thanks"}
        without = {k: v for k, v in packs.items() if not k.endswith("model.onnx")}
        damaged = {**packs, folder + "assets/voices/de/model.onnx": b"a model??"}
        unknown = {**packs, folder + "assets/voices/de/old-model.onnx": b"the old model"}
        for name, files, fdroid, expected in [
            ("models.apk", packs, False, 0),
            ("model-missing.apk", without, False, 1),
            ("model-damaged.apk", damaged, False, 1),
            ("model-unknown.apk", unknown, False, 1),
            ("models-fdroid.apk", packs, True, 0),
            ("model-missing-fdroid.apk", without, True, 0),
            ("model-damaged-fdroid.apk", damaged, True, 1),
            ("model-unknown-fdroid.apk", unknown, True, 1),
        ]:
            got = run(bundle(name, files), fixtures=[fixture_dir], marker=marker, quiet=True, impressum=False,
                      pinned=pinned, fdroid=fdroid)
            ok &= got == expected
            print(f"self-test {name}: exit {got} (expected {expected}) {'ok' if got == expected else 'WRONG'}")
        found, missing = pinned_findings(pinned, {})
        ok &= not found and len(missing) == 2 and all("scripts/fetch_assets.py" in m for m in missing)
        real = pinned_files()
        ok &= "assets/image_check/marqo-nsfw-384/model.onnx" in real and len(real) > len(fetch_assets.LOCKS)
    print("self-test passed" if ok else "self-test FAILED")
    return 0 if ok else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("bundle", nargs="?", help="an .apk, .aab, .ipa or a Runner.app folder")
    parser.add_argument("--self-test", action="store_true", help="check the checker on synthetic bundles")
    parser.add_argument("--fdroid", action="store_true",
                        help="an F-Droid build from the public tree: don't require the owner's Impressum details, and "
                             "only note missing pinned files")
    parser.add_argument("--without-impressum", action="store_true",
                        help="a build that goes to no store (CI's): don't require the owner's Impressum details")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.bundle:
        parser.error("name a bundle or use --self-test")
    if not Path(args.bundle).exists():
        parser.error(f"{args.bundle}: no such file or folder")
    return run(args.bundle, impressum=not (args.fdroid or args.without_impressum), fdroid=args.fdroid)


if __name__ == "__main__":
    sys.exit(main())
