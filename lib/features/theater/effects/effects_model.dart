// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `effects` of `theater` (plan scene-looks): the effects' pure
/// parameter types and rules, without the components that draw them, for the domain code of the
/// other parts (the part `looks` resolves a scene's look into them, `weather`'s recipes read the
/// rig and the detail budget), trimmed to what they import (guard
/// `test/architecture/theater_entries_test.dart`). A domain file's whole
/// import closure stays free of Flutter and Flame (ADR-0023); `scripts/check_boundaries.py`
/// checks that this file exports only `domain/` files.
library;

export 'domain/audience_limits.dart' show AudienceLimits;
export 'domain/effect_look.dart' show EffectMood;
export 'domain/effect_rules.dart' show ParticleBudget;
export 'domain/effect_variants.dart'
    show
        BoltShape,
        BowLook,
        CloudLook,
        LightningLook,
        MagicGlowLook,
        SkyBodiesLook,
        StreamLook;
export 'domain/indoors.dart' show builtInIndoorWords;
export 'domain/kelvin.dart' show kelvinColour;
export 'domain/light_rig.dart'
    show
        DarkLook,
        DrawnMoonLight,
        KeyLight,
        LightRig,
        NightStrength,
        RigShadows,
        TimeLook,
        WeatherLook,
        lumaOf,
        minAmbientLuminance,
        mixLinear,
        rigOf;
export 'domain/light_rules.dart'
    show
        LightStrength,
        ShadeCue,
        SkyTime,
        StageWeather,
        ThunderRules,
        TransitionPace;
export 'domain/light_source_look.dart'
    show LightSourceLook, SourceFlicker, builtInLightSources, lightSourceOf;
export 'domain/light_sources.dart' show SkyClaim;
export 'domain/look_grade.dart' show GlowScale, LookGrade, lerpArgb;
export 'domain/look_style.dart' show LookStyle, variantFor;
export 'domain/sprite_geometry.dart' show SpriteBox, SpriteView;
export 'domain/stage_detail.dart' show DetailBudget, StageDetail;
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
