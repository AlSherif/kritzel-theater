// SPDX-License-Identifier: AGPL-3.0-or-later

// The effects prototypes of the effects spike (plan effects-spike, Decision 1;
// docs/evaluations/effects.md): theater-internal, not exported by the barrel and not played by
// the runner yet. The script format change (plan 4) maps its steps onto [EffectLook]. Pure Dart,
// like effect_palette.dart, so both can move to the theater's domain with the format change.

/// What an effect shows. The stage kinds play over the whole stage; the figure kinds move one
/// figure about its feet. [sparkle] plays on the stage or around a figure.
enum EffectKind {
  // Stage.
  sparkle,
  night,
  day,
  light,
  rain,
  wind,
  clouds,
  snow,
  // Figure.
  bow,
  stretch,
  squash,
  tilt,
  shake,
  wobble,
  hop,
  fallOver,
  grow,
  shrink,
  spin,

  /// A slow float: the figure rises a little, bobs and settles back (plan effects-round-2).
  float;

  /// Whether this kind moves a figure (false: a stage effect, or a sparkle).
  bool get isFigure => index >= EffectKind.bow.index;

  /// Whether this kind is a light: one light at a time, a new one replaces the old.
  bool get isLight => this == night || this == day || this == light;

  /// Whether a figure effect keeps its end pose until it is reset (tilt, fall over, grow,
  /// shrink); the others return to rest by themselves.
  bool get keepsPose =>
      this == tilt || this == fallOver || this == grow || this == shrink;
}

/// How a story feels: sets the speed and the easing of an effect (the list stays open for the
/// story modifiers spike).
enum EffectMood {
  calm(speed: 0.7, overshoot: 0, darken: 0),
  cheerful(speed: 1.0, overshoot: 0.08, darken: 0),
  exciting(speed: 1.4, overshoot: 0.2, darken: 0),
  spookyButKind(speed: 0.8, overshoot: 0, darken: 0.25);

  const EffectMood(
      {required this.speed, required this.overshoot, required this.darken});

  /// Factor on an effect's speed (durations divide by it).
  final double speed;

  /// How far a figure effect swings past its target before it settles (share of the motion).
  final double overshoot;

  /// How much darker colours and lights get (0..1).
  final double darken;
}

/// Where a stage effect is drawn: behind the figures (sky, clouds, the moon), over everything
/// (light tints, falling particles in front), or on one figure.
enum EffectLayer { behindFigures, overEverything, onFigure }

/// The two looks tried where the style question is open: paper cut-outs moving in steps like a
/// stop-motion puppet show ([paper]), or crayon strokes moving smoothly with a wobble
/// ([crayon]). Lights, glows and the grade look the same in both (smooth, no crayon hatching:
/// plan lights-quick-wins); the style shapes the particles, the weather and the focus marker.
enum EffectStyle { paper, crayon }

/// One effect as the stage plays it.
final class EffectLook {
  EffectLook({
    required this.kind,
    this.intensity = 0.6,
    this.palette = const [],
    this.mood = EffectMood.cheerful,
    this.style = EffectStyle.paper,
    this.duration,
    this.directionDeg,
    this.at,
    this.speed = 1,
  }) {
    if (!(intensity >= 0 && intensity <= 1)) {
      throw ArgumentError.value(intensity, 'intensity', 'must be 0..1');
    }
    if (!(speed > 0 && speed.isFinite)) {
      throw ArgumentError.value(speed, 'speed', 'must be > 0');
    }
  }

  final EffectKind kind;

  /// 0..1: particle count, size spread, tint strength, a figure effect's amplitude.
  final double intensity;

  /// Colours as ARGB, most important first; empty = the kind's fallback ([effectPalette]).
  final List<int> palette;

  final EffectMood mood;
  final EffectStyle style;

  /// How long it plays; null = the kind's own length for a one-shot (sparkle, the figure
  /// effects), until stopped for a lasting one (lights, weather).
  final Duration? duration;

  /// Direction in degrees, clockwise from "to the right" (wind and rain blow toward it; a tilt
  /// or a fall over leans toward its side: below 90 or above 270 = right); null = the kind's
  /// default.
  final double? directionDeg;

  /// A point on the stage, 0..1 (a lamp's light, a sparkle's centre); null = the kind's default.
  final ({double x, double y})? at;

  /// Extra factor on top of the mood's speed.
  final double speed;

  /// The speed the effect plays at: the mood's times [speed].
  double get pace => mood.speed * speed;

  /// Where the kind draws by default.
  EffectLayer get layer => switch (kind) {
        EffectKind.clouds => EffectLayer.behindFigures,
        _ when kind.isFigure => EffectLayer.onFigure,
        _ => EffectLayer.overEverything,
      };

  EffectLook copyWith({
    EffectKind? kind,
    double? intensity,
    List<int>? palette,
    EffectMood? mood,
    EffectStyle? style,
    Duration? duration,
  }) =>
      EffectLook(
        kind: kind ?? this.kind,
        intensity: intensity ?? this.intensity,
        palette: palette ?? this.palette,
        mood: mood ?? this.mood,
        style: style ?? this.style,
        duration: duration ?? this.duration,
        directionDeg: directionDeg,
        at: at,
        speed: speed,
      );
}
