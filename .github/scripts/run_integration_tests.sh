#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Runs every integration test file (integration_test/*_test.dart) on one device with `flutter drive -v`
# (platform.yml). The driver saves screenshots to <screenshot-dir>; results go to <screenshot-dir>/results.txt,
# the verbose drive output of every attempt to $LOG_DIR/<file>-attempt<n>.log (default <screenshot-dir>/logs).
# Runs all files even if one fails, then fails if any failed or no screenshot was written.
#
# Hang guard: each attempt is killed after $ATTEMPT_TIMEOUT seconds (default 900). Only a timed-out attempt
# (no result at all, e.g. the app never connects after the build) is retried, once, and only if
# $DEVICE_RESET is set: that command restarts the device first. A test that fails is never retried.
# Every timeout and retry is written to results.txt (shown in the job summary) and as a workflow warning.
# Usage: run_integration_tests.sh <device-id> <screenshot-dir>
set -euo pipefail
device="$1"
export SCREENSHOT_DIR="$2"
log_dir="${LOG_DIR:-$SCREENSHOT_DIR/logs}"
attempt_timeout="${ATTEMPT_TIMEOUT:-900}"
mkdir -p "$SCREENSHOT_DIR" "$log_dir"
results="$SCREENSHOT_DIR/results.txt"
: > "$results"

# run_bounded <seconds> <log> <command…>: runs the command in its own process group with output to <log>;
# after <seconds> the whole group is killed. Returns the command's status, or 124 on timeout.
run_bounded() {
  local secs="$1" log="$2"
  shift 2
  local marker="$log.timeout"
  rm -f "$marker"
  # perl: setpgrp makes the command a process-group leader (pgid = its pid), so the watchdog can kill the
  # whole tree (flutter, xcodebuild, simctl, log stream); macOS has no setsid or GNU timeout.
  perl -e 'setpgrp(0, 0); exec @ARGV or die "exec $ARGV[0]: $!"' "$@" > "$log" 2>&1 &
  local pid=$!
  (
    sleep "$secs"
    touch "$marker"
    {
      echo "=== run_bounded: no result after ${secs}s; processes in the group before the kill:"
      ps -A -o pid,pgid,etime,command | awk -v g="$pid" 'NR == 1 || $2 == g'
    } >> "$log" 2>&1
    kill -TERM -- "-$pid" 2>/dev/null || true
    sleep 15
    kill -KILL -- "-$pid" 2>/dev/null || true
  ) > /dev/null 2>&1 &
  local watchdog=$!
  local status=0
  wait "$pid" || status=$?
  kill "$watchdog" 2>/dev/null || true
  wait "$watchdog" 2>/dev/null || true
  if [ -f "$marker" ]; then
    rm -f "$marker"
    return 124
  fi
  return "$status"
}

shopt -s nullglob
files=(integration_test/*_test.dart)
if [ "${#files[@]}" -eq 0 ]; then
  echo "No integration tests in integration_test/" >&2
  exit 1
fi

status=0
for file in "${files[@]}"; do
  name="$(basename "$file" .dart)"
  max_attempts=1
  if [ -n "${DEVICE_RESET:-}" ]; then max_attempts=2; fi
  attempt=1
  while :; do
    log="$log_dir/$name-attempt$attempt.log"
    echo "::group::flutter drive $file (attempt $attempt of $max_attempts, log $log)"
    rc=0
    run_bounded "$attempt_timeout" "$log" \
      flutter drive -v --driver=test_driver/integration_test.dart --target="$file" -d "$device" || rc=$?
    cat "$log"
    echo "::endgroup::"
    if [ "$rc" -eq 0 ]; then
      echo "passed $file (attempt $attempt)" >> "$results"
      break
    fi
    if [ "$rc" -ne 124 ]; then
      echo "failed $file (attempt $attempt, exit $rc)" >> "$results"
      echo "::error file=$file::integration test failed on $device (attempt $attempt, exit $rc)"
      tail -n 60 "$log"
      status=1
      break
    fi
    echo "timeout $file (attempt $attempt): no result after ${attempt_timeout}s" >> "$results"
    if [ "$attempt" -ge "$max_attempts" ]; then
      echo "::error file=$file::integration test hung on $device: no result after ${attempt_timeout}s (attempt $attempt)"
      tail -n 60 "$log"
      status=1
      break
    fi
    echo "::warning file=$file::attempt $attempt hung (no result after ${attempt_timeout}s); restarting the device and retrying once"
    echo "::group::reset device before attempt $((attempt + 1))"
    reset_log="$log_dir/$name-reset$attempt.log"
    reset_rc=0
    run_bounded 300 "$reset_log" bash -c "$DEVICE_RESET" || reset_rc=$?
    cat "$reset_log"
    echo "::endgroup::"
    if [ "$reset_rc" -ne 0 ]; then
      echo "device reset failed (exit $reset_rc), not retrying $file" >> "$results"
      echo "::error::device reset failed (exit $reset_rc); not retrying $file"
      status=1
      break
    fi
    echo "device reset, retrying $file" >> "$results"
    attempt=$((attempt + 1))
  done
done

shots=("$SCREENSHOT_DIR"/*.png)
echo "screenshots ${#shots[@]}" >> "$results"
if [ "$status" -eq 0 ] && [ "${#shots[@]}" -eq 0 ]; then
  echo "::error::tests passed but no screenshot was written to $SCREENSHOT_DIR"
  status=1
fi
exit "$status"
