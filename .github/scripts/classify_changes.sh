#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Reads changed file paths (one per line) on stdin and prints three lines for platform.yml, job `changes`:
# - `code=false` if no path touches the app, else `code=true`. Not the app: docs/**, root-level *.md,
#   .github/ISSUE_TEMPLATE/**, .github/pull_request_template.md, cla/**, LICENSE, services/** (the key service,
#   checked by ci.yml's `key-service` job; the device jobs don't run it; plan key-service, Decision 8), website/**
#   and fastlane/** (published texts outside the app, checked by `static-checks`; plan privacy-and-store-texts).
# - `device=true` if a path needs the Android emulator tests on a pull request (owner, 2026-12-31), else
#   `device=false`: native code (android/**, ios/**; the repository has no other native plugin code) and the
#   shaders (shaders/**, compiled for and run only on the device's GPU), the on-device models (the pinned asset
#   lock files assets/*/*.lock.json and scripts/fetch_assets.py: the voices, the cut-out and the image check models run
#   only on the device), the device tests (integration_test/**, test_driver/**), CI (.github/workflows/**,
#   .github/scripts/**) and the packages (pubspec.yaml, pubspec.lock).
#   Every such path is also code, so device=true implies code=true.
# - `release=true` if a path can break a release build that debug builds don't show, or the job that looks for it
#   (platform.yml, `android-release`), else `release=false`: Android's native code, Gradle files and R8 rules
#   (android/**), the packages (pubspec.yaml, pubspec.lock), platform.yml and the scripts the job runs; and what
#   decides the app's size or whether its models are in it (plan app-size): the pinned asset lock files
#   (assets/*/*.lock.json), the samples (assets/samples/**), scripts/fetch_assets.py and the size check with its marks.
#   Every such path is also code.
# No files at all counts as code, device and release (when in doubt, test). Feed it `git diff --name-only --no-renames`, so a
# file moved into docs/ also lists its old path. The PR label `device-tests`, workflow_dispatch and the nightly
# schedule force the emulator tests and the release job in platform.yml, not here; whether iOS runs depends only on the event (the
# nightly schedule; owner, 2026-12-14), not on the files.
set -euo pipefail
seen=0 code=false device=false release=false
while IFS= read -r path || [ -n "$path" ]; do
  [ -z "$path" ] && continue
  seen=1
  case "$path" in
    android/*|pubspec.yaml|pubspec.lock|.github/workflows/platform.yml|.github/scripts/android_*.sh|.github/scripts/check_release_start.py|scripts/check_release_bundle.py|scripts/check_app_size.py|scripts/app_size_limits.json|scripts/fetch_assets.py|assets/*/*.lock.json|assets/samples/*)
      release=true ;;
  esac
  case "$path" in
    android/*|ios/*|shaders/*|assets/*/*.lock.json|scripts/fetch_assets.py|integration_test/*|test_driver/*|.github/workflows/*|.github/scripts/*|pubspec.yaml|pubspec.lock)
      code=true device=true ;;
    docs/*|services/*|website/*|fastlane/*|.github/ISSUE_TEMPLATE/*|.github/pull_request_template.md|cla/*|LICENSE) ;;
    */*) code=true ;;
    *.md) ;;
    *) code=true ;;
  esac
done
if [ "$seen" -eq 0 ]; then code=true device=true release=true; fi
echo "code=$code"
echo "device=$device"
echo "release=$release"
