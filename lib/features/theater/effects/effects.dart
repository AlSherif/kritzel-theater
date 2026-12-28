// SPDX-License-Identifier: AGPL-3.0-or-later

/// `effects`, a part of `theater` (ADR-0023): the stage and figure effects. `domain/` holds the
/// pure rules (the looks with mood and style, the palettes from a drawing's colours, which
/// effects replace which and the particle caps, ADR-0022); `presentation/` the Flame components
/// that draw them, and the fixed 16:9 stage geometry they share with the stage (ADR-0007). The
/// bottom part: it uses no other part.
///
/// The entry the other parts of `theater` use (the module's own public entry is `theater.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/theater.md, "Structure (level 2)".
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
export 'domain/effect_look.dart'
    show EffectKind, EffectLook, EffectMood, EffectStyle;
export 'domain/effect_palette.dart' show DrawingColour, effectPalette, mixArgb;
export 'domain/effect_variants.dart'
    show CloudLook, LightningLook, MagicGlowLook, SkyBodiesLook, StreamLook;
export 'domain/light_bow.dart'
    show
        BowLook,
        afterRainBow,
        bowAppear,
        bowByItselfSeconds,
        bowFadeOutSeconds,
        bowOf,
        bowShimmer;
export 'presentation/light_bow.dart' show LightBow;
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
export 'domain/light_rules.dart'
    show
        GlowLook,
        LightSourceKind,
        LightStrength,
        FocusHint,
        ShadeCue,
        SkyTime,
        ThunderRules,
        TransitionColour,
        TransitionKind,
        TransitionLook,
        TransitionPace,
        TransitionSoftness,
        glowFor,
        shadedGlow,
        speakerShade;
export 'domain/light_sources.dart'
    show
        LightWordKind,
        glowVariantOf,
        keepsPool,
        lightKindOf,
        lightStrengthOf,
        lightWordKind,
        rainbowGlow,
        skyBodyShown,
        skyTimeOf,
        stageGlow,
        timeGlow;
export 'domain/light_tint.dart'
    show
        LightColour,
        LightFlicker,
        TintContext,
        glowWordOfTint,
        lightColourOf,
        tintOf;
export 'domain/look_grade.dart' show GlowScale, LookGrade, lerpArgb;
export 'domain/look_style.dart' show scaledGlow;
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
export 'domain/stage_opening.dart' show OpeningRect, restInOpening, wholeStage;
export 'domain/effect_rules.dart' show FigureHeightLimits, ParticleBudget;
export 'domain/toolkit.dart'
    show
        ColourWashSpec,
        ParticleSource,
        ParticleSpec,
        ToolkitShape,
        WashBlend,
        WashMotion,
        WashRegion;
export 'presentation/colour_wash.dart' show ColourWash;
export 'presentation/directed_particles.dart'
    show DirectedKind, DirectedParticles;
export 'presentation/focus_marker.dart' show FocusMarker;
export 'presentation/paper_particles.dart' show PaperParticles;
export 'presentation/directed_light.dart' show DirectedLight;
export 'presentation/figure_effects.dart' show FigureEffectLayer;
export 'presentation/light_glow.dart' show LightGlow;
export 'presentation/star_lights.dart' show StarLights;
export 'presentation/magic_glow.dart' show MagicGlow;
export 'presentation/sprite_light_map.dart' show SpriteLightMap;
export 'presentation/stage_effects.dart' show StageEffects;
export 'presentation/stage_geometry.dart' show StageGeometry;
export 'presentation/stage_grade.dart'
    show LightPool, StageGrade, loadGradeShader;
export 'presentation/stage_light.dart' show Fading;
export 'presentation/stage_opening_mask.dart' show StageOpeningMask;
export 'presentation/shadow_shapes.dart'
    show LoomingShadow, PassingShadow, passingShapes, shapePath, shapeSize;
export 'presentation/contour_glow.dart' show ContourGlow;
export 'presentation/shadow_silhouette.dart' show ShadowSilhouette;
export 'presentation/stage_transition.dart'
    show StageTransition, TransitionPhase, loadTransitionShader;
export 'presentation/stage_tween.dart' show StageTween;
export 'presentation/variant_recipes.dart'
    show customLitParticles, customParticles, isLitShape;
export 'presentation/lit_particles.dart' show LitParticles;
export 'presentation/weather_atlas.dart' show WeatherAtlas, WeatherSprite;
export 'domain/weather_recipes.dart'
    show LitKind, LitRecipe, LitRecipes, ParticleLight;
export 'presentation/weather_extras.dart' show GoldenShimmer, ThunderFlash;
