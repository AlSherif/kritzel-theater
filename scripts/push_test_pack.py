#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Push the test pack (or a demo pack) to a phone, emulator or simulator (plan ai-wishes-and-test-stories, Design 8).

    python3 scripts/push_test_pack.py --android [<serial>] [--run-as]
    python3 scripts/push_test_pack.py --ios-simulator <udid>
    python3 scripts/push_test_pack.py --ios-device <id>
    ... [--pack build/test_pack] [--demo] [--dry-run]
    python3 scripts/push_test_pack.py --story-player --android [<serial>] | --ios-simulator <udid> | --ios-device <id>

--demo (plan replace-real-drawings, Decision 18) pushes a demo pack instead: a sample pack in the shipped format kept
outside the repository, by default the main checkout's git-ignored samples/demo_pack (the first sample pack, with the
owner's real drawings), into the folder demo_pack beside test_pack; then Settings → Developer → Load demo pack. It is
never built here, never committed and never uploaded.

The pack (build/test_pack/, generated from the kept stories in test/fixtures/test_stories/) is built first when its
manifest is missing or older than the kept stories (the tool's build step, 0 USD, no key). A pack given with --pack is
pushed as it is, never rebuilt (it may hold other stories, e.g. the owner's local samples/test_pack/pack). It replaces
an older pack:
- Android, every build mode (and both flavours, one application id): the app's own external files folder
  (/sdcard/Android/data/app.kritzeltheater.kritzel_theater/files/test_pack), pushed to /data/local/tmp and copied
  there by the shell (adb's push itself may not create folders below Android/data); no `run-as`, no debuggable build.
  If that folder is missing, open Settings → Developer once (it creates it).
- Android fallback, --run-as (debug and profile builds only): /data/local/tmp, then `run-as` into app_flutter/test_pack.
- iOS simulator: the app's data container (`xcrun simctl get_app_container`), Documents/test_pack.
- iOS device: `xcrun devicectl device copy to` into the app data container's Documents/test_pack; works for apps
  installed with development signing (`flutter run` / `scripts/dev_build.py ios`, any mode). If a device refuses it
  for a profile or release build: push once while a debug developer build is installed, then install the other build
  over it with `scripts/dev_build.py ios` (an update keeps the data container; never `flutter install`, which
  uninstalls first).
The app must be a developer build: python3 scripts/dev_build.py (it builds with --dart-define=KRITZEL_DEV=true).
Then in the app: Settings → Developer → Load test stories.

--story-player pushes the developer story player's bundle (build/eval/story-player, built by
`KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart`; or --pack) into the developer lab
(`scripts/dev_build.py --lab`), which has its own ids (Android app.kritzeltheater.kritzel_theater.lab, iOS
app.kritzeltheater.kritzelTheater.lab; owner, 2026-12-25): its documents folder's story-player/, the folder the player
reads. On Android always with `run-as` (the lab is debug or profile only); then reopen Kritzel Lab.
Python 3, standard library only.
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
TEST_FOLDER = "test_pack"
DEMO_FOLDER = "demo_pack"
# The developer lab (flavour lab, scripts/dev_build.py --lab) and the folder its story player reads.
LAB_ANDROID_ID = f"{ANDROID_ID}.lab"
LAB_IOS_ID = f"{IOS_ID}.lab"
PLAYER_FOLDER = "story-player"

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


def main_checkout():
    """The main checkout (a worktree's shared git folder's parent), where the git-ignored samples/ lives."""
    try:
        common = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=ROOT,
                                check=True, text=True, capture_output=True).stdout.strip()
        return Path(common).parent
    except (OSError, subprocess.CalledProcessError):
        return ROOT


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


def push_android(pack, serial, run_as, folder=TEST_FOLDER, app_id=ANDROID_ID):
    base = [adb()] + (["-s", serial] if serial else [])
    tmp = f"/data/local/tmp/{folder}"
    if run_as:
        call(base + ["shell", "rm", "-rf", tmp])
        call(base + ["push", pack, tmp])
        # One quoted string: `adb shell` joins its arguments and the device's shell splits them again.
        copy = f"mkdir -p app_flutter && rm -rf app_flutter/{folder} && cp -r {tmp} app_flutter/{folder}"
        call(base + ["shell", f"run-as {app_id} sh -c {shlex.quote(copy)}"])
        call(base + ["shell", "rm", "-rf", tmp])
        return
    there = call(base + ["shell", "ls", ANDROID_FILES], check=False, capture=True)
    if there.returncode != 0 or "No such file" in (there.stdout or "") + (there.stderr or ""):
        sys.exit(f"{ANDROID_FILES} is missing: install a developer build and open Settings → Developer once")
    # adb's own push can't create folders below Android/data on newer Android versions ("secure_mkdirs failed"),
    # while the shell may (group ext_data_rw): push to /data/local/tmp, then copy there with the shell.
    call(base + ["shell", "rm", "-rf", tmp, f"{ANDROID_FILES}/{folder}"])
    call(base + ["push", pack, tmp])
    call(base + ["shell", f"cp -r {tmp} {ANDROID_FILES}/{folder} && rm -rf {tmp}"])


def push_ios_simulator(pack, udid, folder=TEST_FOLDER, app_id=IOS_ID):
    found = call(["xcrun", "simctl", "get_app_container", udid, app_id, "data"], capture=True)
    container = Path((found.stdout or "").strip() or "<container>")
    target = container / "Documents" / folder
    show(["rm", "-rf", target])
    show(["cp", "-R", pack, target])
    if not DRY:
        shutil.rmtree(target, ignore_errors=True)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(pack, target)


def push_ios_device(pack, device, folder=TEST_FOLDER, app_id=IOS_ID):
    call(["xcrun", "devicectl", "device", "copy", "to", "--device", device, "--domain-type", "appDataContainer",
          "--domain-identifier", app_id, "--source", pack, "--destination", f"Documents/{folder}"])


def main():
    global DRY
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    where = parser.add_mutually_exclusive_group(required=True)
    where.add_argument("--android", nargs="?", const="", metavar="SERIAL", help="an Android device or emulator")
    where.add_argument("--ios-simulator", metavar="UDID", help="an iOS simulator")
    where.add_argument("--ios-device", metavar="ID", help="an iPhone or iPad")
    parser.add_argument("--run-as", action="store_true", help="Android fallback for debug and profile builds")
    parser.add_argument("--pack", help="the pack folder (default build/test_pack, with --demo the main checkout's "
                                       "samples/demo_pack)")
    kind = parser.add_mutually_exclusive_group()
    kind.add_argument("--demo", action="store_true", help="push a demo pack (Load demo pack) instead of the test pack")
    kind.add_argument("--story-player", action="store_true",
                      help="push the story player's bundle (default build/eval/story-player) into the developer lab")
    parser.add_argument("--dry-run", action="store_true", help="print the commands, change nothing")
    args = parser.parse_args()
    DRY = args.dry_run
    if args.story_player:
        bundle = Path(args.pack or ROOT / "build" / "eval" / "story-player").resolve()
        if not (bundle / "index.json").exists():
            sys.exit(f"no story-player bundle in {bundle} (index.json missing): build it with "
                     "KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart")
        if args.android is not None:
            push_android(bundle, args.android or None, True, PLAYER_FOLDER, LAB_ANDROID_ID)
        elif args.ios_simulator:
            push_ios_simulator(bundle, args.ios_simulator, PLAYER_FOLDER, LAB_IOS_ID)
        else:
            push_ios_device(bundle, args.ios_device, PLAYER_FOLDER, LAB_IOS_ID)
        print("Next: reopen Kritzel Lab (the developer lab); its list shows the bundle's stories.")
        return 0
    folder = DEMO_FOLDER if args.demo else TEST_FOLDER
    default = main_checkout() / "samples" / "demo_pack" if args.demo else ROOT / "build" / "test_pack"
    pack = Path(args.pack or default).resolve()
    if args.demo or args.pack:
        if not (pack / "manifest.json").exists():
            sys.exit(f"no pack in {pack} (a pack folder with manifest.json)")
    else:
        ensure_pack(pack)
    if args.android is not None:
        push_android(pack, args.android or None, args.run_as, folder)
    elif args.ios_simulator:
        push_ios_simulator(pack, args.ios_simulator, folder)
    else:
        push_ios_device(pack, args.ios_device, folder)
    action = "Load demo pack" if args.demo else "Load test stories"
    print(f"Next: in the app (a developer build), Settings → Developer → {action}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
