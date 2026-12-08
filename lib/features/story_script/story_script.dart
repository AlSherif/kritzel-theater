// SPDX-License-Identifier: AGPL-3.0-or-later

/// story_script: the story script model and its validation, shared by story writing, editing and
/// the theater. A script has a cast and scenes; a scene has a transition, a backdrop, roles on
/// stage, an optional scrolling travel and a timeline of sealed steps. `validateScript` is the only
/// way to a `ValidScript`, the type the theater plays. Pure Dart, no Flutter, no wire format. See
/// docs/modules/story_script.md and ADR-0003.
library;

export 'domain/backdrop.dart'
    show
        Backdrop,
        BackdropItem,
        CanvasBackdrop,
        Curtain,
        Cut,
        Fade,
        Fill,
        GradientFill,
        ImageBackdrop,
        Pan,
        SceneTransition,
        SolidFill,
        Travel;
export 'domain/script_length.dart' show estimateLength;
export 'domain/script_limits.dart' show ScriptLimits, TimingDefaults;
export 'domain/script_validation.dart'
    show
        InvalidScript,
        ScenePart,
        ScriptIssue,
        ScriptIssueKind,
        ScriptValidation,
        ValidScript,
        validateScript;
export 'domain/story_script.dart'
    show
        CastMember,
        DrawingRef,
        Facing,
        FigureRef,
        MediaRef,
        Placement,
        RoleId,
        Scene,
        StagePoint,
        StageSide,
        StoryScript,
        Voice;
export 'domain/timeline_step.dart'
    show
        BounceStep,
        EnterStep,
        ExitStep,
        FlipStep,
        GestureStep,
        MoveStep,
        Narrator,
        RoleSpeaker,
        SayStep,
        ScaleStep,
        Speaker,
        SpinStep,
        TimelineStep,
        TogetherStep,
        WaitStep,
        WiggleStep;
