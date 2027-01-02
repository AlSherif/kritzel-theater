// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// How a practical light meets the dark (ADR-0036 "Amendment: a light takes its share", owner,
// 2027-01-02): each light takes a share of the dark away, so lights that overlap never add up to
// more than the whole and never bleach the drawing. `withPracticals` in
// `shaders/stage_grade.frag` does it per pixel with the same numbers (`light_share_test.dart`
// compares them); the grade without shader filters, the choice of the practicals and the light a
// place gets use this. Pure Dart.

/// The numbers of the share, as `stage_grade.frag` has them (`SHARE_…`, `DAY_TINT`).
abstract final class LightShare {
  /// How early the share in the middle nears 1 (it is 1 at strength 1).
  static const double gain = 4.0;

  /// The wide soft body's part of a point light's share; the rest is the small hot core's.
  static const double body = 0.86;

  /// How fast the core falls off.
  static const double core = 14.0;

  /// How much deeper a light's colour is where its share is small.
  static const double depth = 0.55;

  /// How much a light tints its place by day, where nothing can get brighter.
  static const double dayTint = 0.45;
}

/// The share of the dark a point light (a lamp, a candle, a fire, a pool) of [strength] takes at
/// the distance [r] (0 at the light, 1 at its radius): `(1 − r²)²`, wide and soft, with a small
/// core; nowhere flat, 0 with no slope at the radius.
double pointShare(double r, double strength) {
  final s = strength.clamp(0.0, 1.0);
  final r2 = r * r;
  if (s <= 0 || r2 >= 1) return 0;
  final q = (1 - r2) * (1 - r2);
  final core = 1 / (1 + LightShare.core * r2);
  return s *
      (1 + LightShare.gain) /
      (1 + LightShare.gain * s) *
      q *
      (core + (1 - core) * LightShare.body);
}

/// How much of its strength the light of a fire, of sparks or of stars that an effect plays keeps
/// at a stage's [darkness] (`LightRig.darkness`): all of it from dusk on, an eighth by day, where
/// it can only tint the paper.
double effectLightAt(double darkness) =>
    0.125 + 0.875 * (darkness * 2).clamp(0.0, 1.0);

/// The hue of [argb] at full brightness, squared per channel (0..1): what the shader mixes the
/// lights' colours in (its `uC`, times the strength).
({double r, double g, double b}) lightHueSquared(int argb) {
  final r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
  final most = math.max(1, math.max(r, math.max(g, b)));
  double ch(int c) => (c / most) * (c / most);
  return (r: ch(r), g: ch(g), b: ch(b));
}

/// The colour a light of [argb] gives a place it takes [share] of (0..1 per channel): its own
/// where it shines fully, deeper further out; [dark] (darkness with a source): its own all over.
({double r, double g, double b}) sharedLight(int argb, double share,
    {bool dark = false}) {
  final hue = lightHueSquared(argb);
  double ch(double squared) {
    final c = math.sqrt(squared);
    if (dark) return c;
    return c * (1 - (1 - c) * LightShare.depth * (1 - share.clamp(0.0, 1.0)));
  }

  return (r: ch(hue.r), g: ch(hue.g), b: ch(hue.b));
}
