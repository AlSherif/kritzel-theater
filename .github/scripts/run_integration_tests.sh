#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Runs every integration test file (integration_test/*_test.dart) on one device with `flutter drive -v`
# (platform.yml). The driver saves screenshots to <screenshot-dir>; results go to <screenshot-dir>/results.txt,
# the verbose drive output of every attempt to $LOG_DIR/<file>-attempt<n>.log (default <screenshot-dir>/logs).
# Runs all files even if one fails, then fails if any failed or no screenshot was written.
#
# Hang guards. A test that fails is never retried; only an attempt without any result is:
# - Launch hang ($LAUNCH_TIMEOUT seconds, off when unset): the app was launched ("Waiting for VM Service port")
#   but no "VM Service URL" line followed in time, so no Dart runs (seen on the iPad simulator: the app starts
#   paused and never connects). The attempt is killed at once and retried up to $LAUNCH_RETRIES times
#   (default 2). Before the kill, $HANG_EVIDENCE (a shell command, optional) is run for at most 90 s with its
#   output in <log>.hang-evidence.txt (iOS: simulator log and app process state, for the root cause).
# - Attempt timeout ($ATTEMPT_TIMEOUT seconds, default 900): no result at all. Retried once per file.
# Retries happen only if $DEVICE_RESET is set (that command restarts the device first). With $TIME_BUDGET
# (seconds since the script started; unset = no limit) a file's first attempt starts only if it fits, and a
# retry only if it fits together with a reset (a file that doesn't fit is reported as skipped and fails), so a
# step limit above the budget never cuts a run off before the summary. Every hang, retry and skipped retry is written to
# results.txt (shown in the job summary) and as a workflow warning or error.
# Usage: run_integration_tests.sh <device-id> <screenshot-dir>
set -euo pipefail
device="$1"
export SCREENSHOT_DIR="$2"
log_dir="${LOG_DIR:-$SCREENSHOT_DIR/logs}"
attempt_timeout="${ATTEMPT_TIMEOUT:-900}"
launch_timeout="${LAUNCH_TIMEOUT:-}"
launch_retries="${LAUNCH_RETRIES:-2}"
time_budget="${TIME_BUDGET:-}"
reset_timeout=300
mkdir -p "$SCREENSHOT_DIR" "$log_dir"
results="$SCREENSHOT_DIR/results.txt"
: > "$results"

# run_bounded <seconds> <log> <command…>: runs the command in its own process group with output to <log>;
# after <seconds> the whole group is killed. With $launch_timeout set, the group is also killed when the log
# shows a launch ("Waiting for VM Service port") without a "VM Service URL" line within that many seconds.
# Returns the command's status, 124 on timeout, or 125 on a launch hang.
run_bounded() {
  local secs="$1" log="$2"
  shift 2
  local marker="$log.timeout" launch_marker="$log.launchhang"
  rm -f "$marker" "$launch_marker"
  : > "$log"
  # perl: setpgrp makes the command a process-group leader (pgid = its pid), so the watchdog can kill the
  # whole tree (flutter, xcodebuild, simctl, log stream); macOS has no setsid or GNU timeout.
  perl -e 'setpgrp(0, 0); exec @ARGV or die "exec $ARGV[0]: $!"' "$@" > "$log" 2>&1 &
  local pid=$!
  kill_group() {
    {
      echo "=== run_bounded: $1; processes in the group before the kill:"
      ps -A -o pid,pgid,etime,command | awk -v g="$pid" 'NR == 1 || $2 == g'
    } >> "$log" 2>&1
    kill -TERM -- "-$pid" 2>/dev/null || true
    # Up to 15 s for a clean exit, then force.
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
      kill -0 -- "-$pid" 2>/dev/null || return 0
      sleep 1
    done
    kill -KILL -- "-$pid" 2>/dev/null || true
  }
  (
    sleep "$secs"
    touch "$marker"
    kill_group "no result after ${secs}s"
  ) > /dev/null 2>&1 &
  local watchdog=$!
  local launch_watchdog=""
  if [ -n "$launch_timeout" ]; then
    (
      launched=""
      while kill -0 "$pid" 2>/dev/null; do
        if [ -z "$launched" ] && grep -q -F "Waiting for VM Service port" "$log"; then launched=$SECONDS; fi
        if [ -n "$launched" ]; then
          if grep -q -F "VM Service URL" "$log"; then exit 0; fi
          if [ $((SECONDS - launched)) -ge "$launch_timeout" ]; then
            touch "$launch_marker"
            if [ -n "${HANG_EVIDENCE:-}" ]; then
              # In its own process group; after 90 s the whole group is killed, so it can't hang the guard or
              # leave commands running into the device reset.
              perl -e 'setpgrp(0, 0); my $c = fork; if (!$c) { exec @ARGV or die "exec $ARGV[0]: $!" }
                $SIG{ALRM} = sub { $SIG{TERM} = "IGNORE"; kill "TERM", -$$; sleep 2; kill "KILL", -$$; exit 124 };
                alarm 90; waitpid($c, 0); exit($? >> 8)' bash -c "$HANG_EVIDENCE" > "$log.hang-evidence.txt" 2>&1 || true
            fi
            kill_group "app launched but no VM Service URL after ${launch_timeout}s (launch hang)"
            exit 0
          fi
        fi
        sleep "${LAUNCH_POLL:-5}"
      done
    ) > /dev/null 2>&1 &
    launch_watchdog=$!
  fi
  local status=0
  wait "$pid" || status=$?
  kill "$watchdog" 2>/dev/null || true
  wait "$watchdog" 2>/dev/null || true
  if [ -n "$launch_watchdog" ]; then
    # The launch watchdog may still be in its kill sequence; let it finish, it ends with the group.
    wait "$launch_watchdog" 2>/dev/null || true
  fi
  if [ -f "$launch_marker" ]; then
    rm -f "$launch_marker" "$marker"
    return 125
  fi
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
  attempt=1
  launch_hangs=0
  timeouts=0
  if [ -n "$time_budget" ] && [ $((SECONDS + attempt_timeout)) -gt "$time_budget" ]; then
    echo "skipped $file: an attempt would not fit into the time budget (${SECONDS}s of ${time_budget}s used)" >> "$results"
    echo "::error file=$file::integration test skipped on $device: an attempt would not fit into the time budget (${SECONDS}s of ${time_budget}s used)"
    status=1
    continue
  fi
  while :; do
    log="$log_dir/$name-attempt$attempt.log"
    echo "::group::flutter drive $file (attempt $attempt, log $log)"
    rc=0
    run_bounded "$attempt_timeout" "$log" \
      flutter drive -v --driver=test_driver/integration_test.dart --target="$file" -d "$device" || rc=$?
    cat "$log"
    echo "::endgroup::"
    if [ "$rc" -eq 0 ]; then
      echo "passed $file (attempt $attempt)" >> "$results"
      break
    fi
    if [ "$rc" -ne 124 ] && [ "$rc" -ne 125 ]; then
      echo "failed $file (attempt $attempt, exit $rc)" >> "$results"
      echo "::error file=$file::integration test failed on $device (attempt $attempt, exit $rc)"
      tail -n 60 "$log"
      status=1
      break
    fi
    if [ "$rc" -eq 125 ]; then
      launch_hangs=$((launch_hangs + 1))
      what="launch hang (no VM Service URL ${launch_timeout}s after the app launch)"
      may_retry=$([ "$launch_hangs" -le "$launch_retries" ] && echo yes || echo no)
    else
      timeouts=$((timeouts + 1))
      what="timeout (no result after ${attempt_timeout}s)"
      may_retry=$([ "$timeouts" -le 1 ] && echo yes || echo no)
    fi
    echo "$what: $file (attempt $attempt)" >> "$results"
    reason=""
    if [ -z "${DEVICE_RESET:-}" ]; then
      reason="no device reset configured"
    elif [ "$may_retry" != yes ]; then
      reason="retries for this kind of hang used up"
    elif [ -n "$time_budget" ] && [ $((SECONDS + reset_timeout + attempt_timeout)) -gt "$time_budget" ]; then
      reason="another attempt would not fit into the time budget (${SECONDS}s of ${time_budget}s used)"
    fi
    if [ -n "$reason" ]; then
      echo "not retrying $file: $reason" >> "$results"
      echo "::error file=$file::integration test hung on $device: $what, attempt $attempt; not retrying: $reason"
      tail -n 60 "$log"
      status=1
      break
    fi
    echo "::warning file=$file::attempt $attempt: $what; restarting the device and retrying"
    echo "::group::reset device before attempt $((attempt + 1))"
    reset_log="$log_dir/$name-reset$attempt.log"
    reset_rc=0
    run_bounded "$reset_timeout" "$reset_log" bash -c "$DEVICE_RESET" || reset_rc=$?
    cat "$reset_log"
    echo "::endgroup::"
    if [ "$reset_rc" -ne 0 ]; then
      echo "device reset failed (exit $reset_rc), not retrying $file" >> "$results"
      echo "::error::device reset failed (exit $reset_rc); not retrying $file"
      status=1
      break
    fi
    echo "device reset, retrying $file (attempt $((attempt + 1)))" >> "$results"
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
