#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# The one required check `checks` (ci.yml, job `checks`): passes only when every job it sums up succeeded
# (key-service, static-checks and the unit-tests shards; a matrix job's result is a failure when any shard failed).
# A failure, cancellation or skip of any of them fails it (a skipped job would otherwise count as passed). Prints one
# line for the job summary.
# Usage: checks_result.sh <name>=<result> ...
set -euo pipefail
if [ "$#" -eq 0 ]; then
  echo "failed: no job results given"
  exit 1
fi
failed=""
for pair in "$@"; do
  name="${pair%%=*}" result="${pair#*=}"
  if [ "$name" = "$pair" ] || [ -z "$name" ]; then
    echo "failed: '$pair' is not <name>=<result>"
    exit 1
  fi
  [ "$result" = success ] || failed="$failed $name=${result:-none}"
done
if [ -n "$failed" ]; then
  echo "failed:$failed (all: $*)"
  exit 1
fi
echo "passed: $*"
