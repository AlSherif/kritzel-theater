#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# The aggregate check `platform` (platform.yml, job `platform-result`). Passes when the `changes` job succeeded and
# - docs-only (code=false): every platform job was skipped;
# - code changed: android-build succeeded; android-test succeeded when the emulator tests were due (device=true), or
#   was skipped when they were not (device=false: a pull request without native, device-test, CI or package changes
#   and without the label `device-tests`, or a push to main; owner, 2026-12-31); ios-test and ios-build succeeded on
#   the nightly (schedule) run, or were skipped on any other event (owner, 2026-12-14: iOS runs on GitHub only at
#   night).
# Fails on any failure, cancellation or other mix. Prints one line for the job summary.
# Usage: platform_result.sh <changes-result> <code> <device> <event> <ios-test> <android-test> <ios-build> <android-build>
set -euo pipefail
changes="$1" code="$2" device="$3" event="$4" ios_test="$5" android_test="$6" ios_build="$7" android_build="$8"
if [ "$changes" != success ]; then
  echo "failed: the changes job ended with '$changes'"
  exit 1
fi
results="ios-test=$ios_test android-test=$android_test ios-build=$ios_build android-build=$android_build"
expect() { # <name> <result> <wanted>
  if [ "$2" != "$3" ]; then
    echo "failed: $1 ended with '$2' (expected '$3'; $results)"
    exit 1
  fi
}
if [ "$code" = false ]; then
  for pair in "ios-test $ios_test" "android-test $android_test" "ios-build $ios_build" "android-build $android_build"; do
    set -- $pair
    expect "$1" "$2" skipped
  done
  echo "skipped: docs-only"
  exit 0
fi
expect android-build "$android_build" success
if [ "$device" = true ]; then
  expect android-test "$android_test" success
  android="Android build and emulator tests"
else
  expect android-test "$android_test" skipped
  android="Android build; emulator tests not needed"
fi
case "$event" in
  schedule)
    expect ios-test "$ios_test" success
    expect ios-build "$ios_build" success
    echo "ran: $android, iOS"
    ;;
  *)
    expect ios-test "$ios_test" skipped
    expect ios-build "$ios_build" skipped
    echo "ran: $android (iOS runs nightly)"
    ;;
esac
