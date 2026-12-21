// SPDX-License-Identifier: AGPL-3.0-or-later

/// `script`, a part of `stories` (ADR-0018, ADR-0023): the story script model and its
/// validation and its edit operations (plans record-in-place and manual-adjustment), shared by story writing, editing and
/// the theater. A script has a cast and scenes; a
/// scene has a transition, a backdrop, roles on stage (with size and figure), an optional
/// scrolling travel with its travellers, a timeline of sealed steps (lines, moves, gestures,
/// figure and stage effects, transformations) and a free stage wish; the script has a mood and a
/// style for its effects. `validateScript` is the only way to a `ValidScript`, the type the
/// theater plays. Pure Dart, no Flutter, no wire format. The bottom part: it uses no other part.
///
/// The entry the other parts of `stories` use; `stories.dart` re-exports it whole, so other
/// modules reach the script through the module's public entry. See docs/modules/stories.md,
/// "Script (part)", and ADR-0003.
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
        ScreenBackdrop,
        SceneTransition,
        SolidFill,
        Travel;
export 'domain/script_edits.dart'
    show
        EditRefusal,
        EditRefused,
        EditResult,
        Edited,
        LinePath,
        ScriptLine,
        attachRecording,
        lineAt,
        linesWithPaths,
        unknownStepsIn,
        moveStart,
        removeRecording,
        scaleStart,
        scriptFromScene,
        setLineText,
        swapBackdrop,
        swapRoleFigure,
        swapSceneFigure,
        Unchanged;
export 'domain/json_extras.dart' show JsonExtras;
export 'domain/script_texts.dart'
    show ScriptText, ScriptTextKind, storyTexts, withTexts;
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
        ClipRef,
        DrawingRef,
        Facing,
        FigureRef,
        Placement,
        RoleId,
        Scene,
        ScreenRef,
        StageDirection,
        StagePoint,
        StageSide,
        StoryMood,
        StoryScript,
        StoryStyle,
        Voice;
export 'domain/timeline_step.dart'
    show
        BounceStep,
        EnterStep,
        ExitStep,
        FigureEffectKind,
        FigureEffectStep,
        FlipStep,
        GestureStep,
        MoveStep,
        Narrator,
        OpaqueStep,
        RoleSpeaker,
        SayStep,
        ScaleStep,
        Speaker,
        SpinStep,
        StageEffectEnd,
        StageEffectKind,
        StageEffectStep,
        TimelineStep,
        TogetherStep,
        TransformLook,
        TransformStep,
        WaitStep,
        WiggleStep;
