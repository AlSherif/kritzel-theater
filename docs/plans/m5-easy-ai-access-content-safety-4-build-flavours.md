---
type: Plan
title: "M5 · Easy AI access & content safety · 4/8 · Build flavours: Play and F-Droid"
description: "Fourth plan of the batch (decision 10, ADR-0027 decision 6): Android gets the product flavours play and fdroid; two Dart entry points (lib/main.dart for Play and iOS, lib/main_fdroid.dart) choose the store build's wiring, so Play-only Dart packages and native libraries (Play Integrity, Play Billing; added by plans 6 and 7) never reach the F-Droid build; a prepare script removes the Play-only packages from the F-Droid build tree; a CI job builds the F-Droid APK and fails when it holds Google proprietary classes; a guard test keeps Play-only imports out of what main_fdroid.dart reaches. iOS keeps one build. No feature change, 0 USD."
tags: [plan, build, flavours, android, fdroid, play, ci, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: build-flavours
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 4/8 · Build flavours: Play and F-Droid

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 4. Inputs: decision 10 (owner, 2026-12-21:
"10. okay": a Play and an F-Droid flavour, F-Droid keeps the own key and the own endpoint without Kritzel AI, purchases
or Play Integrity, iOS one build), [ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md) decision 6,
CLAUDE.md's hard rule "F-Droid-friendly", the [easy AI access](../evaluations/easy-ai-access.md) report's L9, L12 and
I8 (one switch for D4's per-flavour asset sets too). Mode **detailed**: the build, CI and every Android command change.

**When and where:** after plan 3 is merged; worktree `../kritzel-theater-next`, branch `feat/build-flavours`. Before
plan 6 (Play Integrity) and plan 7 (Play Billing), which put Play-only code into the `play` flavour.

## Outcome and scope
- **Outcome:**
  - `android/app/build.gradle(.kts)` declares the flavour dimension `store` with `play` and `fdroid` (same
    `applicationId`; `fdroid` adds nothing proprietary);
  - `lib/main.dart` (Play and iOS) and `lib/main_fdroid.dart` (F-Droid) call one `runKritzelTheater(StoreBuild)` in
    `lib/app/`;
  - `StoreBuild` (`play`, `appStore`, `fdroid`) is passed to `appOverrides()`, which wires the store-only adapters
    only for the store builds (nothing yet; plans 6 and 7 add them through `lib/app/store_wiring.dart`, imported only
    by `lib/main.dart`);
  - `fdroid/play_only_packages.txt` lists the Dart packages the F-Droid tree must not contain (empty now; plan 7 adds
    `in_app_purchase` and its platform packages);
  - `scripts/fdroid_prepare.py` removes them from `pubspec.yaml` in a build tree and checks that
    `lib/main_fdroid.dart`'s import closure doesn't need them;
  - CI builds both APKs;
  - every Android command in CI and the docs names its flavour.
- **Acceptance:**
  - `flutter build apk --debug --flavor play` and `flutter build apk --debug --flavor fdroid -t lib/main_fdroid.dart`
    (after the prepare script on a copy) both succeed locally and in CI;
  - the F-Droid APK contains no class under `com/google/android/gms`, `com/google/android/play`,
    `com/android/billingclient` or `com/google/firebase` (checked from the APK's dex);
  - the guard test fails when a file reachable from `lib/main_fdroid.dart` imports a listed package or
    `lib/app/store_wiring.dart`;
  - the device tests run on the `play` flavour unchanged;
  - iOS builds and runs as before (no Xcode schemes);
  - all gates.
- **Non-goals:**
  - no Play Integrity or billing code (plans 6, 7);
  - no F-Droid metadata texts (plan 8);
  - no per-flavour asset sets (D4's delivery line; this plan leaves room: `assets` stay shared, a per-flavour list is
    a later change of `StoreBuild`'s wiring);
  - no submission to F-Droid (after the beta, owner).

## Repository and architecture
- Today: no flavours; `lib/main.dart` → `lib/app/app.dart`, `appOverrides()` in `lib/app/app_overrides.dart`; Android
  builds in `.github/scripts/android_build.sh` (`flutter build apk <args>`), device tests in
  `.github/scripts/run_integration_tests.sh` and `write_test_entry.sh`, jobs in `.github/workflows/platform.yml`; local
  commands in `CLAUDE.md` "Build & test"; native code home rule in `test/architecture/channel_home_guard_test.dart`.
- **Native Play-only code** lives in `android/app/src/play/` (Kotlin, flavour source set) with
  `playImplementation(...)` dependencies; the channel home guard learns that a channel's native side may sit in a
  flavour source set.
- **Dart Play-only code** sits in the owning module's `data/` (e.g. `ai_access/purchases/data/store/`), imported only
  by `lib/app/store_wiring.dart`; the module's barrel exports only ports and pure types, never the store adapters (the
  F-Droid closure must not reach them).
- **Why two entry points:** Flutter registers every plugin in `pubspec.yaml` for every flavour, so a Play-only plugin
  must leave the F-Droid tree's `pubspec.yaml`, and no compiled Dart file may import it. A `--dart-define` alone can't
  remove an import.

```mermaid
flowchart LR
  mainp["lib/main.dart (changed)"] --> run["runKritzelTheater(StoreBuild) (new, lib/app)"]
  mainf["lib/main_fdroid.dart (new)"] --> run
  mainp --> sw["lib/app/store_wiring.dart (new, empty now)"]
  run --> ov["appOverrides(storeBuild) (changed)"]
  prep["scripts/fdroid_prepare.py (new)"] -->|removes| pkgs[("fdroid/play_only_packages.txt (new)")]
  ci["platform.yml: android-build play + fdroid (changed)"] --> prep
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Flavours | Android `play` and `fdroid`, dimension `store`; iOS one build (`StoreBuild.appStore` from `lib/main.dart` on iOS) | Decision 10; App Attest is Apple's own, so iOS needs no split | owner |
| 2. Excluding Play-only packages | Two entry points plus the prepare script and a guard test | Flutter has no per-flavour plugin list; a separate pubspec per flavour would fork dependency resolution; patching only in F-Droid's build recipe would leave it untested here | isaqb |
| 3. Same application id | Both flavours `app.kritzeltheater.kritzel_theater` | F-Droid signs with its own key, so the two can't be installed over each other anyway; one id keeps deep links and the OAuth callback the same | judgement |
| 4. Default flavour for local runs | `flutter run --flavor play` on Android (documented); iOS without `--flavor` | Flutter needs `--flavor` once flavours exist on Android | Flutter |
| 5. F-Droid in CI | A new job `android-build (fdroid)` on pull requests: prepare a copy, build debug, inspect the dex; not a device test job | The F-Droid build must keep building; its behaviour is the same app minus store code, covered by the unit tests of `appOverrides(StoreBuild.fdroid)` | CLAUDE.md |

## Tasks
### T1 — Gradle flavours and entry points
- `android/app/build.gradle(.kts)`: `flavorDimensions += "store"`, `play`, `fdroid`; `android/app/src/play/` and
  `src/fdroid/` kept with a `.gitkeep`; `lib/main_fdroid.dart`, `runKritzelTheater`, `StoreBuild`,
  `appOverrides(storeBuild)` (tests: fdroid wires no store adapter, play and appStore wire the store wiring's set).
- Check: both local builds (Acceptance); `flutter test test/app/`.

### T2 — The prepare script and the guard
- `fdroid/play_only_packages.txt`, `fdroid/README.md` (what the F-Droid build is), `scripts/fdroid_prepare.py`
  (works on a given directory, never on the checkout unless asked; `--check` mode for CI), a Dart test
  `test/architecture/fdroid_closure_test.dart` (walks `lib/main_fdroid.dart`'s import closure, like the boundary
  checker, and fails on a listed package or `store_wiring.dart`); the channel home guard accepts
  `android/app/src/play/`.
- Check: the script's self-test (a temp tree with a fake package); `flutter test test/architecture/`.

### T3 — CI and scripts
- `android_build.sh` passes `--flavor play` where it builds for tests; `run_integration_tests.sh` and
  `write_test_entry.sh` accordingly (their self-test `test_run_integration_tests.sh` updated); `platform.yml`: the
  `android-build` job's artifact named for `play`, the new `android-build (fdroid)` job (prepare, build, dex check with
  `apkanalyzer dex packages` or `dexdump`), counted by the aggregate `platform` job; actions pinned by SHA as in
  `ci.yml`.
- Check: the scripts' self-tests in `checks`; the PR's Platform run green with both builds.

### T4 — Docs and delivery
- `CLAUDE.md` "Build & test" (`flutter run --flavor play`, the F-Droid build commands) and "Platform tests";
  architecture §2 or §8 ("Builds": the two flavours, what each contains), `fdroid/README.md`, `TASKS.md`,
  `docs/log.md`.
- Batch pipeline; next branch `feat/key-service`.

## Verification
All gates of CLAUDE.md "Build & test" with the flavour; the PR's Platform run (Android phone and tablet shards on
`play`, both APK builds). Deferred: none (the nightly iOS run covers iOS unchanged).

## Authority
Repository edits in `android/**`, `lib/main.dart`, `lib/main_fdroid.dart`, `lib/app/**`, `fdroid/**`, `scripts/**`,
`.github/**`, `test/**`, `integration_test/**`, `docs/**`, `CLAUDE.md`, `TASKS.md`. No new dependency (the dex check
uses the Android SDK tools present on the runner). VCS writes as the batch pipeline describes. Changing the required
checks of the `main` ruleset is the owner's step: the new job reports through the aggregate `platform` check, so none
is needed. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: two entry points and a
closure guard instead of a forked pubspec; Play-only code only in the composition root's store wiring and in flavour
source sets). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-21): **approved by the owner** with the batch on PR #163, in these words:

> "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
> audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the see
> the effort and barriers etc.
> Language check: the check should first run on the prompt or rather on the data package that is sent to AI before it
> is sent (block the request and propose a solution based on where the bad language was found). only after that we
> send and check the response
> scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
> have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
> check if ios and android offer anything in that regard.
> The rest as recommended."

"The rest as recommended" settles the open points: the licence exception for Google's Play Integrity and
Play Billing libraries in the `play` flavour only; decision 11 (free models only with an own key, through the
setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
stories a month"; Q1–Q8 as recommended (Q3 replaced by the image answer). The image check left the batch (it runs
only on export or upload, planned after its spike), so the batch has 8 plans and the privacy plan is now plan 8.
This revision: the F-Droid texts' plan is plan 8; the numbering. No change of scope.

## Execution notes (nonbinding)
- Start 2026-12-25 on `feat/build-flavours` (from main `8dfab3f5`, with plan 3's two closing notes commits); no
  uncommitted changes before the first edit.
- T1 done: flavour dimension `store` with `play` and `fdroid` (`android/app/build.gradle.kts`, `src/play/` and
  `src/fdroid/` with `.gitkeep`); `StoreBuild` (`lib/app/store_build.dart`), `runKritzelTheater` (`lib/app/run_kritzel_theater.dart`,
  the former body of `main`), `lib/main.dart` (`StoreBuild.ofStoreEntry(defaultTargetPlatform)` and `storeOverrides()`)
  and `lib/main_fdroid.dart`; `appOverrides(storeBuild:, storeWiring:)`. Decisions: `appOverrides` takes the store
  wiring as a list from `lib/main.dart` instead of importing `store_wiring.dart` (it is reached by the F-Droid entry);
  `storeBuild` is required so no caller forgets it; the integration tests' start helper wires as `lib/main.dart` does
  (store build of the platform plus `storeOverrides()`); `lib/main_fdroid.dart` joins `compositionRoots` in
  `architecture-rules.json`. `flutter build apk --debug --flavor play` built `app-play-debug.apk` locally;
  `flutter test test/app/` passed (148).
- T2 done: `fdroid/play_only_packages.txt` (empty), `fdroid/README.md`, `scripts/fdroid_prepare.py` (prepare a tree,
  `--check`, `--self-test`), `scripts/check_fdroid_apk.py` (the dex check, `--self-test`), the guard
  `test/architecture/fdroid_closure_test.dart`, both self-tests in `ci.yml`'s `checks`. Decisions: the dex check is
  a small standard-library Python reader of the APK's `classes*.dex` class definitions instead of `apkanalyzer` or
  `dexdump` (runs and self-tests anywhere, no SDK path guessing; it agreed with `dexdump` on the Play APK: 14,877
  classes) and counts only defined classes (Flutter's embedding refers to Play Core classes for deferred components
  without carrying them); the prepare script refuses a git checkout (a tree with `.git`) without `--in-place`
  rather than only "this checkout" (a copy carries the script too; CI and F-Droid's build server pass
  `--in-place` in their disposable checkouts); after preparing, `--check` also fails when `pubspec.lock` still holds
  a listed package (pulled in by another one); the channel home guard is unchanged: it checks only the Dart side,
  which stays in a module's `data/` for flavour code too (the native side's home in `src/play/` is documented in
  architecture §8). Local: `fdroid_prepare.py` on a copy of the worktree (nothing to remove, check ok, 555 files
  reached), but building in that copy failed on the copied OpenCV CMake cache (absolute paths), so the F-Droid APK
  was built in the worktree (`flutter build apk --debug --flavor fdroid -t lib/main_fdroid.dart`, identical tree
  while the list is empty): 14,877 classes, none forbidden; CI's `android-build (fdroid)` covers the prepared tree.
- T3 done: `platform.yml`: `android-test` warms `--flavor play` and runs every file on `app-play-debug.apk`
  (`FLAVOR: play` for the per-file rollback); `android-build` is a matrix `android-build (play)` /
  `android-build (fdroid)` (the F-Droid leg prepares the checkout in place, `flutter pub get`, `--check`, builds
  `--flavor fdroid -t lib/main_fdroid.dart`, runs `check_fdroid_apk.py`); artifacts `kritzel-theater-android-<flavour>-debug`;
  `android_build.sh` refuses arguments without `--flavor`; `run_integration_tests.sh` takes `FLAVOR` for a build per
  file (self-test cases `flavor`, `no_flavor`); `dev_build.py` builds and runs `--flavor play` on Android (`run` asks
  `flutter devices` whether `-d` is iOS); `check_release_bundle.py` and `push_test_pack.py` docstrings name the
  flavoured paths. Decisions: one matrix job instead of a second job (no duplicated steps; `platform` counts both legs
  through `needs.android-build.result`, so `platform_result.sh` and the required checks stay as they are); only the
  play leg saves the native and Gradle caches (two legs would race for one key); the F-Droid leg prepares CI's own
  disposable checkout (`--in-place`) instead of a copy, so the restored caches and fetched assets keep their paths;
  `flutter drive --use-application-binary` needs no flavour (checked locally). Local checks: the runner's self-test
  passed; on an Android emulator (agent AVD `kt_langcheck_phone`, arm64, cold boot, animations off) the suite entry
  built with `--flavor play` and `SHARD=1/12` ran 3 files on it, all passed (ai_scan, manual_adjustment,
  segmentation); the F-Droid debug APK installed and started to the home screen with no crash.
- T4 done: architecture §2 and §8 ("Builds", native code in `src/play/`), the module pages' wiring mentions
  (`runKritzelTheater`), CLAUDE.md "Build & test" and "Platform tests", README, `fdroid/README.md` (with what stays
  open before a submission: ONNX Runtime's prebuilt libraries, the assets fetched at build time), `TASKS.md` (line
  ticked; the release-APK follow-up says it is not part of this plan: its CI builds debug APKs), `docs/log.md`;
  docs validator conformant (3 old warnings).
- Code review (`/code-review` medium on the branch, 1 finding, fixed): `dev_build.py run` without `-d` (or with an
  iOS device it couldn't look up) always added `--flavor play`, which fails on iOS; it now asks `flutter devices` for
  the platform of `-d` or of every connected mobile device, adds the flavour for Android, none for iOS, and none with
  a note when it can't tell.
- Gates on the branch: format, analyze, boundaries (and self-test), SPDX, licences, build_runner (no change) passed;
  `flutter test`: 4,436 passed, 28 skipped, 1 failed: `test/core/parent_gate_test.dart` "every key fits whole, nothing
  to scroll (small phone landscape, de)" fails by chance (2 of 3 runs of the file alone): the gate's random maths
  question (plan audience-setting) sometimes needs 11 px of scrolling in German on a small phone in landscape; not
  touched by this plan (lib/core), reported for a follow-up. Intent: push `feat/build-flavours` and open the PR (not
  merged by this session).
- Pushed `feat/build-flavours` at `6c77d76e`; PR #203 opened (https://github.com/AlSherif/kritzel-theater/pull/203), not merged by this session.
- CI on `6c77d76e`: CI run 51694836707 (`checks` green, 27 min; the parent gate flake did not hit) and Platform run 51694836733 green: `android-build (play)` and `android-build (fdroid)` (prepared, built offline, 14,878 classes, none forbidden), all six Android device shards on `play`, `platform` passed. Not merged by this session; these notes stay local (no notes-only push on a green head).
- Done: merged as PR #203 (merge commit 7ce5b434) on 2026-12-25 by the coordinator; CI and Platform green at 6c77d76e (both android-build legs, six Android device groups); 0 USD. Not to be resumed.
