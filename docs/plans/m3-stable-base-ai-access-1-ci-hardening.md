---
type: Plan
title: "M3 · Stable base & AI access · 1/4 · CI hardening"
description: "The Android integration run retries a hung `flutter drive` after restarting the app and adb, and takes a result the driver already reported; the iOS tablet suite runs as two parallel jobs; `ios_settle.sh` goes; Android screenshots show images or the gap is documented; a self-test for the runner script."
tags: [plan, ci, github-actions, integration-tests, android, ios, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T16:00:00Z }
contract_version: 3
plan_id: ci-hardening
milestone: M3
batch: "Stable base & AI access"
revision: 1
mode: detailed
baseline: fdfe8e1
---
# M3 · Stable base & AI access · 1/4 · CI hardening

Ticket: none. TASKS.md, M3: "CI hardening, first M3 plan" with its lines "With CI hardening" (`ios_settle.sh`,
Android screenshots). The third such line (the `opencv_figure_cutter_test` flake) moved to plan 2,
[native-crash](m3-stable-base-ai-access-2-native-crash.md): its likely cause is the same freed-buffer read as the
native crash (see there). Batch plan 1 of 4 (M3 "Stable base & AI access", approved scope: owner 2026-12-14).
Mode **detailed**: it changes the required check's jobs and the runner every platform job uses.

## Outcome and scope
- **Outcome:** a hung Android `flutter drive` no longer fails a pull request or a `main` run by itself: an attempt
  whose test result was already reported counts with that result, and an attempt without a result is retried once
  after restarting the app and adb. The iOS tablet suite runs as two parallel jobs (owner, 2026-12-14), so each has
  room for launch-hang retries. `ios_settle.sh` is gone. Android screenshots show images, or the gap is documented.
- **Acceptance:** the runner self-test (T2) passes locally and in `checks`; this PR's `platform` run is green with the
  full matrix (the workflow change counts as native, so iOS phone, tablet 1/2 and tablet 2/2 run); each iOS tablet
  shard's integration step ends well inside its budget (target: under 35 min); the job summaries show per-file times.
- **Non-goals:** no change to the tests' assertions; no paid or larger runners; no repository settings (the required
  check stays `platform`, which already sums up the matrix by job); no change to the nightly schedule.

## Repository and architecture
- `.github/scripts/run_integration_tests.sh` (199 lines): runs `integration_test/*_test.dart` one by one with
  `flutter drive -v` in a bounded process group (`run_bounded`, returns 124 on timeout, 125 on a launch hang);
  retries only with `$DEVICE_RESET` set; `TIME_BUDGET`, `ATTEMPT_TIMEOUT`, `LAUNCH_TIMEOUT`, `LAUNCH_RETRIES`,
  `HANG_EVIDENCE`; writes `results.txt` (job summary). Runs under macOS bash 3.2 and Linux bash 5: keep it 3.2-safe
  (no associative arrays, no `mapfile`).
- `.github/workflows/platform.yml`: `ios-test` matrix `device: [phone, tablet]` (step limit 70 min, `TIME_BUDGET`
  3900, `ATTEMPT_TIMEOUT` 720, `LAUNCH_TIMEOUT` 120, `DEVICE_RESET` = simctl shutdown/boot/bootstatus +
  `ios_settle.sh`); the boot step also calls `ios_settle.sh`; `android-test` matrix phone/tablet inside
  `reactivecircus/android-emulator-runner` with `ATTEMPT_TIMEOUT` 1500 and no `DEVICE_RESET` (so no retry: the
  "no device reset configured" failures). `platform-result` reads `needs.ios-test.result` (one result for the whole
  matrix, so extra matrix entries need no change there or in `platform_result.sh`).
- `.github/scripts/ios_settle.sh`: theater-hardening experiment 2, did not prevent the launch hang (TASKS.md).
- `test_driver/integration_test.dart`: host side; `onScreenshot` writes `$SCREENSHOT_DIR/<name>.png`.
- Android screenshots: tests call `binding.convertFlutterSurfaceToImage()` before `takeScreenshot` (e.g.
  `integration_test/plates_test.dart:98`); images (thumbnails, segmentation overlays) come out blank.
- Evidence of the hang (2026-12-13/14, Android only; failed `platform` runs on `main`): 49278341012 and 49180105371
  and 49124417362 (phone), 49113850254 (tablet). Last nightly (49126900483): iOS tablet integration step 51 min,
  phone 43 min, Android about 17–18 min.
- Docs naming these scripts: `docs/plans/m1-script-player-1-platform-ci.md` and
  `docs/plans/m2-capture-extract-3-theater-hardening.md` (records; not edited), `CLAUDE.md` "Build & test".

```mermaid
flowchart TD
  A[flutter drive attempt] -->|exit 0| P[passed]
  A -->|exit ≠ 0, not a hang| F[failed, no retry]
  A -->|no exit| R{result line already in the log?}:::new
  R -->|yes, grace period over| K[kill; take the reported result]:::new
  R -->|no, ATTEMPT_TIMEOUT| D{DEVICE_RESET set and retry left and fits TIME_BUDGET?}
  D -->|yes| X[reset: iOS simctl reboot / Android app + adb restart]:::changed --> A
  D -->|no| F
  classDef new fill:#d4f7d4,stroke:#2a7a2a
  classDef changed fill:#fff3c4,stroke:#a07800
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| iOS tablet time | two matrix entries `tablet` shard 1/2 and 2/2, each a full job | owner chose this over a higher budget or only shortening tests: it keeps scaling as M3/M4 add tests; 4 macOS jobs at once (phone, tablet ×2, build) stay under the free concurrency of 5 | owner 2026-12-14 |
| Shard assignment | `SHARD=k/n`: sorted file list, round-robin; greedy by measured time only if round-robin leaves one shard over 35 min | simple, deterministic, no data file to keep current | planner |
| Result already reported | if the log holds the driver's final result line and `flutter drive` hasn't exited after a 60 s grace period, kill it and use that result | the hang is often after all tests passed (TASKS.md); a retry would only cost time. The exact line comes from the T1 logs; if the hanging logs hold none, this rule is dropped and noted | planner |
| Android reset | force-stop and uninstall the app, restart the adb server, wait for the device and `sys.boot_completed`; an emulator reboot (`adb reboot` + boot wait) only if T1 shows the emulator itself stuck | the emulator belongs to the emulator-runner action and can't be relaunched from the script; an app/adb restart is the cheapest reset | planner |
| Android attempt timeout | 1500 → 600 s, `TIME_BUDGET` 3900 like iOS | a file takes about 1.5 min; 600 leaves room for a retry inside the 70 min step limit | planner, nightly timings |
| `ios_settle.sh` | remove; boot and reset use `simctl bootstatus -b` only | it did not prevent the hang; the launch-hang retries do the work; saves at least 20 s per boot | TASKS.md |
| Runner self-test | bash test with a fake `flutter` on `PATH`, run in `checks` | the script decides pass/fail for the required check; its hang paths are otherwise only exercised by real hangs | planner |

## Tasks
### T1 — Evidence from the hung runs
- Download the drive logs of the four runs above (`gh run download <id> -n drive-logs-android-<device>`; the
  artifact exists also for failed runs) into a gitignored folder (`build/`), find the hung file's last lines: did the
  driver print its final result (e.g. "All tests passed")? Which file, which test, how long? Record the exact result
  lines (pass and fail) and per-file times in the execution notes.
- Stop if: no artifact is available for any of the four runs (note it, take the result lines from a passing run's
  log, keep the rest of the plan).

### T2 — Runner: reported result, Android reset, shards, self-test
- Paths: `.github/scripts/run_integration_tests.sh`, new `.github/scripts/test_run_integration_tests.sh`,
  `.github/workflows/ci.yml` (run the self-test in `checks`).
- Behavior: (1) while an attempt runs, a watcher (in the existing `run_bounded` loop) checks the log for the result
  line from T1; once seen, it waits `RESULT_GRACE` seconds (default 60) for `flutter drive` to exit, then kills the
  group and returns the reported result (0 for pass, 1 for failure) with a `results.txt` note "result reported,
  drive did not exit; killed after the grace period" and a workflow warning. (2) `SHARD=k/n` (optional) selects every
  n-th file of the sorted list starting at k. (3) `results.txt` gets each file's duration. (4) Header comment updated.
- Self-test: a fake `flutter` script on `PATH` that, per target file name, passes, fails, hangs after printing the
  result line, hangs without output, or hangs before the VM Service URL; asserts the runner's exit status and
  `results.txt` lines for each, with short timeouts (`ATTEMPT_TIMEOUT=5`, `RESULT_GRACE=2`) and a fake
  `DEVICE_RESET` that counts its calls; and `SHARD` selection. Runs in under a minute.
- Check: `bash .github/scripts/test_run_integration_tests.sh` in the repo root (macOS bash 3.2) → passes.

### T3 — Workflow: iOS shards, Android reset, no settle script
- Paths: `.github/workflows/platform.yml`, delete `.github/scripts/ios_settle.sh`.
- `ios-test` matrix with `include`: `{device: phone, shard: '1/1'}`, `{device: tablet, shard: '1/2'}`,
  `{device: tablet, shard: '2/2'}`; job name `ios-test (${{ matrix.device }} ${{ matrix.shard }})`; `SHARD` passed to
  the runner; screenshot, log and summary names carry the shard (e.g. `screenshots-ios-tablet-1of2`); keep the
  header comment's description of the matrix current. Boot step and `DEVICE_RESET` without `ios_settle.sh`.
- `android-test`: `ATTEMPT_TIMEOUT: 600`, `TIME_BUDGET: 3900`, `DEVICE_RESET` as decided, with the package
  `app.kritzeltheater.kritzel_theater` (from `android/app/build.gradle.kts`); the comment above the step updated.
- Check: `actionlint` is not installed: review the YAML by reading; the PR's own run is the test.

### T4 — Android screenshots with images (time-boxed)
- Try once: in `test_driver/integration_test.dart`, when `ANDROID_SCREENCAP_SERIAL` is set (set by the Android job
  to `emulator-5554`), `onScreenshot` ignores the bytes and writes `adb -s <serial> exec-out screencap -p` instead
  (the test waits for the host's answer, so the screen is still). Compare one CI artifact (`scan-library`,
  `segmentation-*`) with the previous run's.
- If images still come out blank or the capture fails: revert that change and document the gap in
  `integration_test/README.md` (create it if missing: what the Android screenshots don't show and why) instead.
- Stop if: the attempt needs more than this one approach; document the gap and move on.

### T5 — Docs and TASKS
- `CLAUDE.md` "Build & test" platform paragraph: the iOS tablet suite runs in two shards; an Android hang is
  retried after an app/adb restart. `TASKS.md`: tick the CI hardening line and the two "With CI hardening" lines
  (`ios_settle.sh`, Android screenshots). `docs/log.md` entry. `document-with-okf` impact check.

### T6 — Delivery
Branch `feat/ci-hardening`. CLAUDE.md batch pipeline (PR, `/code-review` medium, CI green, merge commit, close-out
onto the next plan's branch `feat/native-crash`).

## Verification
- Local: the self-test (T2); the CLAUDE.md gates that apply (`dart format` for `test_driver`, `flutter analyze`,
  `python3 scripts/check_spdx.py` for the new script, docs validator). No Dart app code changes, so `flutter test`
  only if T4 touched `test_driver`.
- CI on the PR: `checks` (with the self-test) and the full `platform` matrix (native change). Look at the job
  summaries: per-file times, tablet shards' durations, any "result reported" or reset lines.
- Deferred: the next hangs on `main` show whether the reported-result rule and the Android reset work; the next
  session notes it in this plan's execution notes if it sees one.

## Authority
Edits to the paths in T2–T5 and adjacent files. Agreed extensions (owner batch approval, CLAUDE.md "Batch
pipeline"): **no dependency changes**; **external reads:** `gh run view`/`gh run download` of this repository's
runs (T1); **external runs:** GitHub Actions on this branch and PR (full matrix, because the workflow changes);
**VCS and remote:** branch `feat/ci-hardening`, commits, push, one PR to `main`, CI status reads, merge with a merge
commit after green `checks` and `platform`, local branch deletion, `main` pull, prune, the next plan's local branch for
the close-out; **judgement** as in the batch pipeline. No force push, no push to `main`, no repository settings,
no paid runners. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; approved by the owner 2026-12-14; unchanged by the architecture
check of the same day.

## Execution notes (nonbinding)
- Start 2026-12-14: worktree `kritzel-theater-next`, branch `feat/ci-hardening` from `origin/main` 04d91b2 (after the baseline fdfe8e1 only the docs-only M3 planning PR #66); working tree clean before the first edit.
- T1 done: drive logs of all four runs downloaded (`build/t1`, gitignored). Only one was a hang: 49180105371 phone, `app_test`: the device printed `I/flutter ( 4630): 00:09 +3: All tests passed!`, then nothing for 1413 s until the kill (the driver's own `All tests passed.` never came; `flutter drive` was waiting in `requestData`). The other three were not hangs: 49278341012 phone `review_test` died of a SIGSEGV in a DartWorker (`DriverError: … Service has disappeared`, exit 1; plan 2 native-crash), 49124417362 phone and 49113850254 tablet `speaker_cues_test` failed ("setState() or markNeedsBuild() called during build" on a `ValueListenableBuilder<Offset?>`, device `Some tests failed.`, driver `Failure Details:`, exit 1; follow-up in TASKS.md). Result lines: Android device reporter `<mm:ss> +<n>: All tests passed!` / `<mm:ss> +<n> -<k>: Some tests failed.` (logcat, prefixed `I/flutter (<pid>): `); host driver `All tests passed.` / `Failure Details:`; iOS logs carry only the host lines. Per-file times (`"flutter drive" took`): Android tablet (49278341012) 32–260 s, total ≈ 23 min (longest `stage_sets_from_image` 260 s, `wide_stage_sets` 198 s, `stage_preview` 141 s); iOS phone (nightly 49126900483) 110–329 s, total ≈ 43 min for 11 files; iOS tablet 97–401 s, `stage_preview` needed a launch-hang retry.
- T2 done: `run_integration_tests.sh` gets a result watchdog (pass `All tests passed[.!]` at the line end, failure `Some tests failed.` or `Failure Details:`; a failure wins; `RESULT_GRACE` default 60 s, `RESULT_POLL` 5 s) that kills a drive still running after the grace period and counts the reported result (return 126 internally); decision: a timeout whose log already holds a result also counts with that result (the grace period may straddle the timeout). `SHARD=k/n` (sorted with `LC_COLLATE=C`, round-robin, validated: exit 2 on a bad value), per-file durations in `results.txt`, header updated. New self-test `.github/scripts/test_run_integration_tests.sh` (12 cases incl. shards; runs the runner with the test's own bash) passes with macOS bash 3.2 and bash 5.3 in ≈ 35 s; `checks` runs it (`ci.yml`). Check: `bash .github/scripts/test_run_integration_tests.sh` → passed; `check_spdx.py` → 0 without header.
- T3 done: `platform.yml`: `ios-test` matrix `include` phone 1/1, tablet 1/2, tablet 2/2 with a `slug` (`phone`, `tablet-1of2`, `tablet-2of2`) for the artifact, log and summary names; job name `ios-test (<device> <shard>)`; `SHARD` passed; boot step and `DEVICE_RESET` without `ios_settle.sh` (deleted). Shard check: round-robin on the 13 files with the iOS tablet times of run 49162137507 gives ≈ 27 min (1/2, 7 files) and ≈ 22 min (2/2, 6 files), both under 35 min, so no greedy assignment. `android-test`: `ATTEMPT_TIMEOUT` 600, `TIME_BUDGET` 3900, `DEVICE_RESET` = adb server restart, wait for the device and `sys.boot_completed`, force-stop and uninstall the app; decision: its serial sits in a step variable `EMULATOR_SERIAL`, not `ANDROID_SERIAL` (adb reads that one, and the emulator-runner action's own adb calls run in the same environment); no emulator reboot (T1 showed no stuck emulator, only a stuck driver). YAML parsed with PyYAML and the reset command checked with `bash -n`; the PR run is the real test.
- T4 done without a code change (decision): the premise no longer holds: the Android phone and tablet screenshots of run 49278341012 show the `scan-library` thumbnails and the `segmentation-*` photos with their outlines. The planned `adb screencap` in `onScreenshot` would not have helped anyway: on Android and iOS `integrationDriver` gets the screenshots only with the final result data, after the whole file ran, so a capture there would show the last screen. `test_driver` untouched, so no `flutter test`; no README gap note. This PR's Android screenshot artifacts are the confirmation.
- T5 done: `CLAUDE.md` "Build & test" (runner, self-test, tablet shards, reported result, resets), `TASKS.md` (CI hardening and both "With CI hardening" lines ticked; new M3 line for the `speaker_cues_test` failure "setState() … called during build" in `caption_overlay.dart` seen in T1), `docs/architecture/architecture.md` §8 Testing (shards) and §11 (Android drive hang), `docs/log.md`. `document-with-okf` impact check: no further concept affected (no module page, ADR or evaluation describes the CI runner). Checks: OKF validator conformant (2 tolerated warnings), `check_boundaries.py` and `check_spdx.py` pass.
- Delivery (T6): intent: push `feat/ci-hardening` and open the PR to `main` (base 04d91b2).
- Delivery: intent: open the PR `ci: harden the platform test runner and split the iOS tablet suite` (body via pr-summary).
- Delivery: PR #67 opened: https://github.com/AlSherif/kritzel-theater/pull/67 (head 99bb03a). The notes after it stay local until the next code push (a notes-only push would restart the full matrix).
- `/code-review` medium on `origin/main...feat/ci-hardening` (head 99bb03a): 3 findings. Fixed: (1) a reported pass whose drive never got the result data saves no screenshot or summary line for that file: the runner now writes "no screenshot saved for <file>" to `results.txt` plus a workflow warning (self-test case updated so the fake, like the real hang, saves none); (2) Android `TIME_BUDGET` counts from the script's start, after the emulator's cold boot inside the same 70-min step: 3900 → 3500 s. Not fixed (3) "reset the device after a reported-result kill": T1 contradicts it: in run 49180105371 the files after the killed `app_test` passed normally, so the hang does not carry over; a reset would only cost time. Self-test passes with bash 3.2 and 5.3.
- Delivery: intent: push the review fixes (restarts the PR run).
- Delivery: pushed 32e782f (review fixes), PR body refreshed (links at 32e782f, review decisions). CI run 49331477603 (`checks`, with the runner self-test on Linux bash 5) success; Platform run 49331477690 (full matrix, 7 jobs incl. ios-test (tablet 1/2) and (tablet 2/2)) in progress at hand-back; the earlier runs on 99bb03a were cancelled by the push. Pending: Platform result, merge, close-out onto `feat/native-crash`.
- Platform run 49331477690: all green except `ios-test (phone 1/1)`, failed twice (attempts 1 and 3) in `stage_sets_from_image_test` "a stage set from an image (de)": `Bad state: No element` from `tapKey('libraryTab-images')` right after `tapKey('library')`. Reproduced on a local iPhone 18 Pro simulator (iOS 27.2, the model `pick_simulator.py phone` picks) with a temporary dump at that point (removed): cause is the orientation, not the language: the English variant runs first and plays the theater, which locks landscape and on close only releases the lock, so the simulator stays landscape (874 × 402) for the German variant; there the review's "saved" snack bar (U10, PR #64; key `reviewSaved`, bottom 334–402) still covers the lower half of home's library button (306–378) when the test taps its centre, so the tap hits the note and the library never opens; `waitFor` then timed out silently. Android rotates back and the iOS tablet's button sits higher, hence phone-only. Decision: a test-flow fix, not an app fix (the app behaves as designed: a transient Material note over the bottom; a person sees it and taps again or waits): the test waits until the note has gone (bounded 20 s, then asserts it is gone) before tapping "library"; the layout finding (note over "Bibliothek" in phone landscape) joins U13 in TASKS.md's UI design exploration line. `waitFor` now fails with "<finder> did not show within <limit>" in `stage_sets_from_image_test` and `wide_stage_sets_test` (same helper) and in `stage_preview_test` (its `tapKey` keeps the first, lenient wait with `orFail: false` before scrolling lists back to the top). Decision: fixed in this PR because only this PR runs the iOS jobs before the nightly. Checks: `dart format` clean, `flutter analyze` no issues, `flutter drive … stage_sets_from_image_test.dart` on the iPhone simulator: failed before the fix (reproduced twice), passed after it both from a landscape start and from a fresh boot (en in portrait, de in landscape, as in CI). `flutter test` not run: no `lib/` or `test/` change.
- Delivery: intent: push the fix (restarts the full Platform matrix of PR #67) and refresh the PR body.
- Delivery: pushed bf151e0 (fix) and 8eb0c1f (notes); PR #67 body refreshed (links at 8eb0c1f, iOS phone fix under Testing and Review Decisions). New runs: CI 49374757721, Platform 49374757626 (full matrix, queued at hand-back). Pending: Platform result, merge, close-out onto `feat/native-crash`.
- Owner-requested adjustment (owner via the coordinator, 2026-12-14, corrected the same day): iOS runs on GitHub only for the nightly `schedule` event, no longer for any pull request (native changes included), push or `workflow_dispatch` (Android only); on-demand iOS checks run locally on this machine's iPhone and iPad simulators (full suite for `ios/`, `pubspec.*` or plugin changes, otherwise the affected files) with the results in the PR; a failed nightly can be rerun with `gh run rerun` (keeps the schedule event). Reason (owner): nothing in the GitHub iOS jobs needs GitHub; the nightly keeps the clean-runner/other-Xcode check and the failure issue. Done: `platform.yml` (`ios-test`, `ios-build`: `if: github.event_name == 'schedule'`; header and `changes` comments; `platform-result` passes `EVENT` instead of `NATIVE`), `platform_result.sh` (iOS `success` on `schedule`, `skipped` otherwise; docs-only still all skipped), `classify_changes.sh` prints only `code` (the `native` output had no other user), `CLAUDE.md` "Targets" and "Build & test" (plus the one-file `flutter drive` command and `pick_simulator.py`), architecture §8, `docs/log.md`, the TASKS.md CI hardening line. Deviation from the plan's acceptance ("full matrix on this PR"): this PR's own run now skips iOS; the iOS check of the branch is the local one. Checks: result script on 6 cases (PR, dispatch, push → iOS skipped passes, iOS success on dispatch fails, schedule needs success, docs-only), YAML parses, `bash -n` both scripts, `check_spdx.py`, OKF validator conformant (2 tolerated warnings); actionlint not installed. Local iOS check of the stage-set fix: `stage_sets_from_image_test` passed in both languages on the iPhone 18 Pro (iOS 27.2; en portrait, de landscape, as in CI) and on the iPad Pro 13-inch (M5) (iOS 27.2; both portrait), the simulators `pick_simulator.py` picks.
- Delivery: intent: push the iOS-nightly change (reruns PR #67 with the new workflow: iOS jobs skipped, `platform` on Android) and refresh the PR body.
- Delivery: pushed 12a2075 (ci) and 25d9849 (docs; with the earlier local notes commit 65550cb); PR #67 body refreshed (links at 25d9849, iOS-nightly bullet, local iOS check, deviation note). New runs: CI 49376371326, Platform 49376371883 (iOS jobs skipped as intended, Android in progress at hand-back); 49374757626/49374757721 on 8eb0c1f were cancelled by the push. Pending: Platform result, merge, close-out onto `feat/native-crash`.
- Merge: PR #67 green after one rerun of `android-test (tablet)` (its first attempt hit the native SIGSEGV in `stage_preview_test` that plan 2, native-crash, addresses; Platform 49376371883 attempt 2: `platform` pass, iOS skipped as intended); merged with a merge commit as 615a828 by the coordinator, 2026-12-14.
- Done: CI hardening delivered (reported-result rule, Android reset, iOS tablet shards, `ios_settle.sh` removed, runner self-test), the iOS phone stage-set test fixed, iOS on GitHub only nightly (owner); merged as PR #67 (615a828). Not to be resumed.
