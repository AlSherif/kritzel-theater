#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Reads changed file paths (one per line) on stdin and prints one line for platform.yml, job `changes`:
# `code=false` if every path is docs-only, else `code=true`. Docs-only: docs/**, root-level *.md,
# .github/ISSUE_TEMPLATE/**, .github/pull_request_template.md, cla/**, LICENSE.
# No files at all counts as code (when in doubt, test). Feed it `git diff --name-only --no-renames`, so a file
# moved into docs/ also lists its old path. Whether iOS runs depends only on the event (the nightly schedule;
# owner, 2026-12-14), not on the files.
set -euo pipefail
seen=0 code=false
while IFS= read -r path || [ -n "$path" ]; do
  [ -z "$path" ] && continue
  seen=1
  case "$path" in
    docs/*|.github/ISSUE_TEMPLATE/*|.github/pull_request_template.md|cla/*|LICENSE) ;;
    */*) code=true ;;
    *.md) ;;
    *) code=true ;;
  esac
done
if [ "$seen" -eq 0 ]; then code=true; fi
echo "code=$code"
