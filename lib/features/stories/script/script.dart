// SPDX-License-Identifier: AGPL-3.0-or-later

/// `script`, a part of `stories` (ADR-0018, ADR-0023): the story script model and its
/// validation and its edit operations (plans record-in-place and manual-adjustment), shared by story writing, editing and
/// the theater. A script has a cast and scenes; a
/// scene has a transition, a backdrop, roles on stage (with size and figure), an optional
/// scrolling travel with its travellers, a look (weather, time of day, lights; format v5), a
/// timeline of sealed steps (lines, moves, gestures, figure and stage effects, transformations,
/// looks, glows, focus, lights, particles, washes) and a free stage wish; the script has a mood
/// and a style for its effects, a mood look and season, an opening and a closing. Looks are
/// referred to by open ids (`LookId`) the theater's definitions resolve (ADR-0028); the writer
/// reads them through the `LookVocabulary` port. `validateScript` is the only way to a `ValidScript`, the type the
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
        Change,
        ChangeColour,
        ChangeEdge,
        ChangeKind,
        ChangePace,
        Cut,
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
export 'domain/effect_id.dart' show EffectId, EffectIds, EffectSettings;
export 'domain/effect_resolution.dart'
    show ResolvedEffect, ResolvedHow, resolveEffect;
export 'domain/effect_vocabulary.dart'
    show
        EffectCategory,
        EffectDetail,
        EffectEntry,
        EffectPlace,
        EffectSettingSpec,
        EffectVocabulary,
        normalizeEffectWords;
export 'domain/json_extras.dart' show JsonExtras;
export 'domain/lighting.dart'
    show
        AmbientSource,
        FigureTarget,
        FocusKind,
        LightSourceTarget,
        LightTarget,
        lightSourceKindOf,
        lightSourceKinds,
        otherLightKind,
        LightingKind,
        LookStrength,
        ParticleShape,
        ParticleSource,
        ParticleSpec,
        ParticlesKind,
        PointTarget,
        RoleTarget,
        WashBlend,
        WashMotion,
        WashRegion,
        WashSpec,
        skyTimeHint;
export 'domain/look_choices.dart'
    show LookChoices, UnknownLookId, unknownLookIds;
export 'domain/look_id.dart' show LookId, LookIds;
export 'domain/look_vocabulary.dart' show LookAxis, LookEntry, LookVocabulary;
export 'domain/scene_look.dart'
    show LightSources, SceneLook, SkyBodies, StoryLook, TimeStrength;
export 'domain/script_texts.dart'
    show ScriptText, ScriptTextKind, storyTexts, withTexts;
export 'domain/script_length.dart' show estimateLength, lengthForLimits;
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
        FigureEffectStep,
        FlipStep,
        FocusStep,
        GestureStep,
        GlowStep,
        LightStep,
        LightingEnd,
        LookStep,
        MoveStep,
        Narrator,
        OpaqueStep,
        ParticlesStep,
        RoleSpeaker,
        SayStep,
        ScaleStep,
        Speaker,
        SpinStep,
        StageEffectEnd,
        StageEffectStep,
        TimelineStep,
        TogetherStep,
        TransformLook,
        TransformStep,
        WaitStep,
        WashStep,
        WiggleStep;
