---
type: Plan
title: "M2 · Capture & extract · 3/8 · Theater hardening: per-scene image memory, a public test probe, the iOS launch hang"
description: The stage decodes backdrop drawings per scene instead of all up front and skips off-screen travel views; integration tests observe the stage through a small test probe exported by the theater barrel; the intermittent iOS simulator launch hang in CI is investigated to a documented root cause.
tags: [plan, theater, ci, performance, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T15:30:00Z }
contract_version: 3
plan_id: theater-hardening
milestone: M2
batch: "Capture & extract"
revision: 2
mode: detailed
baseline: 7e5240ef0f160863b9920721ce1540038281b53c
---
# M2 · Capture & extract · 3/8 · Theater hardening: per-scene image memory, a public test probe, the iOS launch hang

Ticket: none. TASKS.md, M1 follow-ups: "Theater memory: decode drawings per scene …", "Theater test hook
(`@visibleForTesting`) through the barrel …", "Root cause of the intermittent iOS simulator launch hang in CI". Added
to the M2 batch by the owner on 2026-12-08 ("as soon as possible"); its place in the order is in CLAUDE.md "Current
batch". Executed under the CLAUDE.md "Batch pipeline". Mode **detailed**: it changes the stage's image lifecycle, adds
a (test-only) public interface to `theater`, and touches the shared CI runner. The baseline is `main` when this starts.

## Outcome and scope
- **Outcome:** a show with several large family drawings keeps at most two scenes' drawings decoded; travel strips
  render only the views in sight; integration tests no longer import `theater/presentation/theater_game.dart`; the
  iOS launch hang has a documented cause (and a fix if one is within the runner or workflow).
- **Acceptance:** tests below; `platform.yml` green; the hang findings in `docs/log.md` and the PR.
- **Non-goals:** no change to the script model, the runner semantics, the stage geometry or the visuals.

## Repository and architecture
- `lib/features/theater/presentation/theater_game.dart`: `onLoad` decodes every cast sprite (`_sprites`) and every
  backdrop drawing of all scenes (`_drawings`, long side capped) before the show; sprites are released on removal;
  test getters (`views`, `curtainClosed`, `veilOpacity`, `activity`, `activityProgress`, `sceneIndex`) and
  `@visibleForTesting pauseWhen` are used by `integration_test/sample_show_test.dart` through a direct import.
- `TheaterScreen({script, language, images, voice})` in `theater_screen.dart`; barrel `lib/features/theater/theater.dart`.
- CI runner `.github/scripts/run_integration_tests.sh` (launch-hang guard: no "VM Service URL" within 120 s → kill,
  simulator reset, retry up to 2); drive logs in the `drive-logs-*` artifacts. Earlier evidence: after "Waiting for VM
  Service port" the log ends with "The log reader failed unexpectedly"; the app starts paused, so no Dart code runs.

### Behavior (binding)
- **Per-scene drawings:** cast sprites stay decoded for the whole show (small). Backdrop drawings (image backdrops,
  canvas item figures, travel tiles) are decoded for the current scene and prefetched for the next one while the
  current one plays; drawings no scene from the current one onward needs are released (`Image.dispose`). Before the
  first scene, `onLoad` decodes scene 1 and starts scene 2. `beginScene(i)` waits for scene i's drawings at most
  1.5 s, then plays with paper for any still missing (it never stalls the show). Replay starts the cycle again.
- **Off-screen travel views:** during a travel only the strip views that intersect the stage (plus one ahead) are
  rendered; the others are not mounted (or not rendered) until they come into view.
- **Test probe:** `abstract interface class TheaterProbe` (exported from the barrel, annotated
  `@visibleForTesting`) with read-only `sceneIndex`, `activity`, `activityProgress`, `curtainClosed`, `veilOpacity`,
  plus `pauseWhen(bool Function(TheaterProbe) condition)`. `TheaterScreen` gets an optional
  `@visibleForTesting void Function(TheaterProbe probe)? onProbe`, called once the stage is loaded. Widget and
  integration tests use the probe instead of importing presentation files of `theater`; Flame unit tests inside
  `test/features/theater/` may keep using the game directly.
- **iOS hang investigation (time-boxed):** at most **three** CI experiments, each a commit to this branch:
  1. capture evidence on every launch hang: simulator logs for the app around the hang (`xcrun simctl spawn <udid>
     log show --last 3m` filtered to the Runner process and to `flutter`), whether the app process is running
     (`xcrun simctl spawn <udid> launchctl list` or equivalent), into the `drive-logs-*` artifact;
  2. and 3. test the most likely cause the evidence points to (for example the log reader dying while the VM service
     is up; launching with an explicit VM service port; waiting for the simulator to settle after boot) and keep what
     lowers the hang rate across the platform runs of this branch.

  Success is a documented cause with evidence. A fix is kept only if it stays in the runner script or the workflow and
  doesn't weaken the "a failing test is never retried" rule; otherwise the guard stays as it is.

### Diagram
```mermaid
sequenceDiagram
  participant R as TimelineRunner
  participant G as TheaterGame (changed)
  participant C as drawing cache (new)
  G->>C: onLoad: decode scene 1, prefetch scene 2
  R->>G: beginScene(1)
  G->>C: wait for scene 1 (≤ 1.5 s)
  G->>C: prefetch scene 2, release unused
  R->>G: beginScene(2)
  G->>C: wait for scene 2, prefetch scene 3, release scene 1 drawings
```
Copied (unmarked) into `docs/modules/theater.md` in T4.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Memory window | current + next scene | Prefetch hides decode time; a story has at most 3 scenes, but family drawings are up to 2048 px each | planner |
| Missing drawing at scene start | wait ≤ 1.5 s, then paper | The show must not stall; paper is the existing fallback | planner |
| Test access | `TheaterProbe` via `onProbe`, `@visibleForTesting` | Keeps `presentation/` private to the module; no production caller | owner follow-up, planner |
| Hang work | three experiments, cause documented | Each experiment costs a ~35-minute run; the guard already keeps CI green | planner |
| CocoaPods files (T6) | commit `ios/Podfile.lock`, `project.pbxproj`, `contents.xcworkspacedata` as the owner's `flutter run` left them | flutter_tts needs CocoaPods next to the Swift package manager; Flutter recommends committing them | owner, revision 2 |
| Docs-only PRs (T7) | `changes` job + aggregate required check `platform` in `platform.yml`; device jobs skipped when every changed file is docs-only | Workflow-level `paths-ignore` would never report the required check; one aggregate check keeps the ruleset simple | owner, revision 2 |

## Tasks
### T1 — Per-scene drawings and travel views
- Paths: `lib/features/theater/presentation/` (new drawing cache, `theater_game.dart`, travel/backdrop components).
- Tests in `test/features/theater/`: with a 3-scene script and counting fake images, at most two scenes' drawings are
  decoded at any time and released ones are disposed; scene 2 is ready when it begins (prefetch); a slow image (never
  completes) gives paper after 1.5 s of game time and the show continues; replay decodes again; during a travel only
  views in sight (plus one) are rendered.
- Check: `flutter test test/features/theater` → all pass.

### T2 — Test probe
- Paths: `lib/features/theater/presentation/theater_probe.dart` (or inside `theater_game.dart`), `theater_screen.dart`,
  barrel; `integration_test/sample_show_test.dart` and any widget tests outside `test/features/theater/` switch to the
  probe.
- Check: `grep -rn "theater/presentation" integration_test test/app` → no matches; `flutter test` → all pass.

### T3 — iOS launch hang
- Paths: `.github/scripts/run_integration_tests.sh`, `.github/workflows/platform.yml` (only what the experiments need).
- Record each experiment (what changed, runs, hang count, evidence) in the execution notes as it finishes.
- Check: the runner's local fake-`flutter` test cases (as earlier plans did) still pass; `platform.yml` green.

### T4 — Docs
- `docs/modules/theater.md` (image lifecycle with the diagram, the probe), `docs/log.md` (hang findings),
  architecture §11 (the voice-and-sync and CI notes if affected), `TASKS.md` (tick the three lines, link this plan).

### T6 — Commit the CocoaPods integration (revision 2)
- Paths: `ios/Podfile.lock`, `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner.xcworkspace/contents.xcworkspacedata`,
  exactly as in the working tree, staged by path, one separate commit
  `build(app): commit the CocoaPods integration of the iOS project`.
- Check: `ios-build` and the iOS test jobs stay green. If CI's `pod install` changes them again, note it; don't fight it.

### T7 — One aggregate required check for `platform.yml` (revision 2)
- A `changes` job (plain git, no new third-party action): on `pull_request` it diffs
  `github.event.pull_request.base.sha...HEAD` and sets `code=false` only when every changed file is docs-only
  (`docs/**`, root `*.md` files, `.github/ISSUE_TEMPLATE/**`, `.github/pull_request_template.md`, `cla/**`, `LICENSE`);
  anything else or any doubt sets `code=true`; `push` and `workflow_dispatch` always `code=true`.
- The six existing jobs get `needs: changes` and `if: needs.changes.outputs.code == 'true'`, names unchanged.
- A final job id `platform-result`, name `platform`: needs all six plus `changes`, `if: always()`; fails when any
  needed job is `failure` or `cancelled` or `changes` didn't succeed; passes when all six succeeded or all were skipped
  by the docs-only rule; one job-summary line (`tests ran` / `skipped: docs-only`). No workflow-level `paths-ignore`.
- Checks: local script tests of the classifier on fixture file lists; on this PR `platform` green with the tests run;
  `actionlint` only if already available locally.
- Docs: CLAUDE.md "Build & test" platform paragraph (one sentence); `TASKS.md` M0 line "Skip the device tests for
  docs-only PRs …" ticked, noting the owner still swaps the required checks; `docs/log.md`.
- Owner step (pending, in the PR body): after the merge, replace the six platform required checks in the "Protect main"
  ruleset with the single check `platform`, keeping `checks`.

### T5 — Delivery (batch pipeline)
Branch `feat/theater-hardening` (prepared by the previous close-out, or from `main`). CLAUDE.md batch pipeline;
close-out onto the next plan's branch in the batch order.

## Verification
Local gates; `ci.yml` and `platform.yml` green; the sample show screenshots unchanged in content; hang findings in the
PR. Manual (owner, pending): the sample show on a real device still plays smoothly through all scenes.

## Authority
Edits to the paths in T1–T4 and adjacent tests; the checks above. Agreed extensions (owner, 2026-12-08, added to the
M2 batch): **no dependency changes**; **external runs:** GitHub Actions runs on this branch and PR (including the up
to three experiment runs), `gh run download` and job-log reads; **VCS and remote:** branch `feat/theater-hardening`,
commits, push, one PR to `main`, CI status reads, committing the owner's CocoaPods integration files (T6), merge with a merge commit after green CI, local branch deletion,
`main` pull, prune, creating the next plan's local branch for the close-out; **judgement** as in the CLAUDE.md batch
pipeline. No force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08; revision 2 (T6, T7), 2026-12-08. (Added to the M2 batch; executed under the CLAUDE.md "Batch pipeline".)

## Execution notes (nonbinding)
- Start 2026-12-08 on local `feat/theater-hardening` (= `main` 83885eb + 3 unpushed drawing-library close-out commits). Baseline 7e5240e is older than `main`; the commits since touch none of the theater code, only `integration_test/sample_show_test.dart` (4 lines) and `test/app` (demo images), so the plan holds. Pre-existing uncommitted changes, not mine, never staged: `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner.xcworkspace/contents.xcworkspacedata` (modified), `ios/Podfile.lock`, `samples/` (untracked).
- Revision 2 (T6, T7) relayed by the orchestrator from the owner, 2026-12-08; plan file updated accordingly. The pre-existing `ios/` files now belong to T6.
- T1 done (1b6a4d9): `presentation/scene_drawings.dart` (new `SceneDrawings`: request/ready/retain, released images disposed on the next frame after removed views left the tree, late decodes of released images disposed at once), `theater_game.dart` (cast sprites for the whole show; scenery images = image-backdrop drawings + canvas item figures outside the cast, for backdrop and travel tile; window = current + next scene, released after the transition; `beginScene` synchronous when ready, else waits ≤ 1.5 s game time then paper; travel strip views built and mounted only in sight plus the next). Tests: new `test/features/theater/scene_images_test.dart` (6), travel tests in `scenery_test.dart` adapted to the mounted-views rule, `test/app/sample_show_test.dart` gives real time per frame (prefetch decodes need it). Decisions: after the last scene the "next" is the first (prefetch for a replay; keeps the two-scene window) — reason: "Replay starts the cycle again" without a stall; release happens after the transition rather than at its start — reason: the outgoing views still draw the old images, and it keeps the window at two scenes. `flutter test test/features/theater` → all pass.
- T2 done (6e2a242): `TheaterProbe` (`@visibleForTesting`) lives in `presentation/theater_probe.dart` as a `part of 'theater_screen.dart'` with a private adapter `_GameProbe` — reason: `@visibleForTesting` on the interface makes any non-test library that implements or names it a lint warning, so the game can't implement it; `StageActivity` stays in `theater_game.dart`, barrel exports `StageActivity, TheaterProbe, TheaterScreen`. `TheaterScreen.onProbe` as planned; added `resume()` to the probe (the test must continue the show after a paused screenshot) and `@visibleForTesting static TheaterScreen.probeOf(context)` — reason: the integration test opens the screen through `KritzelTheaterApp`, which can't pass `onProbe` without naming the test-only type in `lib/app`. `grep -rn "theater/presentation" integration_test test/app` → none; `flutter test` → 274 pass; analyze, format, boundaries, SPDX clean.
- T3 experiment 1 (05c4711, e7192f7, placement fix 70017a5): `run_integration_tests.sh` runs `$HANG_EVIDENCE` (≤ 90 s, perl alarm) before killing a launch-hung attempt, output `<log>.hang-evidence.txt` in the drive-logs artifact; new `.github/scripts/ios_hang_evidence.sh` (host `ps` of `Runner.app/Runner`, simulator `launchctl list` for UIKitApplication jobs, `sample` of the app process 2 s, simulator `log show --last 3m` for Runner/Flutter/Dart VM/debugserver). Fake-`flutter` cases rerun: launch hang→pass (evidence written), 3 launch hangs (evidence ×3, no 4th try), fail (not retried), timeout→pass, no evidence var, evidence that hangs (killed by the alarm, run goes on). Pre-existing, not changed: the `sleep 300` of a finished reset's watchdog stays orphaned until it ends (harmless). Slip: commit e7192f7 also carries `classify_changes.sh`/`platform_result.sh` (T7, staged early) and put the env line in the wrong job; the next commit fixes the placement (no history rewrite).
- T6 done (8c0f092): the three CocoaPods files committed as they were in the working tree.
- T7 done (0a72db4): `changes` job (plain git diff `base.sha...HEAD`, `.github/scripts/classify_changes.sh`), the six jobs `needs: changes` + `if: code == 'true'`, `platform-result` (name `platform`, `if: always()`, `.github/scripts/platform_result.sh`, summary line). Local checks: classifier on 10 fixture lists and result script on 8 cases → all as expected; YAML parses; actionlint not installed (not run). CLAUDE.md platform paragraph: one sentence.
- Intent: first push of `feat/theater-hardening` to `origin` (carries the 3 drawing-library close-out commits) and one PR to `main`.
- Pushed `feat/theater-hardening` (head 966c440); PR #12 https://github.com/AlSherif/kritzel-theater/pull/12 opened.
- T4 partly done: theater module page (image lifecycle with the diagram, probe, travel views), architecture §8 Testing (platform check, probe), TASKS.md (M0 docs-only line, M1 toolchain line, the two theater follow-ups). Open: docs/log.md and §11 with the hang findings, the hang line in TASKS.md. Code review (/code-review medium) started in the background on main...feat/theater-hardening.
- T3 evidence extended (a5d6bb5): the hang evidence also lists the app's listening TCP ports (is the Dart VM service up?) and the host's log reader processes (`simctl spawn … log stream`). Experiment 2 (9418ecc), chosen from the earlier evidence ("The log reader failed unexpectedly" right after "Waiting for VM Service port"): `.github/scripts/ios_settle.sh` after every simulator boot and in DEVICE_RESET waits until the simulator's `log show` answers (≤ 120 s), then 20 s settle. Tested locally with a fake `xcrun` (fails twice, then answers). Shares the platform run with T1–T7 (the first run, 48097291825, was superseded by this push after ~8 min; its Android/changes jobs had started, no iOS job had).
- Intent: second push (evidence + experiment 2 + T4 docs + notes).
- Pushed head 3abf31e (correction: run 48097291825 was superseded after ~2 min, not ~8). Platform run 2 = 48097749186 (T1–T7 + evidence + experiment 2). RESUME POINT: wait for run 48097749186 and the CI run on 3abf31e; download `drive-logs-ios-*` artifacts (by artifact id via the API) and read any `*.hang-evidence.txt` and the results.txt hang lines; apply confirmed `/code-review` findings (review was started on main...feat/theater-hardening at ~16:45; rerun it if its result is lost); then write the hang findings into `docs/log.md`, architecture §11, TASKS.md hang line and the PR body; experiment 3 only if the evidence calls for it; then merge per the batch pipeline.
- CI run 48097748658 (ci.yml, 3abf31e): success. `/code-review` medium on main...HEAD: 7 findings. Fixed: (important) docs-only classifier fed by `git diff` with rename detection would let a move of code into docs/ skip the tests → `--no-renames` (1308ab6); evidence command's 90 s alarm killed only bash → own process group, whole group killed (fake-`flutter` rerun: evidence with a hanging child, no strays) and `ios_settle.sh` no longer claims an answer after its timeout (c22fa10); `onProbe` ran before `_play()` → show starts first (6508b7b); pre-existing unbounded first-scene wait in `onLoad` and the late-image-stays-paper behaviour documented on the module page (f6f3067; both match the plan's binding behaviour, no code change). Not fixed (not confirmed): real-time cost of `runAsync` per frame in `test/app/sample_show_test.dart` — measured: the whole test/app suite runs in ~5 s locally (100 ms frames, not 16 ms). Local: format, analyze, `flutter test test/features/theater` (101) pass.
- Intent: third push (review fixes); supersedes platform run 48097749186.
- Pushed head 1feed4d. Runs: CI 48098636614, Platform 48098636925 (run 2, 48097749186, superseded). RESUME POINT: wait for Platform 48098636925 and CI 48098636614; download the `drive-logs-ios-*` artifacts by id (`gh api repos/AlSherif/kritzel-theater/actions/runs/48098636925/artifacts`, then `gh api .../actions/artifacts/<id>/zip > x.zip` into a fresh scratch dir), read `results.txt` hang lines and any `*.hang-evidence.txt`; if a job failed only from the launch hang: `gh run rerun 48098636925 --failed` and record it. Then: hang findings into `docs/log.md`, architecture §11, the TASKS.md hang line, the PR body (incl. experiment 3 only if evidence calls for it; otherwise say experiment 2 kept/dropped by the evidence), merge with a merge commit once all required checks are green, cleanup and close-out onto `feat/drawing-capture` per CLAUDE.md.
- Runs on 1feed4d: CI 48098636614 success; Platform 48098636925 success, all 8 jobs (incl. `changes`, `platform`; `ios-build` green with the committed CocoaPods files, no CI-side change observed); CLA success. Superseded: runs 48097291825/48097291822 (966c440) and 48097749186 (3abf31e; its `platform` job reported failure because the others were cancelled — expected with `if: always()`). Hang occurrences: 1 — `ios-test (phone)`, `app_test` attempt 1, retried after the reset, passed (tablet: 0; no rerun needed).
- T3 findings (artifact `drive-logs-ios-phone`, id 16186648860): app running and idle (sample), Dart VM service listening on 127.0.0.1:56259, simulator log has "The Dart VM service is listening" at 16:07:13.039; the tool's `simctl spawn … log stream` (requested 2 ms after `simctl launch`, which took 5 s) started inside the simulator only at 16:07:13.417, 378 ms after that one-time line, so the tool never saw it. "The log reader failed unexpectedly" appears only at the guard's kill. Cause: race in the Flutter tool between the app's VM service line and the late start of its log stream on a busy simulator. No runner/workflow fix can hand the URL to the running tool: guard kept as it is. Experiment 2 (settle) did not prevent the hang (the reset log shows the settle ran; the hang came after the boot-time settle) → kept for now, removal filed as a follow-up (deviation from "keep only what lowers the rate": removing it costs one more ~35-min platform run). Experiment 3 not run (cause found; nothing in scope to test). Side note: the reset's `simctl shutdown` returned before the boot, which then said "already booted".
- Decision: the findings docs (`docs/log.md`, architecture §11, TASKS.md) go into the close-out branch (docs-only; pushing them here would rerun the six required platform jobs). PR body updated with the findings.
- Intent: merge PR #12 with a merge commit (head 1feed4d, all required checks green).
- Merged PR #12 as f8c0e1e (merge commit); `main` pulled, remote branch deleted by GitHub, `git fetch --prune` done. Close-out on local `feat/drawing-capture` (from `main` f8c0e1e): notes commits cherry-picked, hang findings in `docs/log.md`, architecture §11 and TASKS.md (hang line ticked, settle-removal follow-up added); local `feat/theater-hardening` deleted with `-D` after checking only this plan file differed. Pending for the owner: swap the six platform required checks for `platform` in the "Protect main" ruleset; manual real-device run of the sample show.
- Done: ready-for-review → merged, 2026-12-08. Not to be resumed.
