#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test of platform_result.sh (CI job `static-checks`): when the required check `platform` passes and when it fails.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
failures=0
# check <pass|fail> <changes> <code> <device> <event> <ios-test> <android-test> <ios-build> <android-build>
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
check pass $S false false pull_request $K $K $K $K
check fail $S false false pull_request $K $K $K $S
# Code, no emulator tests due (a lib/-only pull request, a push to main): the build ran, the emulator tests skipped.
check pass $S true false pull_request $K $K $K $S
check pass $S true false push $K $K $K $S
check fail $S true false pull_request $K $K $K $F
check fail $S true false pull_request $K $S $K $S
# Code, emulator tests due (device paths, the label, workflow_dispatch): both ran and passed.
check pass $S true true pull_request $K $S $K $S
check pass $S true true workflow_dispatch $K $S $K $S
check fail $S true true pull_request $K $F $K $S
check fail $S true true pull_request $K $C $K $S
check fail $S true true pull_request $K $K $K $S
# Nightly: everything, iOS included.
check pass $S true true schedule $S $S $S $S
check fail $S true true schedule $F $S $S $S
check fail $S true true schedule $K $S $K $S
# iOS outside the nightly run is a mix.
check fail $S true true pull_request $S $S $S $S
# The changes job itself failed.
check fail $F '' '' pull_request $K $K $K $K
if [ "$failures" -gt 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "all cases passed"
