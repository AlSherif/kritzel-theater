---
type: Plan
title: "Drawing library: drift store, files and public API of drawings"
description: The drawings module gets its domain model (drawings, figures with kind, name, can-speak and facing, scenery layouts), its own drift database and file folder, Riverpod wiring and the public API other modules use.
tags: [plan, drawings, drift, riverpod, data, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T09:30:00Z }
contract_version: 3
plan_id: drawing-library
revision: 1
mode: detailed
baseline: 7e5240ef0f160863b9920721ce1540038281b53c
---
# Drawing library: drift store, files and public API of drawings

Ticket: none. TASKS.md, M2: "Save sprites to library (drift)" (the store part), "Several drawings per session: … the
library keeps the elements of all of them". Batch plan 2 of 6 (after [demo-drawings](demo-drawings.md); baseline is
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
