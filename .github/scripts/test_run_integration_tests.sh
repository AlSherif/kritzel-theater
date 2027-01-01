#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test for run_integration_tests.sh (plan ci-hardening, T2): runs the runner against a fake `flutter` on PATH
# that, per target file name, passes, fails, hangs after printing a result line, hangs without output (always or
# only on the first attempt) or hangs before the VM Service URL; checks the runner's exit status, results.txt and
# how often the fake $DEVICE_RESET ran; the $SHARD selection; the build-once mode ($APP_BINARY: the fake takes the
# file from $KRITZEL_TEST_FILE; selection hangs and errors, an app restart), the flavour of a build per file
# ($FLAVOR) and the entry generator write_test_entry.sh. Short timeouts, about a minute in all.
# Runs under macOS bash 3.2 and Linux bash 5 (the `static-checks` job in ci.yml).
# Usage: .github/scripts/test_run_integration_tests.sh (from anywhere)
set -euo pipefail
runner="$(cd "$(dirname "$0")" && pwd)/run_integration_tests.sh"
generator="$(cd "$(dirname "$0")" && pwd)/write_test_entry.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/runner-selftest.XXXXXX")"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/bin"
cat > "$work/bin/flutter" <<'FAKE'
#!/usr/bin/env bash
# Fake `flutter drive`: the behaviour comes from the target file's name, or with --use-application-binary from
# $KRITZEL_TEST_FILE (the arguments are kept in $FAKE_STATE/<name>.args either way).
set -u
target="" prebuilt=""
for arg in "$@"; do
  case "$arg" in
    --target=*) target="${arg#--target=}" ;;
    --use-application-binary=*) prebuilt=yes ;;
  esac
done
if [ -n "$prebuilt" ]; then
  name="${KRITZEL_TEST_FILE:?fake flutter: --use-application-binary without KRITZEL_TEST_FILE}"
  echo "$*" > "$FAKE_STATE/$name.args"
else
  name="$(basename "$target" .dart)"
  echo "$*" > "$FAKE_STATE/$name.args"
fi
calls="$FAKE_STATE/$name.calls"
n=$(($(cat "$calls" 2>/dev/null || echo 0) + 1))
echo "$n" > "$calls"
shot() { printf 'png' > "$SCREENSHOT_DIR/$name.png"; }
echo "[        ] Waiting for VM Service port to be available..."
case "$name" in
  launch_hang_test) exec sleep 300 ;;
esac
echo "[ +500 ms] VM Service URL on device: http://127.0.0.1:12345/abc=/"
case "$name" in
  pass*_test)
    echo "[  +18 ms] I/flutter ( 4630): 00:09 +3: All tests passed!"
    shot
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
  fail_test)
    echo "[ +293 ms] I/flutter ( 7952): 00:59 +1 -1: Some tests failed."
    echo "[ +465 ms] Failure Details:"
    exit 1 ;;
  reported_pass_test) # like the real hang: the driver never gets the result data, so it saves no screenshot
    echo "[  +18 ms] I/flutter ( 4630): 00:09 +3: All tests passed!"
    exec sleep 300 ;;
  reported_fail_test)
    echo "[ +293 ms] I/flutter ( 7952): 00:59 +1 -1: Some tests failed."
    exec sleep 300 ;;
  hang_once_test)
    if [ "$n" -eq 1 ]; then exec sleep 300; fi
    shot
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
  hang_test) exec sleep 300 ;;
  capture_test) # asks for a capture, waits for it, then passes
    echo "[  +10 ms] I/flutter ( 4630): KRITZEL_CAPTURE stage-night"
    sleep 3
    shot
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
  no_answer_once_test) # the driver's selection got no answer from the app, once
    if [ "$n" -eq 1 ]; then
      echo 'Could not select the integration test file "no_answer_once_test" (KRITZEL_TEST_FILE) in the app: TimeoutException: no answer to ext.kritzel.selectTestFile within 120s (no answer from the app)' >&2
      exit 1
    fi
    shot
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
  select_error_test) # the app answered: an unknown file
    echo 'Could not select the integration test file "select_error_test" (KRITZEL_TEST_FILE) in the app: Invalid params: Unknown test file' >&2
    exit 1 ;;
  gone_test | lost_answer_test | lost_failure_test) # the app went away: in its tests, or after them
    if [ "$name" = lost_failure_test ]; then echo "[  +18 ms] I/flutter ( 7952): 03:10 +2 -1: Some tests failed."; fi
    echo "The app closed its connection while running the integration test file \"$name\"; a new attempt runs it in a new process (app gone)" >&2
    exit 1 ;;
  restart_once_test | restart_test) # the app restarted after the selection (restart_once_test: only the first time)
    if [ "$name" = restart_test ] || [ "$n" -eq 1 ]; then
      echo "The app restarted (isolate 1 exited) while running the integration test file \"$name\"; a new attempt runs it in a new process (app restarted)" >&2
      exit 1
    fi
    shot
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
  lost_once_test | lost_test) # the emulator dropped off adb in the middle of the test (lost_once_test: only once)
    if [ "$name" = lost_test ] || [ "$n" -eq 1 ]; then
      echo "[        ] Original error: ext.flutter.driver: (112) Service has disappeared"
      echo "[  +22 ms] adb: device offline"
      exit 1
    fi
    shot
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
  die_once_test | die_test | die_quietly_once_test | die_passed_once_test | die_failed_test)
    # The emulator's process ends in the middle of the test ($FAKE_STATE/dead: the hooks below find no device):
    # before the app's service was up (quietly), after the tests had passed, or after one had failed.
    if [ "$name" != die_test ] && [ "$name" != die_failed_test ] && [ "$n" -gt 1 ]; then
      shot
      echo "[  +70 ms] All tests passed."
      exit 0
    fi
    : > "$FAKE_STATE/dead"
    case "$name" in
      die_quietly_once_test) echo "[  +22 ms] adb: device 'emulator-5554' not found"; exit 1 ;;
      die_passed_once_test) echo "[  +18 ms] I/flutter ( 4630): 00:09 +3: All tests passed!" ;;
      die_failed_test) echo "[ +293 ms] I/flutter ( 7952): 00:20 +1 -1: the second test" ;;
    esac
    echo "[        ] Original error: ext.flutter.driver: (112) Service has disappeared"
    echo "[  +22 ms] adb: device offline"
    exit 1 ;;
  ends_then_dies_test) # passes, and the emulator ends after it
    shot
    : > "$FAKE_STATE/dead"
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
  crash_test) # the app's service went away, the device is still there
    echo "[        ] Original error: ext.flutter.driver: (112) Service has disappeared"
    exit 1 ;;
  offline_only_test) # the device was gone, but no test was cut off
    echo "[  +22 ms] adb: device offline"
    exit 1 ;;
  fail_then_lost_test) # a failure was reported before the device went away
    echo "[ +293 ms] I/flutter ( 7952): 00:59 +1 -1: Some tests failed."
    echo "[        ] Original error: ext.flutter.driver: (112) Service has disappeared"
    echo "[  +22 ms] adb: device offline"
    exit 1 ;;
  failing_when_lost_test) # one test had failed, the next was running when the device went away: no final result
    echo "[ +293 ms] I/flutter ( 7952): 00:20 +1 -1: the second test"
    echo "[        ] Original error: ext.flutter.driver: (112) Service has disappeared"
    echo "[  +22 ms] adb: device offline"
    exit 1 ;;
  rebuild_test) # with --use-application-binary flutter drive should never build
    echo "[ +100 ms] Running Gradle task 'assembleDebug'..."
    shot
    echo "[  +70 ms] All tests passed."
    exit 0 ;;
esac
echo "fake flutter: unknown target $target" >&2
exit 3
FAKE
chmod +x "$work/bin/flutter"

failures=0
fail() {
  echo "FAIL: $*"
  failures=$((failures + 1))
}

# run_case <case> <expected exit> <expected resets> <test files…> [-- env assignments…]: runs the runner in a fresh
# directory with the given test files; stdout/stderr in $work/<case>/out.txt, results in $results_file.
run_case() {
  local case_name="$1" want_rc="$2" want_resets="$3"
  shift 3
  local dir="$work/$case_name"
  mkdir -p "$dir/integration_test" "$dir/state"
  # For the build-once cases (APP_BINARY=app-play-debug.apk); not a *_test.dart file, so no test file.
  : > "$dir/app-play-debug.apk"
  : > "$dir/integration_test/suite_entry.dart"
  while [ "$#" -gt 0 ] && [ "$1" != -- ]; do
    : > "$dir/integration_test/$1.dart"
    shift
  done
  [ "$#" -gt 0 ] && shift
  local rc=0
  (
    cd "$dir"
    export PATH="$work/bin:$PATH" FAKE_STATE="$dir/state" ATTEMPT_TIMEOUT=4 RESULT_GRACE=2 RESULT_POLL=1 \
      LAUNCH_POLL=1
    unset FLAVOR CAPTURE_HOOK DEVICE_RESET DEVICE_CHECK DEVICE_START START_TIMEOUT DEVICE_STARTS DEVICE_SETTLE LAUNCH_TIMEOUT SHARD TIME_BUDGET HANG_EVIDENCE LOG_DIR APP_BINARY TEST_ENTRY KRITZEL_TEST_FILE
    for assignment in "$@"; do export "${assignment?}"; done
    "$BASH" "$runner" fake-device "$dir/shots" # the same bash as this test (3.2 on macOS)
  ) > "$dir/out.txt" 2>&1 || rc=$?
  results_file="$dir/shots/results.txt"
  local resets
  resets=$(cat "$dir/state/resets" 2>/dev/null || echo 0)
  if [ "$rc" -ne "$want_rc" ]; then fail "$case_name: exit $rc, expected $want_rc"; fi
  if [ "$resets" -ne "$want_resets" ]; then fail "$case_name: $resets device resets, expected $want_resets"; fi
  echo "--- $case_name (exit $rc, resets $resets)"
  if [ -f "$results_file" ]; then sed 's/^/    /' "$results_file"; fi
}

# expect_line <case> <extended regex>: results.txt of the last case has a matching line.
expect_line() {
  if ! grep -q -E "$2" "$results_file"; then fail "$1: no line matching '$2' in results.txt"; fi
}
expect_no_line() {
  if grep -q -E "$2" "$results_file"; then fail "$1: unexpected line matching '$2' in results.txt"; fi
}

reset="DEVICE_RESET=echo reset >> \"\$FAKE_STATE/resets.log\"; wc -l < \"\$FAKE_STATE/resets.log\" | tr -d ' ' > \"\$FAKE_STATE/resets\""

run_case pass 0 0 pass_test -- "$reset"
expect_line pass '^passed integration_test/pass_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line pass '^screenshots 1$'

run_case fail 1 0 fail_test -- "$reset"
expect_line fail '^failed integration_test/fail_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'

run_case reported_pass 0 0 pass_test reported_pass_test -- "$reset"
expect_line reported_pass '^passed integration_test/reported_pass_test\.dart \(attempt 1, [0-9]+s; result reported, drive did not exit; killed 2s after the result\)$'
expect_no_line reported_pass 'timeout'
expect_line reported_pass '^  no screenshot saved for integration_test/reported_pass_test\.dart: the driver did not get the result data$'
expect_no_line reported_pass 'no screenshot saved for integration_test/pass_test'

# Result reported, but the attempt timeout comes before the end of the grace period: the result still counts.
run_case reported_at_timeout 0 0 pass_test reported_pass_test -- "$reset" RESULT_GRACE=30
expect_line reported_at_timeout '^passed integration_test/reported_pass_test\.dart \(attempt 1, [0-9]+s; result reported, drive did not exit; killed at the attempt timeout \(4s\)\)$'

run_case reported_fail 1 0 reported_fail_test -- "$reset"
expect_line reported_fail '^failed integration_test/reported_fail_test\.dart \(attempt 1, [0-9]+s; result reported, drive did not exit; killed 2s after the result\)$'

run_case hang_once 0 1 hang_once_test -- "$reset"
expect_line hang_once '^timeout \(no result after 4s\): integration_test/hang_once_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line hang_once '^device reset, retrying integration_test/hang_once_test\.dart \(attempt 2\)$'
expect_line hang_once '^passed integration_test/hang_once_test\.dart \(attempt 2, [0-9]+s\)$'

run_case hang 1 1 hang_test -- "$reset"
expect_line hang '^not retrying integration_test/hang_test\.dart: retries for this kind of hang used up$'

run_case hang_no_reset 1 0 hang_test
expect_line hang_no_reset '^not retrying integration_test/hang_test\.dart: no device reset configured$'

run_case launch_hang 1 1 launch_hang_test -- "$reset" LAUNCH_TIMEOUT=2 LAUNCH_RETRIES=1
expect_line launch_hang '^launch hang \(no VM Service URL 2s after the app launch\): integration_test/launch_hang_test\.dart \(attempt 2, [0-9]+s\)$'
expect_line launch_hang '^not retrying integration_test/launch_hang_test\.dart: retries for this kind of hang used up$'

# The emulator dropped off adb without a result: one retry after a device reset. One sign alone or a reported result
# is a failure.
run_case lost 1 2 lost_once_test lost_test -- "$reset"
expect_line lost '^device lost \(it went away before the tests. result arrived\): integration_test/lost_once_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line lost '^passed integration_test/lost_once_test\.dart \(attempt 2, [0-9]+s\)$'
expect_line lost '^not retrying integration_test/lost_test\.dart: retries for this kind of hang used up$'
run_case not_lost 1 0 crash_test offline_only_test fail_then_lost_test failing_when_lost_test -- "$reset"
expect_line not_lost '^failed integration_test/crash_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'
expect_line not_lost '^failed integration_test/offline_only_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'
expect_line not_lost '^failed integration_test/fail_then_lost_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'
expect_line not_lost '^failed integration_test/failing_when_lost_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'

# The emulator's process ended: the reset finds no device, $DEVICE_START boots it again, the file is retried once.
# Another file's end, a start that fails, one that doesn't fit the budget, and no more starts than $DEVICE_STARTS.
check="DEVICE_CHECK=[ ! -e \"\$FAKE_STATE/dead\" ]"
dead_reset="DEVICE_RESET=echo 'no process'; [ ! -e \"\$FAKE_STATE/dead\" ]"
start="DEVICE_START=echo start >> \"\$FAKE_STATE/starts\"; rm -f \"\$FAKE_STATE/dead\"; echo booted"
evidence="HANG_EVIDENCE=echo seen"
# expect_starts <case> <number>: how often the fake $DEVICE_START ran in the last case.
expect_starts() {
  local starts
  starts="$(grep -c start "$work/$1/state/starts" 2>/dev/null || true)"
  if [ "${starts:-0}" != "$2" ]; then fail "$1: $starts device starts, expected $2"; fi
}
run_case died 0 0 die_once_test pass_test -- "$check" "$dead_reset" "$start" "$evidence"
expect_starts died 1
expect_line died '^device lost \(it went away before the tests. result arrived\): integration_test/die_once_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line died '^device reset failed \(exit 1\), device started again \(booted\), retrying integration_test/die_once_test\.dart \(attempt 2\)$'
expect_line died '^passed integration_test/die_once_test\.dart \(attempt 2, [0-9]+s\)$'
expect_line died '^passed integration_test/pass_test\.dart \(attempt 1, '
if [ "$(cat "$work/died/shots/logs/die_once_test-attempt1.device-evidence.txt" 2>/dev/null)" != seen ]; then
  fail "died: no evidence of the lost device"
fi
# Without adb's or the app's words for it, and after the tests had passed: lost all the same, and never a pass.
run_case died_quietly 0 0 die_passed_once_test die_quietly_once_test -- "$check" "$dead_reset" "$start"
expect_starts died_quietly 2
expect_line died_quietly '^passed integration_test/die_passed_once_test\.dart \(attempt 2, '
expect_line died_quietly '^passed integration_test/die_quietly_once_test\.dart \(attempt 2, '
# A failure stays one and is not retried; the next file gets a device.
run_case died_failed 1 0 die_failed_test pass_test -- "$check" "$dead_reset" "$start"
expect_starts died_failed 1
expect_line died_failed '^failed integration_test/die_failed_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'
expect_line died_failed '^the device did not answer before integration_test/pass_test\.dart: device reset failed \(exit 1\), device started again \(booted\)$'
expect_line died_failed '^passed integration_test/pass_test\.dart \(attempt 1, '
run_case died_between 0 0 ends_then_dies_test pass_test -- "$check" "$dead_reset" "$start" "$evidence"
expect_starts died_between 1
expect_line died_between '^passed integration_test/pass_test\.dart \(attempt 1, '
if [ ! -s "$work/died_between/shots/logs/pass_test-before.device-evidence.txt" ]; then fail "died_between: no evidence"; fi
# It can't be brought back: said once, the files after it are not run, not failed.
run_case gone_for_good 1 0 die_once_test pass_a_test pass_b_test -- "$check" "$dead_reset" "DEVICE_START=exit 3"
expect_line gone_for_good '^device reset failed \(exit 1\); starting it again failed \(exit 3\), not retrying integration_test/die_once_test\.dart$'
expect_line gone_for_good '^not run integration_test/pass_a_test\.dart: the device is gone$'
expect_line gone_for_good '^not run integration_test/pass_b_test\.dart: the device is gone$'
expect_line gone_for_good '^device gone: 2 file\(s\) not run$'
expect_no_line gone_for_good '^(failed|passed) '
if [ "$(grep -c '^::error' "$work/gone_for_good/out.txt")" != 1 ]; then fail "gone_for_good: not exactly one error"; fi
run_case gone_between 1 0 ends_then_dies_test pass_a_test pass_b_test -- "$check" "$dead_reset" "DEVICE_START=exit 3"
expect_line gone_between '^device gone: 2 file\(s\) not run$'
if [ "$(grep -c '^::error' "$work/gone_between/out.txt")" != 1 ]; then fail "gone_between: not exactly one error"; fi
run_case no_time_to_start 1 0 die_once_test pass_test -- "$check" "$dead_reset" "$start" TIME_BUDGET=400 START_TIMEOUT=600
expect_starts no_time_to_start 0
expect_line no_time_to_start 'starting it again would not fit into the time budget \([0-9]+s of 400s used\), not retrying integration_test/die_once_test\.dart$'
expect_line no_time_to_start '^device gone: 1 file\(s\) not run$'
run_case dies_again 1 0 die_test die_once_test pass_test -- "$check" "$dead_reset" "$start"
expect_starts dies_again 2
expect_line dies_again '^not retrying integration_test/die_test\.dart: retries for this kind of hang used up$'
expect_line dies_again 'already started again 2 times$'
expect_line dies_again '^not run integration_test/pass_test\.dart: the device is gone$'

run_case shard_2of3 0 0 pass_a_test pass_b_test pass_c_test pass_d_test pass_e_test -- SHARD=2/3
expect_line shard_2of3 '^shard 2/3: 2 of 5 files$'
expect_line shard_2of3 '^passed integration_test/pass_b_test\.dart '
expect_line shard_2of3 '^passed integration_test/pass_e_test\.dart '
expect_no_line shard_2of3 'pass_(a|c|d)_test'

run_case shard_1of1 0 0 pass_a_test pass_b_test -- SHARD=1/1
expect_line shard_1of1 '^shard 1/1: 2 of 2 files$'
expect_line shard_1of1 '^passed integration_test/pass_a_test\.dart '
expect_line shard_1of1 '^passed integration_test/pass_b_test\.dart '

run_case shard_invalid 2 0 pass_a_test -- SHARD=3/2

# Without a prebuilt app each file builds itself: on Android with the device tests' flavour (plan build-flavours),
# on iOS (FLAVOR unset) without one.
run_case flavor 0 0 pass_test -- FLAVOR=play
case "$(cat "$work/flavor/state/pass_test.args" 2>/dev/null || true)" in
  "drive -v --flavor play --driver="*"--target=integration_test/pass_test.dart "*) ;;
  *) fail "flavor: flutter drive got '$(cat "$work/flavor/state/pass_test.args" 2>/dev/null)'" ;;
esac
run_case no_flavor 0 0 pass_test
case "$(cat "$work/no_flavor/state/pass_test.args" 2>/dev/null || true)" in
  *--flavor*) fail "no_flavor: flutter drive got a flavour" ;;
esac

# Build once: every file on the prebuilt app, picked through KRITZEL_TEST_FILE; failures and retries as before.
prebuilt="APP_BINARY=app-play-debug.apk"
run_case prebuilt 1 1 fail_test hang_once_test pass_test -- "$reset" "$prebuilt"
if [ "$(head -n 1 "$results_file")" != "app built once: app-play-debug.apk" ]; then
  fail "prebuilt: first line of results.txt is '$(head -n 1 "$results_file")'"
fi
expect_line prebuilt '^passed integration_test/pass_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line prebuilt '^failed integration_test/fail_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'
expect_line prebuilt '^device reset, retrying integration_test/hang_once_test\.dart \(attempt 2\)$'
expect_line prebuilt '^passed integration_test/hang_once_test\.dart \(attempt 2, [0-9]+s\)$'
expect_no_line prebuilt 'rebuilt'
args="$(cat "$work/prebuilt/state/pass_test.args" 2>/dev/null || true)"
case "$args" in
  *"--use-application-binary=app-play-debug.apk "*"--target=integration_test/suite_entry.dart "*) ;;
  *) fail "prebuilt: flutter drive got '$args'" ;;
esac

run_case prebuilt_selection 1 1 no_answer_once_test select_error_test -- "$reset" "$prebuilt"
expect_line prebuilt_selection '^no selection \(the app did not answer the driver.s test file selection\): integration_test/no_answer_once_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line prebuilt_selection '^passed integration_test/no_answer_once_test\.dart \(attempt 2, [0-9]+s\)$'
expect_line prebuilt_selection '^failed integration_test/select_error_test\.dart \(attempt 1, exit 1, [0-9]+s\)$'

run_case prebuilt_launch_hang 1 1 launch_hang_test -- "$reset" "$prebuilt" LAUNCH_TIMEOUT=2 LAUNCH_RETRIES=1
expect_line prebuilt_launch_hang '^not retrying integration_test/launch_hang_test\.dart: retries for this kind of hang used up$'

run_case prebuilt_rebuild 0 0 rebuild_test -- "$prebuilt"
expect_line prebuilt_rebuild '^  app rebuilt despite APP_BINARY: integration_test/rebuild_test\.dart \(attempt 1\)$'
expect_line prebuilt_rebuild '^passed integration_test/rebuild_test\.dart '

run_case prebuilt_restart 1 3 restart_once_test restart_test -- "$reset" "$prebuilt"
expect_line prebuilt_restart '^app restart \(the app restarted after the test file was selected\): integration_test/restart_once_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line prebuilt_restart '^passed integration_test/restart_once_test\.dart \(attempt 2, [0-9]+s\)$'
expect_line prebuilt_restart '^device reset, retrying integration_test/restart_test\.dart \(attempt 3\)$'
expect_line prebuilt_restart '^not retrying integration_test/restart_test\.dart: retries for this kind of hang used up$'

# An app that went away: before its tests' first line (the device's log still shows the file before), after them (the
# result is in the drive log on Android, in the evidence on iOS), or after a failure. Its own "All tests passed!" never
# makes the file a pass, and a failure is not retried.
passed_report='Df Runner[71139:2d0c1] (Flutter) flutter: 03:10 +3: All tests passed!'
now="\$(date '+%Y-%m-%d %H:%M:%S').412"
run_case gone 1 2 gone_test pass_test -- "$reset" "$prebuilt" \
  "HANG_EVIDENCE=echo '2027-01-01 09:48:57.412 $passed_report'; echo '2027-01-01 09:48:58.001 Df launchd[1:2] exited'"
expect_line gone '^app gone \(the app closed its connection before its tests ended\): integration_test/gone_test\.dart \(attempt 3, [0-9]+s\)$'
expect_line gone '^not retrying integration_test/gone_test\.dart: retries for this kind of hang used up$'
run_case answer_lost 1 1 lost_answer_test pass_test -- "$reset" "$prebuilt" "HANG_EVIDENCE=echo \"$now $passed_report\""
expect_line answer_lost '^answer lost \(the app closed its connection after its tests had ended: 03:10 \+3: All tests passed!\): integration_test/lost_answer_test\.dart \(attempt 1, [0-9]+s\)$'
expect_line answer_lost '^device reset, retrying integration_test/lost_answer_test\.dart \(attempt 2\)$'
expect_line answer_lost '^not retrying integration_test/lost_answer_test\.dart: retries for this kind of hang used up$'
run_case failure_lost 1 0 lost_failure_test pass_test -- "$reset" "$prebuilt"
expect_line failure_lost '^failed integration_test/lost_failure_test\.dart \(attempt 1, [0-9]+s; a test had failed when the app closed its connection: 03:10 \+2 -1: Some tests failed\.\)$'

# The evidence of a restarted or crashed app and of a launch hang lies beside the attempt's log.
run_case evidence 1 1 restart_once_test launch_hang_test pass_test -- "$reset" "$prebuilt" LAUNCH_TIMEOUT=2 LAUNCH_RETRIES=0 "HANG_EVIDENCE=echo seen"
for file in restart_once_test-attempt1.log.crash-evidence.txt launch_hang_test-attempt1.log.hang-evidence.txt; do
  if [ "$(cat "$work/evidence/shots/logs/$file" 2>/dev/null)" != seen ]; then fail "evidence: no $file"; fi
done
if [ "$(ls "$work"/evidence/shots/logs/*evidence.txt | wc -l | tr -d ' ')" != 2 ]; then fail "evidence: not exactly two files"; fi

# The settle command runs once, before the first file; its last line goes to results.txt.
settle="DEVICE_SETTLE=echo settling; echo settle >> \"\$FAKE_STATE/settles\"; ls \"\$FAKE_STATE\" | grep -c calls | sed 's/^/files run before: /'"
run_case settle 0 0 pass_a_test pass_b_test -- "$settle"
expect_line settle '^device settle \(exit 0, [0-9]+s\): files run before: 0$'
if [ "$(wc -l < "$work/settle/state/settles" | tr -d ' ')" != 1 ]; then fail "settle: not run exactly once"; fi
run_case settle_fails 0 0 pass_test -- "DEVICE_SETTLE=echo no adb; exit 3"
expect_line settle_fails '^device settle \(exit 3, [0-9]+s\): no adb$'
expect_line settle_fails '^passed integration_test/pass_test\.dart'

# A capture marker runs the hook once with the capture's file; without a hook nothing is captured.
run_case capture 0 0 capture_test pass_test -- "CAPTURE_HOOK=printf cap > \"\$1\"; echo hooked >> \"\$FAKE_STATE/captures\""
if [ "$(cat "$work/capture/shots/captures/capture-stage-night.png" 2>/dev/null)" != cap ]; then fail "capture: no capture file"; fi
if [ "$(wc -l < "$work/capture/state/captures" 2>/dev/null | tr -d ' ')" != 1 ]; then fail "capture: hook not run exactly once"; fi
expect_line capture '^passed integration_test/capture_test\.dart'
expect_line capture '^screenshots 2$'
run_case capture_off 0 0 capture_test
if [ -e "$work/capture_off/shots/captures/capture-stage-night.png" ]; then fail "capture_off: captured without a hook"; fi

run_case prebuilt_missing 2 0 pass_test -- "$reset" APP_BINARY=missing.apk
if [ -e "$work/prebuilt_missing/state/pass_test.calls" ]; then fail "prebuilt_missing: flutter drive ran"; fi

run_case prebuilt_no_entry 2 0 pass_test -- "$reset" "$prebuilt" TEST_ENTRY=integration_test/missing.dart
if [ -e "$work/prebuilt_no_entry/state/pass_test.calls" ]; then fail "prebuilt_no_entry: flutter drive ran"; fi

# The entry generator: every *_test.dart (sorted), nothing else; no test file → exit 1.
gen="$work/generator"
mkdir -p "$gen/integration_test/support"
: > "$gen/integration_test/b_test.dart"
: > "$gen/integration_test/a_test.dart"
: > "$gen/integration_test/helper.dart"
: > "$gen/integration_test/support/typing.dart"
gen_rc=0
(cd "$gen" && "$BASH" "$generator") > "$gen/out.txt" 2>&1 || gen_rc=$?
entry="$gen/integration_test/suite_entry.dart"
if [ "$gen_rc" -ne 0 ]; then fail "generator: exit $gen_rc"; fi
expected_entry="$(cat <<'DART'
// SPDX-License-Identifier: AGPL-3.0-or-later
// Generated by .github/scripts/write_test_entry.sh; do not edit.

import 'support/suite_selection.dart';

import 'a_test.dart' as a_test;
import 'b_test.dart' as b_test;

void main() => runSelectedTestFile(const {
      'a_test': a_test.main,
      'b_test': b_test.main,
    });
DART
)"
if [ "$(cat "$entry" 2>/dev/null)" != "$expected_entry" ]; then
  fail "generator: unexpected entry:"
  cat "$entry" 2>/dev/null || true
fi
echo "--- generator (exit $gen_rc): $(cat "$gen/out.txt")"
rm -f "$gen"/integration_test/*_test.dart "$entry"
gen_rc=0
(cd "$gen" && "$BASH" "$generator") > "$gen/out.txt" 2>&1 || gen_rc=$?
if [ "$gen_rc" -ne 1 ]; then fail "generator without test files: exit $gen_rc, expected 1"; fi
if [ -e "$entry" ]; then fail "generator without test files: wrote $entry"; fi

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed; runner output in the cases' out.txt:"
  for out in "$work"/*/out.txt; do
    echo "===== $out"
    tail -n 30 "$out"
  done
  exit 1
fi
echo "run_integration_tests.sh self-test passed"
