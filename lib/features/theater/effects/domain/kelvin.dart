// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// The colour of a light by its colour temperature (plan light-rig, T1; the lights round,
// 2026-12-25, section 4.2: "key colours are the black-body colour of the Kelvin value mixed 25 %
// toward white"). Pure Dart.

/// The colour (opaque ARGB) of a light of [kelvin] (1000..40000 K) on the stage: the black-body
/// colour by the common curve fit to the Planckian locus, mixed [toWhite] (0..1) toward white
/// (the eye adapts; a pure 2300 K orange would wipe out a drawing's own colours). The lights
/// round's values: 2400 K → `#FFB46D`, 5600 K → `#FFF3E9`.
int kelvinColour(double kelvin, {double toWhite = 0.25}) {
  final t = kelvin.clamp(1000.0, 40000.0) / 100;
  final r = t <= 66 ? 255.0 : 329.698727446 * math.pow(t - 60, -0.1332047592);
  final g = t <= 66
      ? 99.4708025861 * math.log(t) - 161.1195681661
      : 288.1221695283 * math.pow(t - 60, -0.0755148492);
  final b = t >= 66
      ? 255.0
      : t <= 19
          ? 0.0
          : 138.5177312231 * math.log(t - 10) - 305.0447927307;
  final w = toWhite.clamp(0.0, 1.0);
  int ch(double v) {
    final c = v.clamp(0.0, 255.0);
    return (c + (255 - c) * w).round().clamp(0, 255);
  }

  return 0xFF000000 | ch(r) << 16 | ch(g) << 8 | ch(b);
}
