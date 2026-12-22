#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Build or run a developer build of Kritzel-Theater (plan ai-wishes-and-test-stories, ADR-0029): the app with
`--dart-define=KRITZEL_DEV=true`, which shows Settings → Developer → "Load test stories". It adds that define and
nothing else, prints each command before it runs it, and names the next step (push the test pack).

    python3 scripts/dev_build.py run [--mode debug|profile|release] [-d <device>]   # flutter run
    python3 scripts/dev_build.py apk [--mode profile|release] [-d <serial>]         # flutter build apk (+ adb install)
    python3 scripts/dev_build.py ios [--mode profile|release] [-d <device>]         # flutter build ios (+ flutter install)
    python3 scripts/dev_build.py ... --dry-run                                      # print the commands only

Android builds run without the computer in every mode. On iOS a debug build starts only while `flutter run` is
attached (iOS 14 and later); profile and release builds run on their own. Never a store build: store builds come only
from `flutter build appbundle` / `flutter build ipa` without the define, checked with
scripts/check_release_bundle.py, never from an Xcode archive right after a developer build
(ios/Flutter/Generated.xcconfig keeps the last command's defines).
"""
import argparse
import shlex
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFINE = "--dart-define=KRITZEL_DEV=true"


def commands(action, mode, device):
    """The commands for [action] in [mode] on [device] (None: the default device)."""
    on = ["-d", device] if device else []
    mode_flag = [] if mode == "debug" else [f"--{mode}"]
    if action == "run":
        return [["flutter", "run", *mode_flag, DEFINE, *on]]
    if action == "apk":
        built = [["flutter", "build", "apk", f"--{mode}", DEFINE]]
        apk = f"build/app/outputs/flutter-apk/app-{mode}.apk"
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
    for command in commands(args.action, mode, args.device):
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
