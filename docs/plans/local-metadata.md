---
type: Plan
title: "Local metadata: colours, brightness and size per figure and drawing, stored where the M3 AI scan will add its descriptions"
description: ADR-0014 and its implementation - OpenCV measures each figure's and drawing's main colours, brightness and size on the device; they are stored in metadata tables (drift schema v6) that also hold the descriptive metadata the M3 AI scan will write, kept apart from user tags and from the fields figures already have; existing figures are measured in the background; the figure sheet shows the colours.
tags: [plan, drawings, metadata, opencv, adr, migration, m2.5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T10:00:00Z }
contract_version: 3
plan_id: local-metadata
revision: 1
mode: detailed
baseline: df69b84
---
# Local metadata: colours, brightness and size

Ticket: none. TASKS.md, M2.5: "Local metadata: colours, brightness, size per figure and drawing (OpenCV), stored next
to the descriptive metadata the AI scan adds in M3". Owner request 2026-12-09 (FIRST_DRAFT.md, "Owner feedback after
the M2 batch", item 5). Batch plan 8 of 8, the last of the M2.5 batch. Mode **detailed**: a persisted data design that
M3 builds on (schema v6), background work over the whole library, and a privacy-relevant boundary (what may later be
sent as text metadata).

## Outcome and scope
- **Outcome:** every figure and drawing knows its main colours (with their shares and a plain colour word), its
  brightness and its size, measured on the device; the storage is ready for M3's descriptive metadata (what it shows,
  category, attributes, colour words, title, style, mood) without another schema change.
- **Acceptance:** tests below; `checks` and `platform` green.
- **Non-goals:** no AI scan and no network (M3), no on-device classifier (evaluation), no search or story use of the
  metadata (M4), no metadata for saved backdrops (their flat image is a drawing derived from figures and drawings that
  have it; revisit in M4 if the story model needs it), no theme or mood guessing.

## Repository and architecture
- `drawings`: figures already carry name, suggested role (figure-roles), orientation (figure-orientation), box and
  tags (tags-and-library-views); `FigureCutter.cutOut` makes sprites and masks off the UI isolate at save;
  `inspectDrawing` measures size and thumbnail on `addDrawing`; OpenCV modules core, imgproc, imgcodecs, photo
  (ADR-0008); drift schema v5 with migration tooling.
- M3 (TASKS.md): one vision call per drawing returns per figure a name, descriptive tags (what, category, attributes,
  colours), orientation and a suggested role, per drawing a title, theme(s), style and mood; all editable.

### Architecture decision (ADR-0014, binding)
- **Three kinds of figure knowledge, kept apart:** *fields* the family and the AI both set and the app acts on (name,
  suggested role, orientation: their own columns, as today); *user tags* (organising, own tables); *metadata*
  (describing, never acted on by the app's rules): `measured` (local, recomputable) and `description` (from the AI or
  typed by the family, M3).
- **Storage:** tables `figure_metadata(figure_id PK → figures on delete cascade, measured_json, measured_version,
  description_json, description_source, updated_at)` and `drawing_metadata(drawing_id PK → drawings on delete
  cascade, …same…)`. Each section is a versioned JSON document mapped to typed domain classes by a codec in `data/`
  (like the story storage format: every key written, unknown keys rejected, a version per section, migrations in the
  codec), so M3 can add description fields with a codec version bump instead of a schema change; the measured section
  can be recomputed at any time and is versioned by the measuring code (`measuredVersion` constant: an older version
  is re-measured).
- **Domain types:** `MeasuredLook(colours: List<ColourShare(argb, share, word)>, brightness 0..100 (mean L*),
  areaShare, heightShare)` for figures; `MeasuredDrawing(colours, brightness, paperArgb, inkShare)` for drawings;
  `FigureDescription` / `DrawingDescription` are declared now with the M3 fields (what, category, attributes, colour
  words; title, themes, style, mood), all optional, plus `source: ai | family` and `editedByFamily`, written by
  nothing yet.
- **Colour words:** a fixed list of eleven keys (red, orange, yellow, green, blue, purple, pink, brown, black, grey,
  white), nearest in Lab; localized only for display. They are what later becomes text metadata for the AI; no image
  data is stored in metadata.
- **Rejected:** columns on `figures` (every M3 field becomes a schema change); a generic key-value table (untyped,
  loses the per-section versioning).

### Behavior (binding)
- **Measuring (data, OpenCV, off the UI isolate):** figure: the sprite's opaque pixels (alpha ≥ 128), ignoring
  near-paper pixels (Lab distance < 12 to the drawing's paper colour); k-means in Lab with k = 3 (fewer if fewer
  distinct pixels), colours below 8 % share dropped, sorted by share; brightness = mean L*; `areaShare` = mask area /
  drawing area, `heightShare` = box height / drawing height. Drawing: the same colours over its ink pixels (the
  segmenter's ink map rule), brightness over the whole sheet, the paper colour (the median used for flattening),
  `inkShare`.
- **When:** at `saveFigures` (inside the cutter's isolate run, so no second decode) and at `addDrawing` (with
  `inspectDrawing`); existing figures and drawings without metadata or with an older `measuredVersion` are measured by
  a background backfill started when the library opens, one at a time, off the UI isolate, idempotent and safe to
  interrupt.
- **Port:** `DrawingLibrary.figureMetadata(FigureId)`, `drawingMetadata(DrawingId)` (null until measured); no
  setter for `measured` outside the library; a `setDescription` is not added before M3.
- **UI:** the figure sheet (from tags-and-library-views) shows up to three colour swatches with their words; nothing
  else visible.
- **Schema v6:** migration 5 → 6 creates both tables; the backfill fills them.

### Diagram
```mermaid
erDiagram
  FIGURES ||--o| FIGURE_METADATA : "described by (new)"
  DRAWINGS ||--o| DRAWING_METADATA : "described by (new)"
  FIGURES ||--o{ FIGURE_TAGS : "tagged"
  FIGURE_METADATA {
    string figure_id PK
    string measured_json "colours, brightness, size"
    int measured_version
    string description_json "M3: what, category, attributes"
    string description_source
  }
  DRAWING_METADATA {
    string drawing_id PK
    string measured_json "colours, brightness, paper, ink"
    int measured_version
    string description_json "M3: title, themes, style, mood"
    string description_source
  }
```
No new module dependency; the level-1 diagram is unchanged. The data model moves to the drawings module page.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Separation | fields, user tags, metadata (measured, description) | owner: descriptive metadata apart from user tags | owner 2026-12-09, planner |
| Storage | one row per subject, versioned JSON sections, typed codec | M3 fields without schema changes; typed in the domain | planner |
| Colours | k-means in Lab, k ≤ 3, colour words from a fixed list | stable, small, usable as text for the AI | planner |
| Backfill | background, idempotent, on library open | existing libraries get metadata without a blocking migration | planner |
| Backdrops | no metadata now | derived from figures and drawings that have it | planner |

## Tasks
### T1 — ADR-0014
- `docs/architecture/adr/0014-figure-and-drawing-metadata.md`, ADR index, architecture §9, §12 (glossary: Tag,
  Metadata).

### T2 — Domain, codec, schema v6
- `lib/features/drawings/domain/` (metadata types, colour words, port methods), `data/` (tables, `.g.dart`, metadata
  codec with versions, library), `drift_schemas/drawings/` (v6). Tests: codec round trip, unknown key and newer version
  rejected, migration 5 → 6, delete cascade, colour word mapping table.

### T3 — Measuring and backfill
- `data/opencv_figure_cutter.dart` (measure at cut-out), `data/drawing_images.dart` or `inspectDrawing` (measure at
  add), a backfill service in `data/` started by the provider, `presentation/` figure sheet swatches, l10n (colour
  words). Tests: synthetic sheets with known colours (a red figure on white gives red ≥ 80 %, brightness in range,
  shares sum ≤ 1), paper pixels ignored, backfill measures only missing or outdated rows and survives an interruption.

### T4 — Docs and close
- `docs/modules/drawings.md` (metadata section, data model), `docs/log.md`, `TASKS.md` (tick the line; under M3 note
  that the AI scan writes `description` through ADR-0014; under M2.5 follow-ups or M5: "speaker cue glow in the
  figure's main colour").

### T5 — Delivery (last plan of the batch)
Branch `feat/local-metadata`. CLAUDE.md batch pipeline; as the last plan, close out onto a local
`docs/close-m2.5-batch` branch (not pushed; the owner lands it), with the CLAUDE.md batch paragraph saying the M2.5
batch is done.

## Verification
- Local gates (generated code current, migration and codec tests, measuring tests with the real OpenCV on the host).
- CI: `checks`; `platform` Android phone + tablet on the PR; iOS nightly (pending in the PR).

## Authority
Edits to the paths in T1–T4, adjacent tests and generated files; the checks above. Agreed extensions (owner batch
approval): **no dependency changes**; **external runs** and **VCS and remote** as in [speaker-cues](speaker-cues.md)
for branch `feat/local-metadata`, plus the local close-out branch `docs/close-m2.5-batch`; **judgement** as in the
CLAUDE.md batch pipeline. No force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-10, as part of the M2.5 batch (ADR-0011 to ADR-0014 included).

## Execution notes (nonbinding)
- Start 2026-12-10 in worktree `kritzel-theater-next` on `feat/local-metadata` at 1d9aa51 (origin/main 8069772 + 3 tags close-out notes commits); clean tree, no pre-existing changes. Adapted to the merged plans: schema v5 → v6 (`from5To6`); metadata rows must survive `saveFigures`' delete-and-reinsert (tags-and-library-views).
- Issue #40 "Nightly platform run failed" was open (run 48589895585 at 855877f: iOS phone, `stage_preview_test` `tapKey` found no backdrop tile after the show: the try-on-stage screen's lazy `ListView` had dropped its top row). Fixed first in its own commit: `tapKey` jumps the vertical lists back to the top when its key isn't built. Verified on Android in this PR; iOS pending for the nightly run.
- T1 done: ADR-0014 (accepted, with the part-descriptions hook), ADR index, architecture §9 and §12 (Tag, Metadata). Decision: the paper colour is the median colour of the pixels outside the ink map (flattening uses a local maximum, not a median, so there is no flattening median to reuse).
- T2 done (code + tests): `domain/metadata.dart`, `domain/colours.dart` (Lab, colour words with a few reference shades per word, deterministic k-means seeded from the fullest Lab cells), tables `figure_metadata`/`drawing_metadata` (schema v6, dump, migration group), `data/metadata_codec.dart` (description carries its own `version` key; `description_source` column), port `figureMetadata`/`drawingMetadata`; `metadata_test.dart` and migration tests pass. T3 code in the same commit (measuring in `data/opencv_metadata.dart`, cutter, `addDrawing` measurer injected only by `onDevice`, `MetadataBackfill` started by `drawingLibraryProvider`, sheet swatches, l10n); its tests next. Decisions: the segmenter's ink map became the shared `inkMap` with strict Mat lifetimes; a kept figure re-saved without a measurement keeps its description and is re-measured in the background.
- T3 tests: `opencv_metadata_test.dart` (real OpenCV: red disc with a paper margin is ≥ 80 % red, no white; blue box; sprite re-measure matches; drawing ink colours, paper, ink share), `metadata_library_test.dart` (add/save/cascade/pending/no overwrite; backfill only missing or outdated, interrupted, failing, closed library), sheet swatches in `library_views_test.dart` (4 sizes, en + de). All pass; full gates next.
- T4 done: `docs/modules/drawings.md` (metadata section, data model, v5 → v6), `docs/log.md`, TASKS.md (line ticked; M3: the AI scan writes `description` through ADR-0014; M5: speaker cue glow in the figure's main colour). Also `integration_test/stage_preview_test.dart` checks every saved cut is measured (real cutter; colours required only for the synthetic sheet's figures). Docs validator conformant (2 known warnings).
- Local gates on d0850f9+: format clean, analyze clean, `flutter test` 832 passed, boundaries 0 violations, SPDX clean, docs validator conformant. Intent: first push of `feat/local-metadata` with -u and a PR to `main` (Fixes #40).
- Pushed 4020196 (first push, -u); PR #43 https://github.com/AlSherif/kritzel-theater/pull/43; runs: CI 48642038098, Platform 48642038096 (CLA 48642038023). Next: /code-review medium.
- Review (/code-review medium, 6 findings): fixed the important one (the backfill could store an old cut's look for a re-cut figure: `storeMeasurements` now takes the measured box and skips a changed one, and the backfill re-reads each sprite and drops a replaced one; tests added) and four nits (docs now say a failed measurement is retried at the next start; preallocated sample buffers; `addDrawing` measures after the inspection, not beside it, and `sheetOf` no longer clones a small image; the sheet's metadata future swallows errors). Not fixed: pre-existing finalizer-held Mats in `_spritePng`/`softAlpha` (tracked by the SIGSEGV task in TASKS.md M2.5, out of scope).
- Full `flutter test` 834 passed, format/boundaries/SPDX clean. Intent: push the review fixes (supersedes runs 48642038098/48642038096).
- Pushed 6406d95 (review fixes); PR #43 body updated; runs: CI 48643651063, Platform 48643651435 (CLA 48643643569 passed); runs on 4020196: CI passed, Platform cancelled (superseded).
- CI on 6406d95 green (checks, platform: Android phone, tablet, android-build); PR #43 clean. Intent: merge PR #43 with a merge commit (--match-head-commit 6406d95).
- Merged PR #43 as 1ca07b3 (merge commit); issue #40 closed; fetched and pruned; close-out onto local `docs/close-m2.5-batch` from origin/main.
- Done: merged 2026-12-10 as 1ca07b3 (PR #43); last plan of the M2.5 batch, closed on local `docs/close-m2.5-batch`; iOS pending for the nightly run. Not to be resumed.
