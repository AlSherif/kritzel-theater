#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test for android_emulator.sh: runs its commands against a fake `adb` and a fake `emulator` (a sleeping process
# named like the real one, on a port no real emulator uses).
# Runs under macOS bash 3.2 and Linux bash 5 (the `static-checks` job in ci.yml).
# Usage: .github/scripts/test_android_emulator.sh (from anywhere)
set -euo pipefail
script="$(cd "$(dirname "$0")" && pwd)/android_emulator.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/emulator-selftest.XXXXXX")"
serial=emulator-5999
processes() { ps -A -ww -o pid=,args= | awk -v dir="$work" 'index($2, dir "/qemu-system-fake") == 1 { print $1 }'; }
cleanup() {
  # shellcheck disable=SC2046 # one argument per process
  kill -KILL $(processes) 2>/dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT
mkdir -p "$work/bin"

# The device answers while $FAKE/answers exists.
cat > "$work/bin/adb" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >> "$FAKE/adb.calls"
case "$*" in
  *-server* | devices) exit 0 ;;
  *) [ -e "$FAKE/answers" ] || { echo "adb: device offline" >&2; exit 1; } ;;
esac
case "$*" in
  *"getprop sys.boot_completed") printf '1\r\n' ;;
  *"cat /proc/loadavg") echo "0.50 0.40 0.30 1/100 1" ;;
esac
FAKE
# Boots at once, or ends at once with $FAKE/ends_with.
cat > "$work/bin/emulator" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >> "$FAKE/emulator.calls"
echo "INFO | fake emulator"
if [ -e "$FAKE/ends_with" ]; then exit "$(cat "$FAKE/ends_with")"; fi
: > "$FAKE/answers"
exec -a "$FAKE/qemu-system-fake" perl -e 'sleep 300' -- "$@"
FAKE
chmod +x "$work/bin/adb" "$work/bin/emulator"
export FAKE="$work" PATH="$work/bin:$PATH" EMULATOR_BINARY="$work/bin/emulator" EMULATOR_LOG="$work/logs/emulator.log" \
  EMULATOR_OPTIONS="-no-window -camera-back none" EMULATOR_AVD=test EMULATOR_ANSWER=3 EMULATOR_BOOT=6

failures=0
fail() {
  echo "FAIL: $*"
  failures=$((failures + 1))
}
# run <expected exit> <command>: its output is in $out.
run() {
  local rc=0
  out="$("$BASH" "$script" "$2" "$serial" 2>&1)" || rc=$?
  echo "--- $2 (exit $rc): $(echo "$out" | tail -n 1)"
  if [ "$rc" -ne "$1" ]; then fail "$2: exit $rc, expected $1: $out"; fi
}
expect() { if ! echo "$out" | grep -q -E "$1"; then fail "no line matching '$1' in: $out"; fi; }

# Nothing runs: no answer, and the reset says so at once instead of waiting for a device.
run 1 check
run 1 reset
expect "^the emulator's process has ended$"

# It starts with the action's options, answers and has settled; the hook's end doesn't end it.
run 0 start
# The clock may tick over while it settles.
expect '^emulator started again after [0-9]+s, settled after [01]s'
if [ "$(cat "$work/emulator.calls")" != "-port 5999 -avd test -no-window -camera-back none" ]; then
  fail "start: the emulator got '$(cat "$work/emulator.calls")'"
fi
if [ "$(grep -c 'settings put global .*_scale 0.0' "$work/adb.calls")" != 3 ]; then fail "start: animations not off"; fi
if ! grep -q 'uninstall app.kritzeltheater' "$work/adb.calls"; then fail "start: the old app and its data kept"; fi
run 0 check
first="$(processes)"
if [ "$(echo "$first" | grep -c .)" != 1 ]; then fail "start: not exactly one process: $first"; fi
: > "$work/adb.calls"
run 0 reset
if ! grep -q 'uninstall app.kritzeltheater' "$work/adb.calls"; then fail "reset: app not removed"; fi

# The process lives but doesn't answer: the reset gives up, and a start replaces it.
rm "$work/answers"
run 1 reset
expect '^no answer from the device within 3s$'
run 0 evidence
expect '^lives: '
run 0 start
if [ -z "$(processes)" ] || [ "$(processes)" = "$first" ]; then fail "start: the old emulator was not replaced"; fi

# It crashes: the start fails without waiting for a boot, and the evidence says how it ended.
echo 139 > "$work/ends_with"
rm "$work/answers"
run 1 start
expect "^the emulator's process has ended$"
run 0 evidence
expect '^has ended$'
expect '^emulator ended, exit status 139$'
expect '^INFO \| fake emulator$'

# The memory log needs Linux' /proc.
if [ -r /proc/meminfo ]; then
  "$BASH" "$script" memory "$serial" > "$work/memory.txt" 2>&1 &
  watcher=$!
  sleep 2
  kill "$watcher"
  out="$(cat "$work/memory.txt")"
  echo "--- memory: $out"
  expect '^[0-9:]{8} available [0-9]+ of [1-9][0-9]* MB, swap used [0-9]+ of [0-9]+ MB; emulator [0-9]+, java [0-9]+, dart [0-9]+, other [1-9][0-9]* MB'
fi

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed"
  exit 1
fi
echo "android_emulator.sh self-test passed"
