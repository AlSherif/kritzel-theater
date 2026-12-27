// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'kelvin.dart';
import 'light_source_look.dart';

// A light effect's tint when the writer gave none, and its flicker (plan effects-round-2,
// Decision 7; ADR-0030). The rules are data (the light category's `tints` in
// `assets/theater/looks/effects.json`), evaluated here at play time: the first rule whose `when`
// matches gives the tint. Pure Dart.

/// What the tint rules read about a light effect: the colour word of its source figure's
/// `glow:` tag ([glow]; null for none), its preset (the light id's first two segments, e.g.
/// `light:candle`; null for a bare `light`), the scene's [mood], [weather] and [time] look ids
/// and its [source] (`scene`, `sky`, or the kind of a placed source: a light source's word, `role`,
/// `figure`).
typedef TintContext = ({
  String? glow,
  String? preset,
  String? mood,
  String? weather,
  String? time,
  String source,
});

/// The tint a light without one plays in by [rules] (first match wins): a colour word
/// (`warm`, `cold`, `red` …). A rule's `when` may name `glowTag: true` (the source has a glow
/// colour; the rule's tint `glow` then means that colour), `preset`, and lists of `mood`,
/// `weather`, `time` and `source` ids; each named key must match. Without a matching rule: null
/// (plan light-sources-and-shapes: no warm default; the light plays neutral, [lightColourOf]).
String? tintOf(List<Map<String, Object?>> rules, TintContext context) {
  for (final rule in rules) {
    final when = rule['when'];
    final tint = rule['tint'];
    if (tint is! String || when is! Map<String, Object?>) continue;
    if (!_matches(when, context)) continue;
    if (tint == 'glow') {
      if (context.glow case final glow?) return glow;
      continue;
    }
    return tint;
  }
  return null;
}

/// The colour a light effect plays in (plan light-sources-and-shapes, Decision 1; the light
/// category's tint order): [tint], the writer's explicit word, wins; then the source figure's
/// glow colour ([TintContext.glow]); then the writer's [kelvin]; then the Kelvin of the source
/// its preset names in [sources] (`light:candle`: 1900 K; not the sun, which is the key, nor
/// magic, which plays its tint); then the tint [rules] ([tintOf]); else a bare light's neutral
/// white (4500 K). A tint word is returned as [LightColour.tint] (the stage plays its glow
/// variant's colours), a colour as [LightColour.colour].
LightColour lightColourOf(List<Map<String, Object?>> rules, TintContext context,
    {String? tint,
    double? kelvin,
    Map<String, LightSourceLook> sources = builtInLightSources}) {
  if (tint != null) return (tint: tint, colour: null);
  if (context.glow case final glow?) return (tint: glow, colour: null);
  if (kelvin != null) {
    return (tint: null, colour: kelvinColour(kelvin, toWhite: 0.4));
  }
  final preset = context.preset;
  final word = preset == null ? null : sourceWordOf(preset);
  if (word != null &&
      word != 'light' &&
      word != 'magic' &&
      !preset!.startsWith('light:sun')) {
    final source = lightSourceOf(word, sources);
    return (tint: null, colour: source.colour);
  }
  if (tintOf(rules, context) case final ruled?) {
    return (tint: ruled, colour: null);
  }
  return (tint: null, colour: lightSourceOf('light', sources).colour);
}

/// A light's colour: a tint word ([tint], its glow variant's colours) or a colour ([colour],
/// opaque ARGB); exactly one is set.
typedef LightColour = ({String? tint, int? colour});

bool _matches(Map<String, Object?> when, TintContext c) {
  for (final MapEntry(:key, :value) in when.entries) {
    final ok = switch (key) {
      'glowTag' => (value == true) == (c.glow != null),
      'preset' => value == c.preset,
      'mood' => _in(value, c.mood),
      'weather' => _in(value, c.weather),
      'time' => _in(value, c.time),
      'source' => _in(value, c.source),
      // A condition this version doesn't know never matches (a later rule may).
      _ => false,
    };
    if (!ok) return false;
  }
  return true;
}

bool _in(Object? list, String? value) =>
    value != null && list is List && list.contains(value);

/// The glow colour variant's word a tint word plays with (`glow.<word>`): every colour word is
/// its own, `neutral` plays white.
String glowWordOfTint(String tint) => tint == 'neutral' ? 'white' : tint;

/// How a light flickers (the light effect's `flicker` setting; directed lights too).
enum LightFlicker {
  none,
  soft,
  normal,
  strong,

  /// A failing light: irregular drop-outs.
  stutter;

  /// The flicker named [word]; [none] for an unknown word or none.
  static LightFlicker of(Object? word) =>
      values.where((f) => f.name == word).firstOrNull ?? none;

  /// The light's brightness factor (0..1) at [t] seconds on the stage clock; [seed] keeps two
  /// lights from flickering alike. 1 for [none].
  double at(double t, {int seed = 0}) {
    final s = seed * 1.37;
    // A sum of incommensurable waves reads as a living flame, not a pulse.
    double wobble(double depth, double speed) {
      final w = math.sin((t + s) * 7.3 * speed) * 0.5 +
          math.sin((t + s) * 12.9 * speed + 1.3) * 0.3 +
          math.sin((t + s) * 23.1 * speed + 2.1) * 0.2;
      return 1 - depth * (0.5 + 0.5 * w);
    }

    return switch (this) {
      none => 1,
      soft => wobble(0.12, 0.7),
      normal => wobble(0.25, 1),
      strong => wobble(0.45, 1.3),
      stutter => _stutter(t + s),
    };
  }

  /// Mostly on, with short irregular drop-outs (a failing lamp): in each 0.9 s slot, a slot's
  /// hash decides whether and where it drops.
  static double _stutter(double t) {
    const slot = 0.9;
    final i = (t / slot).floor();
    final h = _hash(i);
    if (h < 0.45) return 1;
    final at = (t / slot - i) * slot;
    final start = 0.1 + 0.5 * _hash(i + 7919);
    final length = 0.06 + 0.12 * _hash(i + 104729);
    if (at < start || at > start + length) return 1;
    return h > 0.85 ? 0.05 : 0.35;
  }

  static double _hash(int i) {
    final x = math.sin(i * 12.9898 + 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }
}
