#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Runs every integration test file (integration_test/*_test.dart, sorted) on one device with `flutter drive -v`
# (platform.yml). The driver saves screenshots to <screenshot-dir>; results go to <screenshot-dir>/results.txt
# (each file with its result, attempt and duration), the verbose drive output of every attempt to
# $LOG_DIR/<file>-attempt<n>.log (default <screenshot-dir>/logs). Runs all files even if one fails, then fails if any
# failed or no screenshot was written. With $SHARD=k/n (optional) it runs only every n-th file of the sorted list,
# starting with the k-th (k = 1..n), so a long suite can be split over parallel jobs.
#
# Build once: with $APP_BINARY (the APK or Runner.app built from $TEST_ENTRY, default
# integration_test/suite_entry.dart, written by write_test_entry.sh) every file runs on that binary:
# `flutter drive --use-application-binary=$APP_BINARY --target=$TEST_ENTRY` with KRITZEL_TEST_FILE=<file name>, which
# the driver (test_driver/integration_test.dart) selects in the app before the tests start. Each file still gets a
# fresh install, its own result, retries and time. A missing binary or entry fails at once (exit 2); an attempt whose
# log shows a build anyway ("Running Gradle task", "Running Xcode build") gets a results line and a warning. An
# attempt whose driver got no answer from the app for the selection ("(no answer from the app)") counts like an
# attempt timeout (retried once after a device reset); an app that answers with an error (an unknown file) fails.
# If the app restarts after the selection (on Android the activity can be recreated on a cold emulator, and its new
# engine runs main again in a new isolate of the same process, where the file can't run again), the driver ends the
# attempt at once ("(app restarted)"); it is retried after a device reset up to $RESTART_RETRIES times (default 2). The
# same when the app goes away, as a crashed one does ("(app gone)"); $HANG_EVIDENCE saves <log>.crash-evidence.txt
# after either (iOS: the simulator log and the newest crash report). If the app's last reporter line, in the drive log
# or that evidence, says that the tests had passed, results.txt says "answer lost": the app went away while it sent
# its answer. That is retried once and never counts as a pass, as the host still had to get the result and the
# screenshots. If a test had failed by then, the file counts as failed and is not retried.
# Without $APP_BINARY each `flutter drive` builds its own file (--target=<file>), as before; on Android with
# `--flavor $FLAVOR` (play for the device tests, plan build-flavours; leave $FLAVOR unset on iOS, which has one build).
# A prebuilt binary needs no flavour.
#
# Hang guards. A test that fails is never retried; only an attempt without any result is:
# - Result reported, drive still running ($RESULT_GRACE seconds, default 60): the log already holds the final
#   result (the device's test reporter "All tests passed!" / "Some tests failed.", or the driver's "All tests
#   passed." / "Failure Details:") but `flutter drive` hasn't exited that long after it (seen on the Android
#   emulator: the driver waits forever for the result data). The attempt is killed and counts with the reported
#   result (a failure wins over a pass); results.txt and a workflow warning say so. Not retried.
# - Launch hang ($LAUNCH_TIMEOUT seconds, off when unset): the app was launched ("Waiting for VM Service port")
#   but no "VM Service URL" line followed in time, so no Dart runs (seen on the iPad simulator: the app starts
#   paused and never connects). The attempt is killed at once and retried up to $LAUNCH_RETRIES times
#   (default 2), each time after $DEVICE_RESET: removing only the app first was tried and hung again in 5 of 10
#   launches, a reboot in 1 of 11 (nightly run 53116952966). Before the kill, $HANG_EVIDENCE (a shell command,
#   optional) is run for at most 90 s with its output in <log>.hang-evidence.txt (iOS: simulator log and app process
#   state, for the root cause).
# - Attempt timeout ($ATTEMPT_TIMEOUT seconds, default 900): no result at all. Retried once per file.
# - Device lost: `flutter drive` failed without reporting a failure, and the device doesn't answer $DEVICE_CHECK (a
#   shell command, optional) right after it, or the log shows both that the app's VM service went away ("Service has
#   disappeared") and that adb lost the device ("adb: device offline"), as when the Android emulator drops off adb for
#   some seconds or its process ends in the middle of a test. $HANG_EVIDENCE saves what is known about it in
#   <file>-attempt<n>.device-evidence.txt (<file>-before.… if it was gone before the file started). Retried
#   once per file, also when the tests had passed but their answer was lost: the app's own "All tests passed!" never
#   counts as a pass. One sign alone with a device that answers (an app that crashed also takes its service with it)
#   or a test that had already failed counts as the failure it is.
# Retries happen only if $DEVICE_RESET is set (that command restarts the device first: iOS simulator reboot, Android
# app and adb restart). If the reset fails and $DEVICE_START is set (a shell command; Android: it boots the emulator
# again), that runs for at most $START_TIMEOUT seconds (default 600), at most $DEVICE_STARTS times in all (default 2)
# and only while it and an attempt fit into the time budget. $DEVICE_CHECK also runs before every file, so a device that
# was lost at the end of a file is brought back the same way for the next one. If a device that has $DEVICE_START can't
# be brought back, the runner says so once ("device gone"), lists the remaining files as "not run" and fails.
# With $TIME_BUDGET (seconds since the script started; unset = no limit) a file's first attempt starts only if it fits, and a retry only if it fits together with a reset (a file that doesn't fit is reported as
# skipped and fails), so a step limit above the budget never cuts a run off before the summary. Every hang, retry and
# skipped retry is written to results.txt (shown in the job summary) and as a workflow warning or error.
# Settle: with $DEVICE_SETTLE (a shell command, optional) the script runs it once before the first file, for at most
# $SETTLE_TIMEOUT seconds (default 300), and writes its last output line and exit status to results.txt; its failure
# fails nothing. Android: .github/scripts/android_settle.sh waits until the cold-booted emulator's own start-up work
# has calmed down, because a file that starts during it can miss the app's own time limits (the cut-out model's 30 s:
# cut_out_model_test failed twice when it ran about two minutes after the boot; plan ask-the-ai-again).
# Capture: with $CAPTURE_HOOK (a shell command, optional) a line "KRITZEL_CAPTURE <name>" in a test's output runs the
# hook once per name and attempt, with the file to write as $1 ($SCREENSHOT_DIR/captures/capture-<name>.png, outside
# the screenshot count), for at most 30 s in its own process group; its output goes to $log_dir/captures.log and its
# failure fails nothing. Android: `adb exec-out screencap`, the real screen as the
# device composes it, which the test's own screenshot (an image view) may not show (plan editor-scene-looks).
# Self-test: .github/scripts/test_run_integration_tests.sh (fake `flutter`, runs in the `static-checks` job).
# Runs under macOS bash 3.2 and Linux bash 5: no associative arrays, no mapfile.
# Usage: run_integration_tests.sh <device-id> <screenshot-dir>
set -euo pipefail
device="$1"
export SCREENSHOT_DIR="$2"
log_dir="${LOG_DIR:-$SCREENSHOT_DIR/logs}"
attempt_timeout="${ATTEMPT_TIMEOUT:-900}"
launch_timeout="${LAUNCH_TIMEOUT:-}"
launch_retries="${LAUNCH_RETRIES:-2}"
restart_retries="${RESTART_RETRIES:-2}"
result_grace="${RESULT_GRACE:-60}"
time_budget="${TIME_BUDGET:-}"
app_binary="${APP_BINARY:-}"
flavor="${FLAVOR:-}"
test_entry="${TEST_ENTRY:-integration_test/suite_entry.dart}"
reset_timeout=300
start_timeout="${START_TIMEOUT:-600}"
device_starts="${DEVICE_STARTS:-2}"
settle_timeout="${SETTLE_TIMEOUT:-300}"
mkdir -p "$SCREENSHOT_DIR" "$log_dir"
results="$SCREENSHOT_DIR/results.txt"
: > "$results"

# run_bounded <seconds> <log> <command…>: runs the command in its own process group with output to <log>;
# after <seconds> the whole group is killed. With $launch_timeout set, the group is also killed when the log
# shows a launch ("Waiting for VM Service port") without a "VM Service URL" line within that many seconds. Once the
# log shows a final test result (see the header) and the command is still running $result_grace seconds later, the
# group is killed too and $reported_status is set to that result (0 pass, 1 failure), $reported_note to how it
# ended. A timeout whose log already holds a result counts the same way.
# Returns the command's status, 124 on timeout, 125 on a launch hang, or 126 on a reported result.
# capture_watch <log>: runs $CAPTURE_HOOK for each new "KRITZEL_CAPTURE <name>" line in <log>, until killed.
capture_watch() {
  local watched="$1" handled=" " name
  while :; do
    for name in $(grep -a -o -E 'KRITZEL_CAPTURE [A-Za-z0-9_-]+' "$watched" 2>/dev/null | cut -d ' ' -f 2 || true); do
      case "$handled" in *" $name "*) continue ;; esac
      handled="$handled$name "
      echo "=== capture $name ($watched)" >> "$log_dir/captures.log"
      mkdir -p "$SCREENSHOT_DIR/captures"
      # Bounded like $HANG_EVIDENCE: a hung adb can't outlive the attempt by more than 30 s.
      perl -e 'setpgrp(0, 0); my $c = fork; if (!$c) { exec @ARGV or die "exec $ARGV[0]: $!" }
        $SIG{ALRM} = sub { $SIG{TERM} = "IGNORE"; kill "TERM", -$$; sleep 2; kill "KILL", -$$; exit 124 };
        alarm 30; waitpid($c, 0); exit($? >> 8)' bash -c "$CAPTURE_HOOK" capture \
        "$SCREENSHOT_DIR/captures/capture-$name.png" >> "$log_dir/captures.log" 2>&1 || true
    done
    sleep "${CAPTURE_POLL:-1}"
  done
}

# run_evidence <file>: runs $HANG_EVIDENCE (if set) with its output in <file>, in its own process group; after 90 s the
# whole group is killed, so it can't hang the guard or leave commands running into a reset. Never fails.
run_evidence() {
  [ -n "${HANG_EVIDENCE:-}" ] || return 0
  perl -e 'setpgrp(0, 0); my $c = fork; if (!$c) { exec @ARGV or die "exec $ARGV[0]: $!" }
    $SIG{ALRM} = sub { $SIG{TERM} = "IGNORE"; kill "TERM", -$$; sleep 2; kill "KILL", -$$; exit 124 };
    alarm 90; waitpid($c, 0); exit($? >> 8)' bash -c "$HANG_EVIDENCE" > "$1" 2>&1 || true
}

run_bounded() {
  local secs="$1" log="$2"
  shift 2
  local marker="$log.timeout" launch_marker="$log.launchhang" result_marker="$log.reported"
  rm -f "$marker" "$launch_marker" "$result_marker"
  reported_status="" reported_note=""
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
            run_evidence "$log.hang-evidence.txt"
            kill_group "app launched but no VM Service URL after ${launch_timeout}s (launch hang)"
            exit 0
          fi
        fi
        sleep "${LAUNCH_POLL:-5}"
      done
    ) > /dev/null 2>&1 &
    launch_watchdog=$!
  fi
  # Result watchdog: polls the log for the final result line; a failure line wins over a pass line.
  (
    seen=""
    while kill -0 "$pid" 2>/dev/null; do
      if [ -z "$seen" ]; then
        if grep -q -E "$fail_pattern" "$log"; then
          seen=$SECONDS result=1
        elif grep -q -E "$pass_pattern" "$log"; then
          seen=$SECONDS result=0
        fi
      elif grep -q -E "$fail_pattern" "$log"; then
        result=1
      fi
      if [ -n "$seen" ] && [ $((SECONDS - seen)) -ge "$result_grace" ]; then
        echo "$result" > "$result_marker"
        kill_group "result reported (exit $result) but no exit ${result_grace}s later"
        exit 0
      fi
      sleep "${RESULT_POLL:-5}"
    done
  ) > /dev/null 2>&1 &
  local result_watchdog=$!
  local status=0
  wait "$pid" || status=$?
  kill "$watchdog" 2>/dev/null || true
  wait "$watchdog" 2>/dev/null || true
  # If the result watchdog is killing the group, let it finish; otherwise stop it now rather than at its next poll.
  if [ ! -f "$result_marker" ]; then kill "$result_watchdog" 2>/dev/null || true; fi
  wait "$result_watchdog" 2>/dev/null || true
  if [ -n "$launch_watchdog" ]; then
    # The launch watchdog may still be in its kill sequence; let it finish, it ends with the group.
    wait "$launch_watchdog" 2>/dev/null || true
  fi
  if [ -f "$launch_marker" ]; then
    rm -f "$launch_marker" "$marker"
    return 125
  fi
  if [ -f "$result_marker" ]; then
    reported_status="$(cat "$result_marker")"
    reported_note="killed ${result_grace}s after the result"
    rm -f "$result_marker" "$marker"
    return 126
  fi
  if [ -f "$marker" ]; then
    rm -f "$marker"
    # A result reported within the grace period before the timeout still counts.
    reported_note="killed at the attempt timeout (${secs}s)"
    if grep -q -E "$fail_pattern" "$log"; then
      reported_status=1
      return 126
    elif grep -q -E "$pass_pattern" "$log"; then
      reported_status=0
      return 126
    fi
    return 124
  fi
  return "$status"
}

# Final result lines: the device's test reporter (Android logcat "I/flutter (pid): 00:09 +3: All tests passed!",
# "… +1 -1: Some tests failed.") and the driver's own lines ("All tests passed.", "Failure Details:").
pass_pattern='All tests passed[.!][[:space:]]*$'
fail_pattern='Some tests failed[.][[:space:]]*$|Failure Details:'
# A test of the file failed before the end: the reporter's count of failures ("00:20 +1 -1: …") or the framework's
# report. Such an attempt is never taken for a lost device.
failed_test_pattern='[0-9]+:[0-9][0-9] [+][0-9]+( ~[0-9]+)? -[0-9]+: |EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK'

# last_report <since> <log>...: the last line of the app's own test reporter in the logs that exist, from its time on
# ("03:10 +3: All tests passed!", "00:20 +1 -1: the second test"), or nothing. The device's log reaches back to the
# attempt or file before: its lines (they start with the date) count only from <since> ("2027-01-01 09:48:57") on.
last_report() {
  local since="$1"
  shift
  cat "$@" 2>/dev/null |
    awk -v since="$since" '!/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] / || substr($0, 1, 19) >= since' |
    grep -a -o -E 'flutter.* [0-9]+:[0-9][0-9] [+][0-9]+( ~[0-9]+)?( -[0-9]+)?: .*' |
    tail -n 1 | grep -o -E '[0-9]+:[0-9][0-9] [+][0-9]+( ~[0-9]+)?( -[0-9]+)?: .*' || true
}

shopt -s nullglob
LC_COLLATE=C # the same file order (and so the same shards) on macOS and Linux
all_files=(integration_test/*_test.dart)
if [ "${#all_files[@]}" -eq 0 ]; then
  echo "No integration tests in integration_test/" >&2
  exit 1
fi
if [ -n "$app_binary" ]; then
  if [ ! -e "$app_binary" ]; then
    echo "::error::APP_BINARY $app_binary does not exist (build $test_entry first)"
    exit 2
  fi
  if [ ! -f "$test_entry" ]; then
    echo "::error::the test entry $test_entry does not exist (.github/scripts/write_test_entry.sh writes it)"
    exit 2
  fi
  echo "app built once: $app_binary" >> "$results"
fi
files=()
if [ -n "${SHARD:-}" ]; then
  shard_re='^([0-9]+)/([0-9]+)$'
  if ! [[ "$SHARD" =~ $shard_re ]] || [ "${BASH_REMATCH[1]}" -lt 1 ] ||
    [ "${BASH_REMATCH[1]}" -gt "${BASH_REMATCH[2]}" ]; then
    echo "SHARD must be k/n with 1 <= k <= n, got '$SHARD'" >&2
    exit 2
  fi
  shard_k="${BASH_REMATCH[1]}"
  shard_n="${BASH_REMATCH[2]}"
  i=0
  for file in "${all_files[@]}"; do
    if [ $((i % shard_n)) -eq $((shard_k - 1)) ]; then files+=("$file"); fi
    i=$((i + 1))
  done
  echo "shard $SHARD: ${#files[@]} of ${#all_files[@]} files" >> "$results"
  if [ "${#files[@]}" -eq 0 ]; then
    echo "Shard $SHARD has no files (${#all_files[@]} in integration_test/)" >&2
    exit 1
  fi
else
  files=("${all_files[@]}")
fi

count_shots() {
  local shots=("$SCREENSHOT_DIR"/*.png)
  echo "${#shots[@]}"
}

# device_answers: whether $DEVICE_CHECK finds the device (always without one).
device_answers() {
  [ -n "${DEVICE_CHECK:-}" ] || return 0
  run_bounded 60 "$log_dir/device-check.log" bash -c "$DEVICE_CHECK"
}

# device_evidence <log prefix>: what $HANG_EVIDENCE knows about a device that is lost, in <log prefix>.device-evidence.txt
# and in the job log; once per prefix.
evidence_taken=""
device_evidence() {
  if [ -z "${HANG_EVIDENCE:-}" ] || [ "$evidence_taken" = "$1" ]; then return 0; fi
  evidence_taken="$1"
  echo "=== evidence of the lost device ($1.device-evidence.txt)"
  run_evidence "$1.device-evidence.txt"
  cat "$1.device-evidence.txt" || true
}

# recover_device <log prefix>: $DEVICE_RESET, and if that fails $DEVICE_START. Says in $recovered how the device came
# back. If it didn't, it returns 1 with the reason in $recovered, and $device_gone is set if the device has a
# $DEVICE_START (without one, as on iOS, the next file tries its luck).
starts_used=0
device_gone=""
recovered=""
recover_device() {
  local reset_log="$1-reset.log" start_log="$1-start.log" rc=0
  run_bounded "$reset_timeout" "$reset_log" bash -c "$DEVICE_RESET" || rc=$?
  cat "$reset_log"
  if [ "$rc" -eq 0 ]; then
    recovered="device reset"
    return 0
  fi
  recovered="device reset failed (exit $rc)"
  [ -n "${DEVICE_START:-}" ] || return 1
  device_evidence "$1"
  if [ "$starts_used" -ge "$device_starts" ]; then
    recovered="$recovered; already started again $starts_used times"
  elif [ -n "$time_budget" ] && [ $((SECONDS + start_timeout + attempt_timeout)) -gt "$time_budget" ]; then
    recovered="$recovered; starting it again would not fit into the time budget (${SECONDS}s of ${time_budget}s used)"
  else
    starts_used=$((starts_used + 1))
    rc=0
    run_bounded "$start_timeout" "$start_log" bash -c "$DEVICE_START" || rc=$?
    cat "$start_log"
    if [ "$rc" -eq 0 ]; then
      recovered="$recovered, device started again ($(tail -n 1 "$start_log"))"
      return 0
    fi
    recovered="$recovered; starting it again failed (exit $rc)"
  fi
  device_gone=yes
  return 1
}

if [ -n "${DEVICE_SETTLE:-}" ]; then
  settle_log="$log_dir/device-settle.log"
  settle_rc=0
  run_bounded "$settle_timeout" "$settle_log" bash -c "$DEVICE_SETTLE" || settle_rc=$?
  echo "device settle (exit $settle_rc, ${SECONDS}s): $(grep -v '^===' "$settle_log" | tail -n 1)" >> "$results"
fi

status=0
not_run=0
for file in "${files[@]}"; do
  name="$(basename "$file" .dart)"
  if [ -z "$device_gone" ] && [ -n "${DEVICE_RESET:-}" ] && ! device_answers; then
    echo "::warning file=$file::the device does not answer before $file; bringing it back"
    echo "::group::bring the device back before $file"
    device_evidence "$log_dir/$name-before"
    recover_device "$log_dir/$name-before" || true
    echo "::endgroup::"
    echo "the device did not answer before $file: $recovered" >> "$results"
    if [ -n "$device_gone" ]; then
      echo "::error::device gone on $device: $recovered; the remaining files are not run"
      status=1
    fi
  fi
  if [ -n "$device_gone" ]; then
    echo "not run $file: the device is gone" >> "$results"
    not_run=$((not_run + 1))
    continue
  fi
  file_start=$SECONDS
  attempt=1
  launch_hangs=0
  timeouts=0
  restarts=0
  answers_lost=0
  losses=0
  if [ -n "$time_budget" ] && [ $((SECONDS + attempt_timeout)) -gt "$time_budget" ]; then
    echo "skipped $file: an attempt would not fit into the time budget (${SECONDS}s of ${time_budget}s used)" >> "$results"
    echo "::error file=$file::integration test skipped on $device: an attempt would not fit into the time budget (${SECONDS}s of ${time_budget}s used)"
    status=1
    continue
  fi
  while :; do
    log="$log_dir/$name-attempt$attempt.log"
    echo "::group::flutter drive $file (attempt $attempt, log $log)"
    shots_before=$(count_shots)
    attempt_since="$(date '+%Y-%m-%d %H:%M:%S')"
    rc=0
    capture_pid=""
    if [ -n "${CAPTURE_HOOK:-}" ]; then
      : > "$log"
      capture_watch "$log" > /dev/null 2>&1 &
      capture_pid=$!
    fi
    if [ -n "$app_binary" ]; then
      run_bounded "$attempt_timeout" "$log" env KRITZEL_TEST_FILE="$name" \
        flutter drive -v --use-application-binary="$app_binary" --driver=test_driver/integration_test.dart \
        --target="$test_entry" -d "$device" || rc=$?
    else
      run_bounded "$attempt_timeout" "$log" \
        flutter drive -v ${flavor:+--flavor "$flavor"} --driver=test_driver/integration_test.dart --target="$file" \
        -d "$device" || rc=$?
    fi
    if [ -n "$capture_pid" ]; then
      kill "$capture_pid" 2>/dev/null || true
      wait "$capture_pid" 2>/dev/null || true
    fi
    cat "$log"
    echo "::endgroup::"
    no_selection=""
    app_restart=""
    app_gone=""
    device_lost=""
    if [ -n "$app_binary" ]; then
      if grep -q -E 'Running Gradle task|Running Xcode build' "$log"; then
        echo "  app rebuilt despite APP_BINARY: $file (attempt $attempt)" >> "$results"
        echo "::warning file=$file::attempt $attempt on $device: flutter drive built the app although APP_BINARY was set"
      fi
      # The driver's lines from test_driver/select_test_file.dart (noAnswerMarker, restartMarker, goneMarker): a hang,
      # an app restart or an app that went away, not a test failure.
      if [ "$rc" -ne 0 ] && [ "$rc" -lt 124 ]; then
        if grep -q -F "Could not select the integration test file" "$log" &&
          grep -q -F "(no answer from the app)" "$log"; then
          no_selection=yes
        elif grep -q -E 'while running the integration test file .*\(app restarted\)' "$log"; then
          app_restart=yes
        elif grep -q -E 'while running the integration test file .*\(app gone\)' "$log"; then
          app_restart=yes
          app_gone=yes
        fi
      fi
    fi
    # The driver's own line can't tell an app that went away from a device that did: ask the device first.
    if [ "$rc" -ne 0 ] && [ "$rc" -lt 124 ] && ! grep -a -q -E "$fail_pattern|$failed_test_pattern" "$log"; then
      if ! device_answers; then
        device_lost=yes
      elif [ -z "$no_selection" ] && [ -z "$app_restart" ] && grep -q -F "Service has disappeared" "$log" &&
        grep -q -F "adb: device offline" "$log"; then
        device_lost=yes
      fi
    fi
    if [ -n "$device_lost" ]; then
      no_selection="" app_restart="" app_gone=""
      echo "::group::device lost while running $file"
      device_evidence "$log_dir/$name-attempt$attempt"
      echo "::endgroup::"
    fi
    took=$((SECONDS - file_start))
    if [ "$rc" -eq 126 ] && [ -n "$reported_status" ]; then
      note="result reported, drive did not exit; $reported_note"
      if [ "$reported_status" = 0 ]; then
        echo "passed $file (attempt $attempt, ${took}s; $note)" >> "$results"
        echo "::warning file=$file::attempt $attempt on $device: all tests passed, but flutter drive did not exit; $reported_note"
        # On a prebuilt app the driver saves each screenshot as it is taken; without one (and for summary lines
        # always) only once it has the result data, which a hung drive may never get.
        if [ "$(count_shots)" -eq "$shots_before" ]; then
          echo "  no screenshot saved for $file: the driver did not get the result data" >> "$results"
          echo "::warning file=$file::no screenshot saved for $file on $device (the driver did not get the result data)"
        fi
      else
        echo "failed $file (attempt $attempt, ${took}s; $note)" >> "$results"
        echo "::error file=$file::integration test failed on $device (attempt $attempt; flutter drive did not exit after the reported failure; $reported_note)"
        tail -n 60 "$log"
        status=1
      fi
      break
    fi
    if [ "$rc" -eq 0 ]; then
      echo "passed $file (attempt $attempt, ${took}s)" >> "$results"
      break
    fi
    if [ "$rc" -ne 124 ] && [ "$rc" -ne 125 ] && [ -z "$no_selection" ] && [ -z "$app_restart" ] &&
      [ -z "$device_lost" ]; then
      echo "failed $file (attempt $attempt, exit $rc, ${took}s)" >> "$results"
      echo "::error file=$file::integration test failed on $device (attempt $attempt, exit $rc)"
      tail -n 60 "$log"
      status=1
      break
    fi
    if [ "$rc" -eq 125 ]; then
      launch_hangs=$((launch_hangs + 1))
      what="launch hang (no VM Service URL ${launch_timeout}s after the app launch)"
      may_retry=$([ "$launch_hangs" -le "$launch_retries" ] && echo yes || echo no)
    elif [ -n "$app_restart" ]; then
      restarts=$((restarts + 1))
      # An app that went away may have crashed: keep what the device knows about it.
      run_evidence "$log.crash-evidence.txt"
      may_retry=$([ "$restarts" -le "$restart_retries" ] && echo yes || echo no)
      what="app restart (the app restarted after the test file was selected)"
      if [ -n "$app_gone" ]; then
        what="app gone (the app closed its connection before its tests ended)"
        report="$(last_report "$attempt_since" "$log" "$log.crash-evidence.txt")"
        if [[ "$report" =~ ^[0-9]+:[0-9]+\ [+][0-9]+(\ ~[0-9]+)?\ -[0-9]+: ]]; then
          echo "failed $file (attempt $attempt, ${took}s; a test had failed when the app closed its connection: $report)" >> "$results"
          echo "::error file=$file::integration test failed on $device (attempt $attempt; the app closed its connection after: $report)"
          tail -n 60 "$log"
          status=1
          break
        elif [[ "$report" == *"All tests passed!"* ]]; then
          what="answer lost (the app closed its connection after its tests had ended: $report)"
          answers_lost=$((answers_lost + 1))
          if [ "$answers_lost" -gt 1 ]; then may_retry=no; fi
        fi
      fi
    elif [ -n "$device_lost" ]; then
      losses=$((losses + 1))
      what="device lost (it went away before the tests' result arrived)"
      may_retry=$([ "$losses" -le 1 ] && echo yes || echo no)
    elif [ -n "$no_selection" ]; then
      timeouts=$((timeouts + 1))
      what="no selection (the app did not answer the driver's test file selection)"
      may_retry=$([ "$timeouts" -le 1 ] && echo yes || echo no)
    else
      timeouts=$((timeouts + 1))
      what="timeout (no result after ${attempt_timeout}s)"
      may_retry=$([ "$timeouts" -le 1 ] && echo yes || echo no)
    fi
    echo "$what: $file (attempt $attempt, ${took}s)" >> "$results"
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
    echo "::warning file=$file::attempt $attempt: $what; resetting the device and retrying"
    echo "::group::reset device before attempt $((attempt + 1))"
    back=yes
    recover_device "$log_dir/$name-attempt$attempt" || back=""
    echo "::endgroup::"
    if [ -z "$back" ]; then
      echo "$recovered, not retrying $file" >> "$results"
      echo "::error file=$file::$recovered; not retrying $file${device_gone:+; the device is gone, the remaining files are not run}"
      status=1
      break
    fi
    echo "$recovered, retrying $file (attempt $((attempt + 1)))" >> "$results"
    attempt=$((attempt + 1))
  done
done

if [ "$not_run" -gt 0 ]; then echo "device gone: $not_run file(s) not run" >> "$results"; fi
shots=("$SCREENSHOT_DIR"/*.png)
echo "screenshots ${#shots[@]}" >> "$results"
if [ "$status" -eq 0 ] && [ "${#shots[@]}" -eq 0 ]; then
  echo "::error::tests passed but no screenshot was written to $SCREENSHOT_DIR"
  status=1
fi
exit "$status"
