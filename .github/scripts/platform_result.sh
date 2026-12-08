#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# The aggregate check `platform` (platform.yml, job `platform-result`): passes when the `changes` job succeeded
# and either every platform job succeeded (code changed) or every one was skipped (docs-only); fails on any
# failure, cancellation or mix. Prints one line for the job summary.
# Usage: platform_result.sh <changes-result> <code: true|false> <platform job result>...
set -euo pipefail
changes="$1" code="$2"
shift 2
if [ "$changes" != success ]; then
  echo "failed: the changes job ended with '$changes'"
  exit 1
fi
want=success line="tests ran"
if [ "$code" = false ]; then want=skipped line="skipped: docs-only"; fi
for result in "$@"; do
  if [ "$result" != "$want" ]; then
    echo "failed: a platform job ended with '$result' (expected '$want'; results: $*)"
    exit 1
  fi
done
echo "$line"
