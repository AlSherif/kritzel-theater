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
export 'domain/effect_variants.dart'
    show
        BoltShape,
        CloudLook,
        GlowHint,
        LightningLook,
        MagicGlowLook,
        RainbowLook,
        SkyBodiesLook,
        StreamLook;
export 'domain/light_rules.dart' show ShadeCue, TransitionPace;
export 'domain/look_grade.dart' show GlowScale, LookGrade, SkyGrade;
export 'domain/look_style.dart' show LookStyle, variantFor;
export 'domain/scene_time.dart'
    show
        NightStrength,
        SceneTime,
        TimeLight,
        TimeLightSide,
        TimeLook,
        lowSunAt,
        maxNightDarkness,
        sceneDarkness;
export 'domain/sprite_geometry.dart' show SpriteBox, SpriteView;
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
