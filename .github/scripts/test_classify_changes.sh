#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Self-test of classify_changes.sh (CI job `static-checks`): which change lists skip the platform jobs (code=false),
# which run the Android emulator tests on a pull request (device=true) and which the release build (release=true).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
failures=0
check() {
  local expected="$1" input="$2" got
  got="$(printf '%b' "$input" | "$here/classify_changes.sh" | tr '\n' ' ' | sed 's/ $//')"
  if [ "$got" = "$expected" ]; then
    echo "ok   $expected  <- $(printf '%b' "$input" | tr '\n' ' ')"
  else
    echo "FAIL expected '$expected', got '$got'  <- $(printf '%b' "$input" | tr '\n' ' ')"
    failures=$((failures + 1))
  fi
}
# Docs only: nothing runs.
check 'code=false device=false release=false' 'docs/index.md\n'
check 'code=false device=false release=false' 'README.md\nTASKS.md\n'
check 'code=false device=false release=false' 'services/key_service/src/app.ts\nservices/key_service/package-lock.json\n'
check 'code=false device=false release=false' 'docs/services/key-service.md\nservices/key_service/openapi.json\n'
check 'code=false device=false release=false' '.github/pull_request_template.md\ncla/README.md\nLICENSE\n'
check 'code=false device=false release=false' '.github/ISSUE_TEMPLATE/bug.yml\n'
check 'code=false device=false release=false' 'website/de/datenschutz.html\nfastlane/metadata/android/de-DE/title.txt\n'
# App code without native, device-test, CI or package changes: the builds run, the emulator tests don't.
check 'code=true device=false release=false'  'lib/main.dart\n'
check 'code=true device=false release=false'  'lib/features/theater/stage/stage.dart\ntest/features/theater/stage_test.dart\n'
check 'code=true device=false release=false'  'website/style.css\nassets/legal/impressum.json\n'
check 'code=true device=false release=false'  'services/key_service/src/app.ts\nlib/main.dart\n'
check 'code=true device=false release=false'  'scripts/check_spdx.py\n'
check 'code=true device=false release=false'  '.github/dependabot.yml\n'
check 'code=true device=false release=false'  'analysis_options.yaml\n'
check 'code=true device=false release=false'  'docs/index.md\nlib/app/shell.dart\n'
# Native code and shaders.
check 'code=true device=true release=true'   'android/app/build.gradle.kts\n'
check 'code=true device=true release=false'   'ios/Runner/AppDelegate.swift\n'
check 'code=true device=true release=false'   'shaders/stage_grade.frag\n'
# The on-device models.
check 'code=true device=true release=true'    'assets/cut_out/cut_out.lock.json\n'
check 'code=true device=true release=true'    'assets/voices/voices.lock.json\nassets/image_check/image_check.lock.json\n'
check 'code=true device=true release=true'    'scripts/fetch_assets.py\n'
check 'code=true device=false release=false'  'assets/themes/looks.json\nassets/stories/playwright/cards.json\n'
# The device tests.
check 'code=true device=true release=false'   'integration_test/app_test.dart\n'
check 'code=true device=true release=false'   'test_driver/integration_test.dart\n'
# CI.
check 'code=true device=true release=false'   '.github/workflows/ci.yml\nservices/key_service/wrangler.toml\n'
check 'code=true device=true release=false'   '.github/scripts/run_integration_tests.sh\n'
# Packages.
check 'code=true device=true release=true'   'pubspec.yaml\n'
check 'code=true device=true release=true'   'pubspec.lock\n'
# The release build's own job: its workflow and the scripts it runs.
check 'code=true device=true release=true'   '.github/workflows/platform.yml\n'
check 'code=true device=true release=true'   '.github/scripts/android_build.sh\n'
check 'code=true device=true release=true'   '.github/scripts/check_release_start.py\n'
check 'code=true device=false release=true'  'scripts/check_release_bundle.py\n'
# The app's size: its check, the marks and the sample pack.
check 'code=true device=false release=true'  'scripts/check_app_size.py\n'
check 'code=true device=false release=true'  'scripts/app_size_limits.json\n'
check 'code=true device=false release=true'  'assets/samples/drawings/sample-boats-0.png\n'
check 'code=true device=true release=true'   'docs/log.md\nandroid/app/proguard-rules.pro\n'
# Mixed: one device path is enough.
check 'code=true device=true release=true'   'docs/index.md\nlib/main.dart\nandroid/gradle.properties\n'
# Look-alikes outside the device paths.
check 'code=true device=false release=false'  'lib/android/thing.dart\nwebplayer/webstage/pubspec.yaml\n'
# Nothing listed: when in doubt, test.
check 'code=true device=true release=true'   ''
if [ "$failures" -gt 0 ]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "all cases passed"
