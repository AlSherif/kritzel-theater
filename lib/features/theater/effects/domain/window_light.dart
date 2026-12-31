// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'light_rig.dart';
import 'light_rules.dart';
import 'light_sources.dart' show stageGlow;
import 'look_grade.dart';
import 'look_style.dart' show scaledGlow;
import 'stage_look.dart';
import 'star_sky.dart' show darkSky;

/// How strongly a drawn window gives light.
enum WindowShine { faint, mild, bright }

/// The window light a story asks for (`light:window`; owner, 2026-12-31: "stronger variants
/// avsilable if the writer calls for it"): how strongly the scene's drawn windows give light
/// ([shine]), whether a shaft of light shows from each window into a room ([shaft], a
/// sunbeam), and a colour of its own ([colour], ARGB; null: the window's own).
final class WindowLight {
  const WindowLight(
      {this.shine = WindowShine.mild, this.shaft = false, this.colour});

  final WindowShine shine;
  final bool shaft;
  final int? colour;

  @override
  bool operator ==(Object other) =>
      other is WindowLight &&
      other.shine == shine &&
      other.shaft == shaft &&
      other.colour == colour;

  @override
  int get hashCode => Object.hash(shine, shaft, colour);
}

/// The window light of a `light:window` step: its shine by the step's [strength] (under 0.35
/// faint, from 0.8 bright, else mild), with a [shaft] of light when its beam shows, in
/// [colour] when it names one.
WindowLight askedWindowLight(
        {double strength = 0.6, bool shaft = false, int? colour}) =>
    WindowLight(
      shine: strength < 0.35
          ? WindowShine.faint
          : strength >= 0.8
              ? WindowShine.bright
              : WindowShine.mild,
      shaft: shaft,
      colour: colour,
    );

/// How a drawn window looks now:
/// - [glow]: how strongly it glows itself, as a factor on a window's glow (0: not at all);
/// - [cold]: whether that glow is the cold light from outside (a room at night) and not the
///   warm light from inside;
/// - [spill]: how much light it casts outward around itself, as a share of what the dark
///   lacks (a house at night lights the ground under its windows);
/// - [patch]: the patch of light it lays on a room's floor, as a strength (null: the key's
///   own, as the time has it).
typedef WindowLook = ({double glow, bool cold, double spill, double? patch});

/// A window that gives no light of its own.
const WindowLook darkWindow = (glow: 0, cold: false, spill: 0, patch: null);

/// The look of a drawn window (owner, 2026-12-31: "windows can be considered a light source
/// too, by default the should have a mild glow and light shining out of them based on thr
/// time of day"), by the [time], whether the scene is a room ([indoors]) and what a story
/// [asked] for:
/// - **By itself, outdoors** (a house seen from outside): under a dark sky ([darkSky]: a
///   night, the blue hour, dusk) a mild warm glow from inside, dimmer before the night, and a
///   little light on what stands around it; by day nothing.
/// - **By itself, in a room:** by day the daylight comes in (the patch the key gives; no
///   glow); under a dark sky a faint cold glow from outside, a little stronger under a moon
///   ([moon]), which also gives the patch.
/// - **A time without a sky** (`darkRoom`, pitch black): as before, the warm glow of a window
///   the scan didn't mark as one that needn't glow ([optional]).
/// - **Asked for:** at any time of day, by its shine: faint, mild or bright, warm from a house
///   and as light coming in for a room (a glow and a patch even where the key gives none;
///   cold under a dark sky).
WindowLook windowLook(TimeLook time,
    {required bool indoors,
    bool moon = false,
    bool optional = false,
    WindowLight? asked}) {
  if (asked != null) {
    final (glow, spill, patch) = switch (asked.shine) {
      WindowShine.faint => (0.5, 0.15, 0.25),
      WindowShine.mild => (1.0, 0.35, 0.45),
      WindowShine.bright => (1.6, 0.6, 0.7),
    };
    return indoors
        ? (glow: glow * 0.7, cold: darkSky(time), spill: 0, patch: patch)
        : (glow: glow, cold: false, spill: spill, patch: null);
  }
  if (!time.hasSky) {
    return optional
        ? darkWindow
        : (glow: 1, cold: false, spill: 0, patch: null);
  }
  if (!darkSky(time)) return darkWindow;
  final night = time.isNight;
  return indoors
      ? (glow: moon ? 0.8 : 0.6, cold: true, spill: 0, patch: null)
      : (
          glow: night ? 1.0 : 0.7,
          cold: false,
          spill: night ? 0.3 : 0.2,
          patch: null
        );
}

/// The cold light of the night outside a room's window (ARGB), where no moon gives its own.
const int coldWindowColour = 0xFFCFDCFF;

/// The pale gold the daylight's shaft from a room's window leans toward (ARGB; owner,
/// 2026-12-31: "we always want to see the beam"): the daylight's own colour is near white and
/// would not show on white paper. Paler than a `sunbeam`'s golden.
const int daylightShaftColour = 0xFFFFCF6E;

/// The colour of a shaft of daylight from a room's window: the key's [daylight] colour (ARGB)
/// seven tenths of the way to [daylightShaftColour].
int daylightShaftOf(int daylight) {
  int mix(int shift) {
    final a = (daylight >> shift) & 0xFF,
        b = (daylightShaftColour >> shift) & 0xFF;
    return (a + (b - a) * 0.7).round() & 0xFF;
  }

  return 0xFF000000 | mix(16) << 16 | mix(8) << 8 | mix(0);
}

/// The glow of a drawn window that looks as [window] under [look] (null: none): a window's
/// glow as at night ([glowFor]) by the mood and the scene looks' glow scale, dimmed by the
/// weather, times the window's own factor; in [colour] (ARGB) when given, else cold from
/// outside ([coldColour], the moon's; else [coldWindowColour]) or its own warm colour. A time
/// without a sky keeps the look's glow ([stageGlow]).
GlowLook? windowGlow(StageLook look, WindowLook window,
    {int? colour, int? coldColour}) {
  if (window.glow <= 0) return null;
  final base = look.timeLook.hasSky
      ? scaledGlow(
          glowFor(LightSourceKind.window,
              mood: look.motion, time: SkyTime.night),
          look.glow.then(GlowScale(
              strength: window.glow * math.min(1.0, look.weatherGlow))))
      : scaledGlow(stageGlow(LightSourceKind.window, look),
          GlowScale(strength: window.glow));
  final c = colour ?? (window.cold ? coldColour ?? coldWindowColour : null);
  if (c == null) return base;
  return GlowLook(
    kind: base.kind,
    colour: c,
    reach: base.reach,
    core: base.core,
    strength: base.strength,
    twinkleHz: base.twinkleHz,
    flickerHz: base.flickerHz,
  );
}
