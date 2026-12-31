#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# The test files of one shard of the unit and widget suite (ci.yml, job `unit-tests`): every `*_test.dart` under
# test/ (the files `flutter test` runs without arguments), sorted by path, the k-th of every n. Each file lands in
# exactly one shard, so every shard compiles only its own files (Flutter's `--total-shards` would load every file in
# every shard and split the tests inside each).
# Usage: test_shard.sh <shard 1..n> <n> [test dir, default test]
set -euo pipefail
shard="$1" total="$2" dir="${3:-test}"
case "$shard$total" in *[!0-9]*|'') echo "usage: test_shard.sh <shard 1..n> <n> [dir]" >&2; exit 2 ;; esac
if [ "$total" -lt 1 ] || [ "$shard" -lt 1 ] || [ "$shard" -gt "$total" ]; then
  echo "test_shard.sh: shard $shard of $total is out of range" >&2
  exit 2
fi
files="$(find "$dir" -name '*_test.dart' -type f | LC_ALL=C sort)"
if [ -z "$files" ]; then
  echo "test_shard.sh: no *_test.dart under $dir" >&2
  exit 1
fi
printf '%s\n' "$files" | awk -v k="$shard" -v n="$total" '(NR - 1) % n == k - 1'
