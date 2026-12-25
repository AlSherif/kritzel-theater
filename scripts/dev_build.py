#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Build or run a developer build of Kritzel-Theater (plan ai-wishes-and-test-stories, ADR-0029): the app with
`--dart-define=KRITZEL_DEV=true`, which shows Settings → Developer → "Load test stories". It adds that define and
nothing else, prints each command before it runs it, and names the next step (push the test pack).

    python3 scripts/dev_build.py run [--mode debug|profile|release] [-d <device>]   # flutter run
    python3 scripts/dev_build.py apk [--mode profile|release] [-d <serial>]         # flutter build apk (+ adb install)
    python3 scripts/dev_build.py ios [--mode profile|release] [-d <device>]         # flutter build ios (+ flutter install)
    python3 scripts/dev_build.py ... --dry-run                                      # print the commands only

On Android it builds the Play flavour (`--flavor play`, plan build-flavours); iOS has one build and gets no flavour.
`run` asks `flutter devices` which platform -d (or, without -d, every connected phone, tablet, emulator and simulator)
is: Android gets the flavour, iOS none; when it can't tell, it adds none and says so (pass -d). Android builds run without the computer in every
mode. On iOS a debug build starts only while `flutter run` is
attached (iOS 14 and later); profile and release builds run on their own. Never a store build: store builds come only
from `flutter build appbundle --flavor play` / `flutter build ipa` without the define, checked with
scripts/check_release_bundle.py, never from an Xcode archive right after a developer build
(ios/Flutter/Generated.xcconfig keeps the last command's defines).
"""
import argparse
import json
import shlex
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFINE = "--dart-define=KRITZEL_DEV=true"
# The Android flavour of a developer build: the store build the device tests run on (plan build-flavours).
FLAVOR = ["--flavor", "play"]


def run_platforms(device):
    """The platforms (`android`, `ios`) of [device] (an id or a name; None: every connected mobile device), as
    `flutter devices` lists them; None when it can't tell (no answer, or no such device)."""
    try:
        listed = subprocess.run(["flutter", "devices", "--machine"], cwd=ROOT, capture_output=True, text=True,
                                timeout=120).stdout
        devices = json.loads(listed[listed.index("["):])
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None
    platforms = set()
    for d in devices:
        if device and device not in (d.get("id"), d.get("name")):
            continue
        platform = str(d.get("targetPlatform", ""))
        if platform.startswith("android"):
            platforms.add("android")
        elif platform.startswith("ios"):
            platforms.add("ios")
    return platforms or None


def run_flavor(platforms):
    """The flavour flags of `flutter run` on [platforms] (see [run_platforms]), with a note when it can't tell."""
    if platforms == {"ios"}:
        return []
    if platforms == {"android"}:
        return FLAVOR
    if platforms is None:
        print("Note: can't tell the device's platform, so no flavour; on Android pass -d <serial> "
              "(it needs --flavor play).", flush=True)
        return []
    print("Note: Android and iOS devices are connected; building the Play flavour for Android. For iOS pass -d.",
          flush=True)
    return FLAVOR


def commands(action, mode, device, run_flags=()):
    """The commands for [action] in [mode] on [device] (None: the default device); [run_flags]: `run`'s flavour."""
    on = ["-d", device] if device else []
    mode_flag = [] if mode == "debug" else [f"--{mode}"]
    if action == "run":
        return [["flutter", "run", *mode_flag, *run_flags, DEFINE, *on]]
    if action == "apk":
        built = [["flutter", "build", "apk", f"--{mode}", *FLAVOR, DEFINE]]
        apk = f"build/app/outputs/flutter-apk/app-{FLAVOR[1]}-{mode}.apk"
        if device:
            built.append(["adb", "-s", device, "install", "-r", apk])
        return built
    built = [["flutter", "build", "ios", f"--{mode}", DEFINE]]
    if device:
        built.append(["flutter", "install", f"--{mode}", "-d", device])
    return built


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["run", "apk", "ios"])
    parser.add_argument("--mode", choices=["debug", "profile", "release"], default=None,
                        help="build mode (run: debug by default; apk and ios: release by default)")
    parser.add_argument("-d", "--device", help="device id (adb serial for apk)")
    parser.add_argument("--dry-run", action="store_true", help="print the commands, run nothing")
    args = parser.parse_args()
    mode = args.mode or ("debug" if args.action == "run" else "release")
    run_flags = run_flavor(run_platforms(args.device)) if args.action == "run" else ()
    for command in commands(args.action, mode, args.device, run_flags):
        print("$ " + shlex.join(command), flush=True)
        if not args.dry_run:
            result = subprocess.run(command, cwd=ROOT)
            if result.returncode != 0:
                return result.returncode
    target = {"run": "--android <serial> | --ios-simulator <udid> | --ios-device <id>",
              "apk": "--android <serial>", "ios": "--ios-device <id>"}[args.action]
    print(f"Next: python3 scripts/push_test_pack.py {target}, then in the app: Settings → Developer → "
          "Load test stories.")
    if args.action == "ios" or (args.action == "run" and args.device and not args.device.startswith("emulator")):
        print("Note: before a store build, run `flutter build ipa` without the define (never archive in Xcode now).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
