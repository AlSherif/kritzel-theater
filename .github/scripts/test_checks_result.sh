#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test of checks_result.sh and test_shard.sh (CI job `static-checks`): when the required check `checks` passes
# and when it fails, and that the shards of the unit and widget suite hold every test file exactly once.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
failures=0
# check <pass|fail> <name>=<result> ...
check() {
  local expected="$1" got line
  shift
  if line="$("$here/checks_result.sh" "$@")"; then got=pass; else got=fail; fi
  if [ "$got" = "$expected" ]; then
    echo "ok   $expected  <- $*: $line"
  else
    echo "FAIL expected $expected, got $got  <- $*: $line"
    failures=$((failures + 1))
  fi
}
S=success K=skipped F=failure C=cancelled
check pass key-service=$S static-checks=$S unit-tests=$S
# One shard failed: the matrix job's result is a failure.
check fail key-service=$S static-checks=$S unit-tests=$F
check fail key-service=$S static-checks=$F unit-tests=$S
check fail key-service=$F static-checks=$S unit-tests=$S
check fail key-service=$S static-checks=$S unit-tests=$C
check fail key-service=$S static-checks=$S unit-tests=$K
check fail key-service=$S static-checks=$S unit-tests=
check fail key-service=$S static-checks=$S unit-tests
check fail

# The shards: a made-up test tree, then the real one.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/t/a/b" "$tmp/t/c"
for f in a/one_test.dart a/b/two_test.dart a/b/three_test.dart c/four_test.dart five_test.dart c/helper.dart \
  c/not_a_test.dart.txt; do
  : >"$tmp/t/$f"
done
# shards_hold_all <dir> <n>: the n shards together are the sorted test files, each once, none empty.
shards_hold_all() {
  local dir="$1" n="$2" k all got
  all="$(find "$dir" -name '*_test.dart' -type f | LC_ALL=C sort)"
  got=""
  for k in $(seq 1 "$n"); do
    part="$("$here/test_shard.sh" "$k" "$n" "$dir")"
    if [ -z "$part" ]; then echo "FAIL shard $k of $n in $dir is empty"; return 1; fi
    got="$got$part"$'\n'
  done
  if [ "$(printf '%s' "$got" | LC_ALL=C sort)" != "$all" ]; then
    echo "FAIL the $n shards of $dir are not every test file exactly once"
    return 1
  fi
  echo "ok   $n shard(s) of $dir hold its $(printf '%s\n' "$all" | wc -l | tr -d ' ') test files once each"
}
for n in 1 2 3 5; do shards_hold_all "$tmp/t" "$n" || failures=$((failures + 1)); done
if "$here/test_shard.sh" 1 2 "$tmp/t" | grep -q -v '_test\.dart$'; then
  echo "FAIL a shard lists a file that is no test"
  failures=$((failures + 1))
fi
for args in "0 3" "4 3" "1 0" "x 3"; do
  # shellcheck disable=SC2086
  if "$here/test_shard.sh" $args "$tmp/t" >/dev/null 2>&1; then
    echo "FAIL test_shard.sh $args accepted"
    failures=$((failures + 1))
  else
    echo "ok   test_shard.sh $args refused"
  fi
done
mkdir -p "$tmp/empty"
if "$here/test_shard.sh" 1 1 "$tmp/empty" >/dev/null 2>&1; then
  echo "FAIL a tree without tests gave a shard"
  failures=$((failures + 1))
fi
# The repository's own suite, with the shard count ci.yml uses.
repo="$(cd "$here/../.." && pwd)"
# The shard count is the length of the job unit-tests' matrix list `shard: [1, 2, …]`.
list="$(sed -n 's/^ *shard: *\[\(.*\)\] *$/\1/p' "$repo/.github/workflows/ci.yml" | head -n 1)"
total="$(printf '%s' "$list" | tr ',' '\n' | grep -c '[0-9]' || true)"
expected=""
for i in $(seq 1 "$total"); do expected="${expected:+$expected, }$i"; done
if [ "$total" -lt 1 ] || [ "$list" != "$expected" ]; then
  echo "FAIL ci.yml's unit-tests matrix is not shard: [1, 2, …, n] (found '$list')"
  failures=$((failures + 1))
else
  shards_hold_all "$repo/test" "$total" || failures=$((failures + 1))
fi
if [ "$failures" -gt 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "all cases passed"
