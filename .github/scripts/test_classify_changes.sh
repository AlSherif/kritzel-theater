#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test of classify_changes.sh (CI job `checks`): which change lists skip the platform device jobs.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
failures=0
check() {
  local expected="$1" input="$2" got
  got="$(printf '%b' "$input" | "$here/classify_changes.sh")"
  if [ "$got" = "$expected" ]; then
    echo "ok   $expected  <- $(printf '%b' "$input" | tr '\n' ' ')"
  else
    echo "FAIL expected $expected, got $got  <- $(printf '%b' "$input" | tr '\n' ' ')"
    failures=$((failures + 1))
  fi
}
check code=false 'docs/index.md\n'
check code=false 'README.md\nTASKS.md\n'
check code=false 'services/key_service/src/app.ts\nservices/key_service/package-lock.json\n'
check code=false 'docs/services/key-service.md\nservices/key_service/openapi.json\n'
check code=false '.github/pull_request_template.md\ncla/README.md\nLICENSE\n'
check code=false 'website/de/datenschutz.html\nfastlane/metadata/android/de-DE/title.txt\n'
check code=true  'website/style.css\nassets/legal/impressum.json\n'
check code=true  'services/key_service/src/app.ts\nlib/main.dart\n'
check code=true  'scripts/check_spdx.py\n'
check code=true  '.github/workflows/ci.yml\nservices/key_service/wrangler.toml\n'
check code=true  'pubspec.yaml\n'
check code=true  ''
if [ "$failures" -gt 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "all cases passed"
