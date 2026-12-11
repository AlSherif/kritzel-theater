---
type: Plan
title: "M2 · Capture & extract · 2/8 · Drawing library: drift store, files and public API of drawings"
description: The drawings module gets its domain model (drawings, figures with kind, name, can-speak and facing, scenery layouts), its own drift database and file folder, Riverpod wiring and the public API other modules use.
tags: [plan, drawings, drift, riverpod, data, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T09:30:00Z }
contract_version: 3
plan_id: drawing-library
milestone: M2
batch: "Capture & extract"
revision: 1
mode: detailed
baseline: 7e5240ef0f160863b9920721ce1540038281b53c
---
# M2 · Capture & extract · 2/8 · Drawing library: drift store, files and public API of drawings

Ticket: none. TASKS.md, M2: "Save sprites to library (drift)" (the store part), "Several drawings per session: … the
library keeps the elements of all of them". Batch plan 2 of 6 (after [demo-drawings](m2-capture-extract-1-demo-drawings.md); baseline is
then that `main`). Executed under the CLAUDE.md "Batch pipeline". Mode **detailed**: the first persisted data of the
app (a schema with migrations), the first Riverpod wiring, and the public API that capture, review, backdrops and
`stories` build on.

## Outcome and scope
- **Outcome:** `drawings` can keep any number of drawings, their figures (sprite, mask, box, kind, name, can-speak,
  facing) and scenery layouts on the device, survive app restarts, and delete everything on request. No screens yet.
- **Acceptance:** the repository tests below pass on an in-memory database and a temporary folder; all gates pass.
- **Non-goals:** no UI, no OpenCV, no AI fields beyond what M3 needs to fill later (name and kind exist already), no
  `.story` import (M5).

## Repository and architecture
- Module page `docs/modules/drawings.md` (owns `drawings.sqlite` and `<app documents>/drawings/`; public interface
  described as "from M2"); ADR-0004 (one drift database and folder per module, references by id); boundary rules in
  `architecture-rules.json` (`drawings → ai_access` only, so **`drawings` must not import `story_script`**: it uses its
  own ids, and `stories` maps `FigureId`/`DrawingId` to `FigureRef`/`DrawingRef` with the same string).
- `pubspec.yaml` has no drift, Riverpod or path_provider yet; `lib/main.dart` and `lib/app/app.dart` are the
  composition roots. `scripts/check_spdx.py` already excludes `*.g.dart`.

### Domain model (binding; `lib/features/drawings/domain/`, pure Dart)
```dart
extension type const DrawingId(String value) {}
extension type const FigureId(String value) {}
extension type const LayoutId(String value) {}

enum FigureKind { character, prop, scenery } // actor / prop / background element
enum FigureFacing { left, right }

final class Drawing {        // a cropped sheet of paper, or a derived image of one
  DrawingId id; DateTime createdAt; int widthPx; int heightPx;
  DrawingOrigin origin;      // sealed: Scanned() | WithoutActors(DrawingId source)
}
final class Figure {
  FigureId id; DrawingId drawing; FigureKind kind; String? name; bool canSpeak;
  FigureFacing facing; PixelBox box; DateTime createdAt;   // box in the drawing's pixels
}
final class SceneryLayout {  // one composed backdrop (backdrops-and-preview)
  LayoutId id; String? name; LayoutFill fill; List<LayoutItem> items; DateTime createdAt;
}
sealed class LayoutFill { }  // SolidLayoutFill(int argb) | GradientLayoutFill(int topArgb, int bottomArgb)
final class LayoutItem {     // same conventions as story_script's BackdropItem / StagePoint
  FigureId figure; double x; double y; double scale; FigureFacing facing; // x centre 0..1, y foot line 0..1
}
```
- **Rules (domain, tested):** `name` trimmed, empty → null, at most 40 characters; `canSpeak` may be true only for
  `character` (setting a prop or scenery figure clears it); a new character defaults to `canSpeak: true`; layout items
  must reference `scenery` or `prop` figures, `scale` in 0.1–3.0, x/y in 0–1, at most 24 items; ids are 128-bit random
  hex strings from `Random.secure()` (no uuid dependency).
- **Port:** `abstract interface class DrawingLibrary` in domain with: `addDrawing(Uint8List jpeg, {origin})`,
  `drawings()`, `drawing(id)`, `drawingBytes(id)`, `thumbnailBytes(id)`, `deleteDrawing(id)`; `saveFigures(DrawingId, List<FigureDraft>)`
  (replaces that drawing's figures; a draft carries sprite PNG, mask PNG, box, kind, name, canSpeak, facing; existing
  ids are kept when the draft carries one), `figures({DrawingId? drawing, FigureKind? kind})`, `figure(id)`,
  `spriteBytes(id)`, `maskBytes(id)`, `updateFigure(id, {kind, name, canSpeak, facing})`; `saveLayout`, `layouts()`,
  `deleteLayout`; `deleteAll()`; plus a `Stream<void> changes` for screens to refresh. Executors may adjust names and
  split the interface if the code reads better; the capabilities are binding.

### Data (binding)
- `drawings.sqlite` (drift, schema version 1): tables `drawings`, `figures` (FK to drawing, cascade delete),
  `scenery_layouts` (items as a JSON text column; one owner, small lists, no joins needed). Deleting a figure removes
  it from every layout's items; deleting a drawing deletes its figures and any `WithoutActors` drawing derived from it.
- Files under `<app documents>/drawings/`: `drawings/<id>.jpg` (quality 90), `thumbs/<id>.jpg` (long side 512, for
  lists and later story cards), `sprites/<id>.png` (RGBA, cropped to the box), `masks/<id>.png` (8-bit alpha, box
  size). **Reconstruction (owner, 2026-12-08):** a scanned drawing is never overwritten, and each figure keeps its box in
  the drawing's pixels plus its mask, so the original setup (which figure stood where) can always be rebuilt from the
  store; no separate setup record is needed. File writes go to a temp name and are renamed, so a crash leaves
  no half file; a row without its file reads as missing (placeholder), never as a crash.
- Riverpod: `flutter_riverpod`; `ProviderScope` in `lib/main.dart`; providers live in `drawings/presentation/`
  (`drawingLibraryProvider`); tests override them. Generated drift code (`*.g.dart`) is committed; `ci.yml` checks it
  is current (`dart run build_runner build --delete-conflicting-outputs` then `git diff --exit-code`).

### Diagram
```mermaid
erDiagram
  DRAWINGS ||--o{ FIGURES : "cut out of"
  DRAWINGS ||--o| DRAWINGS : "WithoutActors source"
  SCENERY_LAYOUTS }o--o{ FIGURES : "items (JSON) refer to"
  DRAWINGS {
    string id PK
    int width_px
    int height_px
    string origin
    string source_id
    datetime created_at
  }
  FIGURES {
    string id PK
    string drawing_id FK
    string kind
    string name
    bool can_speak
    string facing
    int box_x
    int box_y
    int box_w
    int box_h
    datetime created_at
  }
  SCENERY_LAYOUTS {
    string id PK
    string name
    string fill_json
    string items_json
    datetime created_at
  }
```
All new (`drawings.sqlite` v1); files sit next to it. Copied (unmarked) into `docs/modules/drawings.md` in T3. The
level-1 diagram is unchanged (no new module or dependency).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Figure kinds | `character`, `prop`, `scenery` (= actor, prop, background element) | FIRST_DRAFT classification kinds; "background" there is the whole drawing, which is a `Drawing` here | FIRST_DRAFT, owner 2026-12-08 |
| Can speak | per-figure flag, characters only | Owner example "the bush is an actor and can speak"; per-story overrides come with M4 | owner |
| Scenery layouts owned by `drawings` | layouts of the family's background elements live in the library | Reusable across stories and built before any story exists; `stories` converts a layout to a `CanvasBackdrop`. Alternative (layouts in `stories`) needs a story first | planner |
| Ids | own random hex, `drawings` ids ≠ `story_script` types | Boundary rule forbids `drawings → story_script`; `stories` maps by string | rules |
| Cropped drawing format | JPEG q90; sprites and masks PNG | A 2048 px drawing as PNG is ~4–8 MB; sprites need alpha | planner |
| Generated code | committed + CI freshness check | Builds and F-Droid don't need build_runner; drift recommends either way | planner |
| State management | Riverpod (stack), providers in `presentation/` | Architecture §4 stack; first use, conventions noted in §8 | stack |

## Tasks
### T1 — Dependencies and domain
- `flutter pub add drift drift_flutter path_provider flutter_riverpod` and `flutter pub add --dev drift_dev
  build_runner`; `scripts/check_licenses.sh` must pass (all MIT/BSD expected; record versions and licences).
- Domain types, rules and the `DrawingLibrary` port under `lib/features/drawings/domain/`; unit tests in
  `test/features/drawings/` for every rule above.
- Check: `flutter test test/features/drawings` → pass; `python3 scripts/check_boundaries.py` → 0 violations.

### T2 — Drift store and files
- `lib/features/drawings/data/` (database, tables, generated code, file store, `DriftDrawingLibrary`);
  `lib/features/drawings/presentation/drawings_providers.dart`; `lib/main.dart` (`ProviderScope`); barrel
  `lib/features/drawings/drawings.dart` exports the domain types, the port and the provider (never `data/`).
- Tests (in-memory `NativeDatabase.memory()`, temp folder): add/list/read drawings; `saveFigures` replaces and keeps
  ids; files written and read; cascade deletes incl. derived drawings and layout items; `deleteAll` empties database
  and folder; missing file → `null` bytes; reopening a file database keeps data; `changes` emits on writes.
- `ci.yml`: build_runner freshness step. Check: `flutter test` → all pass; `flutter analyze` → no issues.

### T3 — Docs
- `docs/modules/drawings.md`: data model with the ER diagram (unmarked), public interface as built, internal layout;
  architecture §8: one bullet "State: Riverpod providers in each module's `presentation/`, overridden in tests";
  `docs/log.md`; `TASKS.md` (link this plan on the "Save sprites to library" line, not ticked until figure-review).
- Check: okf validator conformant.

### T4 — Delivery (batch pipeline)
Branch `feat/drawing-library` (prepared by the previous close-out). CLAUDE.md batch pipeline: gates, `/code-review`
medium, push, PR, CI green, merge commit, close-out onto `feat/drawing-capture`.

## Verification
Local gates from CLAUDE.md "Build & test" plus `dart run build_runner build --delete-conflicting-outputs && git diff
--exit-code` (no change); `ci.yml` and `platform.yml` green (no new integration test: no UI yet; existing ones must
still pass with `ProviderScope`).

## Authority
Edits to the paths in T1–T3 and adjacent tests; the checks above. Agreed extensions (owner batch approval):
**dependencies** `drift`, `drift_flutter`, `path_provider`, `flutter_riverpod`, dev `drift_dev`, `build_runner` with
the pubspec/lockfile change (any other package only if it is a transitive dependency of these); **external runs** and
**VCS and remote** as in demo-drawings for branch `feat/drawing-library`; **judgement** as in the CLAUDE.md batch
pipeline. No force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval of the M2 plans demo-drawings, drawing-library,
drawing-capture, figure-segmentation, figure-review, backdrops-and-preview, including publishing the six real test
drawings in `test/fixtures/drawings/real/`; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- Start 2026-12-08 on `feat/drawing-library` = `main` a0937f5 (PR #9 merge, newer than the baseline 7e5240e: it adds
  only the demo drawings in `lib/app/demo/`, nothing this plan relies on) plus 5 notes-only commits for demo-drawings.
  Pre-existing working-tree state: only the owner's untracked `samples/` (never staged). Next plan in the batch order on
  `main` today: drawing-capture (PR #10 may change it to theater-hardening).
- T1 done: `drift` 2.35.4, `path_provider` 2.1.6, `flutter_riverpod` 3.5.0 (with `riverpod` 3.5.0), dev `drift_dev`
  2.35.3, `build_runner` 2.17.1; all MIT/BSD-3 (transitives: `sqlite3` 3.9.3 MIT, `jni`, `objective_c`, `hooks`,
  `native_toolchain_c` BSD-3, `uuid` MIT via riverpod). **Deviation: `drift_flutter` not added.** Reason: drift_flutter
  0.3.1 depends on the empty end-of-life stub `sqlcipher_flutter_libs 0.7.0+eol`, whose LICENSE (MIT + OpenSSL's
  Apache-2.0 + SQLCipher's BSD-3) the licence checker reads as "Pixar" and "BSD-3-Clause-HP", so
  `scripts/check_licenses.sh` fails; changing the checker would touch a hard-rule gate. drift_flutter is only a
  convenience opener: the data layer opens the file with drift's own `NativeDatabase.createInBackground` (from
  `package:drift/native.dart`) behind a `LazyDatabase` and sets `PRAGMA temp_store = MEMORY` (what drift_flutter's
  temp-directory setup is for on Android). Licence check → exit 0. Note for F-Droid packaging (follow-up): `sqlite3` 3.x
  downloads a hash-checked prebuilt SQLite in its build hook unless configured to compile from source. Domain types,
  rules and the `DrawingLibrary` port in `lib/features/drawings/domain/`; 21 domain tests pass; boundaries 0 violations;
  analyze clean. Decisions: names are cut (not rejected) at 40 code points (LLM names must still store); a figure made a
  character from prop/scenery can speak by default like a new one; layout names use the same normalization; the port
  takes layout fields in `saveLayout` (the library assigns id and creation time) and adds `layout(id)`.
- T2 done: `lib/features/drawings/data/` (`drawings_database.dart` + committed `.g.dart`, `drawing_files.dart`,
  `drawing_images.dart`, `row_codec.dart`, `drift_drawing_library.dart`), `presentation/drawings_providers.dart`,
  barrel exports the provider, `lib/main.dart` wraps the app in `ProviderScope`; `build.yaml` (drift option
  `store_date_time_values_as_text`); `ci.yml` step "Generated code is current" (`dart run build_runner build`, then
  `git diff --exit-code` and no untracked files in lib/test); CLAUDE.md "Build & test" lists the build_runner command.
  Decisions: build_runner 2.17 removed `--delete-conflicting-outputs` (ignored with a warning), so CI runs it without;
  **thumbnails are PNG (`thumbs/<id>.png`) instead of JPEG**, reason: `dart:ui` encodes only PNG and no JPEG encoder is
  among the approved dependencies (drawing-capture brings OpenCV `imgcodecs` and may switch them to JPEG; thumbnails
  are derived and can be regenerated); stored kind/facing/origin strings are fixed names mapped in `row_codec.dart`,
  not Dart enum names; figures list in save order (rowid; `saveFigures` deletes and re-inserts in draft order),
  drawings and layouts newest first; `saveFigures` also drops layout items whose figure became a character. Tests:
  20 library tests (in-memory db + temp folder, one file-db reopen, one with the real codec on a fixture JPEG);
  verified the cascade test fails without `PRAGMA foreign_keys = ON`. Fresh `build_runner build` output equals the
  committed `.g.dart` and is format-clean. Gates: `flutter test` 266 passed, analyze clean, boundaries 0, SPDX 0, format 0.
- T3 done: `docs/modules/drawings.md` (owns data, public interface as built, invariants, internal layout, "The library"
  section with the rules, the ER diagram unmarked and the file layout), architecture §8 "State" bullet, `docs/log.md`,
  `TASKS.md` (plan linked on "Save sprites to library", not ticked; two follow-ups: JPEG thumbnails once OpenCV is in
  (M2), F-Droid SQLite from source (M5)). okf validator conformant (1 known warning).
- `/code-review` medium on `main...feat/drawing-library` (before the first push): 7 findings. Fixed: `saveFigures`
  now stages every sprite/mask under a unique temp name and moves them in only after the rows commit (a failed save
  left kept figures with new files and old boxes), and reads/validates the existing figures inside its transaction
  (overlapping saves lost figures' files and layout items); `inspectDrawing` turns codec and frame errors into
  `ArgumentError` too (a cut-off JPEG); `addDrawing` rejects bytes that don't start with the JPEG SOI marker (the file
  is stored as `.jpg`); `_changed` skips a closed stream (a write finishing after `close`); unique temp names in
  `DrawingFiles`, staged files deleted on failure. New tests: a failed save keeps the kept figure's files and leaves no
  staged file; PNG bytes and a cut-off real JPEG are rejected. Not fixed: EXIF-rotated photos (unconfirmed; captured
  drawings come from OpenCV without EXIF, and the engine's codec reports oriented sizes). Gates: `flutter test` 267
  passed, analyze clean, format 0, boundaries 0, SPDX 0, build_runner output unchanged, okf conformant.
- Intent: push `feat/drawing-library` to origin (first push; carries the 5 demo-drawings notes commits) and open one PR
  to `main`.
- Pushed `d7a049a` (with `http.postBuffer`). PR #11 https://github.com/AlSherif/kritzel-theater/pull/11 opened (body
  from pr-summary); runs CI 48084264408, Platform 48084264370, CLA 48084264453 (success). Next: wait for CI and Platform
  green (iOS launch-hang only → `gh run rerun <id> --failed`), then merge with `--merge --match-head-commit d7a049a…`.
- CI 48084264408 green; Platform 48084264370: android-build, android-test phone+tablet green, iOS jobs still running
  when PR #10 merged into `main` (`5a7f7ae`, adds theater-hardening, batch order now drawing-library →
  theater-hardening → drawing-capture). Merged `origin/main` into the branch (no conflicts; merge commit, no rebase);
  `flutter test` 267 passed, okf conformant, SPDX 0. PR body: added the known `cla` trailer note (orchestrator).
  Intent: push the merge (restarts the platform run; the iOS jobs of 48084264370 get cancelled).
- Pushed `a62b82b`; runs CI 48086555040, Platform 48086555050 (48084264370 cancelled by the concurrency group), CLA
  48086544052 success. PR body links refreshed to `a62b82b`. Next: wait for both green, then
  `gh pr merge 11 --merge --match-head-commit a62b82b6e552f1f526e9c3fbda4d9b62ab47d87f`; close-out onto
  `feat/theater-hardening` (it is next on `main`).
- Owner decision (via orchestrator, 2026-12-08): no `Co-Authored-By` trailer from now on; added to CLAUDE.md
  "Workflow" in local commit `d77d3e3` (not pushed: the platform run on `a62b82b` is in progress; the close-out carries
  it). Pushed commits keep their trailers; the `cla` check on PR #11 may stay red (known, not required). Not mine, left
  untouched: `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner.xcworkspace/contents.xcworkspacedata` (CocoaPods
  integration) and untracked `ios/Podfile.lock`, all changed at 15:15 UTC by something outside this session.
- CI 48086555040 and Platform 48086555050 on `a62b82b`: green, all seven required checks, no rerun (CLA 48086544052
  passed). PR #11 merged with a merge commit as `83885eb` (`--match-head-commit a62b82b`). Close-out: `main` pulled to
  `83885eb`, pruned; `feat/theater-hardening` created from it (next in the batch order on `main`), the unpushed notes
  commits and the CLAUDE.md trailer rule re-committed onto it without the trailer (not pushed).
- Done: merged as 83885eb95ae5780a49e19d0a2829e05ed8f9761f (PR #11), 2026-12-08. Not to be resumed.
