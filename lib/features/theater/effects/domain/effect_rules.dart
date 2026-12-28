// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'effect_look.dart';

/// The lasting effects a new effect of [kind] ends (ADR-0022, plan effects-spike, Decision 5):
/// a light ends every light (one light at a time), a weather kind ends its own stream (rain,
/// snow, wind and clouds stack with each other and with a light), a sparkle is a burst and ends
/// nothing (sparkles stack).
Set<EffectKind> replacedBy(EffectKind kind) {
  if (kind.isFigure) {
    throw ArgumentError.value(kind, 'kind', 'is a figure effect');
  }
  return switch (kind) {
    _ when kind.isLight => const {
        EffectKind.night,
        EffectKind.day,
        EffectKind.light,
      },
    EffectKind.sparkle => const {},
    _ => {kind},
  };
}

/// The particles all effects on one stage may have alive at once; each effect asks before it
/// spawns one and gives it back when it is gone (plan effects-spike, Decision 6).
final class ParticleBudget {
  ParticleBudget({this.total = ParticleBudget.defaultTotal});

  /// The cap over all effects (measured: docs/evaluations/effects.md, "Cost").
  static const int defaultTotal = 300;

  /// The cap of one effect.
  static const int perEffect = 150;

  final int total;
  int _used = 0;

  /// The particles alive now.
  int get used => _used;

  /// Takes one particle; false when the budget is spent.
  bool take() {
    if (_used >= total) return false;
    _used++;
    return true;
  }

  /// Gives [count] particles back.
  void give(int count) => _used = math.max(0, _used - count);
}

/// How tall a figure may stand on the stage, as a share of the stage height (plan
/// figure-balancing; the lights round's inventory found a size step at 3.15): the writer's
/// size steps (a placement's scale, a scale step) and the effects `figure:grow` and
/// `figure:shrink` keep a figure within [min]..[max]. The script stays as written (ADR-0026);
/// the stage limits what it plays.
abstract final class FigureHeightLimits {
  static const double min = 0.10;
  static const double max = 1.00;

  /// [factor] (a figure's size, 1 = its base height) kept so a figure whose base height is
  /// [baseShare] of the stage stands within [min]..[max].
  static double sizeFactor(double factor, {required double baseShare}) =>
      factor.clamp(min / baseShare, max / baseShare);

  /// The range of a grow or shrink effect's factor on a figure at [sizeFactor] (base height
  /// [baseShare]): within [min]..[max], and never past 1 the wrong way (a grow never shrinks
  /// it, a shrink never grows it, even when it stands outside the limits already).
  static ({double low, double high}) effectRange(
      {required double sizeFactor, required double baseShare}) {
    final height = sizeFactor * baseShare;
    if (height <= 0) return (low: 1.0, high: 1.0);
    return (
      low: math.min(1.0, min / height),
      high: math.max(1.0, max / height),
    );
  }
}
