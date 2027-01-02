// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart' as script
    show
        FocusKind,
        ParticleShape,
        ParticleSource,
        ParticlesKind,
        WashBlend,
        WashMotion,
        WashRegion;

import '../../effects/effects.dart'
    show
        FocusHint,
        ParticleSource,
        ToolkitShape,
        WashBlend,
        WashMotion,
        WashRegion;

// The lighting steps' twins of the script's enums (review "Lighting & looks", F8; split from the
// stage's `script_twins.dart` by plan lighting-part): each an exhaustive `switch` without a
// default, so a value added on the script's side fails the theater's build, not the show.
// `lighting_steps.dart` plays the lighting steps through them;
// test/features/theater/stage/twin_enums_test.dart maps every value.

/// The built-in particles between two places of a particles step.
enum DirectedKind { magic, impact, smoke }

/// The focus look a focus step's [hint] asks for.
FocusHint focusHintOf(script.FocusKind hint) => switch (hint) {
      script.FocusKind.glow => FocusHint.glow,
      script.FocusKind.spotlight => FocusHint.spotlight,
      script.FocusKind.shimmer => FocusHint.shimmer,
      script.FocusKind.pointer => FocusHint.pointer,
    };

/// The built-in directed particles of a particles step's [kind]. Custom particles play by their
/// spec, never as directed ones: as before (where `byName` threw for `custom`), asking for them
/// is an error the stage never reaches (`LightingSteps` plays `custom` through its spec first).
DirectedKind directedKindOf(script.ParticlesKind kind) => switch (kind) {
      script.ParticlesKind.magic => DirectedKind.magic,
      script.ParticlesKind.impact => DirectedKind.impact,
      script.ParticlesKind.smoke => DirectedKind.smoke,
      script.ParticlesKind.custom => throw ArgumentError.value(
          kind, 'kind', 'custom particles play by their spec'),
    };

/// The toolkit's particle shape for a custom spec's [shape].
ToolkitShape toolkitShapeOf(script.ParticleShape shape) => switch (shape) {
      script.ParticleShape.star => ToolkitShape.star,
      script.ParticleShape.dot => ToolkitShape.dot,
      script.ParticleShape.scrap => ToolkitShape.scrap,
      script.ParticleShape.heart => ToolkitShape.heart,
      script.ParticleShape.leaf => ToolkitShape.leaf,
      script.ParticleShape.drop => ToolkitShape.drop,
      script.ParticleShape.flake => ToolkitShape.flake,
      script.ParticleShape.spark => ToolkitShape.spark,
      script.ParticleShape.sprite => ToolkitShape.sprite,
    };

/// Where the toolkit's custom particles come from for a spec's [source]: the step's `from`
/// target is a point on the stage (the step's own position), the edges are the edges.
ParticleSource particleSourceOf(script.ParticleSource source) =>
    switch (source) {
      script.ParticleSource.target => ParticleSource.point,
      script.ParticleSource.edgeTop => ParticleSource.edgeTop,
      script.ParticleSource.edgeLeft => ParticleSource.edgeLeft,
      script.ParticleSource.edgeRight => ParticleSource.edgeRight,
      script.ParticleSource.edgeBottom => ParticleSource.edgeBottom,
    };

/// Where a colour wash lies.
WashRegion washRegionOf(script.WashRegion region) => switch (region) {
      script.WashRegion.stage => WashRegion.stage,
      script.WashRegion.sky => WashRegion.sky,
      script.WashRegion.ground => WashRegion.ground,
      script.WashRegion.target => WashRegion.target,
    };

/// How a colour wash moves.
WashMotion washMotionOf(script.WashMotion motion) => switch (motion) {
      script.WashMotion.still => WashMotion.still,
      script.WashMotion.drift => WashMotion.drift,
      script.WashMotion.pulse => WashMotion.pulse,
      script.WashMotion.cycle => WashMotion.cycle,
    };

/// How a colour wash mixes with the stage.
WashBlend washBlendOf(script.WashBlend blend) => switch (blend) {
      script.WashBlend.tint => WashBlend.tint,
      script.WashBlend.glow => WashBlend.glow,
      script.WashBlend.shade => WashBlend.shade,
    };
