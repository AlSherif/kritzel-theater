---
type: Plan
title: "M1 · Single plan · Script model in story_script"
description: Full story script model (cast, scenes with backdrops, transitions and scrolling travel, sealed timeline steps, media references) plus validation with a compiler-enforced ValidScript gate, in the pure story_script module.
tags: [plan, story-script, story-model, m1]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T00:00:00Z }
contract_version: 3
plan_id: script-model
milestone: M1
batch: "none (single plan)"
revision: 3
mode: detailed
baseline: 41761f273bab0541db6badd7d342f37dbc3edeef
---
# M1 · Single plan · Script model in story_script

Ticket: none (the project uses no ticket system). TASKS.md, M1, first task: "Script model in `story_script` (cast,
scenes, sealed timeline steps, media references) + validation (caps from Q8, role references)", extended by the owner on
2026-12-08 with backgrounds, scene transitions and scrolling travel. Mode **detailed**: this is the central contract
between LLM, player and editor (ADR-0003), and the public interface of `story_script` changes incompatibly
(`checkLimits`/`LimitViolation` are replaced; only `test/features/story_script/script_limits_test.dart` uses them).

## Outcome and scope
- **Outcome:** `story_script` exposes a complete, deeply immutable script model and one validator,
  `validateScript(StoryScript) → ScriptValidation`. Only the validator can produce a `ValidScript`; the theater (later
  task) will accept `ValidScript`, never a raw `StoryScript`. Validation reports every issue with its location, in a
  deterministic order, so the LLM repair round-trip (M4) and the editor can use it.
- **Backgrounds (owner requirement, 2026-12-08):** each scene has a static backdrop: a whole scanned drawing, or a
  canvas (empty paper, a color or gradient, optionally composed of placed figures). Scenes are joined by a transition
  (cut, fade, curtain, or a pan in which figures glide fluidly into the next scene). A scene may open with a *travel*:
  a repeating tile (e.g. woods, tundra) scrolls for a number of screens and stops on the scene's own backdrop, where
  the interaction takes place.
- **Acceptance:** unit tests cover every issue kind, issue locations and order, the length estimate, the warning-only
  cases and immutability; all project gates pass.
- **Non-goals:** no JSON, codec, schema or fixtures (next task, in `stories`); no value equality or `copyWith` (the
  editor task adds what it needs; codec tests will compare JSON); no theater, player, drawings or l10n code; no code in
  other modules. Rendering details (image fit, tile seams, parallax, facing changes during motion, sprite sizing) are
  player decisions. Whether a referenced figure or drawing exists is checked by `stories` against the library, not here.

## Repository and architecture
- Module: `lib/features/story_script/` — `domain/` only, pure Dart (no Flutter, plugins, `lib/core`, `dart:ui`);
  public entry `lib/features/story_script/story_script.dart` (barrel, exports with `show`). Allowed dependencies:
  none. Colors are ARGB `int`s because `dart:ui` is forbidden in domain code. References to other modules' data are
  opaque id types (`FigureRef`, new `DrawingRef`, `MediaRef`), so no module dependency is added (ADR-0004).
- `drawings` already keeps cropped drawings (`docs/modules/drawings.md`), so a whole scanned image is a `DrawingRef`.
- Current slice: `domain/story_script.dart` (`StoryScript`, `CastMember`, `Scene`, `FigureRef`),
  `domain/script_limits.dart` (`ScriptLimits`, `LimitViolation`, `checkLimits`), test
  `test/features/story_script/script_limits_test.dart`. Tests import the barrel and use `flutter_test` (existing
  convention).
- Product sources: FIRST_DRAFT.md decision 3 (cast with voice settings, scenes with background and placement,
  `say {speaker|narrator, text}`, `move`, `enter/exit`, `bounce/wiggle/spin/flip/scale`, `wait`, parallel groups),
  Q5 (whole-figure motion only), Q8 (1–3 scenes, 30–90 s, up to 4 characters + narrator), Q11 (swap figure↔role, so a
  role has its own name); the owner's background requirement above. "jump" is covered by `BounceStep`.
- Uncommitted planning changes in the working tree (this plan, `docs/plans/index.md`, links in `docs/index.md` and
  `TASKS.md`, a workflow line in `CLAUDE.md`, a TASKS.md exploration item, the figure-animation section in
  `FIRST_DRAFT.md` with the matching M6 and evaluation lines in `TASKS.md`): keep them; they become the first commit (T5).
- Figure animation and transformation (limbs, deformation, morphing) is planned for later (FIRST_DRAFT, 2026-12-08;
  TASKS M6) and out of scope here. `FigureRef` stays representation-agnostic, so the model doesn't need to anticipate it;
  new steps arrive later with a storage-format bump.

### Script, cast and scenes (binding signatures; doc comments and private helpers are up to the executor)
`domain/story_script.dart`:
```dart
class StoryScript {            // non-const: copies lists with List.unmodifiable
  StoryScript({required List<CastMember> cast, required List<Scene> scenes});
  final List<CastMember> cast;   // the narrator is not a cast member
  final List<Scene> scenes;      // played in order
}
class CastMember {
  const CastMember({required this.id, required this.name, required this.figure, this.voice = Voice.standard});
  final RoleId id; final String name;   // name: display name in the story language, used in captions
  final FigureRef figure; final Voice voice;
}
class Voice {                  // relative to the device default; the theater maps it to its voice source
  const Voice({this.pitch = 1.0, this.speed = 1.0});
  static const standard = Voice();
  final double pitch; final double speed;
}
class Scene {                  // non-const: copies lists
  Scene({required String id, SceneTransition transition = const Curtain(), Backdrop? backdrop /* null → Backdrop.paper */,
         List<Placement> onStage = const [], Travel? travel, List<TimelineStep> timeline = const []});
}
class Placement { const Placement({required this.role, required this.at, this.facing = Facing.right}); }
class StagePoint {             // normalized on the fixed-aspect stage, both 0..1 inclusive
  const StagePoint(this.x, this.y); // x: horizontal centre, 0 = left edge; y: foot line, 0 = top, 1 = bottom
}
enum Facing { left, right }
enum StageSide { left, right }
extension type const RoleId(String value) {}
extension type const FigureRef(String id) {}   // unchanged: a figure in the drawings library
extension type const DrawingRef(String id) {}  // new: a whole cropped drawing in the drawings library
extension type const MediaRef(String id) {}    // new: attachment (e.g. a recorded line), files owned by `stories`
```

### Backdrops, transitions, travel (`domain/backdrop.dart`, new)
```dart
sealed class Backdrop { const Backdrop(); static final paper = CanvasBackdrop(); }
final class ImageBackdrop extends Backdrop { const ImageBackdrop(this.drawing); final DrawingRef drawing; } // whole scanned drawing filling the stage
final class CanvasBackdrop extends Backdrop {   // non-const: copies list
  CanvasBackdrop({Fill fill = Fill.paper, List<BackdropItem> items = const []}); // no items = empty canvas
}
sealed class Fill { const Fill(); static const paper = SolidFill(0xFFFFF8E7); }
final class SolidFill extends Fill { const SolidFill(this.argb); }
final class GradientFill extends Fill { const GradientFill({required this.topArgb, required this.bottomArgb}); }
class BackdropItem {           // static scenery, painted in list order (back to front); not a cast member, never animated
  const BackdropItem({required this.figure, required this.at, this.scale = 1.0, this.facing = Facing.right});
}

sealed class SceneTransition { const SceneTransition(); Duration get duration; } // how this scene is entered
final class Cut extends SceneTransition { const Cut(); }                          // duration zero
final class Fade extends SceneTransition { const Fade({this.duration = TimingDefaults.fade}); }       // through the paper color
final class Curtain extends SceneTransition { const Curtain({this.duration = TimingDefaults.curtain}); } // stage curtain closes and opens
final class Pan extends SceneTransition { const Pan({this.toward = StageSide.right, this.duration = TimingDefaults.pan}); }

class Travel {                 // non-const: copies list
  Travel({required Backdrop tile, required int screens, StageSide toward = StageSide.right, Duration? duration /* null → screens × TimingDefaults.travelPerScreen */,
          List<TimelineStep> during = const []});
}
```
Binding meaning (the theater implements it later; validation and length estimate depend on it):
- **Scene order:** transition → travel (if any) → timeline. The first scene's transition is how the show opens.
- **Pan:** the camera moves `toward` the given side: the old view slides out, the new view slides in. Roles on stage at
  the end of the previous scene that are also in the new scene's `onStage` stay visible and glide to their new
  placement during the pan; other old roles leave with the old view, other new roles arrive with the new view. Cut,
  Fade and Curtain switch the view in one go. Not allowed on the first scene.
- **Travel:** the scene opens on `tile`; the backdrop scrolls (figures appear to move `toward` the given side) through
  `screens` repeats of the tile and stops on the scene's `backdrop`. Roles on stage keep their screen positions during
  the scroll. The `during` steps start with the scroll; the travel ends when both the scroll and the `during` steps
  have ended. A pan into a travel scene pans to the tile.
- **Stage state:** each scene starts from its `onStage` placements; `during` steps, then `timeline` steps change it.

### Timeline steps (`domain/timeline_step.dart`, new)
```dart
sealed class TimelineStep { const TimelineStep(); }
sealed class Speaker { const Speaker(); }
final class Narrator extends Speaker { const Narrator(); }
final class RoleSpeaker extends Speaker { const RoleSpeaker(this.role); final RoleId role; }
final class SayStep extends TimelineStep { const SayStep(this.speaker, this.text, {this.recording}); final MediaRef? recording; } // recording: later feature, null in v1
final class EnterStep extends TimelineStep { const EnterStep(this.role, this.to, {this.from = StageSide.left, this.duration = TimingDefaults.enter}); }
final class ExitStep extends TimelineStep { const ExitStep(this.role, {this.toward = StageSide.right, this.duration = TimingDefaults.exit}); }
final class MoveStep extends TimelineStep { const MoveStep(this.role, this.to, {this.duration = TimingDefaults.move}); }
final class WaitStep extends TimelineStep { const WaitStep(this.duration); }
sealed class GestureStep extends TimelineStep { RoleId get role; Duration get duration; }
final class BounceStep extends GestureStep { const BounceStep(this.role, {this.times = 2, this.duration = TimingDefaults.bounce}); }
final class WiggleStep extends GestureStep { const WiggleStep(this.role, {this.duration = TimingDefaults.wiggle}); }
final class SpinStep extends GestureStep { const SpinStep(this.role, {this.turns = 1, this.duration = TimingDefaults.spin}); }
final class FlipStep extends GestureStep { const FlipStep(this.role, {this.duration = TimingDefaults.flip}); }   // turns the figure to face the other way
final class ScaleStep extends GestureStep { const ScaleStep(this.role, this.factor, {this.duration = TimingDefaults.scale}); } // size relative to base (1.0); stays until the next ScaleStep in the scene
final class TogetherStep extends TimelineStep { TogetherStep(List<TimelineStep> steps); } // non-const, copies list; children start together, the group ends when all have ended
```

### Limits, defaults, length (`domain/script_limits.dart`, `domain/script_length.dart`)
`ScriptLimits` keeps `minScenes = 1`, `maxScenes = 3`, `maxCharacters = 4`, `minLength = 30 s`, `maxLength = 90 s` and
adds (initial values, adjustable later): `wordsPerMinute = 150` (speech at speed 1.0), `minVoice = 0.5`,
`maxVoice = 2.0` (pitch and speed), `maxStepDuration = 10 s` (steps and transitions), `minScale = 0.5`,
`maxScale = 2.0`, `maxBounces = 5`, `maxTurns = 3`, `maxBackdropItems = 12`, `minItemScale = 0.25`,
`maxItemScale = 4.0`, `maxTravelScreens = 8`, `maxTravelDuration = 30 s`. `LimitViolation` and `checkLimits` are removed.

`abstract final class TimingDefaults` (in `script_limits.dart`): `enter = move = exit = 1500 ms`;
`bounce = wiggle = spin = 1000 ms`; `flip = 300 ms`; `scale = 500 ms`; `fade = 1 s`; `curtain = 2 s`; `pan = 2 s`;
`travelPerScreen = 3 s`.

`Duration estimateLength(StoryScript script)` (public): sum over scenes of transition duration + travel phase (the
longer of `travel.duration` and the sum of its `during` steps) + sum of timeline steps. A step: `SayStep` = word count
(split on whitespace) × 60 s / (`wordsPerMinute` × speaker speed; narrator and unknown roles 1.0); `TogetherStep` = the
longest child; every other step = its `duration`. Recordings don't change the estimate.

### Validation (`domain/script_validation.dart`, new)
```dart
sealed class ScriptValidation { const ScriptValidation(); }
final class ValidScript extends ScriptValidation {
  ValidScript._(this.script, this.warnings, this.estimatedLength); // private: only validateScript creates it
  final StoryScript script; final List<ScriptIssue> warnings; final Duration estimatedLength;
}
final class InvalidScript extends ScriptValidation {
  const InvalidScript(this.issues); final List<ScriptIssue> issues; // all issues, warnings included
}
enum ScenePart { transition, backdrop, onStage, travelTile, travel, timeline } // travel: screens, duration (index null) and during steps
class ScriptIssue {
  const ScriptIssue(this.kind, {this.scene, this.part, this.index, this.child, this.role});
  final ScriptIssueKind kind;
  final int? scene;        // index in scenes
  final ScenePart? part;
  final int? index;        // item index (backdrop, travelTile), placement index (onStage), step index (travel = during, timeline)
  final int? child;        // index inside a TogetherStep
  final RoleId? role;
}
enum ScriptIssueKind { ...; bool get blocking => ...; }
ScriptValidation validateScript(StoryScript script);
```
`validateScript` returns `ValidScript` when no issue is blocking, else `InvalidScript`. Order: script-level issues (in
the table's order), then per scene in index order: scene-level, then parts in `ScenePart` order, items and steps in
index order, children in order.

| Kind | Rule | Blocking |
| --- | --- | --- |
| `noScenes`, `tooManyScenes`, `tooManyCharacters` | Q8 caps | yes |
| `tooLong` / `tooShort` | `estimateLength` > `maxLength` / < `minLength` | yes / **no (warning)** |
| `emptyRoleId`, `duplicateRoleId`, `emptyRoleName` | per cast member (trimmed) | yes |
| `voiceOutOfRange` | pitch or speed outside `minVoice..maxVoice` | yes |
| `emptySceneId`, `duplicateSceneId` | per scene | yes |
| `emptyScene` | no travel and an empty timeline | yes |
| `panWithoutPreviousScene` | `Pan` on the first scene | yes |
| `tooManyBackdropItems` | more than `maxBackdropItems` in a canvas (backdrop or travel tile) | yes |
| `unknownRole` | any role reference (placement, speaker, step) not in the cast; reported instead of stage-state issues for that reference | yes |
| `duplicatePlacement` | a role placed twice in one scene's `onStage` | yes |
| `positionOutOfRange` | a `StagePoint` (placement, item, step) with x or y outside 0..1 | yes |
| `roleAlreadyOnStage` | `EnterStep` for a role on stage | yes |
| `roleNotOnStage` | `ExitStep`, `MoveStep` or `GestureStep` for a role off stage | yes |
| `speakerNotOnStage` | `SayStep` by a role off stage (a voice from offstage is allowed) | **no (warning)** |
| `emptyLine` | `SayStep` text blank after trimming | yes |
| `durationOutOfRange` | step or non-cut transition duration ≤ 0 or > `maxStepDuration`; travel duration ≤ 0 or > `maxTravelDuration` | yes |
| `parameterOutOfRange` | `ScaleStep.factor`, `BounceStep.times` (1..max), `SpinStep.turns` (1..max), item scale, `Travel.screens` (1..max) out of range | yes |
| `togetherTooSmall`, `nestedTogether`, `togetherMultipleLines`, `togetherRoleConflict` | group has < 2 children / a child is a `TogetherStep` / > 1 `SayStep` / one role used by two children (as actor or speaker) | yes |

Stage state: per scene it starts as the set of `onStage` roles; `EnterStep` adds, `ExitStep` removes; travel `during`
steps run first, then the timeline continues from their result. Children of a `TogetherStep` are checked against the
state before the group; their enters/exits apply after it.

### Diagrams
Scene structure (copied into the module page in T4):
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
Timeline steps (copied into the module page in T4):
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
Changed: `StoryScript`, `CastMember`, `Scene`; unchanged: `FigureRef`; everything else is new. Look at the scene order
(transition, travel, timeline) and the single path to `ValidScript`.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Stage positions | Normalized `StagePoint(x, y)`, 0..1 | Flexible for player and editor; the LLM format may offer named spots and map them | owner |
| Length cap | Estimate > 90 s blocks, < 30 s warns | Too long triggers repair; a tiny own-lines story still plays | owner |
| Validation gate | Sealed `ScriptValidation`; `ValidScript` has a private constructor; replaces `checkLimits`/`LimitViolation` | Compiler-enforced "theater plays only validated scripts"; a plain issue list was only a convention | owner |
| Parallel groups | `TogetherStep`, one level, ≤ 1 line, one child per role | FIRST_DRAFT names parallel groups; adding later would need a storage-format bump | owner |
| Backgrounds | Sealed `Backdrop`: `ImageBackdrop(DrawingRef)` or `CanvasBackdrop(fill, items)`; empty canvas = paper | Owner requirement: scanned image, empty/colored canvas, canvas composed of figures. Color and figure backdrops fold into one canvas type | owner + planner |
| Scene transitions | Sealed `SceneTransition`: `Cut`, `Fade`, `Curtain` (default), `Pan` with role carry-over | Owner requirement: fluid or cinematic changes. Pan carries roles present in both scenes; curtain fits the puppet theater | owner + planner |
| Scrolling travel | Optional `Scene.travel`: tile, screens, direction, duration, `during` steps; stops on the scene backdrop | Owner requirement. A scene phase rather than a step: it always comes before the interaction, and `during` lets narration and walking play while scrolling. A plain `ScrollStep` was rejected (unclear what shows before it) | owner + planner |
| Immutability | Constructors that take lists copy them into `List.unmodifiable`; those constructors are non-const | A `ValidScript` must not change after validation | planner |
| Ids | `RoleId` extension type for roles; scene ids stay `String`; steps have no ids (addressed by index) | Type safety for the most-referenced id; ADR-0003 leaves step ids open, Q11 edits work by index | planner |
| Narrator | Sealed `Speaker` (`Narrator` / `RoleSpeaker`) | Explicit for serializers and exhaustive switches; not a cast member | planner |
| Voice | `Voice(pitch, speed)` multipliers in the cast now (default 1.0) | Per-character voices (M5) then need no storage bump | planner |
| Media references | Opaque `MediaRef`; only `SayStep.recording` in v1 | ADR-0003 attachments; recorded lines are the first known case | planner |
| Docs | Diagrams copied into the module page; product decision in FIRST_DRAFT.md; no new ADR (ADR-0003 delegates these details; no new module dependency) | — | planner |

## Tasks
### T1 — Model, backdrops, steps
- Behavior: types exactly as in *Script, cast and scenes*, *Backdrops, transitions, travel* and *Timeline steps*;
  constructors with lists copy them unmodifiable.
- Paths: `lib/features/story_script/domain/story_script.dart` (rewrite), `lib/features/story_script/domain/backdrop.dart` and `lib/features/story_script/domain/timeline_step.dart` (new, SPDX header).
- Check: `flutter analyze` → no issues in these files.

### T2 — Limits, defaults, length estimate, validation
- Behavior: as in *Limits, defaults, length* and *Validation*; remove `LimitViolation` and `checkLimits`.
- Paths: `lib/features/story_script/domain/script_limits.dart`, `lib/features/story_script/domain/script_length.dart` (new), `lib/features/story_script/domain/script_validation.dart` (new); barrel `lib/features/story_script/story_script.dart` exports every public type and function above with `show` (and updates its doc comment).
- Depends on: T1.
- Stop if: a rule in the table turns out contradictory or needs a type not listed here.

### T3 — Tests
- Behavior: replace `test/features/story_script/script_limits_test.dart` with `script_validation_test.dart` and `script_length_test.dart` (a shared sample-script helper in the same folder is allowed). Cover: a sample within all caps (one scene with an image backdrop, one with a composed canvas and a pan, one with a travel and `during` steps) → `ValidScript` without warnings and the right `estimatedLength`; each `ScriptIssueKind` at least once with its location fields (`scene`, `part`, `index`, `child`, `role`); issue order for a script with several issues; `tooShort` and `speakerNotOnStage` alone → `ValidScript` with warnings; stage state flows from `during` into the timeline and resets per scene; together-group stage-state rule; unknown role reports only `unknownRole`; mutating the caller's lists after construction doesn't change the script and the script's lists throw on modification; length estimate for words, speaker speed, together groups, transitions and travel (scroll longer than `during`, and the reverse).
- Depends on: T2.
- Check: `flutter test test/features/story_script` → all pass.

### T4 — Docs and roadmap
- `docs/modules/story_script.md`: public interface, invariants (gate type, scene order, pan carry-over, travel, stage-state rules, length estimate) and both class diagrams without the change note; update `generated`.
- `docs/architecture/architecture.md`: §5 table row for `story_script` (script model, `validateScript` → `ValidScript`); glossary entries for Backdrop, Scene transition and Travel.
- `docs/modules/theater.md`: public interface takes a `ValidScript` and an image loader for `FigureRef` (sprites) and `DrawingRef` (whole drawings). `docs/modules/drawings.md`: public interface also serves cropped drawing bytes by `DrawingRef` (from M2).
- `FIRST_DRAFT.md`: dated product decision (2026-12-08) for backgrounds, transitions and scrolling travel, as in *Outcome and scope*.
- `docs/log.md`: dated entry. `TASKS.md`: tick this task; add "parallel (`together`) groups" to the Flame player task line; add under M1 "Player: backdrops (image, canvas with items), scene transitions (cut, fade, curtain, pan with carry-over), scrolling travel"; add under M2 "Backdrop from a whole scanned drawing (`DrawingRef` lookup in `drawings`)".
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → no errors.

### T5 — Delivery
- Create branch `feat/script-model` from `main` at the baseline, carrying the uncommitted planning changes.
- Commits (Conventional Commits, English, one concern each, attribution line as the session requires): first the planning changes (`docs: add script-model plan, workflow notes and figure animation research`), then code and tests (`feat(story_script)!: …` with a `BREAKING CHANGE:` footer naming the removed `checkLimits`/`LimitViolation`), then the docs from T4 (`docs: …`). Stage files by path, never blanket.
- After all checks in *Verification* pass: push the branch to `origin`, then open a PR to `main` with `GH_CONFIG_DIR="$HOME/.config/gh-private" gh pr create` (check `gh api user --jq .login` prints `AlSherif` first); title in Conventional Commits form, description written with the `pr-summary` skill. Report the PR URL.
- Stop if: a check fails and can't be repaired within the plan, or the `gh` account isn't `AlSherif`.

## Verification
All in the repository root, with Flutter on PATH (see CLAUDE.local.md):
```bash
dart format --output=none --set-exit-if-changed lib test   # exit 0
flutter analyze                                            # No issues found
flutter test                                               # all pass, network guard included
python3 scripts/check_boundaries.py                        # passes, story_script still has no dependencies
python3 scripts/check_spdx.py                              # passes (new files carry the header)
.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs   # no errors
```
`scripts/check_licenses.sh` is not needed: no dependency changes. CI runs the same gates on the PR (deferred acceptance;
the executor reports the PR, it doesn't wait for or act on CI).

## Authority
Edits to the paths in T1–T4 and adjacent tests in `test/features/story_script/`; the checks above and their ordinary
local outputs. Agreed extensions (owner, 2026-12-08): VCS writes and remote actions of T5 only — branch
`feat/script-model`, commits, push of that branch to `origin` (GitHub, `AlSherif/kritzel-theater`), one PR to `main`.
No merge, no push to `main`, no force push. No dependency, `pubspec.yaml` or lockfile changes, no installs. Stop and ask
before touching another module's code. Blocking questions: none.

## Review
Approved by the owner: revision 3, 2026-12-08.

Revision 3 — first commit also carries the figure-animation planning notes; no change to the model or tasks.
Revision 2 — owner's background requirement (backdrops, transitions, scrolling travel), ticket none and PR delivery
added; self-reviewed; submitted for approval. Revision 1 was not approved.

## Execution notes (nonbinding)
- Pre-existing uncommitted planning changes (CLAUDE.md, FIRST_DRAFT.md, TASKS.md, docs/index.md, docs/plans/) committed first on `feat/script-model` as 7cf7147 (T5 commit 1), before any edit.
- T1 done: story_script.dart rewritten, backdrop.dart and timeline_step.dart added; `flutter analyze` clean.
- T2 done: script_limits.dart (+TimingDefaults), script_length.dart, script_validation.dart, barrel; old script_limits_test.dart removed (replaced in T3). Cast issues carry the cast index in `ScriptIssue.index` (scene/part null); `panWithoutPreviousScene` is located at `ScenePart.transition`; together-group issues `togetherTooSmall`/`togetherMultipleLines` carry no child index, `nestedTogether`/`togetherRoleConflict` the child's.
- T3 done: script_validation_test.dart, script_length_test.dart, helper sample_script.dart; `flutter test test/features/story_script` → 40 passed.
- T4 done: module pages (story_script, theater, drawings), architecture §5 row + glossary, FIRST_DRAFT decision, log, TASKS; okf_validate conformant (1 pre-existing warning).
- Verification on the final state: format exit 0, analyze clean, `flutter test` 44 passed, boundaries 0 violations, SPDX 0 missing, okf_validate conformant.
- T5: commits 7cf7147 (planning), 39af7ba (`feat(story_script)!`), 0db0650 (docs); then this notes commit, push of `feat/script-model` to `origin` and one PR to `main` (URL in the session report).
- Done: ready-for-review, 2026-12-08. Not to be resumed.
