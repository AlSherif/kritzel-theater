---
type: Module
title: story_script
description: Defines the story script model (cast, scenes with backdrops, transitions and scrolling travel, sealed timeline steps with stage and figure effects and transformations, clip and screen references; format v2, ADR-0022) and validates scripts into a ValidScript, as pure Dart without any wire format.
tags: [module, core, story-model]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T12:00:00Z }
---

# story_script
**Responsibility:** defines the story script model (cast, scenes with backdrops, transitions and scrolling travel, sealed timeline steps, clip and screen references; since format v2 also effects, transformations, journeys with travellers, mood and style, [ADR-0022](../architecture/adr/0022-story-script-format-v2.md)) and validates scripts. Pure Dart; knows no JSON and no format versions ([ADR-0003](../architecture/adr/0003-story-model-first.md)).
**Owns data:** none (the persisted format belongs to `stories`).
**Public interface:** `lib/features/story_script/story_script.dart` (implementation plan: [script-model](../plans/m1-single-script-model.md)):
- Script: `StoryScript` (cast, scenes, `StoryMood` and `StoryStyle`, defaults cheerful and paper), `CastMember` (`RoleId`, display name, `FigureRef`, `Voice` pitch/speed), `Scene` (id, `SceneTransition`, `Backdrop`, `Placement`s on stage, optional `Travel`, timeline, optional `stageWish`: free text, kept, never played), `Placement` (role, `StagePoint`, `Facing`, `scale` 0.1–3, optional `figure`: the role's figure in this scene), `Facing` (the look on stage, "looks left/right", however the sprite is drawn; the theater turns the sprite by its orientation, [ADR-0012](../architecture/adr/0012-figure-orientation.md); `asDrawn`: unturned until the figure first moves), `StageSide` (enter and exit), `StageDirection` (left, right, up, down: pans and travels).
- Backdrops: sealed `Backdrop` = `ImageBackdrop(DrawingRef)` (a whole scanned drawing or a flat image) | `CanvasBackdrop(Fill, BackdropItem[])` | `ScreenBackdrop(ScreenRef)` (a stage set screen; the opaque reference is resolved by `stories` before playing, an unresolved one plays paper); `Backdrop.paper` is the empty paper canvas. Sealed `Fill` = `SolidFill` | `GradientFill` (ARGB ints).
- Transitions: sealed `SceneTransition` = `Cut` | `Fade` | `Curtain` (default) | `Pan`.
- Timeline: sealed `TimelineStep` = `SayStep` (`Narrator` or `RoleSpeaker`, text, optional `ClipRef` recording) | `EnterStep` | `ExitStep` | `MoveStep` | `WaitStep` | sealed `GestureStep` (`BounceStep`, `WiggleStep`, `SpinStep`, `FlipStep`, `ScaleStep`, `FigureEffectStep` with `FigureEffectKind`, `TransformStep` with `TransformLook`) | `StageEffectStep` (`StageEffectKind`: sparkle, night, day, light, rain, wind, clouds, snow; a sparkle may target a role) | `StageEffectEnd` | `TogetherStep`.
- References into other modules' data are opaque ids: `FigureRef`, `DrawingRef` (drawings), `ClipRef` (a recorded line, resolved by the theater's `TheaterClips` port), `ScreenRef` (a stage set screen, owned and resolved by `stories`).
- `validateScript(StoryScript)` → sealed `ScriptValidation` = `ValidScript` (script, warnings, estimated length) | `InvalidScript` (all issues); `ScriptIssue` (`ScriptIssueKind`, location: scene, `ScenePart`, index, child, role); `estimateLength(StoryScript)`; `ScriptLimits`, `TimingDefaults`.

**Depends on:** nothing.
**Invariants:**
- **Gate type:** only `validateScript` can create a `ValidScript` (private constructor), and the theater takes a `ValidScript`, so every script from any source (LLM, editor, `.story` import, older storage version) is validated here first. The model is deeply immutable: constructors copy their lists into unmodifiable lists.
- **Caps** (Q8 and `ScriptLimits`): 1–6 scenes (Q8 changed by the owner on 2026-12-10, from 1–3, for wide stage sets), up to 6 characters plus narrator (decision 4 after the story spike); an estimate above 90 s blocks, below 30 s only warns. Steps, transitions, voices, scales, counts, canvas items and travel are bounded too.
- **Scene order:** transition → travel (if any) → timeline. The first scene's transition is how the show opens; a `Pan` is not allowed there.
- **Pan carry-over:** the camera moves toward a direction (left, right, up or down); roles on stage at the end of the previous scene that are also in the new scene's `onStage` stay visible and glide to their new placement; other old roles leave with the old view, other new roles arrive with the new one. A pan into a travel scene pans to the travel's tile.
- **Travel:** the scene opens on the tile, which scrolls toward its direction for `screens` repeats and stops on the scene's backdrop; the `travellers` (placed roles) stay mid-stage and walk in place, the scene's other placements arrive with the backdrop. `during` steps start with the scroll; the travel ends when both have ended.
- **Stage state:** each scene starts from its `onStage` placements; `during` steps, then timeline steps change it (`EnterStep` adds, `ExitStep` removes). During a travel only the travellers are on stage. Entering a role on stage or acting with a role off stage is an error; a role speaking from offstage is a warning. Children of a `TogetherStep` are checked against the state before the group and their enters/exits apply after it; a group has 2+ children, no nested group, at most one line and one child per role. Every role reference must be in the cast; an unknown role reports only `unknownRole`.
- **Issue order:** script-level issues (in `ScriptIssueKind` order), then per scene: scene-level issues, then parts in `ScenePart` order, items and steps by index, children in order.
- **Length estimate:** per scene, transition duration + travel phase (the longer of the scroll and its `during` steps) + timeline steps. A line takes its word count at 150 words per minute times the speaker's voice speed; a together group takes its longest child; every other step takes its duration.
- **Effects:** a lasting stage effect (every kind but sparkle) holds until a `StageEffectEnd`, a replacing step or the scene end; a step takes its fade-in (1 s), a sparkle its burst, an end no time. A figure effect lasts its kind's length unless given one; a kept pose lasts until `rest`, the next figure effect of the role or the scene end. A stage effect may target a role only as a sparkle (`effectTargetNotAllowed`).
- **Texts:** stored limits in code points: a role name 1,000, a line 2,000, a stage wish 2,000 (`textTooLong`).
- Whether a referenced figure or drawing exists is checked by `stories` against the library, not here. Rendering details (image fit, tile seams, sprite sizing) belong to the theater.

**Internal layout:** `domain/` only, runs under plain tests: `story_script.dart` (script, cast, scenes, ids), `backdrop.dart` (backdrops, transitions, travel), `timeline_step.dart`, `script_limits.dart` (limits, timing defaults), `script_length.dart`, `script_validation.dart`.

## Model
Scene structure:
```mermaid
classDiagram
  direction LR
  StoryScript "1" *-- "0..6" CastMember : cast
  StoryScript "1" *-- "1..6" Scene : scenes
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
  Backdrop <|-- ScreenBackdrop
  ScreenBackdrop --> ScreenRef
  Placement --> "0..1" FigureRef : figure
  Travel --> RoleId : travellers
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
  GestureStep <|-- FigureEffectStep
  GestureStep <|-- TransformStep
  TimelineStep <|-- StageEffectStep
  TimelineStep <|-- StageEffectEnd
  TransformStep --> FigureRef : to
  SayStep --> Speaker
  Speaker <|-- Narrator
  Speaker <|-- RoleSpeaker
  SayStep --> ClipRef : recording
```

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
