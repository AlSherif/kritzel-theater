---
type: Plan
title: "Stage set from an image: take parts out, the rest becomes the background plate"
description: From an image in the library the family marks the cut-out parts to take out; the rest becomes a background plate (a figure, made by drawings' BackgroundPlates) as the base of a new stage set, and the taken-out parts stand at their original places as actors; the plate's choice can be changed later from the editor. Replaces M2.5's backdrop from a drawing with keep or remove per figure and the role-based "Open as scene".
tags: [plan, stories, drawings, stage-sets, background-plate, ui, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:00:00Z }
contract_version: 3
plan_id: stage-set-from-image
revision: 1
mode: detailed
baseline: 303046d
---
# Stage set from an image

Ticket: none. TASKS.md, M2.6: "Stage set from an image". Owner decision 2026-12-10 (FIRST_DRAFT.md, "Library and stage
sets", item 4). Architecture: ADR-0015 (`docs/architecture/adr/0015-role-free-figures-and-stage-sets.md`) items 2 and 3.
Batch plan 5 of 8, after [role-free-figures](role-free-figures.md). Mode **detailed**: a new flow across `drawings`
(plates, a new exported widget) and `stories` (editor entry), with plate lifetime rules.

## Outcome and scope
- **Outcome:** in the Images tab, "Make a stage set" opens the image with every cut-out outlined and numbered. Tapping
  a part toggles *stays in the background* ↔ *taken out* (hatched); "Take all out" and "Keep all" help. A preview shows
  the background with the taken-out parts painted out (debounced, with a busy indicator). "Next" makes the background
  plate and opens the stage set editor with a new, unsaved stage set: one screen on that plate, the taken-out parts at
  their original places as actors that make sounds. Leaving the editor without saving removes the plate again. In the
  editor, a plate base made from an image offers "Change what stays", which reopens the chooser with the plate's
  choice and swaps in a new plate.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the chooser and of the resulting editor.
- **Non-goals:** several screens (next plan), AI role suggestions (M3), editing a plate's pixels.

## Repository and architecture
- `drawings` (after plans 1–4): `BackgroundPlates.preview(drawing, removed)` / `makePlate(drawing, removed)` /
  `refresh(drawing)`, `Figure.plate` (`AllCutOutsRemoved`, `ChosenRemoved`), `originalPlaces(...)`, `figures(drawing:)`
  (cut-outs), `maskBytes`, `images_tab.dart` (drawing action sheet), `TryOnStage` callback; the deleted M2.5 composer
  drew a drawing base with tappable figure outlines (in git history at the plan baseline:
  `lib/features/drawings/presentation/backdrop_composer_screen.dart`), reusable as a starting point.
- `stories` (after plan 3): `StageSetEditorScreen`, `StageSet`/`PlacedFigure` defaults, `StageSetLibrary` (all stage
  sets, to see whether a plate is still used).
- `lib/app/{app.dart, library_home_screen.dart}` wire module callbacks.

### Behavior (binding)
- **`drawings` exports `DrawingFigureChooser`** (`presentation/drawing_figure_chooser.dart`): a widget showing a
  drawing contained in its box with its cut-outs' outlines (from their masks), numbered, tappable (outlines of smaller
  figures on top so small ones stay tappable), with a `Set<FigureId> marked` drawn hatched and `onToggle(FigureId)`.
  Generic: knows nothing about stage sets.
- **Entry:** `ImagesTab({TryOnStage? onTryOnStage, MakeStageSet? onMakeStageSet})`, `typedef MakeStageSet = void
  Function(BuildContext, DrawingId)`; the action `drawingMakeStageSet` ("Make a stage set" / "Kulisse daraus machen")
  shows when the callback is set; `lib/app` opens stories' `StageSetFromImageScreen(drawing: …)`.
- **`StageSetFromImageScreen`** (`stories/presentation/`): the chooser plus the plate preview
  (`BackgroundPlates.preview`, debounced 500 ms, stale results dropped), "Take all out", "Keep all", "Next". Default:
  nothing taken out. "Next": `makePlate(drawing, takenOut)` (the automatic plate when every cut-out is taken out), then
  `StageSetEditorScreen` with a new stage set: one screen, `PlateScreenBase(plate)`, taken-out figures placed by
  `originalPlaces` (scale clamped to the live range 0.5–2.0, their drawn look), role actor, `makesSounds` on, name =
  figure name; title empty.
- **Plate lifetime:** a `ChosenRemoved` plate made here is deleted when the editor is left without saving, and when
  "Change what stays" replaces it and no other stage set uses it; the automatic plate is never deleted here. A plate
  that a saved stage set uses stays in the library as a figure (deletable there behind the gate; the stage set then
  shows paper and says so, as in plan 3).
- **"Change what stays"** (editor, base section, only for a plate base whose figure has a plate recipe and whose
  drawing still exists): reopens `StageSetFromImageScreen` with the recipe's removed set preselected
  (`AllCutOutsRemoved` → all current cut-outs); "Next" swaps the base to the new plate and adds newly taken-out parts
  as actors at their original places (parts already placed are not added twice).
- de + en strings; phone portrait: preview above the chooser controls; tablet or landscape: side by side.

### Diagram
```mermaid
sequenceDiagram
  participant T as ImagesTab (changed)
  participant C as StageSetFromImageScreen (new)
  participant P as drawings BackgroundPlates
  participant E as StageSetEditorScreen (changed)
  T->>C: Make a stage set (drawing)
  C->>P: preview(drawing, takenOut) debounced
  C->>P: makePlate(drawing, takenOut) on Next
  C->>E: new stage set: plate base + taken-out parts as actors
  E-->>P: delete the plate if left unsaved
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Taken-out parts | placed at their original places as actors | they are what will move; dropping them would lose the scene (the family can remove any) | planner |
| Default selection | nothing taken out | the owner's wording: "mark the parts to remove" | owner item 4 |
| When the plate is made | on "Next", removed again if the editor is left unsaved | the editor works on a real figure id; no orphan plates | planner |
| Outline widget | exported by `drawings` | masks are `drawings` data; `stories` stays free of mask handling | planner |
| All parts taken out | reuse the automatic plate | no duplicate plates | planner |

## Tasks
### T1 — Chooser widget and entry
- Paths: `lib/features/drawings/presentation/{drawing_figure_chooser.dart (new), images_tab.dart}`,
  `drawings.dart`, `lib/app/{app.dart, library_home_screen.dart}`.
- Tests: chooser (outlines, numbering, toggle, small-on-top hit testing) at phone and tablet sizes; Images tab shows
  the action only with the callback.

### T2 — From-image screen and editor integration
- Paths: `lib/features/stories/presentation/{stage_set_from_image_screen.dart (new), stage_set_editor_screen.dart}`,
  `stories/domain/stage_set.dart` (helper to build the new stage set, if useful), `stories.dart`,
  `lib/core/l10n/app_{en,de}.arb`.
- Tests (four sizes): take out two parts → plate made with exactly those, editor shows them as actors at their
  places; leave unsaved → plate deleted; save → plate kept; "Change what stays" swaps the plate, deletes the old one
  only when unused, adds new parts once; all parts → automatic plate reused.
- Integration: `integration_test/stage_sets_from_image_test.dart` (new) on a real photo (e.g. `girl-in-her-room`):
  take out the girl and one more part, Next, give a title and setting, save, try on stage; screenshots
  `stage-set-from-image-<locale>`, `stage-set-from-image-editor-<locale>`.

### T3 — Docs
- `docs/modules/stories.md` (from an image), `docs/modules/drawings.md` (`DrawingFigureChooser`, plate lifetime),
  `docs/log.md`, `TASKS.md` (tick). `document-with-okf` impact check.

### T4 — Delivery
Branch `feat/stage-set-from-image`. CLAUDE.md batch pipeline; close-out onto `feat/script-directions-and-loops`.

## Verification
- Local gates from CLAUDE.md "Build & test".
- CI: `checks`; `platform` Android phone + tablet; iOS nightly (pending in the PR).
- Manual (owner, pending): a stage set from each of two real photos on a phone; the plate looks believable.

## Authority
Edits to the paths in T1–T3, adjacent tests and l10n; the checks above. Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/stage-set-from-image`. No dependency changes, no force
push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
