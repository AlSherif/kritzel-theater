---
type: Plan
title: "M1 · Script + player · 1/4 · Platform tests in GitHub Actions: iOS simulator and Android emulator"
description: Integration tests with screenshots on an iOS simulator and an Android emulator (phone and tablet each) plus iOS-simulator and Android debug builds as artifacts, in a GitHub Actions workflow next to ci.yml.
tags: [plan, ci, integration-test, ios, android, m1]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T17:00:00Z }
contract_version: 3
plan_id: platform-ci
milestone: M1
batch: "Script + player"
revision: 1
mode: detailed
baseline: d031f1eb43c75aca689cad48609377511d67b181
---
# M1 · Script + player · 1/4 · Platform tests in GitHub Actions: iOS simulator and Android emulator

Ticket: none. New M1 task (owner, 2026-12-08: "everything is tested, the UI too, on Android and iOS; use GitHub for
platform tests and everything it offers"; see the CLAUDE.md "Targets" and "Build & test" rules). Batch plan 1 of 4
(then [timeline-runner](m1-script-player-2-timeline-runner.md), [flame-player](m1-script-player-3-flame-player.md), [player-scenery](m1-script-player-4-player-scenery.md)).
Executed under the CLAUDE.md "Batch pipeline" rule. Mode **detailed**: new CI workflow on external runners, a new
dev dependency, and every later plan relies on it. It is also the fastest path to the app running on a simulator: the
owner's local Xcode is not installed yet, the GitHub macOS runner has it.

## Outcome and scope
- **Outcome:** every PR and every push to `main` runs `.github/workflows/platform.yml`: integration tests of the app on
  an iOS simulator and an Android emulator, each as phone and tablet, with screenshots uploaded as artifacts and a job
  summary; plus an Android debug APK (installable on a phone) and an iOS simulator app as artifacts. Today's flow is the
  start screen in English and German; later plans add their flows to `integration_test/`.
- **Acceptance:** the workflow is green on the PR with 4 test jobs (iOS phone, iOS tablet, Android phone, Android
  tablet) and 2 build jobs; artifacts are downloadable; all project gates pass.
- **Non-goals:** no signing, no TestFlight or Play upload (M5); no paid runners; no ruleset change (owner step, see
  *Authority*); no golden-image comparisons (fonts differ per platform; screenshots are for people).

## Repository and architecture
- Existing CI: `.github/workflows/ci.yml` (ubuntu, Flutter 3.50.2 via `subosito/flutter-action` pinned by SHA,
  `cache: true`, `permissions: contents: read`, concurrency per ref); keep it unchanged. Dependabot already updates
  `github-actions` weekly (`.github/dependabot.yml`), so new actions get updates.
- App entry `lib/main.dart` → `KritzelTheaterApp` (`lib/app/app.dart`): start screen with `appTitle` and `homeTagline`
  (l10n, `lib/core/l10n/app_*.arb`). Platforms: `android/`, `ios/` (app id `app.kritzeltheater.kritzel_theater`).
- The repo is public (Q13): standard GitHub-hosted runners, macOS included, are free; no cost.
- `scripts/check_spdx.py` decides which files need SPDX headers; new Dart and YAML files get the header like `ci.yml`.

### Tests and driver (binding)
- Dev dependency `integration_test: {sdk: flutter}` (part of the Flutter SDK, BSD-3-Clause).
- `integration_test/app_test.dart`: starts the real app (`app.main()` or `KritzelTheaterApp`) with the locale forced to
  `en`, then `de`; checks title and tagline text from l10n; takes a screenshot per locale named
  `<flow>-<locale>` (Android needs `convertFlutterSurfaceToImage()` before the first screenshot).
- `test_driver/integration_test.dart`: `integrationDriver(onScreenshot: …)` writes PNGs to
  `build/screenshots/<device>/<name>.png` so CI can upload them.
- Run command per device: `flutter drive --driver=test_driver/integration_test.dart
  --target=integration_test/app_test.dart -d <device-id>` (one target file per flow later; the workflow runs every
  file in `integration_test/`).

### Workflow `.github/workflows/platform.yml` (binding shape)
- Triggers: `pull_request`, `push` to `main`, `workflow_dispatch`. `permissions: contents: read`. Concurrency per ref
  with cancel-in-progress. Flutter 3.50.2 with cache, as in `ci.yml`. Every third-party action pinned by commit SHA with
  a version comment; licences of actions used must be permissive (record them in the PR).
- **ios-test** (`macos-latest`), matrix `device: [phone, tablet]`: pick an available iPhone and iPad simulator from
  `xcrun simctl list devices available -j` (newest runtime; don't hard-code names that change per Xcode), boot it, run
  every integration test file with `flutter drive`, upload `build/screenshots/` as artifact
  `screenshots-ios-<device>`, write a job summary (device, runtime, test files, result).
- **android-test** (`ubuntu-latest`, KVM enabled via the udev rule GitHub documents), matrix
  `device: [phone, tablet]` with emulator profiles (e.g. `pixel_7`, `pixel_tablet`), one API level (34 or newer
  available `google_apis` x86_64 image), using `reactivecircus/android-emulator-runner` (Apache-2.0) with AVD caching;
  run every integration test file; upload `screenshots-android-<device>`; job summary.
- **ios-build** (`macos-latest`): `flutter build ios --simulator --debug`; upload `Runner.app` (zipped) as
  `kritzel-theater-ios-simulator`. **android-build** (`ubuntu-latest`, Java 17 via `actions/setup-java`):
  `flutter build apk --debug`; upload `app-debug.apk` as `kritzel-theater-android-debug`. Artifact retention 14 days.
- Job names stable (`ios-test (phone)` …) so the owner can mark them as required checks.

### Diagram
```mermaid
flowchart LR
  pr["pull_request / push main"] --> ci["ci.yml (unchanged)"]
  pr --> plat["platform.yml"]:::new
  plat --> iost["ios-test: phone, tablet (macOS, simulator)"]:::new
  plat --> andt["android-test: phone, tablet (Linux, emulator, KVM)"]:::new
  plat --> iosb["ios-build: simulator app"]:::new
  plat --> andb["android-build: debug APK"]:::new
  iost --> art[("artifacts: screenshots, APK, simulator app, job summaries")]
  andt --> art
  iosb --> art
  andb --> art
  classDef new fill:#d4f8d4,stroke:#2e7d32
```
Green = new. No module or app-architecture change; level-1 diagram unchanged. The CI/test setup is documented in the
architecture §8 (crosscutting) in T4.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Platform tests first in the batch | This plan before the player plans | Every later UI change is then tested on both platforms in CI; the simulator run doesn't wait for local Xcode | owner rule, planner order |
| Test tool | `integration_test` + `flutter drive` (SDK) | Official, free, no extra service; Patrol/Firebase Test Lab rejected (extra dependency or Google service, F-Droid rule) | planner |
| Devices | phone + tablet per platform, one OS version each | Matches the phone + tablet target; more OS versions later if needed (cost: minutes only) | planner |
| Screenshots | Uploaded artifacts, no golden comparison | Human review in the PR; goldens across platforms are flaky | planner |
| Builds as artifacts | Debug APK + simulator app on every run | The owner can install the APK on an Android phone at once; the simulator app runs on any Mac with Xcode | planner |
| Ruleset | Owner adds the new jobs as required checks after the first green run | Repo settings are the owner's step (hard-stop list) | CLAUDE.md |

## Tasks
### T1 — Integration test and driver
- `flutter pub add --dev "integration_test:{sdk: flutter}"` (or the equivalent pubspec edit + `flutter pub get`); no
  existing version may change.
- Paths: `pubspec.yaml`, `pubspec.lock`, `integration_test/app_test.dart`, `test_driver/integration_test.dart` (new,
  SPDX header). If the analyzer or boundary/SPDX scripts need to know about the new folders, adjust
  `analysis_options.yaml` or the scripts minimally and record it.
- Check: `flutter analyze` → no issues; `dart format` clean. (Local device run only if a simulator is available.)

### T2 — Workflow
- Paths: `.github/workflows/platform.yml` (new), helper scripts under `.github/scripts/` if needed (e.g. simulator
  picker), SPDX headers.
- Check: `actionlint` is not installed: validate YAML by parsing it (`python3 -c "import yaml…"` with `.venv`) and by
  the real run on the PR.

### T3 — Tasks and docs
- `TASKS.md` under M1, above the player tasks: a ticked line "Platform tests in GitHub Actions (iOS simulator +
  Android emulator, phone + tablet, screenshots, debug builds)" linking this plan, and "- [ ] Device toolchain
  on the owner's Mac (Xcode + CocoaPods; Android Studio later) and a first local simulator run". Under M0 add "- [ ]
  Owner: add the platform jobs as required status checks in the `main` ruleset".
- `docs/architecture/architecture.md` §8: one bullet "Testing" (unit, widget at phone/tablet sizes, integration tests
  on iOS simulator and Android emulator in `platform.yml`; screenshots and debug builds as artifacts); `generated`.
- `docs/plans/index.md`: add the four batch plans. `docs/log.md`: dated entry.
- `README.md`: if it has a development or CI section, one line on where to download the debug APK and screenshots
  (the PR's or run's artifacts).
- Check: okf validator conformant, no new warnings.

### T4 — Delivery (batch pipeline)
- Branch `ci/platform-tests` from current `main`. **First commit**, staged by path, before anything else:
  `docs: add M1 plans and testing and batch pipeline rules` with `CLAUDE.md` (owner-approved working-tree edits) and
  the four plan files `docs/plans/m1-script-player-1-platform-ci.md`, `m1-script-player-2-timeline-runner.md`, `m1-script-player-3-flame-player.md`, `m1-script-player-4-player-scenery.md`.
- Commits: `build(deps): add integration_test`, `test: add app integration test with screenshots`,
  `ci: add iOS and Android platform tests and debug builds`, `docs: …`, final execution-notes commit.
- Push early: the workflow can only be verified on GitHub. Repair failing CI runs with further commits on the branch
  (up to three materially different attempts per failure, then stop and report).
- Then the CLAUDE.md batch pipeline: local gates, `/code-review` at medium effort, PR to `main`
  (`GH_CONFIG_DIR="$HOME/.config/gh-private"`; `gh api user --jq .login` = `AlSherif`; description via `pr-summary` plus
  "Decisions and answered questions", links to the run's artifacts, and the owner step "add required checks"), wait
  for **both** workflows green (`gh pr checks <n> --watch`), merge with a merge commit
  (`gh pr merge <n> --merge --match-head-commit <sha>`), `git switch main`, `git pull --ff-only`,
  `git branch -d ci/platform-tests`, `git fetch --prune`.

## Verification
Local, repository root (CLAUDE.local.md PATH): `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`,
`flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`,
`scripts/check_licenses.sh`, okf validator. On GitHub: `ci.yml` and `platform.yml` green on the PR, 4 test jobs and 2
build jobs, artifacts present (download one screenshot and the APK with `gh run download` to confirm they're real).
Deferred (owner): install the debug APK on an Android phone; run the simulator app locally once Xcode is installed;
add required checks.

## Authority
Edits to the paths in T1–T3; the checks above. Agreed extensions (owner, 2026-12-08, CLAUDE.md "Batch pipeline" and
"Build & test"):
- **Dependency:** `integration_test` (Flutter SDK) as dev dependency, with the pubspec/lockfile change.
- **External runs:** GitHub Actions runs on standard (free) runners triggered by this branch and PR; downloading the
  run's artifacts with `gh run download` for verification. No paid runners.
- **VCS and remote:** branch `ci/platform-tests`, commits, pushes of that branch, one PR to `main`, CI status reads,
  merge with a merge commit after green CI, local branch deletion, `main` pull, prune.
- **Judgement:** adapt and resolve open questions, record them in the execution notes and the PR; stop only for the
  CLAUDE.md hard-stop list (ruleset changes stay with the owner).

No force push, no push to `main`, no change to repo settings or secrets. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval with platform-ci, timeline-runner, flame-player,
player-scenery; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- rev 1, baseline d031f1e. Pre-existing uncommitted owner work at start: `CLAUDE.md` (modified) and the four untracked plans `docs/plans/{platform-ci,timeline-runner,flame-player,player-scenery}.md`; committed by path as the first commit `e5016b1` on branch `ci/platform-tests` (T4).
- T1 done: `integration_test` via pubspec edit + `flutter pub get` (`flutter pub add --dev "integration_test:{sdk: flutter}"` rejected the descriptor in this pub version; equivalent per plan). Lockfile: only additions (integration_test, flutter_driver, fuchsia_remote_debug_protocol from the SDK; file, platform, process 3.x BSD-3-Clause, sync_http, webdriver Apache-2.0), no version changed. `integration_test/app_test.dart` (en, de; screenshots `start-<locale>`), `test_driver/integration_test.dart` (writes `$SCREENSHOT_DIR/<name>.png`, default `build/screenshots`; decision: CI sets the per-device folder through this env var, because the driver runs on the host and can't know the device name otherwise). `flutter analyze` no issues, format clean, SPDX and boundary checks pass. Local device run: pending (no simulator runtime / Android SDK); local `flutter build ios --simulator` aborted (`xcodebuild -list` killed, exit -9), so no iOS project changes are committed: Flutter generates its plugin integration on the CI runner.
- T2 done: `.github/workflows/platform.yml` (jobs `ios-test (phone|tablet)`, `android-test (phone|tablet)`, `ios-build`, `android-build`), helpers `.github/scripts/pick_simulator.py` (newest iOS runtime, prefers iPhone Pro / iPad Pro; tested with a fake device list) and `.github/scripts/run_integration_tests.sh` (runs every `integration_test/*_test.dart` with `flutter drive`, all files even after a failure, fails if none or no screenshot; tested with a fake `flutter`). Decisions: a shell script instead of inline loops because `android-emulator-runner` runs each `script` line separately; Android API 34 `google_apis` x86_64 (most used image with this action); AVD cache in two steps as the action's README documents; `actions/setup-java` with `cache: gradle` in both Android jobs (Gradle cache without another action); actions pinned to their latest releases by SHA (checkout v7.0.1, upload-artifact v7.0.2, setup-java v6.3.0, cache v6.1.0 MIT; android-emulator-runner v2.38.0 Apache-2.0; flutter-action v2.23.0 MIT). YAML parses (`.venv` PyYAML), `bash -n` ok; actionlint/shellcheck not installed. `ci.yml` unchanged: its format step still covers only `lib` and `test` (follow-up in TASKS.md).
- Intent: push branch `ci/platform-tests` to `origin` (github.com/AlSherif/kritzel-theater) to start the first platform run.
- Pushed `ci/platform-tests` at `13a0af8`. `platform.yml` only runs for PRs (and `main`; `workflow_dispatch` needs the file on `main`), so the PR is opened now with a preliminary description, replaced at the end. Intent: `gh pr create` base `main`, head `ci/platform-tests`.
- PR opened: https://github.com/AlSherif/kritzel-theater/pull/3 (preliminary description).
- T3 done: `TASKS.md` (M1: ticked platform-tests line, device-toolchain line, follow-up "CI format check covers integration_test/ and test_driver/"; M0: owner step for required checks), architecture §8 "Testing" bullet + `generated`, `docs/plans/index.md` (four batch plans), `docs/log.md` entry, `README.md` (artifacts paragraph under the checks). okf validator: conformant, only the known `../FIRST_DRAFT.md` warning.
- Local gates on `a261972`: format (lib, test, integration_test, test_driver) clean, `flutter analyze` no issues, `flutter test` 106 passed, boundaries 0 violations, SPDX 0 missing, licences ok (direct BSD-3-Clause; 37 transitive: BSD-3-Clause, Apache-2.0, MIT). CLA workflow shows `startup_failure` on this PR as on PR #2 (pre-existing, not required).
- `/code-review medium 3` (skill): 1 important + 3 nits, all fixed: (1) confirmed in the SDK (`_callback_io.dart`): the surface conversion is reverted after every test, so the German Android screenshot would throw; now converted in each test (no-op on iOS); (2) `shell: bash` (pipefail) on the simulator-pick step; (3) picker prefers the highest model number; (4) `cancel-in-progress` only for PR runs, so every `main` commit keeps a full result.
- First platform run (47967972201 on `a261972`): `checks` (ci.yml), `ios-build`, `android-build`, `ios-test (phone)` passed; both `android-test` jobs failed exactly as review finding (1) predicted (en passed, de `StateError`); `ios-test (tablet)` still in "Integration tests" after 27 min (phone: 12 min), looks hung. Intent: push `a059434` (+ this note), which cancels that run.
- Run 2 (47972255668 on `f840029`): `checks`, both builds, `android-test (phone)`, `ios-test (phone)` and `ios-test (tablet)` passed (so the run-1 iPad hang was intermittent); `android-test (tablet)` hung 28 min in the AVD warm-up right after `adb emu kill` (the emulator never exited while saving its snapshot; 15 s in run 1), so I cancelled the run to read the log. Repair attempt 1 (hang): keep AVD caching but make the warm-up optional and bounded (`timeout-minutes: 10`, `continue-on-error`), save the cache only after a successful warm-up (`actions/cache/restore` + `actions/cache/save`, same pinned SHA), clean up a failed warm-up (kill the emulator, drop the half-written AVD), and give both test steps `timeout-minutes: 30` so a hang fails in 30 instead of 60 min. Screenshots of run 1 (`screenshots-ios-phone`) downloaded with `gh run download`: `start-en.png`, `start-de.png` (1206x2622, German tagline visible).
- Intent: push the repair commit to `ci/platform-tests`.
- Checkpoint (session handed back before run 3 finished): pushed `87f260f` (repair attempt 1). Next: wait for run 3 on PR #3; if green, `gh run download` one screenshot + the APK, replace the PR body (pr-summary + decisions + artifact links + owner step + pending checks), merge with `gh pr merge 3 --merge --match-head-commit <sha>`, then `git switch main && git pull --ff-only && git branch -d ci/platform-tests && git fetch --prune`, then the `Done` line. If the Android tablet warm-up or the iPad test hangs again, that is repair attempt 2 for that failure. This note is committed locally only (not pushed, so run 3 isn't cancelled).
- Run 3 (47976718183 on `87f260f`): everything green except `ios-test (tablet)` (job 147175777788, iPad Pro 13-inch (M5), iOS 26.5): simulator booted, `Xcode build done. 142.1s`, then no output until the 30-min step timeout; so the iPad launch hang hit 2 of 3 runs (iPhone always passed; in the green iPad run the driver connected 61 s after the build). Android tablet warm-up fix confirmed. Repair attempt 2 (iPad hang), commit `953a158`: `run_integration_tests.sh` runs each `flutter drive -v` attempt in its own process group (perl `setpgrp`, no GNU `timeout` on macOS) with output to `$LOG_DIR/<file>-attempt<n>.log` (printed in a collapsed group, uploaded as `drive-logs-<platform>-<device>`), kills the group after `ATTEMPT_TIMEOUT` (iOS 720 s, Android 1500 s) and, only for a timed-out attempt and only when `DEVICE_RESET` is set (iOS: simctl shutdown + boot + bootstatus), retries once; a failing test is never retried; timeouts/retries go to results.txt (job summary) and as `::warning`. iOS test jobs warm the build first (`flutter build ios --simulator --debug`, 20 min) so attempts cover install, launch and test; iOS test step timeout 35 min. Tested locally with a fake `flutter` (hang→pass, hang→hang, no reset, fail, pass, reset fails; no stray processes).
- Intent: push the checkpoint commit `e5a6a5f`, repair attempt 2 and this note to `ci/platform-tests` (starts run 4).
- Pushed `e79087f` (repair attempt 2 = `953a158`). Run 4: platform 47981838762, CI 47981838838. Waiting for the result (this note is local only until the next push).
- Run 4 (47981838762 on `e79087f`) all six platform jobs green, CI (47981838838) green; iPad passed on attempt 1 (no retry needed), so the hang did not recur and its root cause stays unconfirmed; the verbose log shows the healthy sequence (`simctl install` → "Waiting for VM Service port" → URL after 1.8 s → connected), and a future hang's log will show which of these stalls. The warm build cut the drive build to 55 s (iPad job 10 min in total). Artifacts checked with `gh run download` into a scratch folder: `screenshots-ios-tablet` (2 PNGs 2064x2752, German tagline visible), `screenshots-android-phone` (2 PNGs 1080x2337, English), `kritzel-theater-android-debug` (`app-debug.apk`, 159 MB, valid zip with manifest, dex, libflutter for arm64/armv7/x86_64), `drive-logs-ios-tablet`.
- Intent: push these notes (new head, so CI runs once more: run 5), then replace PR #3's body and merge with `--match-head-commit` once run 5 is green.
- Run 5 (platform 47983329544, CI 47983329583 on `dff7df7`): all seven checks green, iPad passed on attempt 1. PR #3 body replaced (pr-summary + decisions, deviations, checks, run/artifact links, owner step, pending acceptance); no new `/code-review` (only workflow and script lines changed since the review). Merged with `gh pr merge 3 --merge --match-head-commit dff7df7`; `main` pulled, local branch deleted, pruned.
- Done: merged as 47f2e823d8a2863bbc790de9cb27c23200a4d919 (PR #3), 2026-12-08. Not to be resumed.
