#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test of platform_result.sh (CI job `static-checks`): when the required check `platform` passes and when it fails.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
failures=0
# check <pass|fail> <changes> <code> <device> <release> <event> <ios-test> <android-test> <ios-build> <android-build> \
#   <android-release>
check() {
  local expected="$1" got line
  shift
  if line="$("$here/platform_result.sh" "$@")"; then got=pass; else got=fail; fi
  if [ "$got" = "$expected" ]; then
    echo "ok   $expected  <- $*: $line"
  else
    echo "FAIL expected $expected, got $got  <- $*: $line"
    failures=$((failures + 1))
  fi
}
S=success K=skipped F=failure C=cancelled
# Docs only: everything skipped.
check pass $S false false false pull_request $K $K $K $K $K
check fail $S false false false pull_request $K $K $K $S $K
# Code, no emulator tests due (a lib/-only pull request, a push to main): the build ran, the emulator tests skipped.
check pass $S true false false pull_request $K $K $K $S $K
check pass $S true false false push $K $K $K $S $K
check fail $S true false false pull_request $K $K $K $F $K
check fail $S true false false pull_request $K $S $K $S $K
# Code, emulator tests due (device paths, the label, workflow_dispatch): both ran and passed.
check pass $S true true true pull_request $K $S $K $S $S
check pass $S true true true workflow_dispatch $K $S $K $S $S
check fail $S true true true pull_request $K $F $K $S $S
check fail $S true true true pull_request $K $C $K $S $S
check fail $S true true true pull_request $K $K $K $S $S
# Nightly: everything, iOS included.
check pass $S true true true schedule $S $S $S $S $S
check fail $S true true true schedule $F $S $S $S $S
check fail $S true true true schedule $K $S $K $S $S
# iOS outside the nightly run is a mix.
check fail $S true true true pull_request $S $S $S $S $S
# The release build: due alone (scripts/check_release_bundle.py), due but failed, cancelled or missing, not due but run.
check pass $S true false true pull_request $K $K $K $S $S
check pass $S true true false pull_request $K $S $K $S $K
check fail $S true true true pull_request $K $S $K $S $F
check fail $S true true true pull_request $K $S $K $S $C
check fail $S true true true pull_request $K $S $K $S $K
check fail $S true true true schedule $S $S $S $S $F
check fail $S true false false pull_request $K $K $K $S $S
check fail $S false false false pull_request $K $K $K $K $S
# The changes job itself failed.
check fail $F '' '' '' pull_request $K $K $K $K $K
if [ "$failures" -gt 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "all cases passed"
