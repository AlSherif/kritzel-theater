// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `effects` of `theater` (plan scene-looks): the effects' pure
/// parameter types and rules, without the components that draw them, for the domain code of the
/// other parts (the part `looks` resolves a scene's look into them). A domain file's whole
/// import closure stays free of Flutter and Flame (ADR-0023); `scripts/check_boundaries.py`
/// checks that this file exports only `domain/` files.
library;

export 'domain/audience_limits.dart' show AudienceLimits, limitsFor;
export 'domain/cast_shadow.dart'
    show
        CastLight,
        CastLightKind,
        CastShadow,
        CasterView,
        LoomingPlace,
        ShadowCaster,
        ShadowLength,
        ShadowMode,
        ShadowTuning,
        SunSignals,
        castLight,
        castShadowOf,
        effectiveAt,
        loomingOf,
        mildSunOf;
export 'domain/effect_look.dart' show EffectMood, EffectStyle;
export 'domain/figure_light.dart'
    show
        FigureLight,
        FigureLightTuning,
        figureLightOf,
        figureLightSide,
        lightMapWeights,
        nightLiftOf;
export 'domain/kelvin.dart' show kelvinColour;
export 'domain/indoors.dart'
    show builtInIndoorWords, indoorAmbient, indoorTimes, isIndoors;
export 'domain/light_source_look.dart'
    show
        LightSourceLook,
        SourceFlicker,
        builtInLightSources,
        lightSourceOf,
        sourceWordOf;
export 'domain/practical_choice.dart'
    show
        PracticalCandidate,
        choosePracticals,
        contourGlowOf,
        isPointPractical,
        lightLevelAt,
        practicalLevelAt;
export 'domain/light_rig.dart'
    show
        DarkLook,
        KeyLight,
        LightRig,
        NightStrength,
        Practical,
        RigShadows,
        TimeLook,
        WeatherLook,
        arcOfPlace,
        darkFade,
        glowFrom,
        lumaOf,
        minAmbientLuminance,
        mixLinear,
        mixRigs,
        placeOfArc,
        rigOf,
        shadowTintAt,
        sideFalloff;
export 'domain/effect_variants.dart'
    show
        BoltShape,
        CloudLook,
        GlowHint,
        LightningLook,
        MagicGlowLook,
        SkyBodiesLook,
        StreamLook;
export 'domain/light_bow.dart'
    show BowLook, BowPlace, BowRect, afterRainBow, bowOf;
export 'domain/weather_recipes.dart'
    show LitKind, LitRecipe, LitRecipes, ParticleLight;
export 'domain/bolt.dart' show Bolt, BoltStroke, buildBolt, strokesOf;
export 'domain/light_rules.dart' show ShadeCue, TransitionPace;
export 'domain/look_grade.dart' show GlowScale, LookGrade, lerpArgb;
export 'domain/look_style.dart' show LookStyle, variantFor;
export 'domain/sprite_geometry.dart' show SpriteBox, SpriteView;
export 'domain/stage_detail.dart'
    show
        DetailBudget,
        FigureLightDetail,
        StageDetail,
        detailGoodShare,
        detailStepDownShare,
        detailWindowFrames,
        goodShow,
        goodShowsAfter,
        nextDetail,
        p90,
        startDetail;
export 'domain/stage_look.dart' show StageLook;
export 'domain/toolkit.dart'
    show
        ColourWashSpec,
        ParticleSource,
        ParticleSpec,
        ToolkitShape,
        WashBlend,
        WashMotion,
        WashRegion;
