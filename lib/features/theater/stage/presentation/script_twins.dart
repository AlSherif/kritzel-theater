// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart' as script
    show
        EffectId,
        EffectIds,
        FocusKind,
        ParticleShape,
        ParticleSource,
        ParticlesKind,
        StageEffectEnd,
        StoryMood,
        StoryStyle,
        WashBlend,
        WashMotion,
        WashRegion;

import '../../effects/effects.dart'
    show
        DirectedKind,
        EffectKind,
        EffectMood,
        EffectStyle,
        FocusHint,
        ParticleSource,
        ToolkitShape,
        WashBlend,
        WashMotion,
        WashRegion;

// The theater's twins of the script's enums (review "Lighting & looks", F8): each an
// exhaustive `switch` without a default, so a value added on the script's side fails the
// theater's build, not the show. `lighting_steps.dart` plays the lighting steps through them,
// `theater_game.dart` the mood, the style and the effect kinds;
// test/features/theater/stage/twin_enums_test.dart maps every value.

/// The effects' pace and colours for the story's [mood].
EffectMood effectMoodOf(script.StoryMood mood) => switch (mood) {
      script.StoryMood.calm => EffectMood.calm,
      script.StoryMood.cheerful => EffectMood.cheerful,
      script.StoryMood.exciting => EffectMood.exciting,
      script.StoryMood.spookyButKind => EffectMood.spookyButKind,
    };

/// The effects' look for the story's [style].
EffectStyle effectStyleOf(script.StoryStyle style) => switch (style) {
      script.StoryStyle.paper => EffectStyle.paper,
      script.StoryStyle.crayon => EffectStyle.crayon,
    };

/// The story's style the effects play in ([style]'s way back).
script.StoryStyle storyStyleOf(EffectStyle style) => switch (style) {
      EffectStyle.paper => script.StoryStyle.paper,
      EffectStyle.crayon => script.StoryStyle.crayon,
    };

/// What the stage plays for a stage effect (format v6) until the theater's effect definitions
/// resolve ids (plan effects-round-2, T8): the renderers of format v5, by the id's known prefix.
enum StagePlay {
  sparkle(EffectKind.sparkle),
  night(EffectKind.night),
  day(EffectKind.day),
  light(EffectKind.light),
  rain(EffectKind.rain),
  wind(EffectKind.wind),
  clouds(EffectKind.clouds),
  snow(EffectKind.snow),

  /// Thunder and the rainbow play as scene looks (`SceneLookLayer`), not as stage effects.
  thunder(null),
  rainbow(null);

  const StagePlay(this.kind);

  /// The stage effect it draws; null for a scene look.
  final EffectKind? kind;
}

/// The plays [end] ends; null when it ends every lasting effect.
Set<StagePlay>? stagePlaysEndedBy(script.StageEffectEnd end) {
  if (end.effect == null && end.category == null) return null;
  final named = end.effect == null ? null : stagePlayOf(end.effect!);
  return {
    for (final (id, play) in _stagePlays)
      if (play == named || end.ends(id)) play,
  };
}

/// The renderer of format v5 a stage effect [id] plays; null for an id it doesn't know (the
/// stage skips it).
StagePlay? stagePlayOf(script.EffectId id) {
  for (final (prefix, play) in _stagePlays) {
    if (id.startsWith(prefix)) return play;
  }
  return null;
}

const _stagePlays = [
  (script.EffectIds.magicSparkle, StagePlay.sparkle),
  (script.EffectIds.dayToNight, StagePlay.night),
  (script.EffectIds.nightToDay, StagePlay.day),
  (script.EffectIds.light, StagePlay.light),
  (script.EffectIds.weatherRain, StagePlay.rain),
  (script.EffectIds.weatherWind, StagePlay.wind),
  (script.EffectIds.weatherClouds, StagePlay.clouds),
  (script.EffectIds.weatherSnow, StagePlay.snow),
  (script.EffectIds.weatherThunder, StagePlay.thunder),
  (script.EffectIds.weatherRainbow, StagePlay.rainbow),
];

/// The figure effect a figure effect [id] plays, by its known prefix (until T8); null for one
/// the stage doesn't know (skipped) and for `figure:rest`, which is no effect: the stage returns
/// the figure from a kept pose itself.
EffectKind? figureEffectKindOf(script.EffectId id) {
  for (final (prefix, kind) in _figureKinds) {
    if (id.startsWith(prefix)) return kind;
  }
  return null;
}

const _figureKinds = [
  (script.EffectIds.figureBow, EffectKind.bow),
  (script.EffectIds.figureStretch, EffectKind.stretch),
  (script.EffectIds.figureSquash, EffectKind.squash),
  (script.EffectIds.figureTilt, EffectKind.tilt),
  (script.EffectIds.figureShake, EffectKind.shake),
  (script.EffectIds.figureWobble, EffectKind.wobble),
  (script.EffectIds.figureHop, EffectKind.hop),
  (script.EffectIds.figureFallOver, EffectKind.fallOver),
  (script.EffectIds.figureGrow, EffectKind.grow),
  (script.EffectIds.figureShrink, EffectKind.shrink),
];

/// The stage effect a stage [play] draws. Thunder and the rainbow play as scene looks
/// (`SceneLookLayer` takes them first), so asking for them is an error the stage never reaches.
EffectKind effectKindOfStage(StagePlay play) =>
    play.kind ??
    (throw ArgumentError.value(play, 'play', 'plays as a scene look'));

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
