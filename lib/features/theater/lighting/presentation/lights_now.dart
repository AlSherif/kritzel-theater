// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show LightSources, SceneLook, SkyBodies;

import '../../effects/effects.dart';
import '../../looks/looks.dart' show LookCatalog;
import '../domain/sky_claims.dart';

/// What the drawn lights play by now: the scene's look, the look definitions and the sky claims,
/// with the glows that follow from them. `StageLights` writes it, each frame before anything is
/// drawn; the classes it is split into (`WindowLights`, `NightStars`) only read it.
final class LightsNow {
  LightsNow(this.grade);

  final StageGrade grade;

  StageLook look = StageLook.plain;
  SceneLook scene = SceneLook.plain;

  /// The glow colours and the light sources (until `StageLights.use`: the empty catalog's
  /// fallbacks).
  LookCatalog catalog = LookCatalog.empty();
  bool reduceMotion = false;

  /// Whether this frame begins a scene's light afresh (a new scene or view): what shows then is
  /// there at once, without fading in.
  bool snap = true;

  /// What the lights the steps added say about the sky.
  final SkyClaims claims = SkyClaims();

  /// Whether the scene's light sources are off.
  bool get lightsOff => scene.lightSources == LightSources.off;

  /// Whether the scene keeps its sky bodies as drawn.
  bool get asDrawn => scene.skyBodies == SkyBodies.asDrawn;

  /// Whether a sky body of the light word [word] shows now: by the time, the scene's
  /// `skyBodies` and the lights the steps added ([claims]).
  bool shows(String word) => skyBodyShown(word, look.timeLook,
      asDrawn: asDrawn,
      claim: claims.now(starsShow: skyBodyShown('star', look.timeLook)));

  /// How far [now] (0..1) gets toward [target] in [dt]: in 1.2 s, at once as a scene begins and
  /// under reduced motion.
  double toward(double now, double target, double dt) {
    if (snap || reduceMotion) return target;
    final step = dt / 1.2;
    return now < target
        ? math.min(target, now + step)
        : math.max(target, now - step);
  }

  /// The default glow of a light source of [kind] with the light word [word]: the look's
  /// ([stageGlow]); a sky body only an added light shows now (the time would hide it) glows as
  /// by its day or its night.
  GlowLook defaultGlow(LightSourceKind kind, String word) {
    final broughtOut = isSkyBody(word) &&
        !asDrawn &&
        shows(word) &&
        !skyBodyShown(word, look.timeLook);
    return broughtOut
        ? scaledGlow(
            glowFor(kind,
                mood: look.motion,
                time:
                    kind == LightSourceKind.sun ? SkyTime.day : SkyTime.night),
            look.glow)
        : stageGlow(kind, look);
  }

  /// [glow] in the colour of the hint [colour] (its glow variant's first colour).
  GlowLook coloured(GlowLook glow, String? colour) {
    final variant = glowVariantOf(colour);
    if (variant == null) return glow;
    final colours = catalog.glowOf(catalog.variant('glow', variant)).colours;
    if (colours.isEmpty) return glow;
    return GlowLook(
      kind: glow.kind,
      colour: colours.first,
      reach: glow.reach,
      core: glow.core,
      strength: glow.strength,
      twinkleHz: glow.twinkleHz,
      flickerHz: glow.flickerHz,
    );
  }

  /// The magic glow of the colour hint [hint] (`glow.warm` without one) at [strength].
  MagicGlowLook magicOf(String? hint, LightStrength strength) {
    final base = catalog
        .glowOf(catalog.variant('glow', glowVariantOf(hint) ?? 'glow.warm'));
    final scale = look.glow.strength;
    return MagicGlowLook(
      colours: base.colours,
      cycleHz: base.cycleHz,
      strength: (base.strength * (0.55 + 0.75 * strength.value) * scale)
          .clamp(0.0, 1.0),
      reach: base.reach * look.glow.reach.clamp(0.3, 2.0),
      pulseHz: base.pulseHz,
      sparkles: base.sparkles * look.glow.twinkle.clamp(0.0, 1.0),
    );
  }

  /// Whether the light word [word] is a sun, a moon or a star.
  static bool isSkyBody(String word) =>
      lightWordKind(word) == LightWordKind.source &&
      const {
        LightSourceKind.sun,
        LightSourceKind.moon,
        LightSourceKind.star,
      }.contains(lightKindOf(word));
}
