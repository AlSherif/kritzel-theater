#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Waits until a cold-booted Android emulator has calmed down before the integration tests start ($DEVICE_SETTLE of
# run_integration_tests.sh, platform.yml): for minutes after "boot completed" the system keeps starting and
# compiling its own apps, and a test file that runs then is several times slower. cut_out_model_test failed twice
# when it started about two minutes after the boot: the first photo's model cut ran past the app's 30 s limit
# (CutAssistRules.modelTimeout) and the review fell back to the box cut (plan ask-the-ai-again). Polls the 1-minute
# load average every 5 s until it is below $SETTLE_LOAD (default 2.0), for at most $SETTLE_MAX seconds (default
# 240); then the tests start anyway. Prints one line: how long it waited and the load. Always exits 0.
# Usage: android_settle.sh <serial>
set -uo pipefail
serial="$1"
limit="${SETTLE_LOAD:-2.0}"
max="${SETTLE_MAX:-240}"
start=$SECONDS
load=""
while :; do
  load="$(adb -s "$serial" shell cat /proc/loadavg 2>/dev/null | awk '{print $1}')"
  if [ -n "$load" ] && awk -v l="$load" -v m="$limit" 'BEGIN { exit !(l < m) }'; then
    echo "settled after $((SECONDS - start))s (1-minute load $load, below $limit)"
    exit 0
  fi
  if [ $((SECONDS - start)) -ge "$max" ]; then
    echo "not settled after ${max}s (1-minute load ${load:-unknown}, limit $limit); the tests start anyway"
    exit 0
  fi
  sleep 5
done
