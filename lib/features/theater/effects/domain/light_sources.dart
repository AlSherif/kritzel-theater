// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'effect_variants.dart';
import 'light_rules.dart';
import 'look_grade.dart';
import 'light_rig.dart';
import 'look_style.dart';
import 'stage_look.dart';

// The rules of the drawn light sources on the stage (plan lights-and-toolkit, Decisions 4–6):
// what kind of light a light word is, which sky bodies show at which time of day, and how a
// light source glows under a scene's look. Pure Dart; the stage's light layer applies them.

/// What a light word lights as: a light source kind, a [rainbow] (it glows along its bands) or
/// [magic] (it glows in its colour hint, or in changing colours).
enum LightWordKind { source, rainbow, magic }

/// The kind of light the light word [word] gives (`sun`, `moon`, …; `other_light` and words
/// outside the list glow as [LightSourceKind.otherLight]).
LightSourceKind lightKindOf(String word) => switch (word) {
      'sun' => LightSourceKind.sun,
      'moon' => LightSourceKind.moon,
      'star' => LightSourceKind.star,
      'lamp' => LightSourceKind.lamp,
      'candle' => LightSourceKind.candle,
      'fire' => LightSourceKind.fire,
      'window' => LightSourceKind.window,
      _ => LightSourceKind.otherLight,
    };

/// How the light word [word] lights.
LightWordKind lightWordKind(String word) => switch (word) {
      'rainbow' => LightWordKind.rainbow,
      'magic' => LightWordKind.magic,
      _ => LightWordKind.source,
    };

/// The light word of a light source kind, as stories name it in a light source target
/// (`otherLight` there, `other_light` in a figure's words).
String lightWordOf(LightSourceKind kind) => switch (kind) {
      LightSourceKind.otherLight => 'other_light',
      _ => kind.name,
    };

/// Whether a sky body of the light word [word] shows at [time] (Decision 5, the owner: "if a
/// moon and stars are found and tagged they should be removed during daytime, the same for a
/// tagged sun during nighttime"; plan light-rig: by the time's sun): a sun shows while the
/// time's sun is up ([TimeLook.sunUp]), a moon and stars except in full day
/// ([TimeLook.fullDay]): at dawn, sunrise, golden hour and sunset both show; a dark room shows
/// none; [asDrawn] (the scene keeps them as drawn) and no time ([time] null) show everything;
/// other lights always show.
///
/// Sunshine and night exclude each other (owner, 2026-12-31: "if we add sunshine to a scene we
/// should hide moon and stars and vice versa"): while a step's light [claim]s the sky
/// ([skyClaimOf]), sunshine shows the sun and hides the moon and the stars, and a night light
/// shows the moon and the stars and hides the sun, whatever the time (sunshine without the sun
/// that makes it would look odd). A room without a sky still shows none, and [asDrawn] keeps
/// everything.
bool skyBodyShown(String word, TimeLook? time,
    {bool asDrawn = false, SkyClaim? claim}) {
  if (asDrawn) return true;
  const bodies = {'sun', 'moon', 'star'};
  if (time != null && !time.hasSky) return !bodies.contains(word);
  if (claim != null && bodies.contains(word)) {
    return (word == 'sun') == (claim == SkyClaim.sunshine);
  }
  if (time == null) return true;
  return switch (word) {
    'sun' => time.sunUp,
    'moon' || 'star' => !time.fullDay,
    _ => true,
  };
}

/// What a light a step adds says about the sky: the sun shines, or it is night.
enum SkyClaim { sunshine, night }

/// The sky claim of a light by its word [light]: a light effect's id (`light:sun`,
/// `light:sun:warm`, …) or a light source's kind (`sun`). The sun claims sunshine
/// (`light:sun` and its details, a light on a drawn sun), the moon and the stars the night
/// (`light:moon`, `light:star` and their details, a light on a drawn moon or star); every
/// other light claims nothing. A change of time claims nothing: the new time itself hides
/// what it doesn't show.
SkyClaim? skyClaimOf(String light) {
  final word =
      light.startsWith('light:') ? light.substring(6).split(':').first : light;
  return switch (word) {
    'sun' => SkyClaim.sunshine,
    'moon' || 'star' => SkyClaim.night,
    _ => null,
  };
}

/// The glow factor of a light source of [kind] at [time] (on top of [glowFor]'s day and night
/// rule).
double timeGlow(TimeLook time, LightSourceKind kind) => switch (kind) {
      LightSourceKind.sun => time.sun,
      LightSourceKind.moon => time.moon,
      LightSourceKind.star => time.stars,
      _ => time.lamps,
    };

/// The day or the night of [look] for the glow rules ([glowFor]).
SkyTime skyTimeOf(StageLook look) => look.night ? SkyTime.night : SkyTime.day;

/// How a light source of [kind] glows under [look] by default (Decision 4; the looks spike's
/// lab): its kind's glow ([glowFor]) at [strength] for the time of day and the mood, scaled by
/// the scene looks' glow scale (the boring look's tiny centre-only glows), the time's factor on
/// its kind and the weather's dimming; a sun takes the sun variant's glow (K5; no rays)
/// and the weather's own factor on a sun (K15: no sun glowing through snow and storm). A
/// window glows only at night.
GlowLook stageGlow(LightSourceKind kind, StageLook look,
    {LightStrength strength = LightStrength.normal}) {
  final base = glowFor(kind,
      strength: strength, mood: look.motion, time: skyTimeOf(look));
  var glow = scaledGlow(
      base,
      look.glow.then(GlowScale(
          strength: timeGlow(look.timeLook, kind) *
              math.min(1.0, look.weatherGlow))));
  if (kind == LightSourceKind.sun) {
    final b = look.bodies.clamped();
    glow = GlowLook(
      kind: glow.kind,
      colour: glow.colour,
      reach: glow.reach,
      core: glow.core,
      strength: (glow.strength * b.glowOf(sun: true) * look.weatherSunGlow)
          .clamp(0.0, 1.0),
      twinkleHz: glow.twinkleHz,
      flickerHz: glow.flickerHz,
    );
  } else if (kind == LightSourceKind.moon) {
    final b = look.bodies.clamped();
    glow = withStrength(glow, glow.strength * b.glowOf(sun: false));
  }
  return glow;
}

/// [look] at [strength] (0..1), everything else kept.
GlowLook withStrength(GlowLook look, double strength) => GlowLook(
      kind: look.kind,
      colour: look.colour,
      reach: look.reach,
      core: look.core,
      strength: strength.clamp(0.0, 1.0),
      twinkleHz: look.twinkleHz,
      flickerHz: look.flickerHz,
    );

/// Whether a light source glowing as [look] keeps a pool of light in the night grade (the
/// looks spike's K2: a drawn sun at night lights none; stars never do).
bool keepsPool(GlowLook look, {required bool night}) =>
    look.kind != LightSourceKind.star &&
    !(night && look.kind == LightSourceKind.sun) &&
    look.strength > 0.05;

/// The colour hint ids a glow step or a light's glow words may name (the looks spike's list):
/// the glow variant `glow.<hint>` gives its colours.
const glowHints = {
  'warm',
  'golden',
  'white',
  'silver',
  'blue',
  'green',
  'pink',
  'purple',
  'red',
  'changing',
  // Plan effects-round-2 (Decision 13).
  'yellow',
  'orange',
  'colourful',
  'cold',
};

/// The glow variant id of the colour [hint] (`glow.warm` …); null for no or an unknown hint.
String? glowVariantOf(String? hint) =>
    hint != null && glowHints.contains(hint) ? 'glow.$hint' : null;

/// The light strength of a lighting step's strength name (`soft`, `normal`, `strong`); null
/// for `off`.
LightStrength? lightStrengthOf(String name) => switch (name) {
      'soft' => LightStrength.soft,
      'normal' => LightStrength.normal,
      'strong' => LightStrength.strong,
      _ => null,
    };

/// The magic glow of a rainbow light source: its bands' colours, cycling slowly (Decision 4:
/// "the rainbow glows along its bands").
const MagicGlowLook rainbowGlow = MagicGlowLook(
  colours: [
    0xFFFF7A7A,
    0xFFFFC85A,
    0xFFFFF07A,
    0xFF8BE08B,
    0xFF7FC8FF,
    0xFFB98CFF
  ],
  cycleHz: 0.15,
  strength: 0.55,
  reach: 0.35,
  pulseHz: 0.3,
);
