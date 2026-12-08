#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Waits until a booted iOS simulator's log system answers, then lets it settle (plan theater-hardening, T3
# experiment 2: the launch hang ends with "The log reader failed unexpectedly", so `flutter drive` never reads the
# VM Service URL from the simulator log; a log system still starting up after boot is the suspect).
# Usage: ios_settle.sh <simulator-udid> [settle-seconds, default 20]
set -uo pipefail
udid="$1"
settle="${2:-20}"
start=$SECONDS
answered=yes
until perl -e 'alarm 20; exec @ARGV' xcrun simctl spawn "$udid" log show --last 30s --style compact > /dev/null 2>&1; do
  if [ $((SECONDS - start)) -ge 120 ]; then
    echo "::warning::simulator log system not answering after 120s; going on"
    answered=no
    break
  fi
  sleep 3
done
if [ "$answered" = yes ]; then
  echo "simulator log system answered after $((SECONDS - start))s; settling ${settle}s"
else
  echo "simulator log system did not answer; settling ${settle}s anyway"
fi
sleep "$settle"
