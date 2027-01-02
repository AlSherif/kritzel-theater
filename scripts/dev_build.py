#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Build or run a developer build of Kritzel-Theater (plan ai-wishes-and-test-stories, ADR-0029): the app with
`--dart-define=KRITZEL_DEV=true`, which shows Settings → Developer → "Load test stories". It adds that define and
nothing else, prints each command before it runs it, and names the next step (push the test pack).

    python3 scripts/dev_build.py run [--mode debug|profile|release] [-d <device>]   # flutter run
    python3 scripts/dev_build.py apk [--mode profile|release] [-d <serial>]         # flutter build apk (+ adb install)
    python3 scripts/dev_build.py ios [--mode profile|release] [-d <device>]         # flutter build ios (+ devicectl install)
    python3 scripts/dev_build.py ios -d <simulator>                                 # flutter build ios --simulator (+ simctl install)
    python3 scripts/dev_build.py ... --lab                                          # the developer lab instead
    python3 scripts/dev_build.py ... --dry-run                                      # print the commands only
    python3 scripts/dev_build.py ... --without-models                               # skip the check of the models
    python3 scripts/dev_build.py --self-test

First it runs `scripts/fetch_assets.py --check` (plan app-size): a release or profile build stops when a model file is
missing or old, because the app would then quietly speak with the system voice and cut without its model; a debug build
only warns. `--without-models` skips the check.

Every install updates the app in place and keeps its data (stories, figures, settings, keys): Android with
`adb install -r`, an iPhone or iPad with `xcrun devicectl device install app`, a simulator with `xcrun simctl install`.
Never `flutter install`: it uninstalls the old app first, which wipes its data (owner, 2026-12-25). `ios` asks
`xcrun simctl list` whether -d is a simulator (its UDID or name; it must be booted to install); a simulator gets a
debug build (`--simulator`; profile and release builds run only on a device), anything else a device build.

On Android it builds the Play flavour (`--flavor play`, plan build-flavours); iOS has one build and gets no flavour.
`run` asks `flutter devices` which platform -d (or, without -d, every connected phone, tablet, emulator and simulator)
is: Android gets the flavour, iOS none; when it can't tell, it adds none and says so (pass -d). Android builds run without the computer in every
mode. On iOS a debug build starts only while `flutter run` is
attached (iOS 14 and later); profile and release builds run on their own. Never a store build: store builds come only
from `flutter build appbundle --flavor play` / `flutter build ipa` without the define, checked with
scripts/check_release_bundle.py, never from an Xcode archive right after a developer build
(ios/Flutter/Generated.xcconfig keeps the last command's defines).

--lab builds the developer story player and its labs (tool/story_player_main.dart) instead of the app: the flavour
`lab` on Android and iOS (Android application id app.kritzeltheater.kritzel_theater.lab, iOS bundle id
app.kritzeltheater.kritzelTheater.lab, the Xcode scheme Lab; shown as "Kritzel Lab"), so it installs beside the app
and never over it (owner, 2026-12-25). It has its own data: push the story-player bundle with
`scripts/push_test_pack.py --story-player`. Debug and profile only (`apk` and `ios` on a device default to profile;
the lab has no release build), without the developer define (the player doesn't read it).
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
# The developer lab (--lab): its own flavour on both platforms and its own entry point.
LAB = ["--flavor", "lab", "-t", "tool/story_player_main.dart"]


def flutter_devices():
    """The connected devices as `flutter devices --machine` lists them; None when it gives no answer."""
    try:
        listed = subprocess.run(["flutter", "devices", "--machine"], cwd=ROOT, capture_output=True, text=True,
                                timeout=120).stdout
        return json.loads(listed[listed.index("["):])
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None


def run_platforms(device):
    """The platforms (`android`, `ios`) of [device] (an id or a name; None: every connected mobile device), as
    `flutter devices` lists them; None when it can't tell (no answer, or no such device)."""
    platforms = set()
    for d in flutter_devices() or []:
        if device and device not in (d.get("id"), d.get("name")):
            continue
        platform = str(d.get("targetPlatform", ""))
        if platform.startswith("android"):
            platforms.add("android")
        elif platform.startswith("ios"):
            platforms.add("ios")
    return platforms or None


def ios_target(device):
    """[device] (a UDID or a name) for `ios`: its id and whether it is an iOS simulator, as `xcrun simctl list` lists
    it (a simulator's name becomes its UDID); ([device], False) when it is no simulator or `simctl` gives no answer:
    then it is taken for a device (`devicectl` takes its UDID or its name)."""
    try:
        listed = subprocess.run(["xcrun", "simctl", "list", "devices", "available", "--json"], capture_output=True,
                                text=True, timeout=60).stdout
        runtimes = json.loads(listed).get("devices", {})
    except (OSError, ValueError, AttributeError, subprocess.TimeoutExpired):
        return device, False
    found = [d for ds in runtimes.values() for d in ds if device in (d.get("udid"), d.get("name"))]
    # A name may stand for several simulators (one per runtime): prefer a booted one.
    found.sort(key=lambda d: d.get("state") != "Booted")
    return (found[0]["udid"], True) if found else (device, False)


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


def commands(action, mode, device, run_flags=(), simulator=False, lab=False):
    """The commands for [action] in [mode] on [device] (None: the default device); [run_flags]: `run`'s flavour;
    [simulator]: `ios` on an iOS simulator; [lab]: the developer lab instead of the app. Installs update in place and
    keep the app's data (never `flutter install`, which uninstalls first)."""
    on = ["-d", device] if device else []
    mode_flag = [] if mode == "debug" else [f"--{mode}"]
    android = LAB if lab else [*FLAVOR, DEFINE]
    ios = LAB if lab else [DEFINE]
    if action == "run":
        return [["flutter", "run", *mode_flag, *(LAB if lab else [*run_flags, DEFINE]), *on]]
    if action == "apk":
        built = [["flutter", "build", "apk", f"--{mode}", *android]]
        apk = f"build/app/outputs/flutter-apk/app-{'lab' if lab else FLAVOR[1]}-{mode}.apk"
        if device:
            built.append(["adb", "-s", device, "install", "-r", apk])
        return built
    if simulator:
        built = [["flutter", "build", "ios", "--simulator", f"--{mode}", *ios]]
        if device:
            built.append(["xcrun", "simctl", "install", device, "build/ios/iphonesimulator/Runner.app"])
        return built
    built = [["flutter", "build", "ios", f"--{mode}", *ios]]
    if device:
        built.append(["xcrun", "devicectl", "device", "install", "app", "--device", device,
                      "build/ios/iphoneos/Runner.app"])
    return built


def models_ready(mode, check=None):
    """Whether a build in [mode] may go on, after [check] (the pinned model files are in place; default:
    `scripts/fetch_assets.py --check`, which names each missing or old file)."""
    if check is None:
        def check():
            return subprocess.run([sys.executable, str(ROOT / "scripts" / "fetch_assets.py"), "--check"],
                                  cwd=ROOT).returncode == 0
    if check():
        return True
    fix = "run `python3 scripts/fetch_assets.py` (or pass --without-models)"
    if mode == "debug":
        print(f"Warning: this build lacks the model files above or has old ones: {fix}.", file=sys.stderr, flush=True)
        return True
    print(f"Stopped: a {mode} build needs the model files above: {fix}.", file=sys.stderr, flush=True)
    return False


def self_test():
    """The check of the models: which builds stop and which go on."""
    ok = True
    for mode, in_place, expected in [("release", True, True), ("profile", True, True), ("debug", True, True),
                                     ("release", False, False), ("profile", False, False), ("debug", False, True)]:
        got = models_ready(mode, check=lambda: in_place)
        ok &= got == expected
        print(f"self-test {mode}, models {'in place' if in_place else 'missing'}: "
              f"{'goes on' if got else 'stops'} {'ok' if got == expected else 'WRONG'}")
    print("self-test passed" if ok else "self-test FAILED")
    return 0 if ok else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", nargs="?", choices=["run", "apk", "ios"])
    parser.add_argument("--mode", choices=["debug", "profile", "release"], default=None,
                        help="build mode (run and an iOS simulator: debug by default; apk and ios: release by default)")
    parser.add_argument("-d", "--device", help="device id (adb serial for apk)")
    parser.add_argument("--lab", action="store_true",
                        help="the developer lab (tool/story_player_main.dart, flavour lab) instead of the app")
    parser.add_argument("--dry-run", action="store_true", help="print the commands, run nothing")
    parser.add_argument("--without-models", action="store_true",
                        help="don't check that the pinned model files are in place")
    parser.add_argument("--self-test", action="store_true", help="test the check of the models")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.action:
        parser.error("name an action (run, apk or ios) or use --self-test")
    device, simulator = ios_target(args.device) if args.action == "ios" and args.device else (args.device, False)
    mode = args.mode or ("debug" if args.action == "run" or simulator else "profile" if args.lab else "release")
    if simulator and mode != "debug":
        print(f"An iOS simulator runs only debug builds (not {mode}): leave out --mode or pass --mode debug.",
              file=sys.stderr)
        return 2
    if args.lab and mode == "release":
        print("The lab has no release build (debug and profile only): leave out --mode or pass --mode profile.",
              file=sys.stderr)
        return 2
    if not args.without_models and not args.dry_run and not models_ready(mode):
        return 1
    run_flags = run_flavor(run_platforms(args.device)) if args.action == "run" and not args.lab else ()
    for command in commands(args.action, mode, device, run_flags, simulator, args.lab):
        print("$ " + shlex.join(command), flush=True)
        if not args.dry_run:
            result = subprocess.run(command, cwd=ROOT)
            if result.returncode != 0:
                return result.returncode
    target = {"run": "--android <serial> | --ios-simulator <udid> | --ios-device <id>",
              "apk": "--android <serial>",
              "ios": f"--ios-simulator {device}" if simulator else "--ios-device <id>"}[args.action]
    if args.lab:
        print(f"Next (for the stories; the labs need no bundle): python3 scripts/push_test_pack.py --story-player "
              f"{target}, then reopen Kritzel Lab.")
        return 0
    print(f"Next: python3 scripts/push_test_pack.py {target}, then in the app: Settings → Developer → "
          "Load test stories.")
    if (args.action == "ios" and not simulator) or (args.action == "run" and args.device
                                                    and not args.device.startswith("emulator")):
        print("Note: before a store build, run `flutter build ipa` without the define (never archive in Xcode now).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
