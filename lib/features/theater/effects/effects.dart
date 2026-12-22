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

export 'domain/effect_look.dart'
    show EffectKind, EffectLook, EffectMood, EffectStyle;
export 'domain/effect_palette.dart' show effectPalette, mixArgb;
export 'domain/light_rules.dart'
    show
        TransitionColour,
        TransitionKind,
        TransitionLook,
        TransitionPace,
        TransitionSoftness;
export 'presentation/figure_effects.dart' show FigureEffectLayer;
export 'presentation/stage_effects.dart' show StageEffects, loadLightShader;
export 'presentation/stage_geometry.dart' show StageGeometry;
export 'presentation/stage_transition.dart'
    show StageTransition, TransitionPhase, loadTransitionShader;
