---
type: Plan
title: "M4 · Single plan · Build the app once per device-test shard"
description: "The platform jobs build the app once per shard (one generated entry that imports every integration test file) and every test file runs on that binary with `flutter drive --use-application-binary`; the host driver picks the file at run time through a VM service extension before the test binding starts, so each file still gets a fresh install, its own result, retry and time in the job summary. Measured: the per-file build is 30–37 % of an Android shard's drive time (38–50 s a file) and 32–45 % of an iOS job's (86–117 s a file); a pull request's Android run gets about 7 minutes shorter (about 30 to 23), a nightly iOS shard 16–25 minutes."
tags: [plan, ci, github-actions, integration-tests, android, ios, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T15:00:00Z }
contract_version: 3
plan_id: device-tests-build-once
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: afed47007b475e5b8f8c531d5fc0da38ae8ab88c
---
# M4 · Single plan · Build the app once per device-test shard

Ticket: none. TASKS.md, M4: "CI: build the app once per device-test shard" (owner, 2026-12-20: "this seems like an
obvious choice. plan it in. it can run in parallel no?"). Mode **detailed**: it changes how every platform job (the
required check `platform`) runs the integration tests, and the host driver every local run uses.

**When and where:** after PR #140 (`fix/flaky-tests`: the iOS phone suite in two shards, `typeInto` and flaky-test
fixes) is merged, because it changes the same `ios-test` matrix, `platform.yml` comments and the `CLAUDE.md`
"Platform tests" paragraph. In parallel with the batch "One-tap story": this plan touches only `.github/`,
`test_driver/`, `integration_test/support/`, `.gitignore`, `pubspec.yaml`/`pubspec.lock` (one dev dependency) and docs;
test files the batch adds are picked up without any step (the entry is generated in CI). Shared files to chain, not
edit in parallel (CLAUDE.local.md): `TASKS.md`, `docs/log.md`, `CLAUDE.md`. Worktree `../kritzel-theater-buildonce`
(create it again from `origin/main` if it is gone), branch `feat/device-tests-build-once` from `origin/main`.

## Outcome and scope
- **Outcome:** each Android and iOS test job builds the app once (its existing "Warm the … build" step, now with the
  generated entry as target) and runs every file of its shard on that binary. Per file, as today: a fresh install and
  app start, the file's own result, retries after a device reset, the time budget, screenshots and summary lines,
  its line with time in the job summary.
- **Acceptance:** the runner self-test passes (new cases included) locally (macOS bash 3.2) and in `checks` (Linux);
  this PR's Android run is green with no "Running Gradle task" in any drive log and the per-file times in the summaries
  about 40 s shorter than the baseline below; the local iOS runs of T3 and T6 pass; the first nightly run after the
  merge has all iOS shards green with no "Running Xcode build" in a drive log.
- **Non-goals:** no change to shard counts, time budgets, attempt timeouts, retry rules, the docs-only skip, the
  `android-build`/`ios-build` jobs or which events run iOS; no change to any test file; no artifact passing between
  jobs.

### Baseline (measured from job logs, 2026-12-20)
Per file, `flutter drive` builds again after the warm build: Gradle `assembleDebug` (about 22 s of it the kernel
compile of the new entry, the rest asset packaging and Gradle) or the Xcode build. From `"flutter drive" took` and the
build's `completed in` per file:

| Job (run) | Files | Drive time | Of it build | Build per file |
| --- | --- | --- | --- | --- |
| android-test phone 1/3 … 3/3 (50626268348, push on main) | 9 / 8 / 8 | 1452 / 1073 / 992 s | 434 / 353 / 358 s (30–36 %) | 44–48 s |
| android-test tablet 1/3 … 3/3 (same run) | 9 / 8 / 8 | 1466 / 904 / 948 s | 447 / 333 / 300 s (30–37 %) | 38–50 s |
| ios-test phone 1/1 (50596372635, nightly) | 13 of 22 | 3398 s | 1522 s (45 %) | 117 s |
| ios-test tablet 1/2, 2/2 (same run) | 11 / 11 | 2767 / 2909 s | 1129 / 941 s (41 / 32 %) | 103 / 86 s |

The first drive after the warm build takes longer (75–79 s on Android); the warm build itself took 134–185 s on
Android and 1588–1965 s on iOS (a native cache miss that night). Expected gain (lower bound: the build alone; iOS
also skips per-file Xcode project queries):
- **Android pull request:** the longest shards (phone 1/3, tablet 1/3: 30.2 min jobs) lose about 7.3 min, so the
  `platform` check of a pull request comes about 7 min sooner (about 30 → 23 min). Runner time saved per run: about
  37 min over the six shards.
- **Nightly iOS:** per job 16–25 min less (with PR #140's two phone shards about 18 min each); the whole iOS phone
  suite (25 files) would still not fit one job comfortably (estimate 25 × (261 − 117) s ≈ 3600 s of the 3900 s budget,
  no room for launch-hang retries), so PR #140's two phone shards stay (Decision 7).

## Repository and architecture
- Runner: `.github/scripts/run_integration_tests.sh` (per file: `flutter drive -v --driver=test_driver/integration_test.dart
  --target=<file> -d <device>` under `run_bounded`; launch, result and attempt watchdogs; `$DEVICE_RESET`; `$SHARD`;
  `$TIME_BUDGET`; results.txt), self-test `.github/scripts/test_run_integration_tests.sh` (fake `flutter` choosing its
  behaviour by the `--target` file name; run by `ci.yml` `checks`).
- Workflow: `.github/workflows/platform.yml` jobs `ios-test` ("Warm the iOS build": `flutter build ios --simulator
  --debug`) and `android-test` ("Warm the Android build": `.github/scripts/android_build.sh --debug --target-platform
  android-x64`, which passes its arguments to `flutter build apk`).
- Host driver: `test_driver/integration_test.dart` (`integrationDriver` with `onScreenshot` and `responseDataCallback`).
- 25 test files `integration_test/*_test.dart`, every one `void main()` that calls
  `IntegrationTestWidgetsFlutterBinding.ensureInitialized()` first; helpers in `integration_test/support/`.

Flutter 3.50 facts this design rests on (source of the installed SDK):
1. `flutter drive --use-application-binary=<path>` skips the build: `DriverService.start` passes
   `prebuiltApplication: true` to `device.startApp` (`flutter_tools/lib/src/drive/drive_service.dart`). Android
   (`android/android_device.dart`) then only installs the APK (it builds anyway only when the SDK has licences but no
   platform version, which the runner image doesn't); the iOS simulator (`ios/simulators.dart`) installs the bundle;
   `IOSApp.fromPrebuiltApp` accepts an `.app` directory. Both still print "Waiting for VM Service port…" and the
   VM Service URL, so the runner's launch watchdog keeps working.
2. Isolation stays as today: after each drive `DriverService.stop` stops **and uninstalls** the app, so every file
   starts with empty app data.
3. `flutter drive` starts the app paused (`startPausedDefault => true`); `FlutterDriver.connect` resumes it, first
   setting the VM flag `pause_isolates_on_start` to false so later isolates (our OpenCV workers) don't start paused,
   and waits for the `ext.flutter.driver` extension (`flutter_driver/lib/src/driver/vmservice_driver.dart`).
4. Constructing `IntegrationTestWidgetsFlutterBinding` declares a `tearDownAll`
   (`integration_test/lib/integration_test.dart`), and the first declaration schedules the run of all declared tests in
   the next event-loop turn (`flutter_test/lib/src/test_compat.dart`, `_declarer`). So the binding must not exist
   before the selected file is known, and that file's tests must be declared in the same turn as the binding.
5. `--dart-entrypoint-args` reach only desktop devices, and a `--dart-define` changes the build, so neither can pick
   the file at run time. `flutter test integration_test -d <device>` builds once per file
   (`test/integration_test_device.dart` calls `startApp` with each file as `mainPath`) and has no driver for the
   screenshots.
6. Debug builds include dev-dependency plugins (`flutter_plugins.dart` filters them only in release), so `flutter build
   apk|ios --debug` contains the `integration_test` plugin as `flutter drive`'s own build does.

Design:
- **Generated entry** `integration_test/suite_entry.dart` (gitignored, written by `.github/scripts/write_test_entry.sh`
  in the job before the warm build): SPDX header, a "generated, do not edit" line, `import 'support/suite_selection.dart';`,
  one `import '<name>.dart' as <name>;` per `integration_test/*_test.dart` (LC_COLLATE=C sorted, like the runner), and
  ```dart
  void main() => runSelectedTestFile(const {'ai_scan_test': ai_scan_test.main, /* … every file … */});
  ```
  Output is `dart format`-clean and analyzer-clean as written (a developer may generate it locally). It names every
  file, not only the shard's, so one generator serves all jobs; the runner still picks the shard's files.
- **App side** `integration_test/support/suite_selection.dart` (committed):
  ```dart
  /// Runs one test file's main, chosen by the host driver through the VM service extension
  /// `ext.kritzel.selectTestFile` (param `file`: the file name without `.dart`), before any test binding exists.
  void runSelectedTestFile(Map<String, void Function()> files, {Duration timeout = const Duration(seconds: 120)});
  ```
  It registers the extension with `dart:developer` `registerExtension` and returns; on a known name it answers
  `{"file": name}` and calls `files[name]!()` in one synchronous step (in the callback or a `Timer.run`
  right after it; the file's `main` creates the binding and declares its tests in that step); an unknown name gets an
  error response listing the known names and the wait goes on; a second selection gets an error. No selection within `timeout`: it initializes the binding and
  declares one failing test "no test file selected (KRITZEL_TEST_FILE not set for the driver)", so a run without the
  host step fails quickly instead of hanging. No `print`.
- **Host side** `test_driver/select_test_file.dart` (new) and `test_driver/integration_test.dart`: when the
  environment has `KRITZEL_TEST_FILE`, before `integrationDriver` the driver connects to `VM_SERVICE_URL` with
  `package:vm_service` (http → `ws://…/ws`, as `FlutterDriver.connect` does), takes the first isolate of `getVM()`,
  and if it is paused at start sets `pause_isolates_on_start` to false and resumes it (fact 3); waits up to 120 s for
  `ext.kritzel.selectTestFile` in the isolate's `extensionRPCs` or a `ServiceExtensionAdded` event; calls it; disposes
  the client. Any failure prints one clear line to stderr and exits 1 (the runner counts the file failed, never
  retried, as a real error). Without `KRITZEL_TEST_FILE` nothing changes, so `flutter drive --target=integration_test/<file>`
  (local on-demand runs, CLAUDE.md "Targets") works as today.
- **Runner** gains `$APP_BINARY` (APK or `Runner.app`) and `$TEST_ENTRY` (default `integration_test/suite_entry.dart`).
  With `$APP_BINARY` set it fails at once (exit 2, `::error`) if the binary or entry is missing, writes a line
  `app built once: <APP_BINARY>` at the top of results.txt (shown in the job summary), and runs each attempt as
  `env KRITZEL_TEST_FILE=<name> flutter drive -v --use-application-binary="$APP_BINARY" --driver=test_driver/integration_test.dart --target="$TEST_ENTRY" -d "$device"`;
  after an attempt whose log shows "Running Gradle task" or "Running Xcode build" it adds a results line and a
  `::warning` ("app rebuilt despite APP_BINARY"). Everything else (watchdogs, retries, budget, shards, summary) is
  unchanged. Without `$APP_BINARY` it behaves exactly as today: the rollback and the local per-file path.

Risks and how the plan meets them:
- The prebuilt path behaves differently from a per-file build (a plugin missing, a rebuild after all): T3 proves it
  locally before CI is touched; the runner warns on any rebuild.
- Worker isolates start paused if `pause_isolates_on_start` stays on (fact 3): the select step clears it; T3 runs
  `segmentation_test`, which uses them.
- Test declarations after the binding's start would run an empty suite (fact 4): the binding is created only inside
  the selected file's `main`.
- A compile error in any test file now fails every shard's warm step instead of one file: `flutter analyze` in
  `checks` catches it first.
- The `pubspec` change changes the native and Gradle cache keys: the PR's first run and the first nightly build
  OpenCV and resolve Gradle once from scratch (longer, not failing; the job limits allow a cold iOS build).
- iOS is proven on GitHub only by the nightly after the merge (Decision 8): T6 runs the full iPhone suite locally
  first; a red nightly is fixed or T5 reverted first.

```mermaid
sequenceDiagram
  participant W as platform.yml job (changed)
  participant G as write_test_entry.sh (new)
  participant R as run_integration_tests.sh (changed)
  participant F as flutter drive with the prebuilt app (changed call)
  participant D as test_driver (changed, select step)
  participant A as app with suite_entry and suite_selection (new)
  W->>G: write integration_test/suite_entry.dart
  W->>W: warm step builds the entry once (APK / Runner.app)
  W->>R: APP_BINARY, SHARD, budgets
  loop each file of the shard (retry after a device reset as today)
    R->>F: KRITZEL_TEST_FILE set to the file name
    F->>A: install, launch paused (no build)
    F->>D: run driver with VM_SERVICE_URL
    D->>A: clear pause_isolates_on_start, resume
    D->>A: ext.kritzel.selectTestFile(name)
    A->>A: the file's main creates the binding and tests in one step
    D->>A: integrationDriver collects results and screenshots
    F->>A: stop and uninstall
    F-->>R: exit status, log → results.txt line
  end
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Build once how | One generated entry importing every file's `main`, built in the existing warm step; each file runs on it via `--use-application-binary` | Keeps per-file install, result, retry and isolation. Rejected: (b) `--use-application-binary` with today's per-file builds — still one build per file; (c) `flutter test integration_test -d` — builds per file and loses the driver's screenshots (fact 5); one drive for the whole shard — loses per-file retry and fresh app data | owner's request; Flutter source |
| 2. Pick the file at run time | Host driver calls the app's VM service extension before the binding starts | A `--dart-define` rebuilds; `--dart-entrypoint-args` don't reach mobile devices; `SIMCTL_CHILD_*` env works only on iOS; a file on the device is wiped by the install | facts 3–5 |
| 3. Entry committed or generated | Generated in the job, gitignored | Batch sessions adding test files (the "One-tap story" batch runs in parallel) need no extra step and no check can drift; a compile error still shows in `flutter analyze` of the test file and in the warm step | repo workflow |
| 4. VM service client | Add `vm_service` (BSD-3-Clause, already resolved 15.4.0 transitively) to `dev_dependencies` | The stack's client; `depend_on_referenced_packages` forbids importing a transitive package; a hand-written WebSocket JSON-RPC would be more code to own. Allowlisted licence: the plan decides (CLAUDE.md batch rules) | CLAUDE.md |
| 5. Build per shard or once per platform | Per shard (each job's own warm step), as today | A build job with the binary as artifact saves runner minutes but serializes build before tests and adds an artifact transfer to every pull request's wait; revisit only if macOS minutes become the limit | owner: speed |
| 6. Budgets and timeouts | Unchanged in this plan | One change at a time; with no build an attempt only gets shorter, so the budgets get more headroom. The comments' "per file" times are updated from the PR's run | — |
| 7. Shard counts | Unchanged (Android 3 + 3, iOS phone 2 and tablet 2 after PR #140) | Shard counts are owner decisions (2026-12-16, 2026-12-20). The PR reports what fewer shards would cost (Android 2 per device: about 20 min of tests plus 6 min of setup, about 26 min instead of about 23 with 3; iOS phone in one job: about 3600 s of 3900 s) for the owner to decide later; nonblocking | owner |
| 8. iOS acceptance | Local runs (T3, T6) plus the first nightly after the merge | `workflow_dispatch` and pull requests run Android only (owner, 2026-12-14). A failing nightly opens the issue; the fix or the rollback (T5 revert) comes first in the next session | CLAUDE.md |
| 9. Plan frontmatter | `batch: "Single plan"` | The convention of every existing single plan | repo |

## Tasks
### T1 — App side: selection and generator
- Behavior: `integration_test/support/suite_selection.dart` and `.github/scripts/write_test_entry.sh` as designed;
  `.gitignore` gains `/integration_test/suite_entry.dart`. The script (bash 3.2 compatible, SPDX header, usage line)
  writes the entry from `integration_test/*_test.dart`, fails (exit 1) when there is none, and prints how many files it
  listed.
- Paths: those three; may add a small unit test under `test/` only if `suite_selection.dart` grows logic worth one
  (not required).
- Check (repo root, PATH per CLAUDE.local.md): `.github/scripts/write_test_entry.sh && dart format --output=none
  --set-exit-if-changed integration_test test_driver && flutter analyze` → 0 issues; `python3 scripts/check_spdx.py` → ok.

### T2 — Host side: the select step
- Behavior: `test_driver/select_test_file.dart` (`Future<void> selectTestFile(String vmServiceUrl, String file)` plus
  the error exit) and its call in `test_driver/integration_test.dart` as designed; `vm_service: ^15.4.0` in
  `dev_dependencies` (`flutter pub get` updates `pubspec.lock`: only the dependency kind changes).
- Depends on: T1.
- Check: `flutter pub get`, `flutter analyze` → 0 issues; `scripts/check_licenses.sh` → passes; `git diff pubspec.lock`
  shows no version change.
- Stop if: `pub get` wants to change any resolved version.

### T3 — Local proof on the iPhone simulator (before touching CI)
- Behavior: with the iPhone simulator from `python3 .github/scripts/pick_simulator.py phone` booted:
  `flutter build ios --simulator --debug --target integration_test/suite_entry.dart`, then per file
  `KRITZEL_TEST_FILE=<name> flutter drive -v --use-application-binary=build/ios/iphonesimulator/Runner.app
  --driver=test_driver/integration_test.dart --target=integration_test/suite_entry.dart -d <udid>` for `app_test`,
  `segmentation_test` (OpenCV worker isolates: proves fact 3's flag) and `library_views_test`, then `library_views_test` again.
  Expected: each passes, no "Running Xcode build" in the logs, screenshots saved, the second `library_views_test`
  passes like the first (a fresh install per file, fact 2). Negative: `KRITZEL_TEST_FILE=no_such_test` fails within seconds with the
  known-names message; no `KRITZEL_TEST_FILE` fails with "no test file selected" after about 120 s.
  If a local Android emulator exists (`flutter emulators`), repeat `app_test` and `segmentation_test` there with
  `flutter build apk --debug --target-platform android-x64 --target integration_test/suite_entry.dart` and
  `build/app/outputs/flutter-apk/app-debug.apk`; otherwise the PR's run covers Android.
- Depends on: T2. Writes only `build/` outputs; note the per-file times for the PR.
- Stop if: a prebuilt drive rebuilds the app, or a file passes alone (`--target=<file>`) but fails on the entry for a
  reason that is not a test flake: record the evidence and hand back; the design needs revisiting.

### T4 — Runner and self-test
- Behavior: `$APP_BINARY`/`$TEST_ENTRY` in `run_integration_tests.sh` as designed, header comment updated. Self-test:
  the fake `flutter` takes its behaviour from `$KRITZEL_TEST_FILE` when `--use-application-binary=` is given (and
  records that it got `--use-application-binary` and the entry as `--target`), otherwise from `--target` as now; new
  cases: prebuilt mode with pass, fail, hang_once (retried after a reset) and launch_hang; missing `$APP_BINARY` file →
  exit 2 without running anything; a fake drive that prints "Running Gradle task" → the rebuild warning line; the
  generator writes the expected imports and map for two fake test files plus a non-test file, and exits 1 without files.
- Paths: `.github/scripts/run_integration_tests.sh`, `.github/scripts/test_run_integration_tests.sh`.
- Depends on: T1.
- Check: `bash .github/scripts/test_run_integration_tests.sh` on macOS → all cases pass (still about half a minute);
  `bash -n` on both scripts.

### T5 — Workflow
- Behavior: in `platform.yml`, `ios-test` and `android-test`: a step "Write the test entry"
  (`.github/scripts/write_test_entry.sh`) before the warm step; the warm steps build the entry
  (`flutter build ios --simulator --debug --target integration_test/suite_entry.dart`;
  `.github/scripts/android_build.sh --debug --target-platform android-x64 --target integration_test/suite_entry.dart`);
  the test steps get `APP_BINARY: build/ios/iphonesimulator/Runner.app` and
  `APP_BINARY: build/app/outputs/flutter-apk/app-debug.apk`. Comments: the warm step builds the binary every file
  runs on; the header's and test steps' per-file times; `android_build.sh`'s `KEEP_OFFLINE` comment (no later Gradle
  builds in the test step; kept for the rollback). Actions stay pinned; no new action.
- Paths: `.github/workflows/platform.yml`, `.github/scripts/android_build.sh` (comment only).
- Depends on: T4.
- Check: `python3 -c "import yaml,sys; yaml.safe_load(open('.github/workflows/platform.yml'))"` → no error;
  `git diff` shows only these steps and comments. Rollback = reverting this task's commit (the runner falls back to
  per-file builds without `$APP_BINARY`).

### T6 — Local iOS suite with the new path
- Behavior: the full suite on the iPhone simulator the way the job runs it:
  `.github/scripts/write_test_entry.sh && flutter build ios --simulator --debug --target integration_test/suite_entry.dart`,
  then `APP_BINARY=build/ios/iphonesimulator/Runner.app LAUNCH_TIMEOUT=120 .github/scripts/run_integration_tests.sh <udid> build/screenshots/local-phone`;
  on the iPad simulator `SHARD=1/4` the same way. Results (per-file times, failures with a word on whether they also
  fail on `main` with `--target=<file>`) go into the PR.
- Depends on: T5. About an hour of local simulator time.
- Stop if: a file fails here but passes with `--target=<file>`, and it is not a known flake (TASKS.md lists them).

### T7 — Docs and delivery
- Behavior: `CLAUDE.md` "Platform tests" paragraph: each device job builds the app once from the generated entry and
  runs every file on it (`--use-application-binary`; the driver selects the file through `KRITZEL_TEST_FILE`); the
  local full-suite command of T6 next to the one-file command, which stays. `docs/architecture/architecture.md` §8
  "Testing": one sentence on the build per shard. `docs/log.md`: an entry. `TASKS.md`: tick the line with "done" and
  the measured numbers. Then the delivery per CLAUDE.md (branch, `/code-review` at medium, PR with the baseline and the
  new per-file times, Android CI green, merge, cleanup, `Done` line); the PR lists the T3/T6 iOS results and "nightly
  iOS pending" and proposes Decision 7's numbers to the owner.
- Paths: those docs, this plan's execution notes.
- Depends on: T6.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → no new errors (2 known warnings);
  all gates of CLAUDE.md "Build & test".

## Verification
- Local gates: everything in CLAUDE.md "Build & test" (format, analyze, `flutter test`, boundaries, SPDX, licences,
  runner self-test).
- Behaviour: T3 (single files, isolation, worker isolates, negative cases) and T6 (full iPhone suite, an iPad shard)
  locally; the PR's Android run (all six shards green, the "app built once" line in each summary, no rebuild warning,
  per-file times compared with the baseline table); after the merge the first nightly run (iOS shards green, no
  rebuild warning). A check that couldn't run is reported as pending, never as passed.

## Authority
Repository edits as listed; one allowlisted dev dependency (`vm_service`, no version change); local builds and
simulator/emulator runs (outputs under `build/`). VCS: the branch `feat/device-tests-build-once`, its pushes, the PR and
its merge per the CLAUDE.md batch rules; reruns of failed infrastructure jobs (`gh run rerun --failed`). Not
authorized: repository settings or required checks, paid runners, shard-count or budget changes, any change to test
files beyond `integration_test/support/suite_selection.dart`. A nightly failure after the merge: fix it or revert T5
first in the next session. Blocking questions: none.

## Review
Revision 1 — self-review (stranger test); facts checked in the Flutter 3.50 source; baseline measured from runs
50626268348 and 50596372635. Submitted for approval.

Approved by the owner on 2026-12-20 ("I approve the plan "device-tests-build-once", revision 1.").

## Execution notes (nonbinding)
- Setup: branch `feat/device-tests-build-once` from `origin/main` 9523769 (PR #140 merged), plan commit c295a20
  cherry-picked (TASKS.md merged cleanly), local branch `docs/plan-ci-build-once` deleted. No pre-existing changes in
  the worktree.
- Adjustment (PR #140): the `ios-test` matrix already has the phone suite in two shards (`phone 1/2`, `2/2`), so T5
  changes all four iOS jobs the same way and T6's local iPad run uses `SHARD=1/4` as planned (reason: nothing else in
  the matrix changed).
- Adjustment (PR #140): `integration_test/support/` now holds `typing.dart` (`typeInto`) next to
  `voice_reference.dart`; neither ends in `_test.dart`, so the generator and the runner ignore them, and
  `suite_selection.dart` sits beside them (reason: no change needed to the design).
- Adjustment (PR #140): the runner and its self-test are unchanged since the baseline; only `platform.yml` comments
  and the matrix changed, so T4 and T5 apply as written (reason: checked with `git diff afed470 origin/main`).
- T1 done: `integration_test/support/suite_selection.dart`, `.github/scripts/write_test_entry.sh` (25 files), `.gitignore`; format clean (the generated entry as written), analyze 0 issues, SPDX ok.
- T2 done: `test_driver/select_test_file.dart`, `test_driver/integration_test.dart`, `vm_service: ^15.4.0` in dev_dependencies (lock: only `transitive` → `direct dev`, 15.4.0 kept); analyze 0 issues, licences pass.
- T4 done: `run_integration_tests.sh` (`$APP_BINARY`, `$TEST_ENTRY`, header), self-test with 5 build-once cases and the generator cases; passes under macOS bash 3.2 (`/bin/bash`) and bash 5, about 66 s now (header says about a minute). Deviation: the comment of the self-test step in `ci.yml` names the new cases (comment only; reason: keep the step's description true).
- T3 done (iPhone 18 Pro clone, iOS 27.2): the entry built once (cold OpenCV, 12 min); on it `app_test` 42 s, `segmentation_test` 19 s (its OpenCV `Isolate.run` workers ran: the pause flag is cleared), `library_views_test` 48 s and again 48 s (fresh install), all passed, screenshots saved, no "Running Xcode build"; `no_such_test` failed in 9 s, no selection failed after 129 s with "no test file selected". Fix found: the driver's error line showed only "(-32602) Invalid params"; it now prints the app's details (the known names). Android: own AVD `buildonce_pixel7` created (arm64 host), run after T6 if time allows.
- T5 done: `platform.yml` ("Write the test entry" step and the entry as warm target in `ios-test` and `android-test`, `APP_BINARY` in both test steps, header and step comments), `android_build.sh` comment; YAML parses; per-file time comments follow in T7 with the measured numbers. Local comparison: `app_test` per file 79 s (49 s of it the Xcode build) vs 42 s on the prebuilt app.
- Push intent: branch `feat/device-tests-build-once` to `origin` (no PR yet; pushes of a branch run no workflow).
- Code review (medium, this worktree's branch vs origin/main), 2 findings, both confirmed and fixed: (1) a selection that got no answer from the app exited 1 and was never retried, where a driver connect hang used to reach the attempt timeout and get a retry; now the driver marks such a line "(no answer from the app)" and the runner counts it like an attempt timeout (one retry after a device reset), while an app's error answer (unknown file) still fails at once (deviation from the plan's "never retried"; reason: keep today's retry of hangs); self-test case `prebuilt_selection`. (2) the isolate wait accepted a null pause event and took `isolates.first` unfiltered; it now waits for a real pause event and skips system isolates.
- T6 done (iPhone 18 Pro and iPad Pro 13-inch (M5) clones, iOS 27.2): entry build 51 s (incremental); full iPhone suite on the prebuilt app 1453 s for 25 files (11–139 s a file, mean 58 s), 23 passed, no rebuild, no retry; `stage_preview_test` and `stage_sets_from_image_test` failed in `typeInto` (`typing.dart:40`, "Bad state: No element": the element resolved once is gone after the keyboard opens) and fail the same way per file with `--target=<file>` (the path main uses), so a bug from PR #140 (3c75068), not this plan; not fixed here (test files are out of scope), follow-up in TASKS.md. iPad `SHARD=1/4`: 7 of 7 passed in 592 s, no rebuild. Lesson: a per-file `flutter drive` overwrites `build/ios/iphonesimulator/Runner.app`; the prebuilt drives after it got no answer (correctly marked, the runner would retry).
- T7 docs: `CLAUDE.md` (Platform tests: build once, the local full-suite command next to the one-file one), architecture §8 Testing, `docs/log.md`, `TASKS.md` (line ticked with the local numbers; new line for the `typeInto` bug), the test steps' per-file time comments in `platform.yml`; OKF validate conformant (2 known warnings).
- Android check (own AVD `buildonce_pixel7`, Pixel 7, API 34 arm64; the host is arm64, so `--target-platform android-arm64`): entry APK built in 180 s, `SHARD=1/3` (9 files) through the runner with `APP_BINARY`: 9 of 9 passed in 707 s, no rebuild (`stage_preview_test` passes here: the `typeInto` bug is iOS only so far). My simulator clones and the AVD are deleted.
- Local gates on the final code: format clean, analyze 0 issues, `flutter test` 2831 passed (9 skipped), boundaries 0 violations, SPDX ok, licences pass, runner self-test passes (macOS bash 3.2), OKF validate conformant (2 known warnings). PR intent: push, open the PR "ci: build the app once per device-test shard" against main (Android run expected without per-file builds).
- PR opened: https://github.com/AlSherif/kritzel-theater/pull/141 (head 28bbb7a); runs: CI 50644127643, Platform 50644127790, CLA 50644127730. This note is committed locally only (not pushed, so the head's runs stay as they are); carry it over at the merge.
- Done: PR #141 merged as 602c305 (merge commit) on 2026-12-20, Android CI green with the app built once per shard; pending: the first nightly iOS run after the merge (and the `typeInto` bug in TASKS.md, which fails the iPhone shards' `stage_preview_test` and `stage_sets_from_image_test` independently of this plan). Not to be resumed.
- Follow-up fix after the merge (2026-12-20, branch `fix/build-once-relaunch`, PR #PRNUM): main's Platform runs were red
  since this plan's merge. Cause: on a cold Android emulator the system recreates `MainActivity` shortly after the
  launch (a configuration change it doesn't handle; locally `assetsPaths` and `mcc|mnc` changes relaunch activities
  around boot), and the new activity's Flutter engine runs `main` again in a new isolate of the same process. With
  per-file builds each app started about 45 s later, and the baseline run logged no such restart; with the build once
  the new isolate got no selection and failed after 120 s, while the driver waited for the old one. The design's selection step (T2) changed: the driver
  selects in the first isolate that registers the extension and still runs, and if that isolate exits after the
  selection it ends the attempt ("(app restarted)"), which the runner retries after a device reset
  (`RESTART_RETRIES`, default 2). Running the file again in the restarted process was tried and rejected: the
  `integration_test` plugin keeps the old activity's static "surface converted to an image" flag, so the rerun's first
  screenshot waits forever.
