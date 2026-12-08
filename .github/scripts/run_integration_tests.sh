#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Runs every integration test file (integration_test/*_test.dart) on one device with `flutter drive`
# (platform.yml). The driver saves screenshots to <screenshot-dir>; results go to <screenshot-dir>/results.txt.
# Runs all files even if one fails, then fails if any failed or no screenshot was written.
# Usage: run_integration_tests.sh <device-id> <screenshot-dir>
set -euo pipefail
device="$1"
export SCREENSHOT_DIR="$2"
mkdir -p "$SCREENSHOT_DIR"
results="$SCREENSHOT_DIR/results.txt"
: > "$results"

shopt -s nullglob
files=(integration_test/*_test.dart)
if [ "${#files[@]}" -eq 0 ]; then
  echo "No integration tests in integration_test/" >&2
  exit 1
fi

status=0
for file in "${files[@]}"; do
  echo "::group::flutter drive $file"
  if flutter drive --driver=test_driver/integration_test.dart --target="$file" -d "$device"; then
    echo "passed $file" >> "$results"
  else
    echo "failed $file" >> "$results"
    echo "::error file=$file::integration test failed on $device"
    status=1
  fi
  echo "::endgroup::"
done

shots=("$SCREENSHOT_DIR"/*.png)
echo "screenshots ${#shots[@]}" >> "$results"
if [ "$status" -eq 0 ] && [ "${#shots[@]}" -eq 0 ]; then
  echo "::error::tests passed but no screenshot was written to $SCREENSHOT_DIR"
  status=1
fi
exit "$status"
