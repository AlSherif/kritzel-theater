#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test for run_integration_tests.sh (plan ci-hardening, T2): runs the runner against a fake `flutter` on PATH
# that, per target file name, passes, fails, hangs after printing a result line, hangs without output (always or
# only on the first attempt) or hangs before the VM Service URL; checks the runner's exit status, results.txt and
# how often the fake $DEVICE_RESET ran; and the $SHARD selection. Short timeouts, about half a minute in all.
# Runs under macOS bash 3.2 and Linux bash 5 (the `checks` job in ci.yml).
# Usage: .github/scripts/test_run_integration_tests.sh (from anywhere)
set -euo pipefail
runner="$(cd "$(dirname "$0")" && pwd)/run_integration_tests.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/runner-selftest.XXXXXX")"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/bin"
cat > "$work/bin/flutter" <<'FAKE'
#!/usr/bin/env bash
# Fake `flutter drive`: the behaviour comes from the target file's name.
set -u
target=""
for arg in "$@"; do
  case "$arg" in --target=*) target="${arg#--target=}" ;; esac
done
name="$(basename "$target" .dart)"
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
    unset DEVICE_RESET LAUNCH_TIMEOUT SHARD TIME_BUDGET HANG_EVIDENCE LOG_DIR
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

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed; runner output in the cases' out.txt:"
  for out in "$work"/*/out.txt; do
    echo "===== $out"
    tail -n 30 "$out"
  done
  exit 1
fi
echo "run_integration_tests.sh self-test passed"
