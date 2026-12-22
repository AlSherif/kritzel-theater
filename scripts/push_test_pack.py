#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Push the test pack to a phone, emulator or simulator (plan ai-wishes-and-test-stories, Design 8).

    python3 scripts/push_test_pack.py --android [<serial>] [--run-as]
    python3 scripts/push_test_pack.py --ios-simulator <udid>
    python3 scripts/push_test_pack.py --ios-device <id>
    ... [--pack build/test_pack] [--dry-run]

The pack (build/test_pack/, generated from the kept stories in test/fixtures/test_stories/) is built first when its
manifest is missing or older than the kept stories (the tool's build step, 0 USD, no key). It replaces an older pack:
- Android, every build mode: the app's own external files folder
  (/sdcard/Android/data/app.kritzeltheater.kritzel_theater/files/test_pack), pushed to /data/local/tmp and copied
  there by the shell (adb's push itself may not create folders below Android/data); no `run-as`, no debuggable build.
  If that folder is missing, open Settings → Developer once (it creates it).
- Android fallback, --run-as (debug and profile builds only): /data/local/tmp, then `run-as` into app_flutter/test_pack.
- iOS simulator: the app's data container (`xcrun simctl get_app_container`), Documents/test_pack.
- iOS device: `xcrun devicectl device copy to` into the app data container's Documents/test_pack; works for apps
  installed with development signing (`flutter run` / `flutter install`, any mode). If a device refuses it for a
  profile or release build: push once while a debug developer build is installed, then install the other build over
  it (an update keeps the data container).
The app must be a developer build: python3 scripts/dev_build.py (it builds with --dart-define=KRITZEL_DEV=true).
Then in the app: Settings → Developer → Load test stories. Python 3, standard library only.
"""
import argparse
import os
import shlex
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KEPT = ROOT / "test" / "fixtures" / "test_stories"
ANDROID_ID = "app.kritzeltheater.kritzel_theater"
IOS_ID = "app.kritzeltheater.kritzelTheater"
ANDROID_FILES = f"/sdcard/Android/data/{ANDROID_ID}/files"

DRY = False


def show(command):
    print("$ " + shlex.join(str(c) for c in command), flush=True)


def call(command, check=True, capture=False):
    show(command)
    if DRY:
        return subprocess.CompletedProcess(command, 0, "", "")
    return subprocess.run([str(c) for c in command], check=check, text=True, capture_output=capture)


def adb():
    found = shutil.which("adb")
    if found:
        return found
    for home in (os.environ.get("ANDROID_HOME"), os.environ.get("ANDROID_SDK_ROOT"),
                 str(Path.home() / "Library" / "Android" / "sdk")):
        if home and (Path(home) / "platform-tools" / "adb").exists():
            return str(Path(home) / "platform-tools" / "adb")
    sys.exit("adb not found: put the Android SDK's platform-tools on the PATH")


def newest_kept():
    return max((p.stat().st_mtime for p in KEPT.rglob("*") if p.is_file()), default=0)


def ensure_pack(pack):
    manifest = pack / "manifest.json"
    if manifest.exists() and manifest.stat().st_mtime >= newest_kept():
        return
    if not (KEPT / "runs.json").exists():
        sys.exit(f"no kept test stories in {KEPT.relative_to(ROOT)}")
    env = {k: v for k, v in os.environ.items() if k != "KRITZEL_EVAL_OPENROUTER_KEY"}
    env.update({"KRITZEL_TEST_PACK": "1", "KRITZEL_TEST_PACK_BUILD_ONLY": "1", "KRITZEL_TEST_PACK_OUT": str(pack)})
    command = ["flutter", "test", "tool/test_pack/test_pack_test.dart"]
    print("Building the test pack (0 USD, no key):", flush=True)
    show(command)
    if not DRY:
        subprocess.run(command, cwd=ROOT, env=env, check=True)


def push_android(pack, serial, run_as):
    base = [adb()] + (["-s", serial] if serial else [])
    if run_as:
        tmp = "/data/local/tmp/test_pack"
        call(base + ["shell", "rm", "-rf", tmp])
        call(base + ["push", pack, tmp])
        call(base + ["shell", "run-as", ANDROID_ID, "sh", "-c",
                     f"rm -rf app_flutter/test_pack && cp -r {tmp} app_flutter/test_pack"])
        call(base + ["shell", "rm", "-rf", tmp])
        return
    there = call(base + ["shell", "ls", ANDROID_FILES], check=False, capture=True)
    if there.returncode != 0 or "No such file" in (there.stdout or "") + (there.stderr or ""):
        sys.exit(f"{ANDROID_FILES} is missing: install a developer build and open Settings → Developer once")
    # adb's own push can't create folders below Android/data on newer Android versions ("secure_mkdirs failed"),
    # while the shell may (group ext_data_rw): push to /data/local/tmp, then copy there with the shell.
    tmp = "/data/local/tmp/test_pack"
    call(base + ["shell", "rm", "-rf", tmp, f"{ANDROID_FILES}/test_pack"])
    call(base + ["push", pack, tmp])
    call(base + ["shell", f"cp -r {tmp} {ANDROID_FILES}/test_pack && rm -rf {tmp}"])


def push_ios_simulator(pack, udid):
    found = call(["xcrun", "simctl", "get_app_container", udid, IOS_ID, "data"], capture=True)
    container = Path((found.stdout or "").strip() or "<container>")
    target = container / "Documents" / "test_pack"
    show(["rm", "-rf", target])
    show(["cp", "-R", pack, target])
    if not DRY:
        shutil.rmtree(target, ignore_errors=True)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(pack, target)


def push_ios_device(pack, device):
    call(["xcrun", "devicectl", "device", "copy", "to", "--device", device, "--domain-type", "appDataContainer",
          "--domain-identifier", IOS_ID, "--source", pack, "--destination", "Documents/test_pack"])


def main():
    global DRY
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    where = parser.add_mutually_exclusive_group(required=True)
    where.add_argument("--android", nargs="?", const="", metavar="SERIAL", help="an Android device or emulator")
    where.add_argument("--ios-simulator", metavar="UDID", help="an iOS simulator")
    where.add_argument("--ios-device", metavar="ID", help="an iPhone or iPad")
    parser.add_argument("--run-as", action="store_true", help="Android fallback for debug and profile builds")
    parser.add_argument("--pack", default=str(ROOT / "build" / "test_pack"), help="the pack folder")
    parser.add_argument("--dry-run", action="store_true", help="print the commands, change nothing")
    args = parser.parse_args()
    DRY = args.dry_run
    pack = Path(args.pack).resolve()
    ensure_pack(pack)
    if args.android is not None:
        push_android(pack, args.android or None, args.run_as)
    elif args.ios_simulator:
        push_ios_simulator(pack, args.ios_simulator)
    else:
        push_ios_device(pack, args.ios_device)
    print("Next: in the app (a developer build), Settings → Developer → Load test stories.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
