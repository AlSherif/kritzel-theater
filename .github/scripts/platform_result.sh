#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# The aggregate check `platform` (platform.yml, job `platform-result`). Passes when the `changes` job succeeded and
# - docs-only (code=false): every platform job was skipped;
# - code changed: android-test and android-build succeeded, and ios-test and ios-build succeeded on the nightly
#   (schedule) run, or were skipped on any other event (pull request, push to main, workflow_dispatch; owner,
#   2026-12-14: iOS runs on GitHub only at night).
# Fails on any failure, cancellation or other mix. Prints one line for the job summary.
# Usage: platform_result.sh <changes-result> <code> <event> <ios-test> <android-test> <ios-build> <android-build>
set -euo pipefail
changes="$1" code="$2" event="$3" ios_test="$4" android_test="$5" ios_build="$6" android_build="$7"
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
expect android-test "$android_test" success
expect android-build "$android_build" success
case "$event" in
  schedule)
    expect ios-test "$ios_test" success
    expect ios-build "$ios_build" success
    echo "tests ran (Android and iOS)"
    ;;
  *)
    expect ios-test "$ios_test" skipped
    expect ios-build "$ios_build" skipped
    echo "tests ran (Android; iOS runs nightly)"
    ;;
esac
