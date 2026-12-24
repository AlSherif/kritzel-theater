// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'effect_look.dart';

// The lighting spike's rules (plan lighting-spike, Decisions 4 and 5;
// docs/evaluations/lighting.md): the glow of each light-source kind, the strength steps, day,
// night and weather, the corner moon and sun, the night by brightness, the speaker's and the
// focus's darkening and the transitions without curtains. Pure Dart like effect_look.dart:
// prototypes for the lab, not played by the runner; format v4 maps its steps onto them.

/// What kind of light a light source gives (the scan marks it, Decision 2). [window] glows only
/// at night.
enum LightSourceKind { sun, moon, star, lamp, candle, fire, window, otherLight }

/// The few fixed strengths the writer picks from (Decision 4; the effects spike's 0.3, 0.6, 0.9).
enum LightStrength {
  soft(0.3),
  normal(0.6),
  strong(0.9);

  const LightStrength(this.value);

  final double value;
}

/// The stage's time of day: from the light playing (day: [EffectKind.day]; night:
/// [EffectKind.night] or [EffectKind.light]); [neutral] when no light plays.
enum SkyTime { day, neutral, night }

/// The weather on stage, for dimming (Decision 5): the worst weather kind playing.
enum StageWeather {
  clear(glow: 1, stage: 1),
  clouds(glow: 0.75, stage: 0.92),
  snow(glow: 0.7, stage: 0.95),
  rain(glow: 0.55, stage: 0.85),
  thunder(glow: 0.45, stage: 0.75);

  const StageWeather({required this.glow, required this.stage});

  /// Factor on every glow's strength.
  final double glow;

  /// Factor on the stage's brightness (1 = unchanged).
  final double stage;

  /// The weather of the lasting effects [playing] (the dimmest wins).
  static StageWeather of(Iterable<EffectKind> playing, {bool thunder = false}) {
    var worst = thunder ? StageWeather.thunder : StageWeather.clear;
    for (final kind in playing) {
      final w = switch (kind) {
        EffectKind.clouds => StageWeather.clouds,
        EffectKind.snow => StageWeather.snow,
        EffectKind.rain => StageWeather.rain,
        _ => StageWeather.clear,
      };
      if (w.glow < worst.glow) worst = w;
    }
    return worst;
  }
}

/// How one light source glows now: a soft disc of [colour] reaching [reach] times the source's
/// half size beyond its edge, brightest in a core of [core] of that, at [strength] (0..1).
/// [twinkleHz] pulses a star; [flickerHz] makes a flame breathe (never faster than 1 Hz).
/// [rays] draws soft crayon rays (the sun): [rayCount] of them, sagging by [droop] 0..1 (the
/// looks spike's "unbearably boring" sun).
final class GlowLook {
  const GlowLook({
    required this.kind,
    required this.colour,
    required this.reach,
    required this.core,
    required this.strength,
    this.twinkleHz = 0,
    this.flickerHz = 0,
    this.rays = false,
    this.rayCount = 12,
    this.droop = 0,
  });

  final LightSourceKind kind;
  final int colour;
  final double reach;
  final double core;
  final double strength;
  final double twinkleHz;
  final double flickerHz;
  final bool rays;
  final int rayCount;
  final double droop;
}

/// The glow of a light source of [kind] (Decision 5 and the owner's words of 2026-12-19): stars
/// tight and focussed, the moon brighter and a bit wider, the sun very wide and golden, lamps,
/// candles and fire warm; a drawn sun glows stronger by day, a drawn moon by night, all stars at
/// night; a window only at night; weather dims every glow; the mood shifts it a little.
/// [shining] (the scan's "drawn giving light") adds a little.
GlowLook glowFor(
  LightSourceKind kind, {
  LightStrength strength = LightStrength.normal,
  EffectMood mood = EffectMood.cheerful,
  SkyTime time = SkyTime.neutral,
  StageWeather weather = StageWeather.clear,
  bool shining = false,
}) {
  final (colour, reach, core, base) = switch (kind) {
    LightSourceKind.sun => (0xFFFFC23A, 1.7, 0.35, 0.8),
    LightSourceKind.moon => (0xFFFFF4D6, 1.2, 0.45, 0.85),
    LightSourceKind.star => (0xFFFFF1B0, 0.6, 0.6, 0.9),
    LightSourceKind.lamp => (0xFFFFD27A, 1.6, 0.4, 0.75),
    LightSourceKind.candle => (0xFFFFB347, 1.2, 0.45, 0.7),
    LightSourceKind.fire => (0xFFFF8A2A, 1.6, 0.4, 0.8),
    LightSourceKind.window => (0xFFFFD98A, 0.9, 0.7, 0.6),
    LightSourceKind.otherLight => (0xFFFFE9A8, 1.2, 0.45, 0.65),
  };
  // Day and night: what the owner asked for, and a gentle rule for the rest.
  final byTime = switch ((kind, time)) {
    (LightSourceKind.sun, SkyTime.day) => 1.35,
    (LightSourceKind.sun, SkyTime.night) => 0.35,
    (LightSourceKind.moon, SkyTime.night) => 1.4,
    (LightSourceKind.moon, SkyTime.day) => 0.45,
    (LightSourceKind.star, SkyTime.night) => 1.4,
    (LightSourceKind.star, SkyTime.day) => 0.35,
    (LightSourceKind.window, SkyTime.night) => 1.3,
    (LightSourceKind.window, _) => 0.0,
    (_, SkyTime.night) => 1.35,
    (_, SkyTime.day) => 0.6,
    _ => 1.0,
  };
  // Spooky-but-kind: a little cooler and smaller; exciting: a little wider.
  final moodReach = switch (mood) {
    EffectMood.calm => 0.95,
    EffectMood.cheerful => 1.0,
    EffectMood.exciting => 1.12,
    EffectMood.spookyButKind => 0.9,
  };
  final s = (base *
          (0.45 + 0.75 * strength.value) *
          byTime *
          weather.glow *
          (shining ? 1.1 : 1.0) *
          (1 - mood.darken * 0.3))
      .clamp(0.0, 1.0);
  return GlowLook(
    kind: kind,
    colour: colour,
    reach: reach * (0.7 + 0.5 * strength.value) * moodReach,
    core: core,
    strength: s,
    twinkleHz: kind == LightSourceKind.star ? 0.3 : 0,
    flickerHz: kind == LightSourceKind.candle || kind == LightSourceKind.fire
        ? 0.8
        : 0,
    rays: kind == LightSourceKind.sun,
  );
}

/// [look] under a stage darkened by [shadeDarkness] (0..1) around the speaker or a focus: a
/// light source outside that light darkens with the stage, so the speaker stays the brightest
/// place (the owner: "the whole screen should darken").
GlowLook shadedGlow(GlowLook look, double shadeDarkness) => GlowLook(
      kind: look.kind,
      colour: look.colour,
      reach: look.reach,
      core: look.core,
      strength: look.strength * (1 - shadeDarkness.clamp(0.0, 1.0)),
      twinkleHz: look.twinkleHz,
      flickerHz: look.flickerHz,
      rays: look.rays,
      rayCount: look.rayCount,
      droop: look.droop,
    );

/// What the stage adds to the sky (Decision 5, the owner's rule of 2026-12-19): a small paper
/// sun in a top corner by day and a small moon by night, each only when the drawing has none of
/// its own marked; stars at night always (a few). By day the added sun stands in the top left
/// corner, by night the moon in the top right, each in the other top corner when a drawn light
/// source sits in its own ([busyLeft], [busyRight]).
({bool sun, bool moon, int stars, bool right}) cornerSky({
  required SkyTime time,
  required Set<LightSourceKind> drawn,
  LightStrength strength = LightStrength.normal,
  bool busyLeft = false,
  bool busyRight = false,
}) {
  final sun = time == SkyTime.day && !drawn.contains(LightSourceKind.sun);
  final moon = time == SkyTime.night && !drawn.contains(LightSourceKind.moon);
  final stars = time == SkyTime.night ? (3 + 4 * strength.value).round() : 0;
  final right = sun ? busyLeft : !busyRight;
  return (sun: sun, moon: moon, stars: stars, right: right);
}

/// The night by brightness (Decision 6, the owner: "lighter colors must darken stronger than
/// darker"): the factor a colour of [luminance] (0..1) is multiplied by under a night of
/// [darkness] (0..1). [curve] 0 is today's flat multiply (every colour by 1 - darkness); at 1
/// black keeps its value and white takes the whole darkness. The shader `stage_grade.frag` does
/// the same per pixel.
double nightFactor(double luminance, double darkness, {double curve = 0.7}) {
  final l = luminance.clamp(0.0, 1.0);
  return 1 - darkness * ((1 - curve) + curve * l);
}

/// The relative luminance of an ARGB colour (Rec. 709, on the stored values).
double luminanceOf(int argb) =>
    (0.2126 * ((argb >> 16) & 0xFF) +
        0.7152 * ((argb >> 8) & 0xFF) +
        0.0722 * (argb & 0xFF)) /
    255;

/// How a speaker cue darkens the stage around the speaker (Decision 7): the stage outside a soft
/// ellipse around the speaker's figure is multiplied by 1 - [darkness]; the other figures are
/// darkened with it. [reach] grows the ellipse around the figure's box.
typedef SpeakerShade = ({double darkness, double reach, double softness});

/// The speaker cues as far as the darkening goes (the stage's `SpeakerCueStyle` lives in the
/// `stage` part, which this bottom part can't import): [spotlight], [glow], the moving cues
/// (wiggle, breathing, hop) as [motion], and the [narrator].
enum ShadeCue { spotlight, glow, motion, narrator }

/// The darkening of a speaker cue at [strength] (Decision 7): a spotlight darkens most, a glow a
/// little (so the halo shows), a moving cue not at all (the motion marks the speaker); the
/// narrator darkens the stage evenly a little (no figure to light).
SpeakerShade speakerShade(ShadeCue cue, LightStrength strength) {
  final s = strength.value;
  return switch (cue) {
    ShadeCue.spotlight => (
        darkness: 0.25 + 0.4 * s,
        reach: 1.35,
        softness: 0.45
      ),
    ShadeCue.glow => (darkness: 0.1 + 0.25 * s, reach: 1.5, softness: 0.6),
    ShadeCue.motion => (darkness: 0.0, reach: 1.4, softness: 0.5),
    ShadeCue.narrator => (darkness: 0.1 + 0.15 * s, reach: 0.0, softness: 1.0),
  };
}

/// The focus hints the writer may give a focus on a figure or a stage point (item 6): a soft
/// [glow] around it, a [spotlight] (the stage darkens around it, as for a speaker), a [shimmer]
/// (a few sparkles circling it), a [pointer] (a small paper arrow bobbing above it).
enum FocusHint { glow, spotlight, shimmer, pointer }

/// The transitions without curtains (item 10, revision 2): at the show's start and end and
/// between scenes. The writer picks one per story (start, end) and per scene (into it).
enum TransitionKind {
  /// From and to the dark colour, evenly.
  fade(start: true, between: true),

  /// The new scene shows through the old one (between scenes only; from dark at the start).
  crossFade(start: false, between: true),

  /// The dark breaks up in paper grain, like soaked paper drying.
  paperDissolve(start: true, between: true),

  /// A soft circle opens from a point (a figure or the stage's middle) and closes into it.
  iris(start: true, between: true),

  /// A soft edge wipes across, like a sheet of paper pulled away.
  paperWipe(start: true, between: true);

  const TransitionKind({required this.start, required this.between});

  /// Whether it can open and end a show (from and to the dark).
  final bool start;

  /// Whether it can join two scenes.
  final bool between;
}

/// How fast a transition plays: the owner's "softly but not too slowly".
enum TransitionPace {
  quick(0.6),
  normal(1.1),
  slow(1.8);

  const TransitionPace(this.seconds);

  final double seconds;
}

/// The colour a transition fades through: [black], the stage's [night] (the drawing's darkest
/// colour, else a night blue), or warm [paper].
enum TransitionColour { black, night, paper, day, sunset }

/// How soft a transition's edge is (dissolve, iris, wipe): a share of the stage.
enum TransitionSoftness {
  crisp(0.04),
  soft(0.15),
  dreamy(0.35);

  const TransitionSoftness(this.width);

  final double width;
}

/// One transition as the writer chose it.
typedef TransitionLook = ({
  TransitionKind kind,
  TransitionPace pace,
  TransitionColour colour,
  TransitionSoftness softness,
});

/// The recommended defaults (Decision 8): the show opens from dark with a soft paper dissolve
/// at the normal pace, ends with a fade to dark, and scenes change with a fade through dark.
const TransitionLook defaultStart = (
  kind: TransitionKind.paperDissolve,
  pace: TransitionPace.normal,
  colour: TransitionColour.night,
  softness: TransitionSoftness.soft,
);
const TransitionLook defaultEnd = (
  kind: TransitionKind.fade,
  pace: TransitionPace.slow,
  colour: TransitionColour.night,
  softness: TransitionSoftness.soft,
);
const TransitionLook defaultBetween = (
  kind: TransitionKind.fade,
  pace: TransitionPace.normal,
  colour: TransitionColour.night,
  softness: TransitionSoftness.soft,
);

/// The progress (0..1) of a transition's cover at [t] seconds: a transition between scenes
/// covers in the first half and uncovers in the second; the show's start only uncovers, its end
/// only covers. Eased (smoothstep), so it starts and lands softly. A cross-fade has no cover:
/// its value is the old scene's opacity.
double coverAt(double t, TransitionLook look, {required String phase}) {
  final d = look.pace.seconds;
  double ease(double x) {
    final c = x.clamp(0.0, 1.0);
    return c * c * (3 - 2 * c);
  }

  return switch (phase) {
    'start' => 1 - ease(t / d),
    'end' => ease(t / d),
    _ => t < d / 2 ? ease(t / (d / 2)) : 1 - ease((t - d / 2) / (d / 2)),
  };
}

/// Thunder (item 5): at most two flashes, each [flashSeconds] long and at least
/// [flashGapSeconds] apart (no strobe: well under three flashes a second), with a short shake of
/// the stage. The rumble comes later with sounds.
abstract final class ThunderRules {
  static const int flashes = 2;
  static const double flashSeconds = 0.14;
  static const double flashGapSeconds = 0.38;
  static const double shakeSeconds = 0.5;

  /// The flash's brightness (0..1) at [t] seconds into a thunder of [strength].
  static double flashAt(double t, LightStrength strength) {
    for (var i = 0; i < flashes; i++) {
      final start = i * (flashSeconds + flashGapSeconds);
      final x = (t - start) / flashSeconds;
      if (x >= 0 && x <= 1) {
        // A quick rise and a slower fall; the second flash weaker.
        final shape = x < 0.25 ? x / 0.25 : 1 - (x - 0.25) / 0.75;
        return shape * (0.35 + 0.45 * strength.value) * (i == 0 ? 1 : 0.6);
      }
    }
    return 0;
  }

  /// The stage's shake offset (stage units) at [t] seconds: a damped wobble.
  static double shakeAt(double t, LightStrength strength) {
    if (t < 0 || t > shakeSeconds) return 0;
    final damp = 1 - t / shakeSeconds;
    return math.sin(t * 2 * math.pi * 9) * 10 * strength.value * damp * damp;
  }
}
