#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Reads changed file paths (one per line) on stdin and prints two lines for platform.yml, job `changes`:
# - `code=false` if every path is docs-only, else `code=true`. Docs-only: docs/**, root-level *.md,
#   .github/ISSUE_TEMPLATE/**, .github/pull_request_template.md, cla/**, LICENSE.
# - `native=true` if any path can change how the iOS app is built or packaged, else `native=false`: ios/**,
#   pubspec.yaml, pubspec.lock (plugins and native build hooks such as OpenCV), .github/workflows/**,
#   .github/scripts/**. A native change runs the full iOS matrix (tablet and simulator build) on the pull request.
# No files at all counts as code and native (when in doubt, test everything). Feed it
# `git diff --name-only --no-renames`, so a file moved into docs/ also lists its old path.
set -euo pipefail
seen=0 code=false native=false
while IFS= read -r path || [ -n "$path" ]; do
  [ -z "$path" ] && continue
  seen=1
  case "$path" in
    docs/*|.github/ISSUE_TEMPLATE/*|.github/pull_request_template.md|cla/*|LICENSE) ;;
    */*) code=true ;;
    *.md) ;;
    *) code=true ;;
  esac
  case "$path" in
    ios/*|pubspec.yaml|pubspec.lock|.github/workflows/*|.github/scripts/*) native=true ;;
  esac
done
if [ "$seen" -eq 0 ]; then code=true native=true; fi
echo "code=$code"
echo "native=$native"
