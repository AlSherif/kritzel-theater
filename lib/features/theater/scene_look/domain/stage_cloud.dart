// SPDX-License-Identifier: AGPL-3.0-or-later

// The drawn clouds of a drawing the stage stands on and what the weather does to them (plan
// drawn-clouds). Pure Dart.

import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show DrawingRef, Facing, FigureRef;

import '../../effects/effects_model.dart' show SpriteBox;

/// A drawn cloud of a drawing the stage stands on (plan drawn-clouds).
sealed class StageCloud {
  const StageCloud();
}

/// A cloud painted on the drawing (a cloud on a background plate): its [box] as fractions of
/// the drawing's width and height. The stage darkens it in place; it doesn't move.
final class PlateCloud extends StageCloud {
  const PlateCloud(this.box);

  final SpriteBox box;
}

/// A cloud cut as a fixed figure and played as a layer over the drawing: the [figure] standing
/// with its centre at [x] and its feet at [y] (0..1 of the drawing), [scale] × the base figure
/// height, looking to [facing], as a canvas item stands. The stage darkens it and lets the wind
/// move it, re-entering at the other edge of the picture.
final class LayerCloud extends StageCloud {
  const LayerCloud(
    this.figure, {
    required this.x,
    required this.y,
    this.scale = 1,
    this.facing = Facing.right,
  });

  final FigureRef figure;
  final double x, y, scale;
  final Facing facing;
}

/// Where the stage reads the drawn clouds of a drawing it stands on (the stage's image port
/// `TheaterImages` is one, as for the lights).
abstract interface class StageCloudReader {
  /// The drawn clouds of [drawing]; empty when it has none (or is unknown).
  Future<List<StageCloud>> clouds(DrawingRef drawing);
}

/// What one part of the weather does to the drawn clouds: how far it darkens them toward
/// [cloudShade] ([dark], 0..1) and how fast it moves them ([drift], stage units per second).
typedef CloudHold = ({double dark, double drift});

/// No hold: the clouds as drawn.
const CloudHold noCloudHold = (dark: 0, drift: 0);

/// The colour a darkened cloud turns toward (the plan's storm grey).
const cloudShade = 0xFF3A4254;

/// The steps' values that no scene weather carries (plan drawn-clouds): a downpour darkens a
/// little more than the rain, a wind moves the clouds faster than any rain.
const downpourDark = 0.4;
const windDrift = 30.0;

/// From this strength on a wind is a storm's (`weather:storm` plays its wind at 0.9): it moves
/// the clouds as the stormy weather does.
const galeStrength = 0.9;

/// What a weather step's part of [renderer] (`clouds`, `rain`, `hail`, `snow`, `wind`) with the
/// variant [variant] and [strength] does to the drawn clouds, by the scene weathers' values
/// [weather] gives (`cloudy`, `rainy`, `snowy`, `stormy`): storm clouds darken as a storm, a
/// downpour by [downpourDark], a wind moves them by [windDrift] (a storm's wind as the stormy
/// weather). Another renderer holds nothing.
CloudHold cloudHoldOfStep(String renderer,
    {String? variant,
    double strength = 1,
    required CloudHold Function(String weather) weather}) {
  switch (renderer) {
    case 'clouds':
      final cloudy = weather('cloudy');
      return variant == 'clouds.storm'
          ? (dark: weather('stormy').dark, drift: cloudy.drift)
          : cloudy;
    case 'rain':
      final rainy = weather('rainy');
      return variant == 'rain.downpour'
          ? (dark: math.max(rainy.dark, downpourDark), drift: rainy.drift)
          : rainy;
    case 'hail':
      return weather('rainy');
    case 'snow':
      return weather('snowy');
    case 'wind':
      return (
        dark: 0,
        drift: strength >= galeStrength ? weather('stormy').drift : windDrift
      );
    default:
      return noCloudHold;
  }
}

/// What the weather does to the drawn clouds now: how far they darken ([dark], 0..1, toward
/// [cloudShade]), how fast they move ([drift], stage units per second, along [step]: +1 to the
/// right, -1 to the left) and whether a change shows at once ([instant]: reduced motion).
final class CloudWeather {
  const CloudWeather(
      {this.dark = 0, this.drift = 0, this.step = 1, this.instant = false});

  /// The clouds as drawn: fair weather, a scene played as drawn.
  static const still = CloudWeather();

  /// The larger darkening and the faster drift of [holds] (they don't add up), the drift along
  /// the wind's [directionDeg] (0 to the right, 180 to the left; null: left to right); none
  /// with [reduceMotion] (still, darkened at once).
  factory CloudWeather.of(Iterable<CloudHold> holds,
      {double? directionDeg, bool reduceMotion = false}) {
    var dark = 0.0, drift = 0.0;
    for (final h in holds) {
      dark = math.max(dark, h.dark);
      drift = math.max(drift, h.drift);
    }
    final step =
        directionDeg == null || math.cos(directionDeg * math.pi / 180) >= -1e-9
            ? 1
            : -1;
    return CloudWeather(
      dark: dark.clamp(0.0, 1.0),
      drift: reduceMotion ? 0 : drift,
      step: step,
      instant: reduceMotion,
    );
  }

  final double dark;
  final double drift;
  final int step;
  final bool instant;

  /// The signed speed (stage units per second).
  double get velocity => drift * step;

  @override
  bool operator ==(Object other) =>
      other is CloudWeather &&
      other.dark == dark &&
      other.drift == drift &&
      other.step == step &&
      other.instant == instant;

  @override
  int get hashCode => Object.hash(dark, drift, step, instant);

  @override
  String toString() => 'CloudWeather(dark $dark, drift $drift × $step'
      '${instant ? ', instant' : ''})';
}

/// The centre of a cloud [halfWidth] wide at [x] in a picture from 0 to [width], wrapped: one
/// that has fully left at one edge re-enters at the other.
double wrappedCentre(double x, double halfWidth, double width) {
  final span = width + 2 * halfWidth;
  if (span <= 0) return x;
  if (x - halfWidth > width) return x - span;
  if (x + halfWidth < 0) return x + span;
  return x;
}
