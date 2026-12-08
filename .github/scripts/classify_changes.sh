#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Reads changed file paths (one per line) on stdin and prints `code=false` if every one is docs-only, else
# `code=true` (platform.yml, job `changes`). Docs-only: docs/**, root-level *.md, .github/ISSUE_TEMPLATE/**,
# .github/pull_request_template.md, cla/**, LICENSE. No files at all counts as code (when in doubt, test). Feed it
# `git diff --name-only --no-renames`, so a file moved into docs/ also lists its old path.
set -euo pipefail
seen=0
while IFS= read -r path || [ -n "$path" ]; do
  [ -z "$path" ] && continue
  seen=1
  case "$path" in
    docs/*|.github/ISSUE_TEMPLATE/*|.github/pull_request_template.md|cla/*|LICENSE) ;;
    */*) echo "code=true"; exit 0 ;;
    *.md) ;;
    *) echo "code=true"; exit 0 ;;
  esac
done
if [ "$seen" -eq 0 ]; then echo "code=true"; else echo "code=false"; fi
