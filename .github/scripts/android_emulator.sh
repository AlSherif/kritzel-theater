#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# The Android emulator of the device tests (platform.yml): is it there, reset it, start it again, stop it, and what is
# known about a lost one. The hooks of run_integration_tests.sh and the jobs' last line call it.
# An emulator whose process ends in the middle of a shard (Platform runs 53135091901 and 53136844908, both in
# sample_stories_test; 53051622215, scan_test) never comes back through adb, so "start" boots the same AVD again with
# the same options. One that answers "killing emulator, bye bye" and lives on (53235686044) holds up the job until its
# time limit, so "stop" makes sure that it is gone.
# Usage: android_emulator.sh <command> <serial>, the serial as emulator-<port>
#   check     exit 0 if the device answers and has booted (at most 20 s)
#   reset     restart adb, wait until the device answers (at most $EMULATOR_ANSWER s, default 120), stop and remove the
#             app; exit 1 at once if the emulator's process has ended
#   start     end what is left of the emulator, boot the AVD $EMULATOR_AVD (default test) with $EMULATOR_OPTIONS as
#             the emulator-runner action did, without animations, wait for the boot (at most $EMULATOR_BOOT s, default
#             240; not longer than its process lives), remove the app, and wait until the device has calmed down
#             (android_settle.sh)
#   stop      end the emulator after a green run: ask it to quit, then, if its process is still there after
#             $EMULATOR_QUIT s (default 30), TERM, then KILL; prints one line on what was needed and always exits 0
#   evidence  print the state of the process, the host's memory, the kernel's out-of-memory and crash lines, the
#             emulator's crash data and the end of its output; never fails
#   memory    print one line on the host's memory every 10 s until stopped (Linux)
# The emulator's output and its exit status go to $EMULATOR_LOG (default build/emulator.log), the `memory` lines to
# $EMULATOR_MEMORY_LOG (platform.yml), whose end `evidence` shows.
# Self-test: .github/scripts/test_android_emulator.sh (fake `adb` and `emulator`, runs in the `static-checks` job).
# Runs under macOS bash 3.2 and Linux bash 5.
set -uo pipefail
command="${1:?usage: android_emulator.sh check|reset|start|stop|evidence|memory <serial>}"
serial="${2:?usage: android_emulator.sh $command <serial>}"
port="${serial#emulator-}"
log="${EMULATOR_LOG:-build/emulator.log}"
app=app.kritzeltheater.kritzel_theater
emulator="${EMULATOR_BINARY:-${ANDROID_HOME:-}/emulator/emulator}"

# bounded <seconds> <command…>: ends the command after that time (macOS has no `timeout` everywhere).
bounded() { perl -e 'alarm shift; exec @ARGV or die "exec $ARGV[0]: $!"' "$@"; }
device() { bounded 20 adb -s "$serial" "$@"; }
booted() { [ "$(device shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; }
# The emulator's processes of this port: its launcher becomes qemu-system-….
emulator_pids() {
  ps -A -ww -o pid=,args= | awk -v port="$port" '$2 ~ /(qemu-system-[^\/]*|\/emulator)$/ && index($0 " ", " -port " port " ") { print $1 }'
}
# gone_within <seconds>: until this port's emulator has no process any more; fails after that time.
gone_within() {
  local until=$((SECONDS + $1))
  while [ -n "$(emulator_pids)" ]; do
    if [ "$SECONDS" -ge "$until" ]; then return 1; fi
    sleep 1
  done
}
# Ends this port's emulator by TERM, then KILL (10 s each); $signal is the last one sent. Fails if it outlives both.
end_process() {
  for signal in TERM KILL; do
    # shellcheck disable=SC2046 # one argument per process
    kill "-$signal" $(emulator_pids) 2>/dev/null || true
    if gone_within 10; then return 0; fi
  done
  return 1
}
# wait_booted <seconds>: until the device has booted; fails after that time, or once the emulator's process has ended.
wait_booted() {
  local until=$((SECONDS + $1))
  while ! booted; do
    if [ -z "$(emulator_pids)" ]; then echo "the emulator's process has ended"; return 1; fi
    if [ "$SECONDS" -ge "$until" ]; then echo "no answer from the device within $1s"; return 1; fi
    sleep 2
  done
}
restart_adb() {
  bounded 30 adb kill-server || true
  bounded 30 adb start-server
}
# Every file starts on a fresh install, but `flutter drive` keeps the data of an app that is still there.
remove_app() {
  device shell am force-stop "$app" || true
  device uninstall "$app" || true
}
section() { printf '\n===== %s\n' "$1"; }

case "$command" in
  check) booted ;;

  reset)
    if [ -z "$(emulator_pids)" ]; then echo "the emulator's process has ended"; exit 1; fi
    restart_adb || exit 1
    wait_booted "${EMULATOR_ANSWER:-120}" || exit 1
    remove_app
    ;;

  start)
    pids="$(emulator_pids | paste -s -d ' ' -)"
    if [ -n "$pids" ]; then
      echo "ending the old emulator: $pids"
      if end_process; then echo "it ended with $signal"; else echo "it is still there after $signal"; fi
    fi
    restart_adb || exit 1
    mkdir -p "$(dirname "$log")"
    echo "=== $(date -u '+%Y-%m-%dT%H:%M:%SZ') the emulator is started again" >> "$log"
    # In a session of its own: a hook that runs out of time takes its process group with it, not the device.
    # shellcheck disable=SC2016,SC2086 # $? belongs to the inner shell; the options are separate words
    perl -MPOSIX -e 'exit 0 if fork; POSIX::setsid(); exec @ARGV or die "exec $ARGV[0]: $!"' \
      sh -c '"$@"; echo "emulator ended, exit status $?"' sh \
      "$emulator" -port "$port" -avd "${EMULATOR_AVD:-test}" ${EMULATOR_OPTIONS:-} >> "$log" 2>&1 < /dev/null
    sleep 2 # until the launcher has become the process `emulator_pids` knows
    wait_booted "${EMULATOR_BOOT:-240}" || exit 1
    device shell input keyevent 82 || true
    for scale in window_animation_scale transition_animation_scale animator_duration_scale; do
      device shell settings put global "$scale" 0.0 || exit 1
    done
    remove_app # the AVD keeps its data, so also what the lost attempt left
    echo "emulator started again after ${SECONDS}s, $("$(dirname "$0")/android_settle.sh" "$serial")"
    ;;

  stop)
    pids="$(emulator_pids | paste -s -d ' ' -)"
    quit="${EMULATOR_QUIT:-30}"
    if [ -z "$pids" ]; then
      echo "the emulator was already gone"
      exit 0
    fi
    device emu kill > /dev/null 2>&1 || true
    if gone_within "$quit"; then
      echo "the emulator quit by itself after ${SECONDS}s"
    elif end_process; then
      echo "the emulator didn't quit within ${quit}s and was ended with $signal after ${SECONDS}s: $pids"
    else
      echo "the emulator is still there after $signal (${SECONDS}s): $pids"
    fi
    exit 0
    ;;

  evidence)
    section "$(date -u '+%Y-%m-%dT%H:%M:%SZ') the emulator's process (port $port)"
    pids="$(emulator_pids | tr '\n' ' ')"
    if [ -n "$pids" ]; then echo "lives: $pids"; else echo "has ended"; fi
    grep -a 'emulator ended, exit status' "$log" 2>/dev/null | tail -n 1
    section "adb devices"
    bounded 20 adb devices 2>&1
    section "memory of the host now, and its biggest processes (pid, RSS in kB, age, command)"
    free -m 2>/dev/null || true
    cat /proc/pressure/memory 2>/dev/null || true
    ps -A -ww -o pid=,rss=,etime=,args= | sort -k 2 -n -r | head -n 12 | cut -c 1-200
    section "memory of the host before (the last 5 min)"
    tail -n 30 "${EMULATOR_MEMORY_LOG:-/dev/null}" 2>/dev/null
    section "the kernel's out-of-memory and crash lines"
    { sudo -n dmesg -T 2>/dev/null || dmesg 2>/dev/null; } |
      grep -a -i -E 'out of memory|oom|killed process|segfault|general protection|traps:|qemu' | tail -n 30
    section "the emulator's crash data"
    find "/tmp/android-${USER:-$(id -un)}" -name '*.dmp' -exec ls -l {} + 2>/dev/null || true
    ls -l /var/crash /var/lib/systemd/coredump 2>/dev/null | tail -n 20
    section "the end of the emulator's output ($log)"
    tail -n 60 "$log" 2>/dev/null
    if [ -n "$pids" ]; then
      section "crashes of apps on the device"
      device logcat -b crash -d -v year 2>&1 | tail -n 80
    fi
    exit 0
    ;;

  memory)
    while :; do
      awk -v now="$(date -u '+%H:%M:%S')" '/^(MemTotal|MemAvailable|SwapTotal|SwapFree):/ { m[$1] = int($2 / 1024) }
        END { printf "%s available %d of %d MB, swap used %d of %d MB", now, m["MemAvailable:"], m["MemTotal:"],
          m["SwapTotal:"] - m["SwapFree:"], m["SwapTotal:"] }' /proc/meminfo
      ps -A -ww -o rss=,args= | awk '{ kind = ($2 ~ /qemu-system/) ? "emulator" : ($2 ~ /java$/) ? "java" :
          ($2 ~ /(dart|dartvm|dartaotruntime|flutter_tester)$/) ? "dart" : "other"; sum[kind] += $1 / 1024 }
        END { printf "; emulator %d, java %d, dart %d, other %d MB", sum["emulator"], sum["java"], sum["dart"], sum["other"] }'
      sed -n 's/^some avg10=\([0-9.]*\).*/; waiting for memory \1 %/p' /proc/pressure/memory 2>/dev/null | tr -d '\n'
      echo
      sleep "${EMULATOR_MEMORY_POLL:-10}"
    done
    ;;

  *)
    echo "android_emulator.sh: unknown command '$command'" >&2
    exit 2
    ;;
esac
