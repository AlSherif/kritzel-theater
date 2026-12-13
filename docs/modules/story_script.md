---
type: Module
title: story_script
description: Defines the story script model (cast, scenes with backdrops, transitions and scrolling travel, sealed timeline steps, media references) and validates scripts into a ValidScript, as pure Dart without any wire format.
tags: [module, core, story-model]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T12:00:00Z }
---

# story_script
**Responsibility:** defines the story script model (cast, scenes with backdrops, transitions and scrolling travel, sealed timeline steps, media references) and validates scripts. Pure Dart; knows no JSON and no format versions ([ADR-0003](../architecture/adr/0003-story-model-first.md)).
**Owns data:** none (the persisted format belongs to `stories`).
**Public interface:** `lib/features/story_script/story_script.dart` (implementation plan: [script-model](../plans/m1-single-script-model.md)):
- Script: `StoryScript` (cast, scenes), `CastMember` (`RoleId`, display name, `FigureRef`, `Voice` pitch/speed), `Scene` (id, `SceneTransition`, `Backdrop`, `Placement`s on stage, optional `Travel`, timeline), `StagePoint`, `Facing` (the look on stage, "looks left/right", however the sprite is drawn; the theater turns the sprite by its orientation, [ADR-0012](../architecture/adr/0012-figure-orientation.md)), `StageSide`.
- Backdrops: sealed `Backdrop` = `ImageBackdrop(DrawingRef)` (a whole scanned drawing) | `CanvasBackdrop(Fill, BackdropItem[])`; `Backdrop.paper` is the empty paper canvas. Sealed `Fill` = `SolidFill` | `GradientFill` (ARGB ints).
- Transitions: sealed `SceneTransition` = `Cut` | `Fade` | `Curtain` (default) | `Pan`.
- Timeline: sealed `TimelineStep` = `SayStep` (`Narrator` or `RoleSpeaker`, text, optional `MediaRef` recording) | `EnterStep` | `ExitStep` | `MoveStep` | `WaitStep` | sealed `GestureStep` (`BounceStep`, `WiggleStep`, `SpinStep`, `FlipStep`, `ScaleStep`) | `TogetherStep`.
- References into other modules' data are opaque ids: `FigureRef`, `DrawingRef` (drawings), `MediaRef` (attachments, files owned by `stories`).
- `validateScript(StoryScript)` → sealed `ScriptValidation` = `ValidScript` (script, warnings, estimated length) | `InvalidScript` (all issues); `ScriptIssue` (`ScriptIssueKind`, location: scene, `ScenePart`, index, child, role); `estimateLength(StoryScript)`; `ScriptLimits`, `TimingDefaults`.

**Depends on:** nothing.
**Invariants:**
- **Gate type:** only `validateScript` can create a `ValidScript` (private constructor), and the theater takes a `ValidScript`, so every script from any source (LLM, editor, `.story` import, older storage version) is validated here first. The model is deeply immutable: constructors copy their lists into unmodifiable lists.
- **Caps** (Q8 and `ScriptLimits`): 1–6 scenes (Q8 changed by the owner on 2026-12-10, from 1–3, for wide stage sets), up to 4 characters plus narrator; an estimate above 90 s blocks, below 30 s only warns. Steps, transitions, voices, scales, counts, canvas items and travel are bounded too.
- **Scene order:** transition → travel (if any) → timeline. The first scene's transition is how the show opens; a `Pan` is not allowed there.
- **Pan carry-over:** the camera moves toward a side; roles on stage at the end of the previous scene that are also in the new scene's `onStage` stay visible and glide to their new placement; other old roles leave with the old view, other new roles arrive with the new one. A pan into a travel scene pans to the travel's tile.
- **Travel:** the scene opens on the tile, which scrolls for `screens` repeats and stops on the scene's backdrop; roles keep their screen positions. `during` steps start with the scroll; the travel ends when both have ended.
- **Stage state:** each scene starts from its `onStage` placements; `during` steps, then timeline steps change it (`EnterStep` adds, `ExitStep` removes). Entering a role on stage or acting with a role off stage is an error; a role speaking from offstage is a warning. Children of a `TogetherStep` are checked against the state before the group and their enters/exits apply after it; a group has 2+ children, no nested group, at most one line and one child per role. Every role reference must be in the cast; an unknown role reports only `unknownRole`.
- **Issue order:** script-level issues (in `ScriptIssueKind` order), then per scene: scene-level issues, then parts in `ScenePart` order, items and steps by index, children in order.
- **Length estimate:** per scene, transition duration + travel phase (the longer of the scroll and its `during` steps) + timeline steps. A line takes its word count at 150 words per minute times the speaker's voice speed; a together group takes its longest child; every other step takes its duration.
- Whether a referenced figure or drawing exists is checked by `stories` against the library, not here. Rendering details (image fit, tile seams, sprite sizing) belong to the theater.

**Internal layout:** `domain/` only, runs under plain tests: `story_script.dart` (script, cast, scenes, ids), `backdrop.dart` (backdrops, transitions, travel), `timeline_step.dart`, `script_limits.dart` (limits, timing defaults), `script_length.dart`, `script_validation.dart`.

## Model
Scene structure:
```mermaid
classDiagram
  direction LR
  StoryScript "1" *-- "0..4" CastMember : cast
  StoryScript "1" *-- "1..3" Scene : scenes
  CastMember --> Voice
  CastMember --> FigureRef
  Scene --> SceneTransition : transition
  Scene --> Backdrop : backdrop
  Scene *-- Placement : onStage
  Scene --> "0..1" Travel : travel
  Scene *-- TimelineStep : timeline
  Travel --> Backdrop : tile
  Travel *-- TimelineStep : during
  SceneTransition <|-- Cut
  SceneTransition <|-- Fade
  SceneTransition <|-- Curtain
  SceneTransition <|-- Pan
  Backdrop <|-- ImageBackdrop
  Backdrop <|-- CanvasBackdrop
  ImageBackdrop --> DrawingRef
  CanvasBackdrop --> Fill
  CanvasBackdrop *-- BackdropItem : items
  BackdropItem --> FigureRef
  ValidScript --> StoryScript : validated
```

Timeline steps:
```mermaid
classDiagram
  direction LR
  TimelineStep <|-- SayStep
  TimelineStep <|-- EnterStep
  TimelineStep <|-- ExitStep
  TimelineStep <|-- MoveStep
  TimelineStep <|-- WaitStep
  TimelineStep <|-- GestureStep
  TimelineStep <|-- TogetherStep
  TogetherStep *-- TimelineStep : steps
  GestureStep <|-- BounceStep
  GestureStep <|-- WiggleStep
  GestureStep <|-- SpinStep
  GestureStep <|-- FlipStep
  GestureStep <|-- ScaleStep
  SayStep --> Speaker
  Speaker <|-- Narrator
  Speaker <|-- RoleSpeaker
  SayStep --> MediaRef : recording
```

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
