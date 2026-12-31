#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Evidence for an iOS launch hang (run_integration_tests.sh runs it via $HANG_EVIDENCE before killing the
# attempt) or an app that closed its connection (after the attempt): the app's process state on the host and in the
# simulator, a short stack sample of it, its newest crash report, and the simulator log of the last 3 minutes for the
# app and Flutter. Never fails.
# Usage: ios_hang_evidence.sh <simulator-udid>
udid="$1"
section() { printf '\n===== %s\n' "$1"; }
section "date"; date -u
section "host processes of the app (simulator apps run as host processes)"
ps -A -o pid,ppid,stat,etime,time,command | awk 'NR == 1 || /Runner\.app\/Runner/ && !/awk/'
section "launchd jobs in the simulator (UIKitApplication = running apps)"
xcrun simctl spawn "$udid" launchctl list 2>&1 | grep -i -E 'UIKitApplication|runner|flutter' || echo "(none)"
for pid in $(pgrep -f 'Runner\.app/Runner' || true); do
  section "TCP ports pid $pid listens on (the Dart VM service, if it is up)"
  lsof -nP -a -p "$pid" -iTCP -sTCP:LISTEN 2>&1 || echo "(none)"
  section "sample of pid $pid (2 s)"
  sample "$pid" 2 -mayDie 2>&1 | head -n 120 || true
done
section "crash reports of the app in the last 10 min (newest first; the start of the newest)"
reports="$(find "$HOME/Library/Logs/DiagnosticReports" -name 'Runner-*.ips' -mmin -10 -exec ls -t {} + 2>/dev/null || true)"
echo "${reports:-(none)}"
if [ -n "$reports" ]; then head -c 20000 "$(printf '%s\n' "$reports" | head -n 1)"; echo; fi
section "flutter tool and log reader processes on the host"
ps -A -o pid,ppid,stat,etime,command | awk 'NR == 1 || (/simctl spawn .* log stream|flutter_tools|idevicesyslog/ && !/awk/)'
section "simulator log, last 3 min: process Runner, or messages about Flutter / the VM service / debugserver"
xcrun simctl spawn "$udid" log show --last 3m --style compact --info --debug \
  --predicate 'process == "Runner" OR eventMessage CONTAINS[c] "flutter" OR eventMessage CONTAINS[c] "Dart VM" OR eventMessage CONTAINS[c] "observatory" OR eventMessage CONTAINS[c] "debugserver"' \
  2>&1 | tail -n 400 || true
exit 0
