---
type: Plan
title: "M5 · Single plan · Replace the real drawings with made-up ones"
description: "The repository is public. The owner's child's six real photos and everything derived from them leave the tree: the shipped sample pack, the test fixtures with their ground truth, recorded model masks and scan answers, the device copies embedded in Dart, the evaluation pictures, and the AI answers and stories written on them. In their place comes a set of 17 made-up photos of children's drawings (CC0 images, with a generator under AGPL committed in tool/made_up_drawings). The default scan answers and the model masks are recorded again on the new set, the sample pack (pack 2, new ids) and the developer test stories are rebuilt on it, and the tests that measure real-photo quality switch to it with their thresholds re-measured, before and after in a new evaluation page. The real material is not lost: it moves to the local, git-ignored samples/ folder (photos, ground truth, recorded answers, masks, pack 1 and the old test stories), where demos, spikes, evaluations and any fine-tuning keep using it: the eval harnesses and spike tools read their photo folder from one setting, and a developer build installs pack 1 from the host as a local demo pack. Up to 0.10 USD. The history rewrite runs after the merge, by the orchestrating session with the owner's steps; this plan hands over its path list."
tags: [plan, privacy, samples, drawings, fixtures, evaluation, tool, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-23T10:00:00Z }
contract_version: 3
plan_id: replace-real-drawings
milestone: M5
batch: "Single plan"
revision: 2
mode: detailed
baseline: 3b0842b
---
# M5 · Single plan · Replace the real drawings with made-up ones

Ticket: none. `TASKS.md`, M5: "Replace the six real photos in the shipped sample pack with made-up drawings before the
beta (owner, 2026-12-22)", widened by this plan to the whole repository.

**The owner, 2026-12-22 (binding):**
- "let fable create a bunch of realistic sample images to replace the real ones first"
- "okay, remove the drawings from the git history"
- On the made-up set's open points: "go with your recommendations", which settles:
  1. all 17 photos are kept (12, plus 5 for movement: water, road, sky, beach, river);
  2. the model masks and the recorded scan answers are recorded again with live scans on the eval key, about
     0.05–0.10 USD; the plan's budget is **0.10 USD**;
  3. the photos whose up is at the photo's left side are kept (`quarterTurns` 3);
  4. `mouths.json` is filtered like the real one (only actors whose cut-out is at least 200 px on its long side);
  5. the generator is committed with the images (a `tool/` folder, AGPL for the code), the images are published as
     CC0 with the licence file next to them;
  6. the realism is good enough, no polishing.
- Approving this plan, 2026-12-23: "i approve ideally you still use the real pictures locally for spikes etc. and also
  for demo stories. the generated stories can go into the tests. but for anything that flows into our development,
  finetuning, spikes etc. please use the local stories, can we do that?" Revision 2 does that (Decisions 7, 17, 18;
  T1, T6b): **committed tests and the shipped pack use the made-up set; demos, spikes, evaluations and fine-tuning use
  the real drawings from the local `samples/` folder, and nothing of those runs but numbers is committed.**
- Earlier the same day, for the set's movement images: "add pictures with boats, cars, and maybe birds or butterflies
  etc. to have all types of movement, also add fitting backgrounds".

Mode **detailed**: the change touches what the app ships (the sample pack), the privacy of a child's drawings in a
public repository, about 30 test files with quality thresholds, paid AI runs, and it prepares an irreversible history
rewrite.

**When and where:** runs alone (no side PR that touches `TASKS.md`, `docs/log.md`, `assets/samples/` or
`test/fixtures/` in parallel). Worktree `../kritzel-theater-next`, branch `feat/replace-real-drawings` from
`origin/main`. Baseline `3b0842b`; if `main` moved, the session adapts paths to what is there and records each
adjustment in the execution notes. The figure size classes and stage zones spike (approved, up to 0.30 USD) starts only
after this plan's merge **and** the history rewrite.

## Outcome and scope
**After this plan:**
- No tracked file contains a pixel of the six real photos or anything made from them (photos, crops, plates,
  cut-outs, masks, overlays, screenshots, base64 copies), and no AI answer, ground truth or story derived from them.
  The six names stay only in the dated records listed in Decision 8.
- The made-up set lives in `test/fixtures/drawings/photos/`: 17 photos (CC0), per photo the true masks and
  `truth.json`, the set's `expected.json`, `lights.json`, `mouths.json` (filtered), `zones.json`, `README.md`,
  `LICENSE-images.md`, `sources.json` and the contact sheet. Its generator is in `tool/made_up_drawings/`.
- The default model's scan answers and the cut-out model's masks are recorded on the new set (paid scans, local
  masks).
- Every test, eval harness, developer tool and device fixture that used the real photos uses the made-up set. Where a
  test asserted numbers measured on the real photos, the numbers are measured again and the thresholds set from them
  (Decision 5). Before and after are recorded in the new page `docs/evaluations/made-up-drawings.md`.
- The app ships sample pack 2: eight made-up drawings under new ids, their stage sets and 22 stories (11 recipes in
  German and English), built with `tool/sample_stories/`.
- The developer test stories are written again on pack 2 (Decision 7); the old ones are archived outside the
  repository.
- A guard test fails when a tracked file outside the allowed records names one of the six photos or an old sample id,
  and the local `samples/` folder is ignored by git.
- The real material lives on locally (Decision 17): `samples/` in the owner's checkout (git-ignored) holds the six
  photos, their ground truth (`expected.json`, `lights.json`, `mouths.json`, `README.md`), the default scan answers,
  the model masks, pack 1 as built (`demo_pack/`) and the 30 old test stories with their recorded answers
  (`test_pack/`), copied there and checked before T7 deletes anything.
- Every eval harness and spike tool that reads test photos takes its folder from `KRITZEL_PHOTOS_DIR` (default: the
  committed made-up set); pointed at `samples/real-set`, the same harnesses measure the real drawings. Their raw output
  goes outside the repository.
- A developer build (`KRITZEL_DEV`) installs pack 1 from the host as a local demo pack ("Load demo pack"), so demo
  stories keep the real drawings on the owner's test devices (Decision 18).
- The plan ends with the handover in "After the merge: history rewrite" refreshed by the executor (the exact paths
  and blob ids to purge).

**Acceptance:**
- The guard test `test/architecture/no_real_drawings_guard_test.dart` (Design 7) passes: the six photo names and the
  pack-1 ids appear only in the allowed records of Decision 8. It runs in CI with `flutter test`.
- No image under `assets/`, `test/`, `integration_test/`, `docs/` shows a real drawing. The executor checks it by eye
  on a contact sheet of every tracked image that changed or remained in the touched folders, and lists the check in
  the PR.
- `flutter test` passes with every re-tuned threshold. The before/after table in `docs/evaluations/made-up-drawings.md`
  covers every changed assertion.
- The sample pack test (`test/tool/sample_pack_build_test.dart`) and the pack's manifest check pass. On an Android
  emulator (phone) a fresh install shows the new samples and plays the home story.
- Spend ≤ 0.10 USD, with the privacy count of every paid run at 0.

**Non-goals:**
- The history rewrite itself, deleting GitHub Actions artifacts or caches, contacting GitHub Support (owner steps
  after the merge, see the handover).
- App code that reads `what`, `typical_height_m`, `moves`, `horizon_y` or `zones` (the later spike).
- No app behaviour change except the shipped pack and the developer-build "Load demo pack" (T6b); no new module, module dependency, interface or persisted format.
- Re-running the paid evaluations whose records go (model comparisons, story modifiers, background clean-up with
  image models, the lighting and looks live checks). Their pages keep their tables as dated records.
- Removing pack-1 samples from devices that installed them (Q4).
- The Haiku half of the test stories (Q3).
- Rebuilding the local demo pack with new recipes (it is the pack-1 build as it is; its stories load through the
  format migrations). Annotating the real photos with sizes and zones (the later spike does that locally).

## Repository and architecture
Evidence at `3b0842b`:

**Where the real material is (current tree):**
- `test/fixtures/drawings/real/`: the six photos, `expected.json` (v2 with `regions` and `items`), `lights.json`,
  `mouths.json`, `README.md`, `model-masks/<photo>/<finding>.png` with `manifest.json` (EfficientSAM-S, recorded on the
  host by `scripts/cut_out_sam.py --findings`, read by `test/eval/cut_out/recorded_model.dart`).
- `integration_test/fixtures/real_photos.dart` (base64 of the six photos, 1000 px, ~1 MB), `owl_photo.dart` (one
  photo), `real_truth.dart` and `real_scan_answers.dart` (generated copies; checked by
  `test/features/drawings/real_truth_copy_test.dart` and `real_scan_answers_copy_test.dart`).
- `assets/samples/` (pack 1): 104 drawing files for six ids (`sample-meadow`, `-cat`, `-owl`, `-princesses`,
  `-animals`, `-room`), 7 stage sets and 18 stories, `manifest.json`; ~11 MB. Built by `tool/sample_stories/`
  (`sample_build.dart` reads the truth through `loadTruth()`, the default recorded answers and the model masks;
  `sample_recipe.dart` holds the photo, stage set and story recipes with family names and prompts written for the real
  drawings).
- `test/fixtures/test_stories/` (30 stories on pack-1 ids, `runs.json`, the stage set `test-set-path`) and
  `test/tool/fixtures/test_pack/{muse,haiku}/` (two recorded answers), from plan ai-wishes-and-test-stories;
  `tool/test_pack/test_pack_recipes.dart` names pack-1 stage sets.
- `docs/evaluations/` pictures (checked by eye on contact sheets during planning):
  - showing real drawings: all of `background-clean-up/` (9 real, 3 synthetic), `inpainting-models/` (9 real, 3
    synthetic), `cut-out-quality/cut-outs/` and `regions/`; `lighting/truth-*.jpg` (6), `lighting/glows-family.jpg`,
    `glows-girl.jpg`, `night-curve.jpg`, `weather-sheet.jpg`; `looks/boring.jpg`, `magic.jpg` (its "optional lights"
    tiles), `moods.jpg`, `night.jpg`, `seasons.jpg`, `times.jpg`;
  - only the built-in demo figures (stay): all of `effects/`, `ui-exploration-story-spike/`, the other 15 lighting
    pictures, `looks/crayon.jpg`, `lightning.jpg`, `sky.jpg`, `toolkit.jpg`, `weather-variants.jpg`,
    `written-haiku.jpg`, `written-muse.jpg`. The executor confirms the looks and lighting ones at full size.
- `docs/evaluations/` records derived from them (text): `ai-scan/` (21 model folders, the default model's answers in
  `meta-muse-ember-1.1-minimal/` included, `parts-cutout/`), `story-generation/` (scripts, raw), `story-modifiers/`
  (scripts, raw, round 2 with `reading/`; 1,514 files, 18 MB), `lighting/raw/`, `cut-out-quality/raw/`, `looks/raw/`,
  `looks/written/`. `free-models/raw/` is not derived (model list, rate limits).
- Code that names or reads them (found with grep for the six names and `drawings/real`): `test/support/real_photos.dart`
  (`realDir`, `TruthPhoto`, `loadTruth`, `checkWholeFigure`) and its test; `test/eval/` (`cut_out/*`, `story_inputs.dart`,
  `story_eval.dart`, `one_tap_eval.dart`, `story_effects_inventory.dart`, `ai_scan_eval*.dart`, `assessment_eval*`,
  `free_models_eval*`, `mouths_eval*`, `background_clean_up_eval*`, `lighting/*`, `looks/toolkit_eval.dart`,
  `story_player_bundle_test.dart`, `translation_eval.dart`); `test/features/drawings/` (`review/opencv_segmenter_test`,
  `opencv_figure_cutter_test`, `cut_out_quality_eval_test`, `ai_cut_assist_eval_test`, `figure_proposals_use_case_test`,
  `scanning/opencv_paper_test`, `library/background_fill_eval_test`, `drift_drawing_library_test`,
  `thumbnail_backfill_test`, the two copy tests); `test/features/stories/writing/own_lines_test.dart` ("Quaki", a name
  the AI gave a real figure); `test/tool/sample_pack_build_test.dart`, `test_pack_build_test.dart`;
  `integration_test/` (`cut_out_model_test`, `segmentation_test`, `scan_test`, `review_test`, `one_tap_story_test`,
  `plates_test`, `stage_preview_test`, `stage_sets_from_image_test`, `wide_stage_sets_test`); `tool/story_player/`
  (`lighting_lab.dart`, `looks_lab.dart`: backdrops by photo name), `tool/marionette_main.dart` (comment),
  `scripts/cut_out_sam.py`, `scripts/check_release_bundle.py` (`FIXTURES`), `lib/` (two doc comments:
  `description_vocabulary.dart`, `review/domain/review.dart`), `.github/workflows/ci.yml` (artifact
  `segmentation-outlines`, generic), docs (`architecture.md` §8, `modules/drawings.md`, evaluation pages, plans,
  `FIRST_DRAFT.md`, `TASKS.md`, `docs/log.md`).
- `test/fixtures/drawings/records/` is hand-written (README; checked: none of the real answers' names in it) and
  stays. `test/fixtures/ai_scan/` and `test/fixtures/stories/llm/` use generic hand-written names ("Hoppel" the hare)
  and stay.
- The local, untracked `samples/` folder in the owner's checkout
  (`/Users/patric.sherif/private/development/kritzel-theater/samples/`) holds the real photos (PNG) and is not in
  `.gitignore`. The batch worktree has no `samples/`; tools reach it by absolute path.
- The developer test pack (`lib/app/developer/test_pack_install.dart`, `scripts/push_test_pack.py`) refuses a pack that
  holds drawings on purpose (it must not shadow a sample); the sample installer (`lib/app/sample_install.dart`,
  `installSamples`, `loadSampleManifest(AssetBundle)`) reads pack 1 from the asset bundle.

**The made-up set** (`/Users/patric.sherif/private/development/kritzel-theater-work/synthetic-samples/`, read-only
input): `out/<name>.jpg` (17 photos, 7.7 MB, JPEG q92, no metadata), `out/<name>/masks/<n>.png` (true masks at the
straightened sheet, long side 1024 px, actors first, then items, in `expected.json` order), `out/<name>/truth.json`,
`meta.json`, `overlay.jpg`, `zones.jpg`; `out/expected.json`, `lights.json`, `mouths.json` (every actor, unfiltered),
`zones.json`, `README.md`, `LICENSE-images.md` (CC0 1.0), `sources.json`, `contact-sheet.jpg`; generator
`gen/*.py` (numpy, opencv-python-headless; `page.py` and `finalize.py`'s page part build the artifact page; comments
point at `../design4`), venv `.venv` (numpy 2.5.5, opencv-python-headless 5.1.0.95). Its README maps every real-set
difficulty profile to made-up photos. `quarterTurns` is 1 (up at the photo's right) or 3 (up at the left);
`test/support/real_photos.dart` turns any count.

**Costs measured before** (for the budget): a default scan (`meta/muse-ember-1.1@minimal`) cost 0.0006–0.0009 USD per
real photo; pack 1's 18 sample stories took 24 requests, 0.0266 USD; the 15 Muse test stories 0.0179 USD (the 15
Haiku ones 0.0405).

**Design (settled):**
1. **New paths only** for everything new, so that the history rewrite can purge old paths and folders without
   touching new content: fixtures in `test/fixtures/drawings/photos/`, device copies in
   `integration_test/fixtures/test_photos.dart`, `photo_truth.dart`, `photo_scan_answers.dart`, pack-2 ids that share
   no prefix with pack 1, new test story job names and stage set id, new evaluation pictures in
   `docs/evaluations/made-up-drawings/`, recorded answers for the test pack tool's dry test in
   `test/tool/fixtures/test_pack_2/`. Paths that must stay (`assets/samples/manifest.json`, `runs.json`, the tools'
   recipe files) keep their path; their old versions are purged by blob id (handover).
2. **Identifiers** that say "real" are renamed: `test/support/real_photos.dart` → `test/support/test_photos.dart`
   (`realDir` → `photosDir`; `TruthPhoto`, `loadTruth`, `checkWholeFigure` keep their names),
   `real_photos_test.dart` → `test_photos_test.dart`, `realPhotos` → `testPhotos`, `realTruth` → `photoTruth`,
   `realScanAnswers` → `photoScanAnswers`, the copy tests → `photo_truth_copy_test.dart`,
   `photo_scan_answers_copy_test.dart`. Comments that say "the six real photos" say "the made-up test photos".
3. **The default answers become fixtures:** `test/fixtures/drawings/photos/scan-answers/<photo>.json` (the eval
   harness's raw answer file, as `docs/evaluations/ai-scan/<model>/<photo>.json` was). One constant
   `scanAnswersDir` in `test/support/test_photos.dart` replaces `recordedDir`/`storyScanAnswers`/`cutoutScanDir` and
   the literal paths in the dry-run tests. `recordedModels` (`test/eval/cut_out/cut_out_paths.dart`) keeps only the
   default model; the free variant's and Haiku's recorded rows leave the cut-out tables (no budget to record them).
4. **Model masks:** `test/fixtures/drawings/photos/model-masks/<photo>/<finding>.png` + `manifest.json`, recorded by
   `scripts/cut_out_sam.py --findings` from the new default answers, as before.
5. **Device copies:** the integration tests run on the six counterparts only (device time stays as today):

   | Real photo (removed) | Counterpart (same difficulty profile) | Pack-2 id |
   | --- | --- | --- |
   | family-on-meadow-sideways | knights-and-dragon-sideways | `sample-knights` |
   | cat-by-tree-sideways | dog-on-a-rug-sideways (up at the left: `quarterTurns` 3) | `sample-dog` |
   | painted-owl-on-branch | painted-elephant-with-balloons | `sample-elephant` |
   | pencil-princesses-sideways | pencil-robots-sideways | `sample-robots` |
   | animals-in-enclosures | sea-animals-in-tanks | `sample-tanks` |
   | girl-in-her-room | boy-in-the-kitchen | `sample-kitchen` |
   | (movement) | boats-on-the-lake | `sample-boats` |
   | (movement) | street-with-cars-sideways | `sample-street` |

   `owl_photo.dart` goes; `scan_test.dart` takes the elephant from `test_photos.dart`. Host tests (`flutter test`) use
   all 17.
6. **The fixture README** (`test/fixtures/drawings/photos/README.md`) is the set's `out/README.md` with this
   repository's paths, plus the sections the real README had that are about the method, not the photos ("Ground
   truth", "Whole-figure check", "Measured criteria", "Mouths", "How the tests use these files"), and the new measured
   tables ("Results", "Items") written from this plan's runs. `test/fixtures/drawings/README.md` points at it.
7. **The guard** (`test/architecture/no_real_drawings_guard_test.dart`, pure Dart over `git ls-files`, like the other
   guards there): fails when a tracked file outside the allowlist of Decision 8 contains one of the six photo names
   or a pack-1 id (`sample-meadow`, `sample-cat`, `sample-owl`, `sample-princesses`, `sample-animals`, `sample-room`,
   `sample-set-journey`, `sample-story-journey`, `sample-story-magic`, `sample-story-own-lines` as whole ids), or when
   a tracked path starts with `samples/`. The guard file itself holds the names (allowlisted).

```mermaid
flowchart LR
  set["made-up set (work folder, read-only)"] --> gen["tool/made_up_drawings (new)<br/>generator, AGPL"]
  set --> fx[("test/fixtures/drawings/photos (new)<br/>17 photos CC0, true masks, truth files")]
  fx --> scan["ai_scan eval, default model<br/>paid, about 0.02 USD"]
  scan --> ans[("photos/scan-answers (new)")]
  ans --> sam["scripts/cut_out_sam.py --findings<br/>local, 0 USD"]
  sam --> mm[("photos/model-masks (new)")]
  fx --> tests["host tests and evals (changed)<br/>thresholds measured again"]
  ans --> tests
  mm --> tests
  fx --> dev[("integration_test/fixtures (new copies)<br/>six counterparts")]
  ans --> dev
  dev --> itests["integration tests (changed)"]
  mm --> sb["tool/sample_stories (changed recipes)<br/>paid, about 0.035 USD"]
  ans --> sb
  sb --> pack[("assets/samples pack 2 (new ids)")]
  pack --> tp["tool/test_pack (changed jobs)<br/>paid, about 0.02 USD"]
  tp --> ts[("test/fixtures/test_stories (rewritten)")]
  real[("real photos and all derived files")] -.-> gone["removed in T7, purged after the merge"]
  classDef new fill:#d9f2d9,stroke:#2e7d32;
  classDef changed fill:#fff3cd,stroke:#b8860b;
  classDef removed fill:#f8d7da,stroke:#a71d2a;
  class gen,fx,ans,mm,dev,pack new;
  class tests,itests,sb,tp,ts,scan,sam changed;
  class real,gone removed;
```

No module, module dependency, public interface or persisted format changes: the pack manifest stays format 1 (pack
version 2 is data), `expected.json` keeps version 2's shape (its new fields are additive and read by nobody), and the
developer test pack loader is unchanged. So no ADR and no `isaqb-software-architect` round (Decision 12).

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Where the new set lives | `test/fixtures/drawings/photos/` and the other new paths of Design 1 | The purge after the merge can then remove old paths and whole old folders without touching new files. Rejected: reusing `real/` and `real_photos.dart` (a path purge would delete the new set; the name would be false) | planning |
| 2 | Renames | "real" identifiers and files renamed (Design 2) | Names must not claim real drawings; a mechanical rename in the same change is cheapest now | planning |
| 3 | Default answers | Recorded again for the 17 photos with `meta/muse-ember-1.1@minimal`, German, scans only (`KRITZEL_EVAL_PARTS=0`), kept as fixtures; only the default model | The app's default; the scan request carries the light and glow words, so the light/glow scoring keeps an input. Other models' recordings cost more than the budget (Haiku about 0.006 USD per photo) | owner (answer 2), repo |
| 4 | Model masks | Recorded on the host with `scripts/cut_out_sam.py --findings` from the new answers (0 USD) | The same method as the real set's masks (plan cut-out-fix) | owner (answer 2), repo |
| 5 | Re-tuning thresholds | For every assertion whose number was measured on the real photos: measure on the made-up set, set the floor (or ceiling) to the measured value, and list the misses by photo and figure as known gaps in the fixture README (skipped by name with their reason, as `opencv_figure_cutter_test.dart` does today). Thresholds that are product bounds stay as they are: time limits (3 s / 10 s segmentation, 60 s fill), candidate range (actors..24), corner error (3 % / 4 % inset), IoU bars (0.7 / 0.6 / 0.85), `minPartsLongSide`. Every changed number goes into the before/after table | Keeps each test a regression guard on data it can see, without pretending the new set is as easy or as hard as the old one. Rejected: keeping the real-set numbers (meaningless on other photos) or lowering bars (would hide regressions). A miss that shows an app error (exception, timeout, wrong orientation) is a bug: stop and report, no app fix in this plan | coordinator brief, repo pattern |
| 6 | The shipped pack | Pack 2: the eight drawings of Design 5, a stage set per drawing plus a two-screen voyage (`sample-set-voyage`: street, then boats), 11 story recipes (one per drawing, `sample-story-voyage`, `sample-story-spell` for magic, `sample-story-our-lines` for the family's own lines) in German and English = 22 stories; home story `sample-story-knights-{de,en}`; `samplePackVersion` 2 | New ids are required: the installer never reinstalls an id it installed before (`installSamples`), and new ids keep the purge path-safe. Eight drawings keep the pack near today's size and cover walking, flying, floating and driving; all 17 stay test fixtures. Q2 lets the owner pick another number | owner ("the shipped sample pack becomes the made-up drawings"), repo |
| 7 | Test stories on a test phone | **Rewritten** on pack 2 with Muse Ember only (17 jobs, about 0.02 USD) and committed as today ("the generated stories can go into the tests"); the 30 old ones, `runs.json`, `test-set-path` and their recorded answers move to `samples/test_pack/` (Decision 17) with a built pack ready for `scripts/push_test_pack.py --pack`; they play beside the local demo pack (Decision 18) | The old test stories are derived from the real drawings (cast names the AI gave, texts about the real figures), so they leave the repository, but they are kept locally for demos | owner (2026-12-23), budget, repo |
| 8 | What counts as derived | Removed now and purged after the merge: (A) every picture of or from the real drawings, base64 copies included; (B) every record made from them: ground truth, recorded AI answers, AI-written stories on their figures, the test pack's recorded answers; (C) the old versions of files that stay but held their text (recipes, `story_inputs.dart`, `one_tap_eval.dart`, `story_effects_inventory.dart`, `own_lines_test.dart`, the pack and test-story manifests): their current content is rewritten, their history versions are purged by blob id. **Stay** as dated records (the allowlist of the guard): `docs/plans/**`, `docs/log.md`, `TASKS.md`, `FIRST_DRAFT.md`, `docs/evaluations/*.md` (the pages keep their result tables with the photo names as labels, plus a note), and the guard itself | The owner: "everything derived from them must leave the repo"; the dated pages are the record of past decisions and name the photos only as labels with short descriptions. Q1 asks whether the names should also be rewritten out of the history | owner, planning |
| 9 | Evaluation pictures | Removed (Decision 8). Regenerated on the made-up set, in `docs/evaluations/made-up-drawings/`, only where a committed tool makes them at 0 USD: the cut-out quality region and cut-out overlays (`KRITZEL_EVAL_DETAILS=1`) and the lighting truth sheets (`KRITZEL_LIGHT_SHEETS=1`), for the six counterparts. The other pages get a one-line note where a picture was ("picture removed on <date>: it showed a real drawing") | Pictures from the developer player's labs or from paid image models would need a simulator session or money for a dated record | planning |
| 10 | The generator in the repository | `tool/made_up_drawings/` (`build.py`, `engine.py`, `kit.py`, `photo.py`, `scenes.py`, `semantics.py`, `finalize.py` without its page part, `requirements.txt` pinning numpy 2.5.5 and opencv-python-headless 5.1.0.95, `README.md`), every `.py` with the SPDX header (`scripts/check_spdx.py` checks Python). It writes into `build/made_up_drawings/` by default and into the fixture folder with `--out`. `page.py`, `__pycache__`, the artifact site and the `../design4` references stay out. Not shipped, so outside `scripts/check_licenses.sh` (which checks the app's Dart dependencies), like the `cut_out_sam.py` venv | Owner (answer 5). The committed images are authoritative; a rebuild is checked once for byte equality and the result recorded (a difference from library versions is not a blocker) | owner, repo |
| 11 | The new truth fields | `figures` (`what`, `typical_height_m`, `moves`, `sky_body`), `horizon_y` and `zones` are committed in `truth.json` per photo and `zones.json`, read by no code in this plan | Input for the approved spike after the history rewrite | owner (brief) |
| 12 | Architecture | No ADR, no architecture round: no module, dependency, interface or persisted-format change | The contract's triggers don't apply; the privacy rule is a product decision (FIRST_DRAFT.md) and a hard rule line (CLAUDE.md) | CLAUDE.md |
| 13 | Rules | CLAUDE.md "Kids' privacy" gains: "No real child's drawing, nor anything made from one (photos, crops, masks, AI answers, stories), is committed; committed tests and the sample pack use the made-up set in `test/fixtures/drawings/photos/`; demos, spikes, evaluations and fine-tuning use the real drawings from the local, git-ignored `samples/` folder, and only their numbers are committed (owner, 2026-12-22 and 2026-12-23)." `FIRST_DRAFT.md` records the decision (dated, with the quotes) and marks the 2026-12-19 exception for the six photos as withdrawn. `.gitignore` gains `/samples/` | Makes the rule durable for every later session; the owner's decision covers this hard-rule change | owner |
| 14 | `mouths.json` filter | Keep an actor when its cut-out's long side, in pixels of the straightened drawing as `SheetRun` stores it, is at least `DrawingAnalysis.minPartsLongSide` (200) and the model path cuts it; the description says so | The same rule as the real file (owner, answer 4) | owner, repo |
| 15 | Budget and order | Cap **0.10 USD** on the eval key, in this order: scans (expected 0.015–0.02), sample stories (expected about 0.035), test stories (expected about 0.02). Each run uses its tool's budget variable: the scan harness 0.04; the sample tool counts `KRITZEL_SAMPLES_SPENT` (the scans' spend) into its cap of 0.075 for scans and samples together; the test pack tool gets what is left of 0.10 minus 0.005 and writes job by job until it is used | The scans gate everything else; the test stories are the part that can shrink | owner (answer 2), measured costs |
| 16 | Pack-1 samples on devices | Left alone (Q4): only the owner's test devices have them; the app has not shipped | No app code for a one-off; the owner can delete them in the library | planning |
| 17 | The real set, locally | Before T7: copy `test/fixtures/drawings/real/` (photos, truth files, README, `model-masks/`) to `samples/real-set/` with the same layout, plus the default model's answers as `samples/real-set/scan-answers/`; pack 1 (`assets/samples/` as at the baseline) to `samples/demo_pack/`; the old test stories and answers to `samples/test_pack/`; a `samples/README.md` that says what each folder is, that it must never be committed or uploaded, and how to use it. Check every copy by SHA-256 before deleting the originals. `.gitignore` gains `/samples/`; the guard fails on any tracked `samples/` path. `KRITZEL_PHOTOS_DIR` (read in `test/support/test_photos.dart`, the one place `photosDir` is defined) points every harness and spike tool at another folder of the same layout; default the committed made-up set, so CI and `flutter test` never need the real one. A run on the real set writes its raw output only to `../kritzel-theater-evaldata/` or `build/`; committed evaluation pages from such runs carry numbers, with the photo names as labels, and no pictures, answers or stories (pictures may go to the owner's private canvas) | The owner, 2026-12-23: real drawings "for anything that flows into our development, finetuning, spikes"; the same layout keeps one code path for both sets. The owner's checkout is the one place that already holds the photos; the main worktree's `samples/` is reached by absolute path from other worktrees. Rejected: keeping the real set in the repository behind a flag (public repo) | owner |
| 18 | Demo stories with the real drawings | A developer-build action "Load demo pack" (Settings → Developer, `KRITZEL_DEV` only, beside "Load test stories") installs a pushed pack-1 folder through `installSamples` from a file-backed asset bundle (`demo_pack` folder, found like `test_pack`); `scripts/push_test_pack.py --demo` pushes `samples/demo_pack/` there. Its ids are pack 1's, so a device that kept pack 1 (Q4) needs nothing, and the archived test stories play on it. The test pack's refusal of drawings stays. The developer marker keeps both actions out of store builds (`scripts/check_release_bundle.py`) | Demo stories keep the real drawings without a byte of them in the repository; reuses the sample installer instead of a second install path (CLAUDE.md "Reuse screens and flows"). Rejected: pushing photos to the gallery and scanning them each time (no ready stories); a rebuild of pack 1 from recipes kept outside the repository (a recipe loader the tool doesn't have; pack 1 as built is enough for demos) | owner (2026-12-23), repo |

## Tasks
Each task ends with a commit on `feat/replace-real-drawings` and a line in "Execution notes (nonbinding)". The key is
read only inside the command: `KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never
printed.

### T1: the made-up set and its generator in the repository
- Behaviour: copy the set into `test/fixtures/drawings/photos/`: the 17 photos, `<name>/masks/*.png`,
  `<name>/truth.json`, `expected.json`, `lights.json`, `mouths.json` (unfiltered until T3), `zones.json`,
  `LICENSE-images.md`, `sources.json`, `contact-sheet.jpg`, and the README draft (Design 6; the measured tables come in
  T4). Not copied: `overlay.jpg`, `zones.jpg`, `meta.json` (regenerable by the generator; the README's sections come
  from `meta.json`). Copy the generator into `tool/made_up_drawings/` (Decision 10) with SPDX headers, `--out`, and a
  README on how to rebuild (a throwaway venv under `build/`, `pip install -r requirements.txt`). Add `/samples/` to
  `.gitignore`. Then the local copies of Decision 17 into
  `/Users/patric.sherif/private/development/kritzel-theater/samples/` (`real-set/`, `demo_pack/`, `test_pack/`,
  `README.md`), from the baseline's files; the owner's six PNGs stay where they are.
- Paths: `test/fixtures/drawings/photos/**`, `tool/made_up_drawings/**`, `.gitignore`; outside the repository:
  `samples/{real-set,demo_pack,test_pack}/`, `samples/README.md`.
- Check: the generator into `build/made_up_drawings/` in a throwaway venv; compare SHA-256 of photos and masks with
  the copied ones; record "identical" or the differing files. `python3 scripts/check_spdx.py` → 0. The local copies:
  SHA-256 of every copied file equals its source; `git -C <main checkout> status --short` shows no `samples/` entry
  once `.gitignore` is merged (until then the folder stays untracked, as today).
- Stop if: an image in the set shows anything that is not plainly made up (it can't, per `sources.json`; a look at the
  contact sheet is enough).

### T2: point the photo support at the new set and record the default answers (paid)
- Behaviour: Design 2 and 3: `test/support/test_photos.dart` reads `photosDir` (`KRITZEL_PHOTOS_DIR` or the
  committed set, Decision 17); `TruthPhoto` reads `quarterTurns` 3;
  `scanAnswersDir`; every user of `realDir`, `recordedDir`, `storyScanAnswers`, `cutoutScanDir` and the literal
  `docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal` path switches. Then the live scan:
  `KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@minimal KRITZEL_EVAL_PARTS=0 KRITZEL_EVAL_OUT=build/eval/rescan
  KRITZEL_EVAL_BUDGET_USD=0.04 KRITZEL_EVAL_OPENROUTER_KEY="$(cat …)" flutter test test/eval/ai_scan_eval_test.dart`
  (probe one photo first with `KRITZEL_EVAL_PHOTOS`). Copy the 17 answer files into `scan-answers/`; keep the run's
  report in `build/` and its numbers for T8.
- Paths: `test/support/test_photos.dart` (renamed), `test/support/test_photos_test.dart` (renamed; the actor count
  and region checks for the new set), `test/eval/**` path constants, `test/fixtures/drawings/photos/scan-answers/`.
- Check: `flutter test test/support/test_photos_test.dart test/eval/ai_scan_eval_dry_run_test.dart` passes; 17 valid
  answers; spend and the harness's privacy count in the notes.
- Stop if: an answer is invalid after the harness's one retry (record it; a photo without a valid answer is dropped
  from the recorded-answer tests by name, not re-asked beyond the cap); spend would pass 0.04.

### T3: model masks, the mouths filter and the device copies
- Behaviour: `KRITZEL_EVAL_DETAILS=1 flutter test test/features/drawings/review/cut_out_quality_eval_test.dart` writes
  `findings.json` and the working images; `python -I scripts/cut_out_sam.py --findings . efficientsam-s
  <encoder.onnx> <decoder.onnx> test/fixtures/drawings/photos/model-masks` (models from `scripts/fetch_assets.py`,
  onnxruntime in a throwaway venv) writes masks and `manifest.json`; `test/eval/cut_out/recorded_model.dart` points
  there. Filter `mouths.json` (Decision 14). Generate `integration_test/fixtures/test_photos.dart` (the six
  counterparts, `sips -Z 1000 -s format jpeg -s formatOptions 65`, base64, as the old file's header says),
  `photo_truth.dart`, `photo_scan_answers.dart`, and the two copy tests.
- Paths: `test/fixtures/drawings/photos/model-masks/**`, `mouths.json`, `test/eval/cut_out/recorded_model.dart`,
  `integration_test/fixtures/{test_photos,photo_truth,photo_scan_answers}.dart`,
  `test/features/drawings/photo_{truth,scan_answers}_copy_test.dart`, `scripts/cut_out_sam.py` (docstring).
- Check: the copy tests pass; every mask has the working size (`RecordedFigureModel` throws otherwise).

### T4: every test on the new set, thresholds measured again
- Behaviour: switch every file listed under "Code that names or reads them" (host tests, evals, dry runs, integration
  tests, `tool/story_player` labs, `tool/marionette_main.dart`, `scripts/check_release_bundle.py` `FIXTURES` →
  `test/fixtures/drawings/photos`, the two `lib/` doc comments) to the new set and the six counterparts (Design 5).
  Integration tests that pick a photo by role take its counterpart and adapt figure names, counts and rotate taps
  (the dog needs three quarter turns or one turn the other way). Recorded-answer scorings that lose their input
  (`lighting/light_tags_test`'s and `glow_tags_test`'s recorded paid runs, the hints answers) score the new default
  answers where the request is the app's scan (light and glow words); otherwise they keep only their hand-made cases
  and say so in a comment. `own_lines_test.dart` uses made-up names. Re-tune per Decision 5: before numbers from the
  current assertions and the real README's tables (copied into the before/after table before T7 removes them), after
  numbers from this run. Fill the README's "Results" and "Items" tables. Regenerate the free evaluation pictures
  (Decision 9) into `docs/evaluations/made-up-drawings/`.
- Paths: the files listed above, `test/fixtures/drawings/photos/README.md`, `docs/evaluations/made-up-drawings/**`.
- Check: `flutter test` (whole suite) passes; `flutter analyze` clean; record the suite's run time before and after.
  If it grows by more than 3 minutes, run the heavy evals in CI on the six counterparts and all 17 with
  `KRITZEL_CUT_OUT_ALL=1` (recorded as an adjustment). Integration tests: run the changed files on an Android emulator
  (phone; `flutter drive`, as `.github/scripts/run_integration_tests.sh` does) before the push; CI runs phone and
  tablet.
- Stop if: a miss is an app error (Decision 5), or a test can only pass by changing app code.

### T5: sample pack 2 (paid)
- Behaviour: rewrite `tool/sample_stories/sample_recipe.dart`: `photoRecipes` for the eight drawings with pack-2 ids,
  `familyNames` only where the new answers leave a name empty (made-up names), `stageSetRecipes` (one per drawing,
  `sample-set-voyage`), `storyRecipes` (Decision 6: the same showcase spread as pack 1: basics, effects, tones and
  genres, a journey, a transformation and entrances; the own-lines story with made-up lines), `samplePackVersion` 2.
  `sample_polish.dart`: polish only where a new story needs it. Build: `KRITZEL_SAMPLES=1
  KRITZEL_SAMPLES_ANSWERS=../kritzel-theater-evaldata/samples-2 KRITZEL_SAMPLES_BUDGET_USD=0.075
  KRITZEL_SAMPLES_SPENT=<T2's spend> KRITZEL_SAMPLES_SHEETS=build/samples/sheets KRITZEL_EVAL_OPENROUTER_KEY="$(cat …)"
  flutter test tool/sample_stories/sample_stories_test.dart`; read the contact sheets and texts (the privacy check:
  no real names, nothing from the old stories). Remove pack-1 files from `assets/samples/`. Update
  `test/tool/sample_pack_build_test.dart`, `test/eval/translation_eval.dart` and `test/app/test_pack_install_test.dart`
  ids.
- Paths: `tool/sample_stories/**`, `assets/samples/**`, the tests named.
- Check: `flutter test test/tool/sample_pack_build_test.dart test/app/` passes; the pack's size in the notes; privacy
  count 0; spend in the notes.
- Stop if: spend would pass the cap (the tool stops; keep what was written); a story fails validation after the
  writer's repair round twice (drop the recipe, record it).

### T6: test stories on pack 2 (paid)
- Behaviour: archive the 30 old stories, `runs.json` and `test-set-path` to
  `../kritzel-theater-evaldata/test-pack/real-archive/` (outside the repository; check the copy before deleting).
  Rewrite `tool/test_pack/test_pack_recipes.dart` with 17 jobs on pack 2 (one or two per stage set as before, the
  kitchen blank story in the eight tones, a three-screen path `test-set-way` over `sample-tanks`, `sample-dog` and
  `sample-elephant`, plus `boats-race` and `street-ride`), Muse Ember only. Run the tool with
  `KRITZEL_TEST_PACK_BUDGET_USD` = what is left of 0.10 minus 0.005. Replace the dry test's fixtures with two answers
  of this run in `test/tool/fixtures/test_pack_2/`. Build and push the pack once to an Android emulator
  (`scripts/push_test_pack.py --android <serial>`, profile developer build) and load it.
- Paths: `tool/test_pack/**`, `test/fixtures/test_stories/**`, `test/tool/fixtures/test_pack_2/**`,
  `test/tool/test_pack_build_test.dart`.
- Check: the format test over `test/fixtures/test_stories/` and `test/tool/test_pack_build_test.dart` pass; on the
  emulator "Load test stories" reports the count and 0 that can't play.
- Stop if: the remaining budget covers fewer than 8 jobs (write those, record the rest as a follow-up).

### T6b: the local demo pack and the real set for spikes (Decisions 17, 18)
- Behaviour: "Load demo pack" in the developer settings (strings in `app_en.arb`/`app_de.arb`), installing a pushed
  `demo_pack` folder through `installSamples` with a file-backed bundle; `scripts/push_test_pack.py --demo [--pack
  <folder>]` (default `samples/demo_pack` of the main checkout). Document `KRITZEL_PHOTOS_DIR` and the local folders in
  `test/fixtures/drawings/photos/README.md` and `samples/README.md`. Probe the real set once through the setting:
  `KRITZEL_PHOTOS_DIR=<main checkout>/samples/real-set flutter test test/support/test_photos_test.dart` with its
  real-set counts (an environment-dependent check skipped without the setting), 0 USD.
- Paths: `lib/app/developer/**`, `lib/app/sample_install.dart` (only if the bundle needs a seam),
  `lib/core/l10n/app_{en,de}.arb`, `scripts/push_test_pack.py`, their tests (widget test at phone and tablet sizes,
  unit test of the file bundle and the installer with a temp folder holding a tiny made-up pack), the README files.
- Check: the tests pass; on the Android emulator: push `samples/demo_pack`, "Load demo pack" installs its drawings,
  stage sets and stories, a pack-1 story plays; push `samples/test_pack`, "Load test stories" reports 30 and 0 that
  can't play. No screenshot of it is committed. `scripts/check_release_bundle.py` on the release APK: OK.
- Stop if: installing from a folder needs a change to `installSamples`' public shape beyond an optional bundle
  argument (record and ask).

### T7: remove the real material and everything derived from it
- Behaviour: delete Decision 8 (A) and (B) from the tree: `test/fixtures/drawings/real/`, the four
  `integration_test/fixtures` files, the old support files, `test/tool/fixtures/test_pack/`, the evaluation pictures
  and folders listed under "Where the real material is". On each evaluation page that loses a picture or raw folder:
  the one-line note, links to removed files turned into plain text, and a link to `made-up-drawings.md`. Add the guard
  (Design 7).
- Paths: the deletions, `docs/evaluations/*.md`, `test/architecture/no_real_drawings_guard_test.dart`.
- Check: the guard passes; `git grep` as in the acceptance; a contact sheet of every image tracked under `docs/`,
  `test/`, `integration_test/` and `assets/` after the change, checked by eye (listed in the PR); OKF validator.

### T8: documentation
- Behaviour: `docs/evaluations/made-up-drawings.md` (type Evaluation): why, the set and its coverage table, the
  recordings (scan answers, masks; cost), the before/after table of every changed assertion (test, metric, real set,
  made-up set, new threshold, known gaps), the sample pack 2 and test story runs (cost, counts), the regenerated
  pictures; listed in `docs/evaluations/index.md`. `docs/modules/drawings.md` (fixture paths), `docs/architecture/
  architecture.md` (§8 samples line), `FIRST_DRAFT.md` and `CLAUDE.md` (Decision 13; CLAUDE.md's status paragraph
  names this plan as done when it is), `TASKS.md` (tick the line; update "Final sample check before the beta" to pack
  2's numbers; follow-ups found), `docs/log.md`. Run `document-with-okf` as an impact check.
- Check: `/Users/patric.sherif/private/development/kritzel-theater/.venv/bin/python
  /Users/patric.sherif/private/development/kritzel-theater/.claude/skills/validate/scripts/okf_validate.py docs` →
  conformant.

### T9: the purge list, gates and delivery
- Behaviour: refresh "After the merge: history rewrite" in the execution notes from the final tree: the path list
  (checked against `git log --all --name-only`: every historical path that matches is listed, no new path matches),
  and the blob ids of group C (`git rev-list --all --objects -- <path>` minus the blob at the head). Then the gates,
  `/code-review` at medium effort with confirmed findings fixed, push, PR (`pr-summary`, head-commit links), CI, merge
  with a merge commit, branch cleanup, `Done` line, per CLAUDE.md "Batch pipeline".
- Check: the gates under "Verification".

## Verification
**Local gates before the push** (working directory: the worktree root):
- `flutter pub get`; `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`;
  `flutter analyze`; `flutter test` (includes the new guard and the network guard);
  `python3 scripts/check_boundaries.py`; `python3 scripts/check_spdx.py`; `scripts/check_licenses.sh` (no new Dart
  dependency); `python3 scripts/check_release_bundle.py --self-test` and on a release APK
  (`flutter build apk --release` → OK, no fixture hash in the bundle); the OKF validator.
- The changed integration test files on an Android emulator phone (T4); the pack and test pack on the emulator (T5,
  T6).

**CI:** `checks` and the Android phone and tablet platform jobs on the PR; iOS in the next nightly run (the change is
Dart-only and assets; no `ios/` or plugin change, so no local iOS run is required).

**Pending manual acceptance (owner):** watch a pack-2 sample story on a phone and a tablet; look at the contact sheet
of the new pack.

## Authority
- Repository edits: the paths of T1–T9 and T6b, adjacent tests and generated files (`*.g.dart` if any; the l10n
  files only for T6b's strings).
- **Agreed extensions (approved with this plan):**
  - read the made-up set from `/Users/patric.sherif/private/development/kritzel-theater-work/synthetic-samples/`
    (read-only);
  - write the local copies into `/Users/patric.sherif/private/development/kritzel-theater/samples/` (new subfolders
    and `README.md` only; the owner's six PNGs untouched), never staged or committed;
  - paid OpenRouter requests through the eval harness and the two tools, with `data_collection: deny`, up to
    **0.10 USD** in all on the eval key (`~/.config/kritzel-eval/openrouter.key`, never printed);
  - write raw answers and the archive outside the repository in `../kritzel-theater-evaldata/` (`samples-2/`,
    `test-pack/`, `test-pack/real-archive/`);
  - throwaway Python venvs under `build/` (numpy, opencv-python-headless, onnxruntime; not project dependencies);
  - the Android emulator for the device checks;
  - VCS and GitHub per CLAUDE.md "Batch pipeline": branch, commits, push, PR, merge after green CI and the code review,
    branch cleanup. Every `gh` call with `GH_CONFIG_DIR="$HOME/.config/gh-private"`.
- **Not authorized:** committing, uploading or publishing anything from `samples/`; the history rewrite, force pushes, deleting Actions artifacts or caches, repository settings,
  contacting GitHub; any other paid call.
- Irreversible effects: none inside this plan (the deletions are in git; the old material stays in the history until
  the owner's rewrite, and in the local archive).
- Blocking questions: none (Q1–Q4 have defaults).

## Open questions for the owner (defaults apply unless answered)
- **Q1: The six names in the dated records.** Default: the evaluation pages, plans, `docs/log.md`, `TASKS.md` and
  `FIRST_DRAFT.md` keep the photo names as labels and their short descriptions (no pixels, no AI answers, no stories);
  the history rewrite purges groups A–C only. Alternative: also replace the six names in every past version with
  neutral labels (`git filter-repo --replace-text`); cosmetic, cheap, but it rewrites the text of old plans.
  Recommendation: the default.
- **Q2: How many drawings ship.** Default: eight (the six counterparts, boats, street), 22 stories. Alternatives: all 17
  (about twice the pack's size, more stories, about 0.03 USD more, over the cap with the test stories) or six.
  Recommendation: eight; the "Final sample check before the beta" decides what stays for the beta.
- **Q3: The Haiku half of the test stories.** Default: Muse Ember only (17 stories). Alternative: the same 17 jobs with
  Haiku, about +0.045 USD, a separate approval. Recommendation: Muse only now.
- **Q4: Pack-1 samples on your devices.** Default: they stay until you delete them in the library. Alternative: the app
  deletes pack-1 ids once at start (code, a test and a migration note). Recommendation: the default; the app hasn't
  shipped.

## After the merge: history rewrite (handover, not a task of this plan)
Runs by the orchestrating session with the owner's steps, after this plan's PR is merged and before the figure size
classes and stage zones spike. The executor refreshes this list in T9; at planning time (`3b0842b`,
`git log --all --name-only`) it is:

**Purge by path (`git filter-repo --invert-paths --paths-from-file <list>`), group A and B:**
- `test/fixtures/drawings/real/` (photos, `model-masks/`, `expected.json`, `lights.json`, `mouths.json`, `README.md`)
- `integration_test/fixtures/real_photos.dart`, `integration_test/fixtures/owl_photo.dart`,
  `integration_test/fixtures/real_truth.dart`, `integration_test/fixtures/real_scan_answers.dart`
- `test/support/real_photos.dart`, `test/support/real_photos_test.dart`,
  `test/features/drawings/real_truth_copy_test.dart`, `test/features/drawings/real_scan_answers_copy_test.dart`
- `assets/samples/drawings/` files with the prefixes `sample-meadow`, `sample-cat`, `sample-owl`,
  `sample-princesses`, `sample-animals`, `sample-room` (glob `assets/samples/drawings/sample-{meadow,cat,owl,
  princesses,animals,room}*`, 104 historical files)
- `assets/samples/stories/sample-set-{meadow,cat,owl,princesses,animals,room,journey}.stage_set.json`,
  `assets/samples/stories/sample-story-{meadow,cat,owl,princesses,animals,room,journey,magic,own-lines}-{de,en}.story.json`
- `test/fixtures/test_stories/stories/test-{muse,haiku}-{animals-party,cat-hearts,meadow-storm,owl-night,path-invite,
  princess-heart,room-box,room-box-blank-calm,room-box-blank-dreamy,room-box-blank-exciting,room-box-blank-funny,
  room-box-blank-sadHopeful,room-box-blank-serious,room-box-blank-spooky,room-box-blank-unbearablyBoring}.story.json`,
  `test/fixtures/test_stories/stage_sets/test-set-path.stage_set.json`, `test/tool/fixtures/test_pack/`
- `docs/evaluations/ai-scan/` (every model folder, including the historical ones no longer in the tree:
  `anthropic-claude-haiku-5.5/`, `google-gemini-3.1-flash-lite/`, `meta-muse-ember-1.1-free/`, `qwen-qwen3.8-flash/`)
- `docs/evaluations/story-generation/`, `docs/evaluations/story-modifiers/`
- `docs/evaluations/background-clean-up/`, `docs/evaluations/inpainting-models/`, `docs/evaluations/cut-out-quality/`
- `docs/evaluations/lighting/raw/`, `docs/evaluations/lighting/truth-{the six names}.jpg`,
  `docs/evaluations/lighting/{glows-family,glows-girl,night-curve,weather-sheet}.jpg`
- `docs/evaluations/looks/raw/`, `docs/evaluations/looks/written/`,
  `docs/evaluations/looks/{boring,magic,moods,night,seasons,times}.jpg`

**Purge by blob id (`--strip-blobs-with-ids`), group C:** every historical version, except the one at the head after
the merge, of `assets/samples/manifest.json`, `test/fixtures/test_stories/runs.json`,
`tool/sample_stories/sample_recipe.dart`, `tool/sample_stories/sample_polish.dart`, `tool/test_pack/test_pack_recipes.dart`,
`test/eval/story_inputs.dart`, `test/eval/one_tap_eval.dart`, `test/eval/story_effects_inventory.dart`,
`test/features/stories/writing/own_lines_test.dart`, `test/fixtures/drawings/README.md` and the evaluation scripts that
held answers inline (the executor adds any further file the guard's grep finds in the history:
`git log --all -G'<six names>|Brauni|Piepsi|Rotkäppchen|Regenbogenwolke' --name-only`, minus the allowlist).

**Owner's steps around it** (from GitHub's guidance on removing sensitive data):
1. A mirror backup on the owner's machine (`git clone --mirror`), kept private.
2. The rewrite in a fresh mirror clone with `git filter-repo` (both lists), then the checks: none of the recorded
   blob ids exists (`git cat-file -e`), `git log --all -S'<first 60 base64 characters of each old photo copy>'` is
   empty, and every image blob left in the history is from an allowed folder (made-up set, demo figures, UI
   screenshots, app icons).
3. Force-push every branch and the tag `cut-out-model-v1`; then re-clone or hard-reset every local worktree
   (`kritzel-theater`, `-plans`, `-next`, others in `git worktree list`), so the old history isn't pushed back.
4. Delete all GitHub Actions artifacts and caches made before the merge (debug APKs carry pack 1, the
   `segmentation-outlines` artifact and the device screenshots `segmentation-<photo>` show the real photos).
5. Ask GitHub Support to remove cached views and the pull request refs (`refs/pull/*`) of the old commits; PR
   descriptions link to old head-commit blobs (pictures included) until then. Check forks
   (`gh api repos/AlSherif/kritzel-theater/forks`).

## Review
Revision 1, self-review (stranger test) done; not independently reviewed. Submitted for the owner's approval with
Q1–Q4 and their defaults.
Revision 2 (2026-12-23): approved by the owner with the condition quoted at the top (real drawings locally for demos,
spikes, evaluations and fine-tuning; made-up ones in the committed tests); Decisions 7, 17, 18, T1, T6b and the
authority changed accordingly; Q1–Q4 at their defaults ("i approve").

## Execution notes (nonbinding)
- Start 2026-12-23: worktree `../kritzel-theater-next`, branch `feat/replace-real-drawings` from the plan branch
  (`bfa824d`, plan PR #187 = `main` `aa0574f` + the plan). Clean tree before the first edit (no pre-existing changes).
  Baseline `3b0842b` → `aa0574f`: only docs moved (the architecture review of "Lighting & looks"); no planned path
  differs (`git diff --stat 3b0842b aa0574f` on the fixtures, assets, tools: empty). The owner's `samples/` holds 14
  PNGs now (not six); none touched.
- T1 done: the set in `test/fixtures/drawings/photos/` (17 photos, 200 masks/truth files/contact sheet, combined
  files, licence, sources, README draft); generator in `tool/made_up_drawings/` (SPDX, `--out`, page part and
  `../design4` references dropped; the JSON descriptions name the repository's paths, not `drawings/real`). Rebuild in
  `build/made_up_drawings_venv` (numpy 2.5.5, opencv 5.1.0): **identical** (200 of 200 photos, masks, truth files and
  contact sheet by SHA-256; the combined files differ only in their descriptions). `check_spdx` 0. `.gitignore`
  `/samples/`. Local copies in the main checkout's `samples/`: `real-set/` (+ `scan-answers/`), `demo_pack/`,
  `test_pack/{kept,answers,pack}` and `README.md`; 224 of 224 files equal to their tracked blob by SHA-256; the old test
  pack built there (30 stories, 0 USD).
- T2 done: `test/support/test_photos.dart` (renamed; `photosDir` from `KRITZEL_PHOTOS_DIR` or `committedPhotosDir`,
  `onCommittedPhotos`, `scanAnswersDir`); every `realDir`, `recordedDir`, `storyScanAnswers`, `cutoutScanDir` and
  literal answer path switched; `recordedModels` = the default only (`recordedScan` reads `scanAnswersDir`);
  `roleJudgementCalls` rewritten from the new README's "or" calls; the dry run on the dog and the elephant; the scan
  harness prints and asserts its privacy count and writes to `build/eval/photos-dir` when `KRITZEL_PHOTOS_DIR` is
  set (adjustment: keeps a real-set run out of `docs/`). Test photo checks: 17 photos, 73 actors, 92 items, quarter
  turns 0/1/3 stand upright (the real-set count check skips without the setting). Paid scans (Muse Ember 1.1
  minimal, German, no parts): probe 0.0005 USD (dog) + run **0.0119 USD**, 17/17 valid, privacy count 0; actors
  @0.5 54/73, @0.3 61/73, items @0.5 66/92, roles 123/138. **Spent so far 0.0124 USD.** Answers in
  `test/fixtures/drawings/photos/scan-answers/`.
- T3 done: model masks recorded with `scripts/cut_out_sam.py --findings` (EfficientSAM-S, onnxruntime 1.32.0 in
  `build/sam_venv`, 0 USD) from the new answers: 157 masks for 157 findings, every one at its photo's working size,
  `manifest.json` with the bundled model's hashes (`model_masks_manifest_test` passes); `modelMasksDir` =
  `$photosDir/model-masks`. `mouths.json` filtered with `askedCutouts` (the mouths eval's own rule, ≥ 200 px and
  cut): 65 entries → 40; pencil-robots-sideways #0–#2 have no cut (open outlines; `cutInBox` finds nothing, no
  exception: a known gap, not an app error), beach-day keeps none (all actors under 200 px). Device copies
  `integration_test/fixtures/{test_photos,photo_truth,photo_scan_answers}.dart` for the six counterparts (1.28 MB of
  base64); the two copy tests renamed and passing (skipped on another `KRITZEL_PHOTOS_DIR`).
- T4 in progress: Decision 17 addition from the coordinator done before T7: 2,225 evaluation records of groups A/B (ai-scan model folders, story-generation, story-modifiers, lighting raw and pictures, looks raw/written and pictures, cut-out-quality, background-clean-up, inpainting-models) copied to the main checkout's `samples/eval-records/` with their `docs/evaluations`-relative paths, 2,225 of 2,225 equal by SHA-256, row added to `samples/README.md`. Paper, segmenter, figure cutter and cut-out quality tests re-tuned (numbers in T8's table); the story eval inputs rewritten on the eight pack photos.
- T4 done (code; device run noted below): every test, harness, tool and device test on the made-up set. Re-tuned
  (Decision 5, bars unchanged, floors = measured, misses skipped by name): paper 11/17 (6 gaps), candidates 15/17 (2
  gaps), taps A 16/73 and B 20/73 (57/53 gaps), cut-out quality floors 21/22 (fallback) and 30/31 (model path),
  cut assist 42 actors and 38 items (3 actors the assist loses are gaps; on the real set 18/18 and 19/36). Decisions:
  `recordsDir()` sends every harness's records to `build/eval/photos-dir/` on another `KRITZEL_PHOTOS_DIR` (keeps a
  real-set run out of `docs/`); tests that only replayed removed records (effects inventory, story bundle, the
  writer-looks rounds, the light/glow and hints recordings) skip with a reason or print an empty table (the records
  are in `samples/eval-records/`); the toolkit eval's eight stored scenes became written scenes on the made-up photos;
  the story eval's path is dog → elephant → knights (tanks → dog → elephant was 11,140 characters, over the limit);
  `figure_proposals_use_case_test` runs on the tanks: on the knights the use case and the eval's assisted run differ
  by one pixel on finding 4 with the fallback (7736 vs 7737 px), a follow-up for the owner; the review device test
  separates the kitchen's boy and cat and cuts the dog off its rug (host run: the line divides it from 0.725 to 0.75 of
  the height, the test uses 0.74). Evaluation pictures regenerated at 0 USD in `docs/evaluations/made-up-drawings/`
  (30 files: cut-out regions and overlays, lighting truth sheets, six counterparts; checked by eye). Full suite on
  this machine: 9:47 (the old suite 9:26), green after the fixes except the T5/T6 test files.
- T4 device check: the nine changed integration test files on an Android emulator (Pixel_7, phone, cold boot,
  animations off; suite APK built once, each file by `flutter drive --use-application-binary`): scan, segmentation,
  cut_out_model, review, plates, one_tap_story, stage_preview, stage_sets_from_image, wide_stage_sets: 9 passed
  (20–124 s each). CI runs phone and tablet.
- T5 done: sample pack 2 in `assets/samples/` (pack-1 files removed by the tool's clean write): 8 drawings (69
  cut-outs; the boats keep 10 of 11 findings), 9 stage sets, 22 stories, home story `sample-story-knights-{de,en}`;
  16 MB (pack 1: 11 MB; the eight photos are larger and hold more figures). Writer Muse Ember 1.1 at low: run 1 27
  requests, 0.0358 USD, voyage-de `AuthorInvalid` once; its retry (`KRITZEL_SAMPLES_ONLY`) 1 request, 0.0013 USD,
  valid. Privacy count 0 in both. **Spent so far 0.0495 USD.** Answers and raw responses in
  `../kritzel-theater-evaldata/samples-2/`. Privacy check: the eight contact sheets read (only made-up pictures) and
  `texts.txt` (no pack-1 or real names, nothing from the old stories). Polish: English role names for five English
  stories whose writer kept the German scan names (knights, dog, robots, kitchen, spell); no line changed; the unused
  `_line` helper removed. `sample_pack_build_test` and `test/app/` pass.
- T5 device check: a fresh profile developer build on the Android emulator (data cleared) installs pack 2 (8
  pictures, 9 stage sets, 22 stories; the stories appear about two minutes after the first start, after the eight
  drawings' plates) and "Play the sample show" plays `sample-story-knights-en` with the English role names.
- T6 done: the 30 old test stories, `runs.json`, `test-set-path` and the two recorded answers archived to
  `../kritzel-theater-evaldata/test-pack/real-archive/` (34 of 34 files equal by SHA-256; also in the main checkout's
  `samples/test_pack/`), then removed. 17 jobs, Muse Ember 1.1 at low: 17 requests, 0.0202 USD, all valid, privacy
  count 0; `way-invite` written again (1 request, 0.0012 USD) after `test-set-way` was changed to stand on the shipped
  knights plate (`alsoOut: {5}`, the sun out, as `sample-set-knights`; the first answer, written with the sun on the
  plate, is kept beside the answers in `superseded/`). **Spent so far 0.0709 USD.** Adjustment: the path is dog →
  elephant → knights (the plan's tanks → dog → elephant is over the request limit, as in T4). Kept stories in
  `test/fixtures/test_stories/` (17, 228 KB), dry fixtures `test/tool/fixtures/test_pack_2/muse/` (dog-ball,
  elephant-night). Emulator: "Load test stories" → 17 loaded, 0 can't play.
- T6b done: "Load demo pack" (`installDemoPack`/`loadDemoPack` in `lib/app/developer/test_pack_install.dart`, the
  manifest's files checked by size and SHA-256 and installed through `installSamples` with a forgetting memory;
  refuses `test-` ids), `demoPackFolders()`, strings in both ARB files, a second section on the developer screen;
  `scripts/push_test_pack.py --demo [--pack]` (default the main checkout's `samples/demo_pack`, found through
  `git rev-parse --git-common-dir`); `demo_pack` added to `check_release_bundle.py`'s asset words (self-test passes).
  Decision: no file-backed `AssetBundle` and no change to `installSamples` (the verified file map serves as its
  `files` port, as "Load test stories" does). Found and fixed: an explicit `--pack` was rebuilt from the repository's
  kept stories when they were newer; it is now pushed as it is (the owner's local `samples/test_pack/pack` was
  overwritten once by this and rebuilt from `samples/test_pack/kept`, 30 stories, 0 USD). Tests: widget test at four
  sizes (phone and tablet, portrait and landscape) and a unit test with the tiny made-up pack. Emulator: demo pack →
  "6 drawings, 18 stories; 0 can't play", a pack-1 story plays (checked by its caption, no screenshot of a real
  drawing taken or kept); the old test pack → 30 loaded, 0 can't play. Probe `KRITZEL_PHOTOS_DIR=<main
  checkout>/samples/real-set flutter test test/support/test_photos_test.dart` → 11 passed (the real-set check runs);
  without the setting 10 passed, 1 skipped.
- T7 done: removed `test/fixtures/drawings/real/` (54 files) and the evaluation records and pictures of groups A/B
  (2,225 files: `ai-scan/` 219, `story-generation/` 363, `story-modifiers/` 1,514, `lighting/` 50, `looks/` 16,
  `cut-out-quality/` 39, `background-clean-up/` 12, `inpainting-models/` 12; copies in the main checkout's
  `samples/eval-records/`); the four `integration_test/fixtures` real files went with T4's commit `5fa66d5`, the old
  test stories and answers with T6. The eight evaluation pages that lost pictures or records carry the dated note, their
  links to removed files are plain text (pictures as "picture removed: <caption>"), and they link to
  `made-up-drawings.md`. Guard `test/architecture/no_real_drawings_guard_test.dart` (a self-check of what it finds,
  then the whole `git ls-files`): passes; the same search over the tree finds 0 files outside the records. Contact
  sheets of every tracked image under `docs/`, `test/`, `integration_test/` and `assets/` (599: 18 test photos and
  sheet, 86 sample-pack pictures, 103 evaluation pictures, 392 masks) checked by eye: only made-up drawings and the
  built-in demo figures (fox, owl, hedgehog); the looks and lighting pictures that stay show only the demo figures.
  OKF validator: conformant (the link to `made-up-drawings.md` waits for T8).
- Merged `origin/main` (`7da9a92`: the plan PR #187 and the review-fix plans PR #188) into the branch before T8, no
  conflicts.
- T8 done: [Made-up drawings](../evaluations/made-up-drawings.md) (why, the rule, the set, the recordings, the
  before/after table of every changed assertion, pack 2, the test stories, the pictures, cost, gaps), listed in the
  evaluations index; `drawings.md` (fixture paths, the made-up numbers beside the real set's), `stories.md` (pack 2),
  `theater.md` (the lighting lab's sheets), architecture §8 (samples line, the demo pack and the guard), ADR-0029
  amendment "the demo pack" (it carries drawings, unlike the test pack; impact check: the ADR said the developer
  material holds no drawings), CLAUDE.md (hard rule "No real drawings in the repository", status paragraph),
  FIRST_DRAFT.md (the decision, the 2026-12-19 exceptions marked withdrawn), `TASKS.md` (line ticked at revision 2,
  final sample check at pack 2's numbers, three follow-ups), `docs/log.md`. Impact check (document-with-okf, done by
  hand over the bundle): no other page names the old fixtures, pack 1's numbers or the old test pack; two stale code
  comments fixed. OKF validator: conformant (3 tolerated warnings, links outside the bundle). Guard passes.
- T9 finding before the gates: the history scan for the purge list found AI text from the old story answers still in
  the tree, outside the six names' pattern: `docs/evaluations/effects/inventory.json` (171 effect steps and 141 stage
  wishes quoted from the story spike's answers on the real drawings) and the quoted wishes in
  `story_effects_inventory.dart`'s overrides. Decision (Decision 8, group B and C): the inventory left the tree, the 23
  overrides moved beside the answers as `story-generation/wish_overrides.json` (read when present; empty without
  them), both copied to the main checkout's `samples/eval-records/` (SHA-256 equal; README row updated); `effects.md`
  carries a dated note at the paragraph.
- T9 purge list refreshed (2026-12-23, at `0f018eb`, `git log --all` over 1,954 commits and 5,131 historical paths,
  the six names, pack 1's ids and the nicknames as the pattern): **by path** 11 folders (`test/fixtures/drawings/real/`,
  `docs/evaluations/{ai-scan,story-generation,story-modifiers,background-clean-up,inpainting-models,cut-out-quality}/`,
  `docs/evaluations/lighting/raw/`, `docs/evaluations/looks/{raw,written}/`, `test/tool/fixtures/test_pack/`) and
  185 files: the 104 pack-1 drawing files and 25 stage set and story files in `assets/samples/`, the 31 old test story
  files under `test/fixtures/test_stories/`, the 16 lighting and looks pictures (truth sheets, `glows-family`,
  `glows-girl`, `night-curve`, `weather-sheet`, `boring`, `magic`, `moods`, `night`, `seasons`, `times`), the four
  `integration_test/fixtures` real files, `test/support/real_photos{,_test}.dart`, the two real copy tests and
  `docs/evaluations/effects/inventory.json` (new, see above); together 2,498 historical paths, none in the tree, and
  no historical path naming a real photo or a pack-1 id is left out; every deleted image in the history is covered.
  **By blob id** 258 blobs from 48 paths: every old version of the plan's named files (manifest, `runs.json`, the
  recipes and polish, `story_inputs`, `one_tap_eval`, `story_effects_inventory`, `own_lines_test`, the fixtures
  README), the versions of the other files in the tree whose text named a real photo or a pack-1 id (the integration
  tests, the eval harnesses, the lighting and looks labs, the moved drawings tests at their old paths), and the first
  versions of `looks/sky.jpg` and `looks/crayon.jpg` (retaken the same day; kept out to be safe, not looked at). The
  exact lists (`purge-paths.txt` for `--invert-paths --paths-from-file`, `purge-blobs.txt` for
  `--strip-blobs-with-ids`, the blobs by path) and the scripts that made them are in the main checkout's
  `samples/history-rewrite/` (local only); run `purge.py` and `purge_lists.py` there again after the merge, since
  `main` may have moved. The owner's steps stay as in "After the merge: history rewrite".
- T9 code review (`/code-review` at medium on `origin/main...feat/replace-real-drawings`), 5 findings, 4 fixed:
  (1) five `tool/made_up_drawings/__pycache__/*.pyc` files had been committed in T1, and they carry absolute local
  paths. Removed, `__pycache__/` and `*.pyc` added to `.gitignore`, and the files added to the purge list.
  (2) The guard missed pack 1's `sample-set-<drawing>` and `sample-story-<drawing>` ids. They are added, with a
  self-test case. The wider guard then found `translation_eval_dry_run_test.dart` still on pack-1 stories
  (owl, cat), which is now switched to elephant and dog.
  (3) The six paper-corner gaps are now held to their measured error plus one point, instead of only being printed.
  (5) The story evals named the made-up photos and threw on `KRITZEL_PHOTOS_DIR`. They now skip with a reason, via
  `storyInputsSkip`. The free-models eval's own lines still spoke of the real set's cat and hearts; they are rewritten
  for the dog.
  Not changed: (4) the device floor of 11 of 18 in `cut_out_model_test` is the count measured on the emulator in T4
  (`build/screenshots/results.txt`), as Decision 5 asks. Comment and docs now say so.
- T9 gates, first run: format, analyze, boundaries, SPDX, licences and the release-bundle self-test were clean.
  `flutter test` took 11:08 (3,914 passed, 22 skipped, 2 failed). Both failures came from `l10n_words_test`:
  T6b's demo-pack strings said "drawing" / "Zeichnung", and the placeholder was named `drawings`. Now they say
  "picture" / "Bild", and the placeholder is `pictures`.
- T9 gates, final run at `391aad4`. `flutter test`: 10:31, 3,916 passed, 22 skipped. Format and analyze are clean.
  Also passing: boundaries (0 violations), SPDX, licences, the release-bundle self-test, and the OKF validator
  (3 tolerated warnings). `flutter build apk --release` passed, and `check_release_bundle.py` on it says "OK: no
  developer code, no test material". The APK holds 196 pack-2 sample files and no pack-1 id. Purge list rerun with
  the wider ids and the `.pyc` files: 11 folders and 190 files by path (2,503 historical paths), 262 blobs from 50
  paths. The lists are in the main checkout's `samples/history-rewrite/`.
- Push intent: push `feat/replace-real-drawings` to `origin` and open the PR with `pr-summary`. Not merging, per the
  orchestrator's instruction: the orchestrator merges after CI and the owner's go.
- Pushed `fa19883` and opened PR #190 (https://github.com/AlSherif/kritzel-theater/pull/190). CI runs: CI
  51337992826, Platform 51337992838; CLA 51337991752 already completed. Not merged, per the orchestrator. This note
  is committed locally only and not pushed, so that it doesn't restart the Platform run.
- CI on `fa19883`: Platform passed (every Android phone and tablet shard). `checks` (run 51337992826) failed on two
  host tests whose numbers differ on the Linux runner (OpenCV gives different values on Linux and macOS):
  - the cut assist eval measured items 37/92 (38 on macOS) and actors 43/73 (42 on macOS);
  - the figure cutter's taps B left pony-under-a-rainbow/pony at 0.41 (acceptable on macOS).
  Fix (Decision 5, both platforms): the items floor is now 37, the lower of the two, and the pony is a named gap in B
  with both numbers. Both platforms' numbers are recorded in the fixture README, the evaluation's before/after table
  and `drawings.md`. Local check: both test files and the guard pass (77), analyze is clean, the validator conformant.
- Push intent: push the CI fix together with the held-back notes commit `bcaf3cd`, update the PR body's head-commit
  links, and hand back the new head SHA and run IDs. Not merging.
- Pushed `2203155` (the CI fix plus the notes commit `bcaf3cd`) and updated the PR body's links to `2203155`. New
  runs: CI 51344197126, Platform 51344197281; CLA 51344193030 completed. This note is committed locally only, not
  pushed. Not merged.
- Runs on `2203155` green (CI 51344197126 `checks` pass; Platform 51344197281: Android phone and tablet, all shards
  pass); merged by the orchestrating session as PR #190 (merge commit `2b8c107`), branch deleted. Pending: the
  owner's history rewrite (handover above; lists in the local `samples/history-rewrite/`), the owner's pack-2 check on
  a phone and a tablet, and the next nightly iOS run.
- Done: plan replace-real-drawings delivered and merged as PR #190 (0.0709 USD of 0.10). Not to be resumed.
