---
type: Plan
title: "M4 · Story writing · 11/11 · Sample stories from the real test photos"
description: "The owner's addition of 2026-12-19: sample stories made from the six real photos in test/fixtures/drawings/real (public in the repository with the owner's consent) ship with the app and showcase the basics, the effects, tones and genres, travels, transformations and entrances. They are generated with the app's own AI scan and writer (0.40 USD on the owner's key), polished with the story editor's edit operations, checked for privacy, shipped as a versioned sample pack in the assets and installed once into the libraries (stories with the system mark sample, origin demo). The home's sample show plays a sample story instead of today's crayon demo show (the demo drawings stay for tests). Carries the batch close-out."
tags: [plan, stories, drawings, samples, assets, ai, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:30:00Z }
contract_version: 3
plan_id: sample-stories
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 11/11 · Sample stories from the real test photos

Ticket: none. Added by the owner on 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): "use
the real test fotos to create sample stories too, which are always delivered with the app (for now) and showcase all
basic functionality, effects, tones etc." Batch plan 11 of 11, the last sequential plan, after plan 9 (manual
adjustment); it carries the batch close-out. Mode **detailed**: derivatives of real children's drawings ship in the app
(the owner lifted the "real photo derivatives stay local" rule for these six photos only), paid requests, two modules
gain an install path, app size grows. (Created at revision 2 with the batch's revision; no revision 1.)

## Outcome and scope
- **Outcome:**
  - A **sample pack** in `assets/samples/` (version 1): per photo the straightened drawing, its figures (sprites, masks,
    names, default roles, orientation, metadata with the AI's description), its background plate, the stage sets made
    from it, and 6–8 stories (storage format v3, `marks: [sample]`, `origin: demo`) with fixed ids, plus a manifest
    (pack version, ids, sizes, SHA-256 per file).
  - **Install once:** at the first start after the pack (or a newer pack version) arrives, `lib/app/sample_install.dart`
    asks `drawings` and `stories` to install their parts through their own ports (`SampleDrawings.install`,
    `SampleStories.install`), idempotent by the fixed ids; a sample the family deleted is not installed again (the
    installed ids are remembered per pack version).
  - The Stories tab shows the samples under "Samples" (plan 7's filter); "Make a new story from this" works on them;
    the home's "Play sample show" plays the first sample story in the app language; `sampleShow` and the demo
    drawings stay for tests and the developer player.
  - The stories together use: every tone and genre of plan 3's list at least once, stage effects (sparkle, night,
    day, light, rain, wind, clouds, snow) and figure effects, a travel and a journey, a transformation, entrances at a
    size and from above or below (v3), a change of screen within a story, a role played by a fixed figure taken out of
    the background, the family's own lines in one story; German and English versions where the writer gives them.
- **Acceptance:** a fresh install lists the samples and plays each without a network; deleting a sample (parent gate)
  keeps it deleted after a restart; the pack's checksum test passes; the privacy check (Decision 4) is recorded with the
  owner's confirmation; the added app size is measured and stated in the PR; spend within the budget.
- **Non-goals:** no download of samples, no recorded voices in the samples (synthesized only), no `.story` import (before
  the beta), no change to the demo drawings used by tests.

## Repository and architecture
- Photos: `test/fixtures/drawings/real/` (six JPEGs and `expected.json`, README); they went to vision models in the AI
  scan evaluation (`docs/evaluations/ai-scan.md`) and the story spike built its inputs from them
  (`test/eval/story_inputs.dart`).
- After plans 1–9: the AI scan (`drawings/ai_scan`, `DrawingAnalyzer`), the cut assist and review, stage set drafts
  (`stories/stage_sets/domain/stage_set_drafts.dart`), the writer (`stories/writing`, `OpenRouterScriptAuthor`), format
  v3 with marks and `basedOn`, the store schema v4, the edit operations (`stories/script/domain/script_edits.dart`), the
  developer player (`tool/story_player_main.dart`), the eval harness pattern (`KRITZEL_EVAL_OPENROUTER_KEY`).
- Install precedent: `drawings`' `BackdropHandover` (data moves through the owner's port, idempotent, run once at
  start); `ResourceOrigin.demo` exists (`resources`).
- Home: `lib/app/app.dart` `_playSampleShow` (`sampleShow` + `DemoImages`).

```mermaid
flowchart LR
  photos["six real photos (test fixtures)"] --> build["sample build tool (tool/, new): AI scan, cuts, drafts, writer, edits"]
  build -- "AI scan + writer, data_collection deny" --> or[[OpenRouter]]
  build --> pack["assets/samples/ pack v1 (new)"]
  pack --> install["lib/app sample_install (new)"]
  install -- "SampleDrawings.install (new port)" --> drawings
  install -- "SampleStories.install (new port)" --> stories
  stories -- "Samples filter, play" --> theater
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Making them | A developer tool `tool/sample_stories/` (not shipped; run like the evals, the key only inside the command) runs the app's own code: straighten and cut the photos as the integration tests do (with the AI scan and the cut assist for names, roles, descriptions and missing figures), make stage set drafts with the draft rules, write the stories with `OpenRouterScriptAuthor` from prompts chosen to cover the showcase list, then polish them with the editor's pure edit operations (`script_edits.dart`: line wording, start places, sizes, figure swaps) recorded as code, so the pack is reproducible and the diff reviewable; the agent watches each in the developer player | "generated with the writer and polished in the editor": the editor's rules, applied repeatably. Alternative: polish by hand in the app on a simulator and export (needs an export path that sharing brings before the beta) | owner |
| 2. Install | Each owner installs its data from the pack: `drawings` (drawings, figures, plates, metadata, origin demo) and `stories` (stage sets, stories with `sample`), each idempotent by fixed ids, without overwriting a resource the family changed; `lib/app` orchestrates after the first frame (never blocking the start) and remembers the installed ids per pack version in `shared_preferences` | ADR-0004: each module writes only its own data; the `BackdropHandover` precedent | ADR |
| 3. Pack format | `assets/samples/manifest.json` (pack version, ids, file list with SHA-256) plus per-module folders in each owner's existing formats (story storage format v3, stage set codec, drawings' sprite/mask PNGs and metadata codec); a checksum and decode test in `test/` | No new interchange format before `.story` sharing | isaqb |
| 4. Privacy check | Before anything is committed: every shipped image (drawings, sprites, plates, flats) is checked for names, faces, signatures, handwriting that names someone, and home details (rooms, addresses, photos in the background); anything found is masked or left out; names the AI gave figures are checked too; the owner confirms the list in the PR (pending manual acceptance) | The owner lifted the local-only rule for these six photos only | owner |
| 5. Budget | At most **0.40 USD** on the owner's key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed): six AI scans, the stories and their change rounds; stop at the cap and report | Owner, 2026-12-19 | owner |
| 6. App size | Measured before and after (release APK arm64 and iOS `Runner.app`); target under 25 MB for the pack (JPEG for drawings at the app's working size, PNG for sprites); stated in the PR | The app is about 206 MB already (voices) | review C3 |
| 7. Home show | "Play sample show" plays the first sample story in the app language (the samples' language versions); if the samples are not installed yet, it plays today's `sampleShow` | Owner: the samples take over from the demo show | owner |
| 8. Docs | `stories.md` and `drawings.md` (sample install), architecture §5 rows, §8 (samples: what ships, the privacy check), §12 ("sample", "sample pack"); `TASKS.md`; `docs/log.md`. No ADR unless the install path needs a decision beyond ADR-0004 (then a short one) | | |

## Tasks
### T1 — Ports and install
- Paths: `drawings` (`SampleDrawings` port and adapter in `library`), `stories` (`SampleStories` in `library`, stage
  sets through `stage_sets`), `lib/app/sample_install.dart`, `lib/main.dart`, tests with a small test pack in
  `test/fixtures/samples/` (synthetic drawings): install, idempotence, deleted stays deleted, newer pack adds only new
  ids.

### T2 — Build tool and runs (paid)
- Paths: `tool/sample_stories/**`, its dry-run test; runs within 0.40 USD; spend in the execution notes.
- Stop if: a showcase item can't be written by the writer (record it and leave it out; never hand-write AI output as if
  generated).

### T3 — Polish, privacy check, pack
- Paths: `assets/samples/**`, `pubspec.yaml` (asset folder), the checksum test; Decision 4's list in the execution notes
  and the PR.

### T4 — Home and Stories tab
- Paths: `lib/app/app.dart`, `stories` tab filter (from plan 7) shows samples; widget tests (phone and tablet);
  `integration_test/sample_stories_test.dart` (fresh install lists and plays a sample offline; delete stays deleted).

### T5 — Docs
- Decision 8.

### T6 — Delivery and batch close-out
- Batch pipeline: branch `feat/sample-stories`, `/code-review` medium, PR (sizes, the privacy list, the spend), CI green,
  merge; then the batch close-out on `docs/close-story-writing` (CLAUDE.md batch pipeline: `Done` line, `TASKS.md`,
  `CLAUDE.md` "Batches", `docs/log.md`), pushed, a docs-only PR merged once green. Then the architecture review of the
  batch (CLAUDE.md, after each batch).

## Verification
All gates of CLAUDE.md "Build & test" (licences: no new dependency); install and checksum tests; the integration test on
Android in CI; a release build size measurement on both platforms. Owner acceptance (pending, listed in the PR): the
privacy list confirmed; the samples watched on the phone and the tablet; the home's show.

## Authority
Repository edits as listed, including `assets/samples/` with derivatives of the six real test photos (owner,
2026-12-19), `pubspec.yaml` (assets only), `lib/app`, `tool/`; paid requests within 0.40 USD on the owner's key. No new
dependency. VCS writes as the batch pipeline describes, including the close-out. Blocking questions: none.

## Review
Revision 2 — created with the owner's answers of 2026-12-19; self-review; submitted for approval with the batch.

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-20 in the worktree `kritzel-theater-next`, branch `feat/sample-stories` (2 notes commits on
  `origin/main` ffa70c4, plan 9's close-out); working tree clean before the first edit. Baseline c6e61ec → ffa70c4:
  plans 1–10 delivered what the plan relies on (writer, format v3 with marks, store v4, `script_edits.dart`, the cut-out
  fix with the bundled EfficientSAM-S and its recorded host masks, the app's 35 % fill; the AI clean-up step is not
  built).
- T1 done: `SampleFiles` (resources, the pack reader both owners share); `drawings`: `SampleDrawings` port,
  `SampleDrawing` (fixed ids; cut-outs as the review's drafts with their finding; plates, one that paints out every
  cut-out being the automatic plate), `sample_drawing_codec.dart` (JSON format 1, strict), `DriftDrawingLibrary.installSample`
  (one transaction, files first: drawing, scan record applied, cut-outs saved and matched with `applyTo`, plates),
  `PackSampleDrawings` (paints the automatic plate at once unless the pack brings it), `sampleDrawingsProvider`;
  `stories`: `SampleStageSets` (stage set part, `sample_stage_set_codec.dart`), `SampleStories` (library part; a story
  must carry `sample` and origin demo and pass the store), providers; `lib/app/sample_install.dart` (manifest,
  `SampleMemory` in `shared_preferences`, `installSamples`, `runSampleInstall` after the first frame from `main`,
  `homeSampleStory`); the home plays the manifest's story in the app language if the library holds it, else
  `sampleShow`. Decisions: drawings record no `ResourceOrigin` yet (the enum's doc: drawings follow with their
  import; a schema bump only for that is not worth it now), the samples are known by their fixed ids; an id is
  remembered once it is in the library, so a failed one is retried at the next start; the manifest is read with
  `cache: false` (a widget test's cached asset future never completes in the next test). Tests: test pack builder
  `test/fixtures/samples/test_pack.dart`, `test/app/sample_install_test.dart` (8), the two codec tests (4);
  `app_test` waits for the home's lookup. Checks: analyze clean, boundaries 0, `flutter test test/app
  test/features/drawings/library test/features/stories` 1043 passed.
- T2 done: `tool/sample_stories/` (recipe, build, polish, contact sheets, the opt-in runner
  `sample_stories_test.dart`, `KRITZEL_SAMPLES=1`) and the dry run `test/tool/sample_pack_build_test.dart` (the cat
  photo, a fake writer, the pack installed by the app). Decisions: the drawings come from the recorded default-model
  scan answers (`docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/`) and the cut-out model's recorded masks, not
  six new scans (the masks exist only for those findings, a fresh scan needs the host ONNX runtime; same default model,
  0 USD, reproducible); stories by the app's writer with the default story model `meta/muse-ember-1.1` at `low`
  through the real `PolicyGateway` (`data_collection: deny` checked on every request: 0 violations). Spend: 22 stories
  written, 24 requests, 0.0266 USD of 0.40 (the two first meadow stories superseded after the name fix, kept in
  `kritzel-theater-evaldata/samples/superseded/`); every raw response in `kritzel-theater-evaldata/samples/raw/`,
  every answer with its brief in `samples/<story>.json`. A ninth recipe `sample-story-magic` asks for the
  transformation (the princesses' story only scaled a princess up; the writer did the `transform` both ways when asked).
- T3 done: polish as code (`sample_polish.dart`: 4 German lines via `setLineText`; English stories' role names into
  English, as a family edit in the tool because the editor has no rename yet: captions show the role name, the
  figures carry the German scan names); the meadow's four unnamed figures got neutral family names matching the
  figures (my first names had them mixed up; found in the privacy check, the two meadow stories rewritten). Pack in
  `assets/samples/` (11 MB, 130 files, manifest with size and SHA-256 of each; a rebuild is byte-identical), listed in
  `pubspec.yaml`; `test/app/sample_pack_test.dart` (checksums, no stray file, < 25 MB, owners read their files, every
  story a valid sample, the whole pack installs with every figure and screen its stories show). Privacy check: every
  image on contact sheets and every AI text in `texts.txt` (scratchpad `samples_privacy/`), all drawings, no
  photographs of people, no handwriting, no real names; flagged for the owner: the Star of David on three figures of
  the princesses drawing. Pending the owner's confirmation.
- T4 done: `test/app/sample_home_test.dart` (the home plays the installed sample story in the app language on phone
  and tablet, portrait and landscape; the English one for an English device; the built-in show when it was deleted;
  the home reads the manifest through `DefaultAssetBundle`), `app_test` gives its sample-button tests an empty story
  library (with the pack in the assets the home now looks the story up), the Stories tab's Samples filter is plan 7's
  (its widget tests stay); `integration_test/sample_stories_test.dart` (a fresh install installs the real pack offline,
  the home plays the English sample, the Samples filter lists them, one is deleted behind the parent gate and stays
  deleted after the install runs again, the home then plays the built-in show).
- T5 done: `docs/modules/stories.md` and `drawings.md` (Samples, public interface), `resources.md` (`SampleFiles`),
  architecture §5 rows, §8 "Samples", §12 "Sample pack" and "Sample", `TASKS.md` (the task ticked; follow-ups: rename a
  role in the editor, role names in the story language from the writer, an origin for sample drawings),
  `docs/log.md`; OKF validator conformant (the 2 known warnings).
- Code review (medium, on this worktree's branch): 2 findings, both confirmed and fixed: stage sets and stories were
  installed (and remembered) even when a sample drawing of the same run failed, so they waited for nothing (now
  `stories`' part waits until every open drawing is in; test "stage sets and stories wait while a sample drawing
  fails"); the home played a sample story whose figures the family had deleted with their drawing (now it needs every
  cast figure in `drawings`' `FigureCatalog`, else the built-in show; widget test).
- Checks: `dart format` clean, `flutter analyze` clean, `flutter test` 2830 passed (9 skipped), boundaries 0
  violations, SPDX 0 missing, licences allowlisted, OKF conformant (2 known warnings); no drift change (build_runner
  not needed). iOS (no native change; the affected files on my own clones of the iPhone 18 Pro and iPad Pro 13-inch
  (M5), iOS 27.2, deleted afterwards): `sample_stories_test` passed on both (its first iPhone run showed my helper
  settling after Play, fixed), `sample_show_test` and `app_test` passed on the iPhone. Size: the pack adds
  10,874,537 bytes (compressed) to the arm64 release APK and 11.1 MB to the iOS Runner.app (130 files, 11,086,574
  bytes). `make_story_test`'s 30 s wait: not touched here, left as its TASKS.md line.
- Intent: push `feat/sample-stories` (`git push -u origin feat/sample-stories`) and open the PR; not merging (the
  orchestrator watches CI and resumes this plan for the merge and the batch close-out).
- Pushed `feat/sample-stories` at 11b83db; PR #137 https://github.com/AlSherif/kritzel-theater/pull/137; runs: CI 50615692870, Platform 50615692881, CLA 50615692868 (passed). This note is committed locally only (unpushed, so CI isn't rerun).
- CI fix: Platform run 50615692881 failed in `android-test (phone 3/3)`: `sample_stories_test` scrolled `find.byType(Scrollable).last`, on a phone a horizontal chip row, so the English sample's card never came into view (`Bad state: No element`). It now scrolls the Stories tab's own list (`libraryStories`); passed on my own Pixel 7 AVD (Android 34, CI's phone profile; created and deleted for this run). The owner confirmed the privacy check on 2026-12-20 ("The privacy check is fine we can reschdule a final check before beta to decide how much stays in from our samples. The star is just a star, don't give it special treatment."): the princesses drawing ships unchanged.
- Green on 660dfb5 (CI 50619317111; Platform 50619317105 after one rerun of `android-test (tablet 1/3)`, which failed
  in `integration_test/stage_preview_test.dart:275` "the room has its automatic plate", the flake also seen on PR
  #136, now a TASKS.md line; CLA 50619315517 after a rerun: GitHub "Service Unavailable"). Merged as PR #137
  (fe83337a3b715ba9735ae97e3cf7c7ee03a3bb8a). Batch close-out on `docs/close-story-writing`.
- Done: the sample pack (six drawings, seven stage sets, eighteen stories in German and English, ~11 MB) installed on
  first start and played from the home, merged as PR #137 (fe83337); the privacy check confirmed by the owner
  2026-12-20 (the princesses drawing ships unchanged; a final sample check before the beta is a TASKS.md line); AI
  spend 0.0266 of 0.40 USD. Open: the owner's device check (watch a sample story on a phone and a tablet). Not to be
  resumed.
