// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// The light sources by colour temperature (plan light-sources-and-shapes, T1; the lights round,
// section 4.4; the owner, 2026-12-23: "light is NOT always warm"): what a candle, a fire, a
// lamp, a cool lamp, a torch, the moon, lightning, magic, a star, a window and a bare light give
// the rig: a colour, a reach, an edge and a flicker. The values are data (`toolkit.json`'s
// `sources`, read by the part `looks`); [builtInLightSources] is the same table for a stage
// without definitions. Pure Dart.

/// How a light source's strength moves: steady ([none]), a candle's [soft] or a fire's
/// [normal] flicker, magic's slow [pulse], a star's [breathing], lightning's two [flashes].
enum SourceFlicker {
  none,
  soft,
  normal,
  pulse,
  breathing,
  flashes;

  /// The flicker named [word]; [none] for an unknown word (ADR-0026 rule 5).
  static SourceFlicker of(Object? word) =>
      values.where((f) => f.name == word).firstOrNull ?? none;
}

/// One light source as the rig plays it: its colour temperature ([kelvin]; null: by its tint,
/// magic), its colour on stage ([colour], opaque ARGB; [colours] for magic's tints), its reach
/// ([radius], a share of the stage height; [ry] for an ellipse, a torch's spot or a window's
/// patch; [radiusMax] the largest a drawn one grows to by its size), where its falloff starts
/// ([inner], 0..1), its [flicker], whether it lights a pool under it ([pool], a lamp) and its
/// [strength] (0..1; lightning's +0.85).
final class LightSourceLook {
  const LightSourceLook({
    this.kelvin,
    required this.colour,
    this.colours = const [],
    this.radius = 0.5,
    this.ry,
    this.radiusMax,
    this.inner = 0.35,
    this.flicker = SourceFlicker.none,
    this.pool = false,
    this.strength = 0.75,
  });

  final double? kelvin;
  final int colour;
  final List<int> colours;
  final double radius;
  final double? ry;
  final double? radiusMax;
  final double inner;
  final SourceFlicker flicker;
  final bool pool;
  final double strength;

  /// Its vertical radius (a share of the stage height): [ry], else [radius].
  double get radiusY => ry ?? radius;

  /// Whether it is a spot (an edge from 0.5 on: a torch, a beam): its reach stays in the dark.
  bool get spot => inner >= 0.5 && inner < 0.8;

  /// Its radius for a drawn one whose box's longer side is [boxShare] of the stage height: the
  /// table's [radius], growing with the drawing up to [radiusMax].
  double drawnRadius(double boxShare) => radiusMax == null
      ? radius
      : (boxShare * 2).clamp(radius, math.max(radius, radiusMax!));

  /// How much of its strength shows at [t] seconds on the stage clock ([seed] keeps two apart):
  /// 1 steady; a candle 12 % and a fire 25 % flicker, magic pulses (0.75..1 at 0.4 Hz), a star
  /// breathes (0.6..1 at 0.15 to 0.5 Hz), lightning's flashes are played by its effect.
  double flickerAt(double t, {int seed = 0}) {
    final s = seed * 1.37;
    double wobble(double depth, double speed) {
      final w = math.sin((t + s) * 7.3 * speed) * 0.5 +
          math.sin((t + s) * 12.9 * speed + 1.3) * 0.3 +
          math.sin((t + s) * 23.1 * speed + 2.1) * 0.2;
      return 1 - depth * (0.5 + 0.5 * w);
    }

    return switch (flicker) {
      SourceFlicker.none || SourceFlicker.flashes => 1,
      SourceFlicker.soft => wobble(0.12, 0.7),
      SourceFlicker.normal => wobble(0.25, 1),
      SourceFlicker.pulse =>
        0.875 + 0.125 * math.sin((t + s) * 2 * math.pi * 0.4),
      SourceFlicker.breathing => 0.8 +
          0.2 * math.sin((t + s) * 2 * math.pi * (0.15 + 0.35 * _unit(seed))),
    };
  }

  static double _unit(int seed) {
    final x = math.sin(seed * 12.9898 + 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  bool operator ==(Object other) =>
      other is LightSourceLook &&
      other.kelvin == kelvin &&
      other.colour == colour &&
      other.radius == radius &&
      other.ry == ry &&
      other.radiusMax == radiusMax &&
      other.inner == inner &&
      other.flicker == flicker &&
      other.pool == pool &&
      other.strength == strength &&
      _sameInts(other.colours, colours);

  @override
  int get hashCode => Object.hash(kelvin, colour, radius, ry, radiusMax, inner,
      flicker, pool, strength, Object.hashAll(colours));
}

bool _sameInts(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The source table of the plan (`toolkit.json`'s `sources` hold the same values): what a stage
/// without definitions plays.
const Map<String, LightSourceLook> builtInLightSources = {
  'light': LightSourceLook(kelvin: 4500, colour: 0xFFFFF1E4, radius: 0.5),
  'candle': LightSourceLook(
      kelvin: 1900,
      colour: 0xFFFFBB73,
      radius: 0.34,
      flicker: SourceFlicker.soft),
  'fire': LightSourceLook(
      kelvin: 2000,
      colour: 0xFFFFB262,
      radius: 0.55,
      flicker: SourceFlicker.normal),
  'lamp': LightSourceLook(
      kelvin: 2800,
      colour: 0xFFFFD0A7,
      radius: 0.6,
      radiusMax: 0.85,
      pool: true),
  'cool': LightSourceLook(kelvin: 5000, colour: 0xFFFFECDD, radius: 0.6),
  'torch': LightSourceLook(
      kelvin: 6000, colour: 0xFFFFF9F2, radius: 0.17, ry: 0.26, inner: 0.5),
  'moon': LightSourceLook(kelvin: 4100, colour: 0xFFC9D9FF, radius: 0.5),
  'lightning': LightSourceLook(
      kelvin: 20000,
      colour: 0xFFDCE6FF,
      radius: 2,
      flicker: SourceFlicker.flashes,
      strength: 0.85),
  'magic': LightSourceLook(
      colour: 0xFFB58CFF,
      colours: [0xFFB58CFF, 0xFF6FE7D2, 0xFFFF8AC8, 0xFF9BE564],
      radius: 0.2,
      radiusMax: 0.45,
      flicker: SourceFlicker.pulse),
  'star': LightSourceLook(
      kelvin: 9000,
      colour: 0xFFE6ECFF,
      radius: 0.02,
      inner: 0.2,
      flicker: SourceFlicker.breathing),
  'window': LightSourceLook(
      kelvin: 2800, colour: 0xFFFFD0A7, radius: 0.22, ry: 0.09, inner: 0.8),
};

/// The source word of a light word or a light effect's preset (`light:candle` → `candle`):
/// `other_light` and `otherLight` light as `cool`; an unknown word or none as a bare `light`.
String sourceWordOf(String? word) {
  final w = word == null
      ? null
      : word.startsWith('light:')
          ? word.substring(6).split(':').first
          : word;
  return switch (w) {
    'other_light' || 'otherLight' => 'cool',
    final String s when builtInLightSources.containsKey(s) => s,
    _ => 'light',
  };
}

/// The source [word] of [table] (a word the table lacks: the built-in one, else a bare light).
LightSourceLook lightSourceOf(
    String? word, Map<String, LightSourceLook> table) {
  final w = sourceWordOf(word);
  return table[w] ?? builtInLightSources[w] ?? builtInLightSources['light']!;
}
