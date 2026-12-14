---
type: Plan
title: "M3 · Stable base & AI access · 2/4 · OpenCV buffers that outlive their Mats (native crash)"
description: "Finds and fixes the cause of the SIGSEGV during scan/cut-out on the Android emulator and of the flaky `opencv_figure_cutter_test`: pixel data read from temporary OpenCV Mats the garbage collector may already have freed; one helper owns every Mat and every pixel copy, a guard test keeps raw `.data` reads out of the code, and a stress test checks byte-identical results under GC pressure and in parallel isolates; the OpenCV files move into `drawings/data/imaging/` and the module page gets a level-2 view."
tags: [plan, drawings, opencv, ffi, memory, flaky-test, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T16:00:00Z }
contract_version: 3
plan_id: native-crash
milestone: M3
batch: "Stable base & AI access"
revision: 2
mode: detailed
baseline: fdfe8e1
---
# M3 · Stable base & AI access · 2/4 · OpenCV buffers that outlive their Mats (native crash)

Ticket: none. TASKS.md, M3: "**Own small plan, early in M3**: Native crash (SIGSEGV in a DartWorker isolate) … in
`stage_preview_test`" and, moved here from CI hardening by the planning session (2026-12-14, same suspected cause):
"`opencv_figure_cutter_test` … failed once in the `checks` job of PR #62 (mask bytes differ)". Batch plan 2 of 4.
Also, from the architecture check (2026-12-14): the OpenCV files move into `drawings/data/imaging/` and the
`drawings` module page gets a level-2 view, because this plan already touches every one of those files and the
batch "AI scan" adds the next responsibility to `drawings` (T4). Mode **detailed**: native memory safety across
isolates, in every OpenCV file of `drawings/data`.

## Outcome and scope
- **Outcome:** no OpenCV pixel data is read after its Mat may have been freed; every Mat the code creates is disposed
  deterministically; the two observed failures (SIGSEGV in a worker isolate during scan/cut-out, "mask bytes differ")
  have a named cause in the execution notes, or a recorded "not reproduced" with what was tried. The OpenCV code sits
  in `drawings/data/imaging/`, and `docs/modules/drawings.md` opens with a level-2 view of the module.
- **Acceptance:** the guard test (T2) and the stress test (T3) pass; all existing drawings tests pass unchanged in
  their expectations; `checks` and `platform` green.
- **Non-goals:** no algorithm changes (outputs stay byte-identical where deterministic before); no move of work off
  the UI isolate (separate M5 line); GrabCut's own randomness is out of scope unless T3 shows refined edges differing
  between runs (then note it as a TASKS line, don't fix it here).

## Repository and architecture
- OpenCV users, all in `lib/features/drawings/data/`: `opencv_figure_cutter.dart` (11 raw `.data` reads),
  `opencv_segmenter.dart` (4), `opencv_actor_remover.dart` (6), `opencv_metadata.dart` (4),
  `opencv_backdrop_renderer.dart` (3), `opencv_paper.dart` (1), `exemplar_fill.dart` (7), `pale_fill.dart` (6),
  `outline_relief.dart` (3). Work runs in `Isolate.run` workers (`OpenCvFigureCutter.cutOut` etc.).
- dartcv4 2.3.3 (`~/.pub-cache/hosted/pub.dev/dartcv4-2.3.3/lib/src/core/mat.dart`): `Mat.data` is
  `dataPtr.asTypedList(total * elemSize)`, a view into native memory with no reference back to the Mat; `dataPtr`'s
  doc: "only valid while this Mat is alive". Mats carry a native finalizer, so an unreachable Mat may be freed by GC
  at any allocation.
- **Suspected cause (binding as the first hypothesis):** reads like
  `Uint8List.fromList(cv.max(blurred, maskMat).data)` (`softAlpha`), `Uint8List.fromList(scaled.data)` after the last
  use of `scaled`, `cv.split(mat)[3].data` (`readMaskSync`, and the test's `cv.split(sprite)[3].data`): once `.data`
  returned, nothing keeps the Mat alive, so the copy may read freed memory: wrong bytes (the flake) or a SIGSEGV (the
  crash, in a busy worker isolate where GC runs often). Code-review lead: `_spritePng` and `softAlpha` leave their
  temporaries to the GC.
- Tests using OpenCV directly: `test/features/drawings/*` (10 files), `test/support/candidate_outlines.dart`,
  `test/support/synthetic_photo.dart`, `test/fixtures/drawings/synthetic.dart`.

```mermaid
flowchart LR
  subgraph before[Today]
    M1[cv.max → temp Mat] --> V1[.data view] --> C1[Uint8List.fromList copy]
    G[GC finalizer frees temp Mat] -. may run between .-> C1
  end
  subgraph after[After this plan]
    S[MatScope.track]:::new --> M2[temp Mat, reachable via scope] --> C2[bytesOf copy]:::new --> D[scope.dispose in finally]:::new
  end
  classDef new fill:#d4f7d4,stroke:#2a7a2a
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Ownership pattern | new `lib/features/drawings/data/opencv_memory.dart`: `MatScope` (`T track<T extends cv.Mat>(T mat)`, also for `VecMat`; `dispose()` frees all in reverse order) used with `try/finally`; `Uint8List bytesOf(cv.Mat mat)` copies the pixels and keeps `mat` reachable until the copy is done (touch `mat` after the copy through a `@pragma('vm:never-inline')` helper) | one place for the rule; the scope's list keeps temporaries reachable, `finally` frees them early instead of at GC time. Rejected: `dispose()` sprinkled by hand (easy to miss, the current state) | planner |
| Guard | a test that fails when `.data` or `.dataPtr` appears in a file of `lib/features/drawings/data/` that imports `opencv_dart` (other `.data` uses, e.g. drift rows, are not Mats), except `opencv_memory.dart` (comments ignored), like `test/architecture/network_guard_test.dart` | keeps the fix from eroding; the regex is simple because all reads go through `bytesOf` | planner |
| Writing into a Mat | `_maskMat`-style writes (`mat.data.setAll`) move into `opencv_memory.dart` as `cv.Mat matFromBytes(Uint8List, w, h, type)` | the guard allows no raw `.data` elsewhere; the returned Mat is reachable, so the write itself was safe | planner |
| Stress test | host test, synthetic sheets, many rounds with allocation pressure and 4 parallel isolates, byte-identical outputs | turns the flake into a reproducible check; first run against the old code to confirm the cause | planner |
| Imaging folder and level-2 view | move the OpenCV files (and `opencv_memory.dart`) into `lib/features/drawings/data/imaging/` in their own commit after T3; the drift database, codecs, files, backfills and the photo source stay in `data/`; a level-2 diagram on the module page | `drawings` is the largest module (about 14,700 lines, 22 domain and 19 data files flat); this plan touches all imaging files anyway, so the move costs one mechanical commit now instead of a second sweep later. Moving the drift files was rejected: `build.yaml` and the generated parts would have to follow for no gain | architecture check 2026-12-14, owner asked to integrate all findings |
| Line moved here | the `opencv_figure_cutter_test` flake | same suspected cause; CI hardening would only have retried it | planner (planning session 2026-12-14) |

## Tasks
### T1 — Reproduce first
- Write the stress test of T3 against the current code (no fix yet) and run it a few times (`flutter test
  test/features/drawings/opencv_memory_stress_test.dart`, macOS host). Record in the notes whether it fails and how
  (different bytes, crash). Also look at the failing `checks` log of PR #62 (`gh run list --branch` of that PR's
  branch, or the PR's checks) for the exact failing expectation.
- Not reproduced after a few runs: keep going (the cause is still the documented hazard); note it.

### T2 — Helper, guard and the fix in every OpenCV file
- Paths: new `lib/features/drawings/data/opencv_memory.dart`; the nine OpenCV files listed above; new
  `test/architecture/opencv_memory_guard_test.dart`; `test/features/drawings/opencv_memory_test.dart` (scope frees
  in reverse order, `bytesOf` copies, double dispose harmless).
- Behavior: in each function, every Mat (and `VecMat`) created by a `cv.*` call, `imdecode`, `split`, `region`,
  `clone` is tracked by a scope or disposed in `finally`; every pixel read goes through `bytesOf`; returned Mats are
  not tracked (the caller owns them). Order of work: `opencv_figure_cutter.dart` first (the flake's path), then the
  segmenter, paper, metadata, actor remover, fills, relief, backdrop renderer.
- Test files and `test/support`/`test/fixtures` helpers that read `.data` of temporaries switch to `bytesOf` too
  (the guard covers only `lib/`, the flake was in a test expectation).
- Check: `flutter test test/features/drawings test/architecture` → all pass, expectations unchanged.

### T3 — Stress test
- Path: `test/features/drawings/opencv_memory_stress_test.dart`.
- Behavior: on 2–3 synthetic sheets (`test/fixtures/drawings/synthetic.dart`), compute a reference once (cut-out
  sprites and masks, `softAlpha`, `readMaskSync`, the segmenter's candidates, metadata), then 50 rounds with
  garbage allocation between calls, and 4 `Isolate.run` workers in parallel for 20 rounds; every result
  byte-identical to the reference. Runtime under 60 s on the host; if longer, reduce rounds and note it.
- Check: passes 3 times in a row locally after T2.

### T4 — Imaging folder and level-2 view (own commit, after T3)
- Paths: `git mv` of `opencv_actor_remover.dart`, `opencv_backdrop_renderer.dart`, `opencv_figure_cutter.dart`,
  `opencv_metadata.dart`, `opencv_paper.dart`, `opencv_segmenter.dart`, `exemplar_fill.dart`, `outline_relief.dart`,
  `pale_fill.dart`, `opencv_memory.dart` into `lib/features/drawings/data/imaging/`; imports in `drawings` and in
  tests updated; the guard test's path follows. No code change in the moved files beyond imports.
- `docs/modules/drawings.md`: a "Structure (level 2)" section near the top with a Mermaid flowchart naming its parent
  (level 1, architecture §5) and the parts: scanning (capture, paper), finding and reviewing figures (segmenter,
  cutter, review), library and metadata (drift store, tags, metadata, backfills), image rendering (plates, hole
  filling, flat images) and the legacy backdrop handover (until the M5 drop), each with its main files and the
  arrows between them; architecture §5's `drawings` row links to it.
- Check: `python3 scripts/check_boundaries.py` → 0 violations; `flutter analyze`; `flutter test test/features/drawings
  test/architecture` → all pass.

### T5 — Docs and TASKS
- `docs/modules/drawings.md`: a short "OpenCV memory" rule (scope + `bytesOf`, the guard). `TASKS.md`: tick the
  native-crash line, the moved flake line and the level-2 line, each with the cause found or what was done. `docs/log.md` entry. `document-with-okf`
  impact check.

### T6 — Delivery
Branch `feat/native-crash`. CLAUDE.md batch pipeline (PR, `/code-review` medium, CI green, merge commit, close-out
onto the next plan's branch `feat/connect-openrouter`).

## Verification
- Local gates from CLAUDE.md "Build & test" (format, analyze, `flutter test`, boundaries, SPDX, docs validator).
- CI: `checks`; `platform` Android phone + tablet on the PR (iOS nightly). The crash was seen once in
  `stage_preview_test` on the Android phone: green PR runs are expected, not proof; the stress test is the evidence.
- Deferred: the nightly runs after the merge; a new SIGSEGV in the drive logs reopens the line.

## Authority
Edits to the paths in T2–T5, adjacent tests. Agreed extensions (owner batch approval, CLAUDE.md "Batch pipeline"):
**no dependency changes**; **external reads:** this repository's CI logs (T1); **external runs:** GitHub Actions on
this branch and PR; **VCS and remote:** branch `feat/native-crash`, commits, push, one PR to `main`, CI status reads,
merge with a merge commit after green `checks` and `platform`, local branch deletion, `main` pull, prune, the next
plan's local branch for the close-out; **judgement** as in the batch pipeline. No force push, no push to `main`.
Stop if: the fix would need a change to dartcv4 itself (a fork or patch): note the evidence and ask the owner.
Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; approved by the owner 2026-12-14.
Revision 2 — after the architecture check (2026-12-14): the guard only looks at files that import OpenCV; the
imaging folder and the level-2 view of `drawings` (T4);
approved by the owner 2026-12-14.

## Execution notes (nonbinding)
- Start 2026-12-14: worktree `kritzel-theater-next`, branch `feat/native-crash` = `origin/main` 615a828 (after the baseline fdfe8e1: plan 1 ci-hardening, PR #67, and the M3 planning docs; none touches `drawings`) plus the two local notes commits closing plan 1; working tree clean before the first edit.
- T1 done: cause confirmed. (1) Stress test `test/features/drawings/opencv_memory_stress_test.dart` (3 synthetic sheets at 700 × 500: segment, prepare, measure, cut out, `readMaskSync`, `softAlpha`; 50 rounds on the test isolate with allocation churn, then 4 `Isolate.run` workers × 20 rounds) against the unfixed code on the macOS host, 4 runs: the main-isolate test always passed, the worker test failed in 2 of 4 runs (run 1: `worker 0 round 19 separate-holes: [cut 1 sprite, cut 1 look, cut 1 readMask(sprite)]`, i.e. the sprite alpha from `softAlpha`'s `cv.max(...).data`; run 3: two workers with `cut box, sprite, mask, look, readMask(...)` differing, i.e. `smoothMaskToDrawing`'s temporaries `cv.morphologyEx(...).data` / `cv.warpAffine(...).data`); no crash on the host. ~16 s per run. (2) PR #62's failing `checks` (run 49214626976 attempt 1): `opencv_figure_cutter_test.dart:137` `expect(cv.split(sprite)[3].data, softAlpha(...))`: "Actual" (the view of the temporary split Mat) starts `208, 149, 181, 53, 14, 95, 0, 0` twice: the little-endian heap pointer 0x00005f0e35b595d0, a freed malloc chunk's free-list links: the test read freed memory. (3) Run 49376371883 attempt 1 `android-test (tablet)`, `stage_preview_test` (artifact `drive-logs-android-tablet` of attempt 1): SIGSEGV `SEGV_MAPERR` in a DartWorker 6 s into "scan, cut out, …", one frame `[anon:dart-code]`: Dart code (a typed-data copy) reading an unmapped address, i.e. a view into a large native buffer that was freed (munmapped) before the copy; plan 1 saw the same in `review_test` (run 49278341012). Finding on the hazard's extent: a Mat held in a named local or parameter stays alive to the end of its scope (`dart:ffi` `Finalizable`, which `Mat` and `VecMat` implement), so reads like `Uint8List.fromList(scaled.data)` were safe; the unsafe ones read `.data`/`.dataPtr` of an unnamed temporary (`cv.max(...).data`, `cv.split(m)[3].data`, `cv.dilate(...).dataPtr`, `cv.gaussianBlur(...).data`, `cv.cvtColor(...).data`), in the cutter, `outline_relief.distancePeaks`, `opencv_paper._trimTableStrips` (scan) and several tests. The fix follows the plan anyway (every read through `bytesOf`), since the rule is easy to break by inlining a local.
- T2 done (ccc7fc2): `lib/features/drawings/data/opencv_memory.dart`: `MatScope` (`track<T extends Finalizable>` for any OpenCV object or vector, refuses others; `dispose` newest first, repeatable), `withMats(body)` (scope disposed in `finally`), copies `bytesOf`, `int32sOf`, `floatsOf` (refuse a non-continuous Mat and, for the typed ones, the wrong depth; touch the Mat afterwards through a `vm:never-inline` helper) and writers `matFromBytes(bytes, w, h, [type])`, `matFromInt32s` (exact size required). Decisions: one `track` for Mats, `VecMat`s and other vectors (contours, `VecPoint2f`) instead of a Mat-only signature, so contours are freed deterministically too; `withMats` added next to the plan's `try/finally` form for one-expression functions; `int32sOf`/`floatsOf`/`matFromInt32s` added beside the plan's `bytesOf`/`matFromBytes` because the label, distance and marker Mats are 32-bit; contour *views* (`VecVecPoint[i]`) are not tracked (their `dispose` is a no-op, the parent owns them). All nine files converted (cutter first): every Mat a function creates is tracked or disposed in `finally`, returned Mats are the caller's, `_decode`s dispose an empty Mat before throwing; private `_maskMat`/`_matOf`/`_bytes`/`_int32s`/`_floats`/`_int32Mat` helpers removed; in-place writes into a Mat's view (`_mergeSmall`, `_workingCopy`, `fadeFillTexture`'s result) now build the bytes in Dart and create the Mat with `matFromBytes` (same bytes). New `test/architecture/opencv_memory_guard_test.dart` (recursive over `drawings/data`, files importing `opencv_dart`, `// …` stripped, at least 9 files checked, plus a pattern self-test) and `test/features/drawings/opencv_memory_test.dart` (reverse order via a probe vector, Mats and `VecMat`s disposed, non-OpenCV refused, `withMats` on return and throw, copies outlive the Mat, region refused, depth checks, exact sizes). Tests reading temporaries switched to `bytesOf` (cutter test incl. line 137, the PR #62 flake; segmenter test; actor-free test); reads of named locals (`flat_images_test`, `synthetic_sheets_test`, `background_fill_eval_test`, `pale_fill_test`) left as they are (safe, see T1). Checks: `flutter test test/features/drawings test/architecture` → 556 passed, expectations unchanged; `flutter analyze` no issues; `check_boundaries.py` 0 violations; `check_spdx.py` 0 missing.
- T3 done (stress test from T1, unchanged): after T2 passes 3 times in a row (≈ 20 s per run incl. compile, tests 16–19 s; under the 60 s budget with the plan's 50 rounds and 4 × 20 worker rounds); before T2 it failed in 2 of 4 runs.
- T3 more evidence: 6 further runs after T2 all passed (9 of 9 in total).
- T4 done (9d11ac6 move, f7a1fcc docs): `git mv` of the nine OpenCV files and `opencv_memory.dart` into `lib/features/drawings/data/imaging/` (53 lines changed, imports only: `../domain/` → `../../domain/`, `metadata_backfill.dart`, `drift_drawing_library.dart`, `drawings_providers.dart`, 12 test files, `test/support/real_photos.dart`, `integration_test/segmentation_test.dart`). Decision: the guard keeps scanning all of `data/` recursively (any future OpenCV file there is covered), only its helper exclusion names `data/imaging/opencv_memory.dart`. `docs/modules/drawings.md`: "Structure (level 2)" after the header block (Mermaid flowchart inside the level-1 block with the five parts, their main files and arrows, `stories` as the caller; a table of parts, main files and sections) and the "OpenCV memory" rule as its subsection (written here instead of in T5, same file); the internal-layout paragraph and two path mentions follow the move; architecture §5's `drawings` row links to the level-2 section; `docs/evaluations/background-fill.md` path updated. Old plans keep their historical paths. Checks: `flutter analyze` no issues, `check_boundaries.py` 0 violations, `flutter test test/features/drawings test/architecture` 556 passed, OKF validator conformant (2 tolerated warnings).
- T5 done (dcf4c52): `TASKS.md` three lines ticked with cause and result; `docs/log.md` entry; `document-with-okf` impact check by hand over the bundle (grep for OpenCV, isolates, guards, the moved paths): architecture §8 Testing gains the two architecture guards, §11 a "native memory through FFI" risk with its mitigation; no ADR affected (ADR-0008 is about the build, not memory use); glossary and other module pages untouched. OKF validator conformant.
- Local gates on 09638fc: `dart format` clean (252 files), `flutter analyze` no issues, `flutter test` 1110 passed, `check_boundaries.py` 0 violations, `check_spdx.py` 0 missing, OKF validator conformant; `build_runner` and `check_licenses.sh` not run (no drift or dependency change). Local iOS check: `stage_preview_test` passed on the iPhone 18 Pro simulator (iOS 27.2, `pick_simulator.py phone`) in 3 min 36 s.
- `/code-review` medium on `feat/native-crash` (before the first push, to save a CI round): no findings.
- Delivery (T6): intent: push `feat/native-crash` (with the two notes commits closing plan 1) and open the PR to `main` (base 615a828).
- Delivery: pushed b198ff0; PR #73 opened: https://github.com/AlSherif/kritzel-theater/pull/73 (`fix(drawings): keep OpenCV Mats alive while their pixels are copied`, body via pr-summary, links at b198ff0). Runs: CI 49395337553, Platform 49395338282 (Android phone and tablet; iOS skipped as intended), in progress at hand-back. These notes stay local until the next code push (a notes-only push would rerun Platform). Pending: CI result, merge, close-out onto `feat/connect-openrouter`.
- Merge: PR #73 green on the first run (Platform 49395338282: Android phone and tablet pass, iOS skipped as intended; CI 49395337553 pass); merged with a merge commit as 6727163 by the coordinator, 2026-12-14, after `main` gained PR #72 (drift 2.36.0, no conflict).
- Done: OpenCV pixel reads and writes go through `opencv_memory.dart` (Mats kept alive and disposed), guard and stress tests added, OpenCV code moved into `drawings/data/imaging/` with a level-2 view; merged as PR #73 (6727163). A new SIGSEGV in the nightly drive logs reopens the native-crash line. Not to be resumed.
