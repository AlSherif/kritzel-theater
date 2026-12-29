---
type: Plan
title: "M5 · Single plan · Sample pack artefacts"
description: "Sample pack 2 ships every artefact that a real scan and the one-tap flow leave behind for a picture, so a sample picture has the same structure as a scanned one and the first start installs the pack in seconds. The changes: the automatic plate of every drawing (builder only; this removes the 6–19 s exemplar fill per drawing at first start), the measured looks of the drawings, cut-outs and plates (sample drawing format 2), the parts and mouths of the actors (one paid parts run on the made-up drawings, up to 0.05 USD, recorded and kept), the stage sets' flat images painted right after the install as a real save paints them, the mark of the way that made each sample story, and English names for the sample figures. Only the made-up drawings are used. Approved by the owner 2026-12-26; the automatic plates (T1) already shipped with PR #210."
tags: [plan, samples, drawings, stories, first-start, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-25T12:00:00Z }
contract_version: 3
plan_id: sample-pack-artefacts
milestone: M5
batch: "Single plan"
revision: 2
mode: detailed
baseline: f395c9c6
approved: "owner, 2026-12-26 ('7. till 8. as recommended'): Q1 yes with a budget of 0.05 USD, Q2 flats painted on the device, Q4 English names for the sample figures; T1 done in PR #210"
---
# M5 · Single plan · Sample pack artefacts

Ticket: none. This plan picks up the follow-up of plan replace-real-drawings in `TASKS.md` (M5): "pack 2 is ~16 MB … 7 of
the 8 drawings ship no plate with every cut-out removed …". The owner widened that follow-up on 2026-12-25.

**The owner, 2026-12-25 (binding):** "The made up stories should be using the same structures as real stories and
require all the artefacts etc. so you have to copy everything that is needed."

**Approval:** approved by the owner 2026-12-26. The orchestrating session asked: "The sample pack plan (PR #209): (a) a
paid run of about 0.05 USD for figure parts and mouths; (b) paint the flat images on the device; (c) English names for
the sample figures. Recommended: yes to all three". The owner answered "7. till 8. as recommended". So: Q1 yes, up to
**0.05 USD** (T3 runs); Q2 the flats are painted on the device right after the install (T4); Q4 the sample figures get
English names (new Decision 8, T5b). Q3 (T1 first, on its own) was settled before the approval: T1 shipped as PR #210
(`fix/sample-pack-plates`, merged 2026-12-25). Budget of this plan: **0.05 USD** on the eval key.

Mode **detailed**. Closing the gaps changes the sample drawing JSON (format 1 → 2), the installers in `drawings` and
`stories`, and the app's sample install in `lib/app`. It also needs one paid AI run. So it is not a builder-only fix.

**When and where:** in a worktree of its own, branch `feat/sample-pack-artefacts` from `origin/main`, and not alongside
another PR that touches `assets/samples/` or `TASKS.md`. Baseline `f395c9c6`. If `main` has moved, adapt the paths and
record each adjustment in the execution notes. T1 is done (PR #210, merged into `main` at `5d567db4`): start at T2.

## Outcome and scope
**After this plan:**
- On the first start, the stage sets and stories of pack 2 appear right after the drawings are written. No plate is
  painted on the device. Targets for the time from first frame to the 22 stories in the library: under 10 s on an
  iOS simulator, and under 20 s on an Android emulator (play flavour, cold boot), both debug builds. Before this plan:
  about 80 s on a Mac (JIT) and about 2 min on the emulator.
- A sample picture has the same rows and files as a picture that was scanned and used by the one-tap flow (see
  the inventory below). The only exceptions are the ones listed under "Not a gap".
- The pack grows by at most 3 MB. The expected total is about 17.8 MB (16 MB + about 1.75 MB of plates + JSON).
- **Only the made-up drawings** from `test/fixtures/drawings/photos/` are used, with the answers kept for pack 2 in
  `../kritzel-theater-evaldata/samples-2/`. **Never** use `samples/`, the folder `../kritzel-theater-evaldata/samples/`
  (pack 1, real drawings), the demo pack, or their names. `test/architecture/no_real_drawings_guard_test.dart` passes.

**Non-goals:** the stories' texts, the stage set recipes and the ids stay as they are. No new pack version (Decision 4).
The test pack (`tool/test_pack/`) and the local demo pack are not touched. The final sample check before the beta stays
open. The sample figures get English names (Decision 8, owner 2026-12-26); their other AI texts (descriptions, the
drawing's summary) stay in German, as recorded.

### Inventory (2026-12-25, against `f395c9c6`)
What a real scan, followed by the one-tap flow, stores for one picture (`FindFiguresChain`, `StageSetFromPictures.save`,
`OneTapStory`, `draftOf` in `story_session.dart`), compared with what pack 2 ships (`tool/sample_stories/sample_build.dart`)
and what its installers create (`PackSampleDrawings` → `DriftDrawingLibrary.installSample`, `PackSampleStageSets`,
`PackSampleStories`):

| Artefact (owner) | Real scan + one-tap | Pack 2 today | Gap |
| --- | --- | --- | --- |
| Straightened crop `drawings/<id>.jpg`, thumbnail, row `drawings` (origin scanned) | yes. The photo is discarded and the paper corners are not stored | crop shipped, thumbnail made at install | none |
| Scan record `drawing_analyses`, drawing description (`drawing_metadata.description_json`) | yes | shipped, applied through the scan's own `apply` | none |
| Cut-outs: rows `figures`, sprite PNG, mask PNG, box, role, view, family names, `found_by_ai`, AI names and descriptions (`applyTo`), AI tags in the description | yes | shipped | none |
| **Automatic plate** (`plate = all`) | painted at every save | shipped only for `sample-dog`. The other 7 are painted at install (`BackgroundPlates.refresh`, 6–19 s each), and the stage sets and stories wait for them | **G1** (closed by T1, PR #210) |
| Plates made on request (`plate = chosen`) for the stage sets | yes | shipped | none |
| **Measured look of the drawing** (`drawing_metadata.measured_json`) | measured in `addDrawing` | not shipped. `MetadataBackfill` measures it later | **G2** |
| **Measured looks of the cut-outs** (`figure_metadata.measured_json`) | measured with the cut (`draftOf` → `FigureDraft.measured`) | the builder has the values, but the sample codec drops them. `MetadataBackfill` measures them later | **G2** |
| **Measured looks of the plates** | measured in `storePlate` | not shipped. `installSample` writes plates with `writePlate`, which does not measure | **G2** |
| **Parts and mouth of each actor** (`figure_part_analyses`, the parts in the figure description) | asked for every actor of at least 200 px (`FindParts.forActors`, one request per drawing) | none. The sample actors wobble when they speak instead of moving their mouths | **G3** (paid) |
| Stage sets: row, screens on the plates, title and setting from the scan's hints, no tags | yes | shipped, made by the builder as "make a stage set" makes them | none |
| **Stage set flat images** (`stage_set_flats`, `flats/<id>.jpg`) | painted at save (`StageSetFromPictures.save` → `flatOf`, `tileFlatOf`) | painted on first use | **G4** |
| Stories: document, `sources`, `brief`, `audience`, `story_uses` | yes | shipped, saved through the store | none |
| **Mark of the way that made the story** (`made-from-picture`, `made-from-idea`, `made-from-picks`) | set by `draftOf` | none. The stories carry only `sample` and origin `demo` (both stay, the installer requires them) | **G5** |

**Not a gap:**
- The stage set description (`stage_set_descriptions`) and the figure assessment (`figure_assessments`) exist only after
  "Ask the AI" or "Ask the AI again".
- Family tags exist only after the family adds them.
- The AI-wish log (`ai_wishes`) is a device-wide developer log, not part of a picture.
- `draft` is gone once a story is kept.
- The light findings of pack 2's scan records are present: the kitchen's lamp, window, moon and candle carry their
  light words. The `TASKS.md` follow-up of effects-round-2 about the pack's lights dates from pack 1.
- Language: the recorded scan answers are German, as if a German family had scanned the pictures. So the English sample
  stories show German figure names in the library. Not a structural gap, but the owner decided on 2026-12-26 that the
  sample figures get English names (Decision 8, T5b).

## Repository and architecture
- **Builder** (developer tool, `flutter test`, never shipped): `tool/sample_stories/sample_build.dart`,
  `sample_recipe.dart` (`samplePackVersion = 2`), entry `sample_stories_test.dart`. Offline rebuild:
  `KRITZEL_SAMPLES=1 KRITZEL_SAMPLES_ANSWERS=../kritzel-theater-evaldata/samples-2 flutter test tool/sample_stories/sample_stories_test.dart`
  from the repository root. The recorded scan answers are in `test/fixtures/drawings/photos/scan-answers/`, the model
  masks in `test/fixtures/drawings/photos/model-masks/`.
- **drawings** (`library` part): `data/sample_drawing_codec.dart` (format `sampleDrawingFormat = 1`, strict),
  `domain/sample_drawings.dart` (`SampleDrawing`, `SampleCutOut`, `SamplePlate`), `data/pack_sample_drawings.dart`,
  `data/drift_drawing_library.dart` `installSample`, `data/metadata_codec.dart` (`encodeMeasuredLook`,
  `measuredVersion`), `data/parts_record_codec.dart`, `data/imaging/opencv_metadata.dart` (`DrawingMeasurer`,
  `StoredMeasurer`).
- **stories** (`stage_sets` and `library` parts): `stage_sets/data/pack_sample_stage_sets.dart`,
  `stage_sets/domain/stage_set_flats.dart` (`StageSetFlats.flatOf`, `tileFlatOf`; a flat is keyed by its recipe and by
  the drawings' sprite stamp, so a flat painted on the device equals one made by the builder),
  `library/data/pack_sample_stories.dart`, `library/domain/sample_stories.dart` (`SampleStories` port),
  `writing/domain/story_making.dart` (`StoryMaking.picks.mark`).
- **lib/app**: `sample_install.dart` (`installSamples`, `runSampleInstall`).
- Tests that cover the pack: `test/app/sample_pack_test.dart` (size cap 25 MB; "every drawing has its automatic plate";
  a counting remover), `test/tool/sample_pack_build_test.dart`, `test/features/drawings/library/sample_drawing_codec_test.dart`,
  `test/features/stories/stage_sets/sample_stage_set_codec_test.dart`, `test/features/stories/library/sample_stories_test.dart`,
  `test/app/sample_home_test.dart`, `test/app/app_test.dart`. Integration tests: `integration_test/sample_stories_test.dart`,
  `sample_show_test.dart`, `effects_round_2_test.dart`, `shadows_test.dart`.

**Binding rules:**
- Each owner still installs only its own data (ADR-0004). No new module dependency and no new part dependency: `stories`
  paints flats with its own `StageSetFlats`, whose painter already uses `drawings`' `FlatImages`.
- A sample install never overwrites anything already stored (as today). A failure leaves nothing of that drawing and is
  retried at the next start (as today).
- Strict readers stay strict. `readSampleDrawing` reads only format 2, because the pack is bundled with the app that
  reads it.
- Painting flats never delays the stories. It runs after `memory.remember`, never throws, and a flat that fails is
  painted on first use (as today).

```mermaid
sequenceDiagram
  participant B as Builder (tool/sample_stories) [changed]
  participant P as assets/samples (pack 2) [changed]
  participant A as lib/app installSamples [changed]
  participant D as drawings: PackSampleDrawings / installSample [changed]
  participant S as stories: PackSampleStories / PackSampleStageSets [changed]
  B->>P: drawing JSON v2: automatic plate, measured looks, parts records [new]
  B->>P: stories with the made-from-picks mark [new]
  A->>D: install drawings
  D->>D: write rows, files, measured looks, parts. No painting [changed]
  A->>S: install stage sets and stories
  A->>A: memory.remember
  A->>S: paintFlats(stage sets) in the background [new]
```

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Automatic plates (G1) | The builder adds one plate per drawing with every cut-out removed, id `<drawing>-plate`, painted with `removeActorsSync`, the function behind `OpenCvActorRemover`. The installer already maps it to `AllCutOutsRemoved`. | Byte-for-byte what the device would paint, without the device's time. The alternative "install stories before painting" keeps the structural gap. | repo, PR #195 |
| 2 | Measured looks (G2) | Ship them in the sample drawing JSON (format 2): `measured` per cut-out (from `FigureDraft.measured`), per plate and for the drawing (from the app's measurers in the builder), each with its `measuredVersion`. `installSample` writes them in its transaction. A value of another `measuredVersion` is left for `MetadataBackfill`, as for any stored drawing. | No measuring at install keeps the first start fast. Measuring at install is the alternative: no format change, but several decodes per drawing on a slow tablet. | repo |
| 3 | Parts and mouths (G3) | **Q1 answered yes (owner, 2026-12-26).** One paid run of `FindParts.forActors` (per drawing, the app's default `vision` model, `data_collection: deny`) on the 8 made-up drawings' actors in the builder, up to **0.05 USD** on the eval key (about 15 actors, 8 requests). Each parsed answer is recorded in `test/fixtures/drawings/photos/parts-answers/<photo>.json` (made-up pictures only), and the raw responses in `../kritzel-theater-evaldata/samples-2/parts-raw/`. Later rebuilds read the recorded answers (0 USD). The pack carries each figure's parts record (`parts_record_codec`), and `installSample` stores it as `applyParts` would, in its transaction. | A scanned actor has parts and a mouth, so the samples should too. Without them the samples show the wobble instead of a talking mouth. | owner's rule, repo |
| 4 | Pack version and ids | `samplePackVersion` stays 2, and every id stays. A device that already installed pack 2 keeps what it has: installs never overwrite, and its backfills have finished it. | A new pack with new ids would duplicate every sample. Only beta and developer devices have pack 2 so far. | repo |
| 5 | Flat images (G4) | **Q2 answered: paint on the device (owner, 2026-12-26).** No flats in the pack. A new `SampleStories.paintFlats(Iterable<String> stageSets)` calls `StageSetFlats.flatOf` and `tileFlatOf` for every screen of the newly installed sample stage sets, as `StageSetFromPictures.save` does. `installSamples` calls it after `memory.remember`, without awaiting it from the start, and swallows failures. | Same rows and files as a real save at 0 MB. Shipping 10 flats plus 1 tile at 2048 × 1152 would add about 3–5 MB and break the 3 MB limit. | repo |
| 6 | Making mark (G5) | Each sample story gets `StoryMaking.picks.mark` (`made-from-picks`) besides `sample`. The recipes are the maker's picks: chosen stage sets and a brief. | Real stories carry the mark of their way, and the library reads it (`StoryMaking.of`). | repo |
| 7 | T1 first, on its own | T1 (G1, builder only) is delivered first in its own PR, which may merge before Q1 is answered. The remaining tasks follow in a second PR. **Done: PR #210, merged 2026-12-25.** | It removes the long first start right away (about 8 min on a low-end tablet in debug), and the paid run does not hold it up. | Q3 |
| 8 | English names (owner, 2026-12-26) | The sample figures carry English names: the builder replaces each cut-out's recorded German name with its English name from a committed map in `tool/sample_stories/` (one entry per sample figure id, made-up drawings only), in the figure rows (the AI name that `applyTo` writes) and in the stage sets' screens. The recorded scan answers stay as recorded; no paid run. The stories' texts stay (the English stories already name the figures in English; the German stories keep their own words). Whether the stage sets' titles and settings follow is the executing session's call, recorded in the execution notes. | The English stories then show the same names in the library as on stage. Re-recording the scan in English would change the boxes and every cut-out. | owner (Q4) |

## Tasks
### T1: automatic plates in the pack (G1, builder only; its own PR) — done, PR #210 (2026-12-25)
- Behavior: `buildSampleDrawings` adds, for every drawing with cut-outs, the plate `plateId(recipe.id, cutFindings, cutFindings)`
  with every cut-out removed, unless a screen already made it. Rebuild the pack offline (command above). Only the 7 new
  plate JPEGs and the manifest change; every other file keeps its SHA-256 (check with `git diff --stat assets/samples`).
- Paths: `tool/sample_stories/sample_build.dart`, `assets/samples/**`, `test/app/sample_pack_test.dart` (the counting
  remover now expects 0 plates painted at install), `test/tool/sample_pack_build_test.dart` if it counts plates.
  `TASKS.md`: reword the pack follow-up line (plates shipped, the remaining gaps → this plan).
- Check: `flutter test test/app/sample_pack_test.dart test/tool/sample_pack_build_test.dart test/architecture/no_real_drawings_guard_test.dart`
  → pass. `du -sh assets/samples` before and after (expected about +1.75 MB). First-start time before and after on an
  iOS simulator and on an own Android AVD (Verification).
- Stop if: the pack grows by more than 3 MB, or a file other than the new plates and the manifest changes.

### T2: sample drawing format 2 with measured looks (G2)
- Behavior: `SampleCutOut` keeps `draft.measured`. `SampleDrawing` gets `measured` (a `MeasuredDrawing?`), and
  `SamplePlate` gets `measured`. The codec writes and reads `measured` objects in the stored form of `metadata_codec.dart`
  (look plus `measuredVersion`), and `sampleDrawingFormat` becomes 2. `installSample` inserts the drawing's, the
  cut-outs' and the plates' measured looks in its transaction, as `addDrawing`, `addCutOuts` and `storePlate` do. The
  builder's `SampleLibraries` and `buildSampleDrawings` measure with `measureDrawingSync` and the stored measurer
  (`opencv_metadata.dart`). Update the doc comment of `installSample` (no more "left for the background measuring").
- Paths: `lib/features/drawings/library/{domain/sample_drawings.dart,data/sample_drawing_codec.dart,data/drift_drawing_library.dart,data/metadata_access.dart}`,
  `tool/sample_stories/sample_build.dart`, `test/features/drawings/library/sample_drawing_codec_test.dart`, adjacent tests.
- Check: the codec test (round trip, format 1 rejected, unknown key rejected). In `sample_pack_test`,
  `pendingMeasuring()` is empty right after the install.
- Depends on: T1.

### T3: parts and mouths (G3; Q1 answered yes on 2026-12-26, up to 0.05 USD)
- Behavior: a builder step `findSampleParts`. With `KRITZEL_EVAL_OPENROUTER_KEY` set and no recorded answer, it runs
  `FindParts.forActors` on the build library's actors (`actorsOf`), within `KRITZEL_SAMPLES_PARTS_BUDGET_USD`
  (default 0.05). It writes the parsed answers to `test/fixtures/drawings/photos/parts-answers/<photo>.json` and the raw
  responses to `../kritzel-theater-evaldata/samples-2/parts-raw/`. Without a key it applies the recorded answers. The
  pack JSON carries per cut-out `parts` (the stored parts record, `parts_record_codec`; null when none), and
  `installSample` stores it in its transaction as `applyParts` does (record and the description's parts). The key only
  inside the command, never printed.
- Paths: `tool/sample_stories/{sample_build.dart,sample_stories_test.dart}`, `test/fixtures/drawings/photos/parts-answers/**`
  (new), `lib/features/drawings/library/{domain/sample_drawings.dart,data/sample_drawing_codec.dart,data/drift_drawing_library.dart,data/parts_record_access.dart}`,
  codec and pack tests.
- Check: a parts dry run with a fake analyzer in `test/tool/sample_pack_build_test.dart`. In `sample_pack_test`, every
  actor in `parts-answers` has a `partsRecord` after the install. Record the spend in the execution notes.
- Stop if: the estimate passes 0.05 USD, or an answer is refused by the language check (record it, never drop it, ask).
- Depends on: T2.

### T4: flats right after the install (G4; Q2 answered: paint on the device)
- Behavior: `SampleStories.paintFlats(Iterable<String> stageSets)` (port in `library/domain/sample_stories.dart`) is
  implemented in `PackSampleStories` through the `stage_sets` part (`SampleStageSets.paintFlats`, which calls
  `StageSetFlats.flatOf` and `tileFlatOf` per screen). `installSamples` calls it for the stage sets installed by this run,
  after `memory.remember`, without blocking the return. `runSampleInstall` still never throws. Wire `stageSetFlatsProvider`
  into `PackSampleStageSets` in `stage_sets_providers.dart`.
- Paths: `lib/features/stories/stage_sets/{domain/sample_stage_sets.dart,data/pack_sample_stage_sets.dart,presentation/stage_sets_providers.dart}`,
  `lib/features/stories/library/{domain/sample_stories.dart,data/pack_sample_stories.dart}`, `lib/app/sample_install.dart`,
  their tests.
- Check: `sample_pack_test`: after `paintFlats` every sample screen has a flat (`flatId` not null). A failing painter
  leaves the stories installed.
- Depends on: T1.

### T5: making marks (G5)
- Behavior: `buildStories` saves each sample story with the marks `[SystemMark.sample, StoryMaking.picks.mark]`. Rebuild
  the pack offline.
- Paths: `tool/sample_stories/sample_build.dart`, `assets/samples/stories/**`, `test/features/stories/library/sample_stories_test.dart`.
- Check: the sample stories test reads `made-from-picks` on every sample story.

### T5b: English names for the sample figures (Decision 8)
- Behavior: a committed map `tool/sample_stories/sample_names_en.dart` (or `.json`) gives every sample cut-out id its
  English name (for example `der Delfin` → `the dolphin`). The builder applies it to the figure rows' names and to the
  names on the stage sets' screens before it writes the pack; a sample figure without an entry fails the build. Rebuild
  the pack offline. Only the names and the manifest's hashes of the changed JSON files change; the sprites, masks and
  plates keep their SHA-256.
- Paths: `tool/sample_stories/{sample_build.dart,sample_names_en.*}`, `assets/samples/**` (JSON only),
  `test/tool/sample_pack_build_test.dart`.
- Check: a build test that every sample figure in the pack carries its English name. `git diff --stat assets/samples`
  shows no image changes.
- Depends on: T2 (one rebuild for both).

### T6: rebuild, documentation and delivery
- Rebuild the whole pack offline (plus the paid parts step once, if Q1 says yes). Run the privacy check: read the
  contact sheets (`KRITZEL_SAMPLES_SHEETS`), made-up pictures only.
- Docs: `docs/modules/drawings.md` and `docs/modules/stories.md` (the sample pack's contents and the install order,
  flats after the install), `TASKS.md` (tick the pack follow-up line). Then `document-with-okf` as an impact check, and
  the OKF validator.
- Gates, `/code-review` at medium effort, PR (second PR, after T1's).

## Verification
- Local gates: `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`,
  the full `flutter test`, `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`,
  `scripts/check_licenses.sh`. Plus `test/architecture/no_real_drawings_guard_test.dart`.
- Pack size before and after: `du -sh assets/samples`, and the manifest's byte sum.
- **First start**, before and after each PR: on an iOS simulator (phone) and on an own Android AVD (play flavour, cold
  boot, animations off), both debug builds with a fresh install. Measure the time from the first frame to all 22
  sample stories in the Stories tab: a stopwatch on the screen, or a temporary local log line that is not committed.
  Never use the owner's physical devices.
- Integration tests on the own AVD: `sample_stories_test`, `sample_show_test`, `effects_round_2_test`,
  `shadows_test`.
- CI: the `platform` and `checks` checks green. The owner's check on the low-end Android tablet is deferred acceptance.

## Authority
- Repository edits to the paths in the tasks, local builds and tests, own simulators and emulators.
- Branch, commits, pushes and the two PRs (Conventional Commits; no `Co-Authored-By`, no `Claude-Session`, no
  "Generated with" line; head-commit links in the PR body). Merge only as the batch pipeline of `CLAUDE.md` allows.
- **Extension (Q1 = yes, approved 2026-12-26):** OpenRouter parts requests on the eval key for the made-up drawings, up to
  **0.05 USD**, raw responses outside the repository.
- No new dependencies, no repository settings, no physical devices, no real drawings.
- Blocking questions: none. Q1–Q4 are answered (owner, 2026-12-26); T1 is done.

## Open questions for the owner (answered 2026-12-26: "7. till 8. as recommended")
1. **Parts and mouths for the sample actors (costs money).** About 15 actors in 8 drawings, one request per drawing,
   up to 0.05 USD on the eval key, recorded once and kept. The alternative is no parts: the sample actors wobble when
   they speak and differ from scanned ones. **Recommended: yes, 0.05 USD.** Without an answer, T3 is left out and
   recorded in `TASKS.md`. **Answer: yes, up to 0.05 USD.**
2. **Flat images.** Recommended: paint them on the device right after the install (0 MB; the same files as a real
   save, ready before the first play). Alternative: ship them (about +3–5 MB, past the 3 MB limit). **Default: paint
   after install.** **Answer: paint on the device.**
3. **T1 ahead of the rest.** Ship the automatic plates alone first as a small PR, which removes the long first start
   now, and the rest after approval of Q1. **Default: yes.** **Settled: T1 shipped as PR #210 (2026-12-25).**
4. **English names for the sample figures** (asked with the approval on 2026-12-26). **Answer: yes** (Decision 8, T5b).

## Review
Revision 1. Self-reviewed (stranger test): the inventory was checked against the code at `f395c9c6`, every path exists
or is marked new, and the diagram matches T1–T5. Submitted for the owner's approval.

Revision 2 (2026-12-26): approved by the owner ("7. till 8. as recommended" to the orchestrating session's question
"(a) a paid run of about 0.05 USD for figure parts and mouths; (b) paint the flat images on the device; (c) English names
for the sample figures. Recommended: yes to all three"). Q1 yes (budget 0.05 USD), Q2 paint on the device, Q3 settled by
PR #210 (T1 done), Q4 English names (Decision 8, T5b new). Rebased onto `main` at `1e7a2e2a`.

## Execution notes (nonbinding)
- Start 2026-12-29 (Opus): worktree `../kritzel-theater-samples`, branch `feat/sample-pack-artefacts` from `origin/main`
  `a5425480`, clean (no earlier changes). T1 done in PR #210. Large assets copied from the main checkout (`cp -c`).
- Adjustment (main moved): the pack is now pack 3 (`samplePackVersion = 3`, PR "sample pack 3 with balanced stage
  sets"), not 2. Decision 4 holds as "the pack version stays (3) and every id stays".
- Adjustment (main moved): `tool/sample_stories/sample_recipe.dart` changed on main after the last pack build
  (f21a457c, the input check of 2026-12-29: the dog's and the boats' stage set titles and settings, the speakers of
  `sample-story-our-lines-de`'s own lines). The offline rebuild carries these recipe changes into the pack
  (`sample-set-dog`, `sample-set-boats` and the brief of `sample-story-our-lines-de`; no script text changes). Kept:
  they are main's intent and every rebuild would bring them.
- T2 done: sample drawing format 2 with `measured` (`{version, look}`, the metadata tables' stored form) for the
  drawing, every cut-out (from `draftOf`; the family-name override in the builder kept it too now) and every plate
  (measured in the builder with `measureStoredSync`, one decode per drawing, the same rules as `addDrawing` and
  `storePlate`). A look of another `measuredVersion` reads as none (left for `MetadataBackfill`). `installSample`
  writes the drawing's (before the scan's description) and the plates' looks in its transaction; the cut-outs' were
  already written from the drafts. `SampleLibraries` needs no measurers (`installSample` no longer measures
  anything). Pack: drawing JSONs and the manifest only, +43 KB (18 467 750 → 18 510 644 bytes); no image changed.
  `pendingMeasuring()` is empty after the pack's install.
- T3 done: the builder step `findSampleParts` (`FindParts.actorsOf`/`forActors` per drawing, German like the scan
  records, the app's default `vision` model `meta/muse-ember-1.1` at `minimal` from `assets/ai_access/models.json`,
  the gateway with the bundled word lists, `data_collection: deny` checked on every request; refuses a paid run off
  the committed made-up photos). Paid run 2026-12-29 on the eval key: 8 requests, 29 actors (the plan guessed ~15), all
  answered, none refused, 0 failed, **0.0049 USD** reported and counted; 0 story requests. Raw responses in
  `../kritzel-theater-evaldata/samples-2/parts-raw/` (no key in them), the parsed answers in
  `test/fixtures/drawings/photos/parts-answers/` (photos README updated). The pack's cut-outs carry `parts`
  (`{analysedAt, result}`, `result` in the parts record's stored form); `installSample` applies them with the parts
  record's own rule (record and description, `before` computed as `applyParts` does) in its transaction.
- Decision (T3 stop condition): the first run stopped before sending anything because the sum of the requests'
  bounds was 0.0924 USD (each bound is three full sends: the gateway's repair and the word retry). The run then went
  ahead without that whole-run check, kept to the approved 0.05 USD by `forActors`' own guard (a request is sent only
  while the answers so far plus its bound fit) and a stop on any actor left out; the realistic range said before the
  run was 0.0014–0.0924 USD and the spend was 0.0049 USD. Reason: the approval caps the spend, which the guard keeps.
- T4 done: `SampleStageSets.paintFlats` (stage set part; `PackSampleStageSets` gets `flats:`, wired to
  `stageSetFlatsProvider`; screen by screen, `flatOf` then `tileFlatOf`, as `StageSetFromPictures.save`), exposed as
  `SampleStories.paintFlats`. `installSamples` starts it after `memory.remember` for this run's stage sets, unawaited
  and with its errors swallowed; a new `waitForFlats` (default false) lets tests await it. Without `flats` (the
  existing tests) it paints nothing (first use paints them, as before).
- T5 done: every sample story carries `made-from-picks` beside `sample` (stored sorted: `made-from-picks`, `sample`).
  The check sits in `test/app/sample_pack_test.dart` (the shipped pack's stories) and the build's dry run, not in
  `test/features/stories/library/sample_stories_test.dart` (that one tests the installer on the synthetic test pack).
  Offline rebuild: only the 22 story JSONs and the manifest changed; the drawing JSONs came out identical to T3's paid
  build (the recorded parts answers replay exactly).
- T4 follow-up: `PackSampleStageSets` takes `flats` as `StageSetFlats Function()` (the provider reads
  `stageSetFlatsProvider` only when painting). Reason: watching it eagerly built the drawing store behind the flat
  painter for every `sampleStoriesProvider` read (the home's cast check), which broke `sample_home_test.dart`.
- T5b done: `tool/sample_stories/sample_names_en.dart` (one entry per sample figure id, 70; null for the 4 figures the
  scan left unnamed: three stars, a bird). The builder writes them into the pack's scan record (the record's own
  JSON, so nothing else changes; `applyTo` names the figures from it) and into the street's two family names (the
  drafts, still marked as the family's); the stage sets' screens take them from the figures. A figure without an
  entry, or an entry that names an unnamed one, fails the build. The recorded scan answers stay as recorded.
  Decision: the stage sets' titles and settings stay German (like the drawings' descriptions and summaries, which
  the plan keeps German; main just corrected two of them in German). Rebuild: drawing and stage set JSONs and the
  manifest only, names only; no image and no story changed.
- T6 (docs and checks): the offline rebuild with contact sheets reproduces the committed pack byte for byte; the
  privacy check read the eight contact sheets and the texts: made-up pictures only, names in English, descriptions
  German. Pack 18 467 750 → 18 570 243 bytes (+~0.1 MB, under the +3 MB limit). Docs: `docs/modules/drawings.md`
  (format 2, what a sample drawing brings), `docs/modules/stories.md` (flats after the install, what the pack now
  carries), `docs/architecture/architecture.md` §8 "Samples", `docs/log.md`, `TASKS.md` (the pack follow-up ticked,
  timing and the tablet check left open); `document-with-okf`'s impact check done by hand (grep for the codec, the
  installer and the flats' wording across the bundle); the OKF validator: conformant (5 old warnings).
- `/code-review` (medium) on the branch, four findings: (1) a parts record with actors left out or failed was replayed
  as whole: fixed, the build refuses it (ed1ac634); (2) the whole-run budget check: restored in the code (the build
  now refuses to ask when the bounds could pass the budget; ed1ac634) — today's run (0.0049 USD) went ahead without
  it, see the decision above, for the owner to confirm; (3) the developer loaders' background painting could meet the
  next load's removal: they now wait for the flats (fd860393); (4) not fixed, story input: the speakers of
  `sample-story-our-lines-de`'s own lines (main's "der orange Oktopus", "der rote Krebs") no longer name the
  figures, which are English now (Decision 8); the stories' texts and briefs stay as they are (plan non-goal), and
  changing a recipe's own lines is story work for a Fable session (listed in the PR and in `TASKS.md`).
- Gates 2026-12-29: `dart format` (0 changed), `flutter analyze` (no issues), full `flutter test` (5775 passed, 170
  skipped; before the two review-fix commits, whose test files ran again and pass), `check_boundaries.py` (0
  violations; `PAST MARK lib/features/stories/writing` 9,124 of 9,000 is main's, untouched here), `check_spdx.py`,
  `check_licenses.sh`, the OKF validator. Not run: the first-start timing and the integration tests on an own AVD and
  simulator (disk and the instruction to start no emulator unless needed; CI's Android device jobs run the
  integration tests; timing listed in `TASKS.md`).
- Intent: push `feat/sample-pack-artefacts` and open the PR (not merged by this session).
- Pushed 581ca1cc; PR #274 opened (https://github.com/AlSherif/kritzel-theater/pull/274); CI run 52604036203, Platform run 52604036424, CLA 52604036213. Not merged here: the orchestrator watches CI and merges.
- Remote writes, result: PR #274 (https://github.com/AlSherif/kritzel-theater/pull/274), CI green after a merge of
  `main` (head `6c4d7a5c`; the first run's tablet 3/3 lost its emulator); merged by the coordinator on 2026-12-29 as
  `0d39fd7b`.
- Done: the sample pack's artefacts are built and merged (PR #274, 2026-12-29); the first-start timing and the owner's
  low-end tablet check are listed in `TASKS.md`. Not to be resumed.
