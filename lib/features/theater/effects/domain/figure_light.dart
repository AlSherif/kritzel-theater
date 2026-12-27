// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'light_rig.dart';

// How the rig's key lights a cut-out figure (plan lit-figures-and-shadows; the lights round,
// 2026-12-25, section 4.1): "Figures get a lit edge on that side (about 5 px at 1600×900, key
// colour, 45 %) and are 12 % brighter on the lit half, 22 % darker on the far half"; "at blue
// hour and darker, figures are 8 % brighter than the backdrop". The stage bakes one light map
// per sprite (`SpriteLightMap`) and draws it with two colour matrices from the numbers here.
// Pure Dart.

/// The key's light on one figure: its [arc] (degrees, as [KeyLight.arc]), its [colour] (opaque
/// ARGB) and how strongly it lights the figure ([strength], 0..1).
final class FigureLight {
  const FigureLight({
    required this.arc,
    required this.colour,
    required this.strength,
  });

  final double arc;
  final int colour;
  final double strength;

  /// The side the light comes from, for tests and the probe: `left`, `right` or `above`.
  String get side => figureLightSide(arc);

  @override
  bool operator ==(Object other) =>
      other is FigureLight &&
      other.arc == arc &&
      other.colour == colour &&
      other.strength == strength;

  @override
  int get hashCode => Object.hash(arc, colour, strength);

  @override
  String toString() => 'FigureLight($side, arc ${arc.toStringAsFixed(1)}, '
      '${strength.toStringAsFixed(2)})';
}

/// The numbers of the figure's light, in one place for the owner's device check.
abstract final class FigureLightTuning {
  /// The lit edge's width (stage units at 1600 × 900) and its share of the key's colour.
  static const double edgeWidth = 5;
  static const double edge = 0.45;

  /// How much brighter the lit half is, and how much darker the far half (full detail).
  static const double litHalf = 0.12;
  static const double farHalf = 0.22;

  /// The key's shining strength at which a figure is lit fully: the morning, afternoon and
  /// evening suns and the moon light fully; the high noon sun (0.16) about half.
  static const double fullAt = 0.3;

  /// Below this share a key lights no figure.
  static const double least = 0.05;

  /// How much brighter figures are than the backdrop from blue hour on, and the darkness over
  /// which that lift comes in (sunset about 0.40, blue hour about 0.52).
  static const double nightLift = 0.08;
  static const double liftFrom = 0.40;
  static const double liftTo = 0.50;
}

/// The light [rig]'s key gives a cut-out figure; null when it gives none: a weather whose key
/// casts no real shadow (clouds, rain, storm, fog, snow's soft light) or a key that doesn't
/// shine (below the horizon, a dark room).
FigureLight? figureLightOf(LightRig rig) {
  if (rig.shadows != RigShadows.real) return null;
  final strength = (rig.key.shining / FigureLightTuning.fullAt).clamp(0.0, 1.0);
  if (strength < FigureLightTuning.least) return null;
  return FigureLight(
      arc: rig.key.arc,
      colour: rig.key.colour | 0xFF000000,
      strength: strength);
}

/// The side a key at [arc] degrees comes from: `left` below 60°, `right` above 120°, `above`
/// between.
String figureLightSide(double arc) => arc < 60
    ? 'left'
    : arc > 120
        ? 'right'
        : 'above';

/// The light map's weights for a key at [arc] degrees: how much of the map's left channel
/// (lit from the left), right channel and top channel it adds (`max(cos arc, 0)`,
/// `max(−cos arc, 0)`, `sin arc`, never below 0). A mirrored sprite swaps the left and the
/// right channel: its drawn left is the stage's right.
({double left, double right, double above}) lightMapWeights(double arc,
    {bool mirrored = false}) {
  final a = arc * math.pi / 180;
  final c = math.cos(a), s = math.max(0.0, math.sin(a));
  final fromLeft = math.max(0.0, c), fromRight = math.max(0.0, -c);
  return mirrored
      ? (left: fromRight, right: fromLeft, above: s)
      : (left: fromLeft, right: fromRight, above: s);
}

/// The factor figures are drawn brighter than the backdrop at a scene's [darkness]
/// ([LightRig.darkness]): 1 by day, up to 1 + [FigureLightTuning.nightLift] from blue hour on,
/// easing in between so a change of time doesn't pop.
double nightLiftOf(double darkness) {
  final t = ((darkness - FigureLightTuning.liftFrom) /
          (FigureLightTuning.liftTo - FigureLightTuning.liftFrom))
      .clamp(0.0, 1.0);
  return 1 + FigureLightTuning.nightLift * t * t * (3 - 2 * t);
}
