#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Opens the issue "Nightly platform run failed", or comments on the open one. Called for a night's first attempt by
# nightly-followup.yml and for its reruns by platform.yml (job `nightly-report`).
# Needs GH_TOKEN (issues: write), GH_REPO, RUN_URL and SHA (the run's commit).
set -euo pipefail
title="Nightly platform run failed"
body="The nightly platform run on main failed at ${SHA:0:7}: $RUN_URL"
number="$(gh issue list --state open --search "\"$title\" in:title" --json number --jq '.[0].number // empty')"
if [ -n "$number" ]; then
  gh issue comment "$number" --body "$body"
else
  gh issue create --title "$title" --body "$body"
fi
