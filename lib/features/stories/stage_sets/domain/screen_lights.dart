// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags, SkyKind;
import 'package:kritzel_theater/features/stories/script/script.dart';

import 'stage_set.dart';

/// A light source a stage set screen shows (plan lights-and-toolkit, Decisions 1 and 2): its
/// [light] words (`resources`' one reading, [LightTags]: what kind of light it is and how it
/// glows). Play-time only, never stored: read from the figures' descriptions (plan glow-tags)
/// each time a show needs it.
sealed class ScreenLight {
  ScreenLight({required this.light});

  final LightTags light;
}

/// A fixed silent figure with a light word placed on the screen: left out of the screen's flat
/// image and played as a layer of its own (Decision 1), so the stage can hide a sun at night.
/// [x] its centre and [y] its foot line (0..1 of the screen), [scale] × the base figure height,
/// looking to [facing], as placed.
final class PlacedScreenLight extends ScreenLight {
  PlacedScreenLight({
    required this.figure,
    required this.x,
    required this.y,
    required this.scale,
    required this.facing,
    required super.light,
  });

  final FigureRef figure;
  final double x, y, scale;
  final Facing facing;
}

/// A light source painted on the screen's background plate (the AI scan found it on the plate's
/// drawing, `drawings`' plate lights): its box as 0..1 of the screen (the plate is contained and
/// centred in the flat image). It stays in the flat image; the stage lights it.
final class PlateScreenLight extends ScreenLight {
  PlateScreenLight({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required super.light,
  });

  final double left, top, right, bottom;
}

/// A drawn cloud a stage set screen shows (plan drawn-clouds): play-time only, never stored,
/// read from the figures' kind words and the plate's scan record (`resources`' one reading,
/// `SkyTags`) each time a show needs it.
sealed class ScreenCloud {
  const ScreenCloud();
}

/// A fixed silent figure that is a cloud, placed on the screen: left out of the screen's flat
/// image and played as a layer of its own, so the stage can darken it and let the wind move it.
/// [x] its centre and [y] its foot line (0..1 of the screen), [scale] × the base figure height,
/// looking to [facing], as placed.
final class PlacedScreenCloud extends ScreenCloud {
  const PlacedScreenCloud({
    required this.figure,
    required this.x,
    required this.y,
    required this.scale,
    required this.facing,
  });

  final FigureRef figure;
  final double x, y, scale;
  final Facing facing;
}

/// A cloud painted on the screen's background plate (the AI scan found it on the plate's
/// drawing, `drawings`' plate clouds): its box as 0..1 of the screen. It stays in the flat
/// image; the stage darkens it in place.
final class PlateScreenCloud extends ScreenCloud {
  const PlateScreenCloud({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left, top, right, bottom;
}

/// Where the stage set part reads the light words of figures and the light sources of a plate,
/// and what of them is a drawn cloud (port; implemented in `data/` over `drawings`' figure
/// catalog).
abstract interface class LightLookup {
  /// [figure]'s light words; null when it is no light (or unknown).
  Future<LightTags?> figureLight(FigureRef figure);

  /// The light sources the background plate [plate] still shows, as 0..1 of a screen it is the
  /// base of; none for an unknown plate or a drawing without a scan record.
  Future<List<PlateScreenLight>> plateLights(FigureRef plate);

  /// What sky thing [figure] is by its kind words (plan drawn-clouds); null for none (or
  /// unknown).
  Future<SkyKind?> figureSky(FigureRef figure);

  /// The drawn clouds the background plate [plate] still shows, as 0..1 of a screen it is the
  /// base of; none for an unknown plate or a drawing without a scan record.
  Future<List<PlateScreenCloud>> plateClouds(FigureRef plate);
}

/// The figures of [screen] that leave its flat image as light layers (Decision 1): the fixed
/// silent placements whose figure has a light word.
Future<Set<FigureRef>> lightFigures(
    StageScreen screen, LightLookup lookup) async {
  final found = <FigureRef>{};
  for (final f in screen.figures) {
    if (f.isLive || found.contains(f.figure)) continue;
    if (await lookup.figureLight(f.figure) != null) found.add(f.figure);
  }
  return found;
}

/// The light sources of [screen] (Decision 2): its plate's, then its light layers in screen
/// order (back to front).
Future<List<ScreenLight>> screenLights(
    StageScreen screen, LightLookup lookup) async {
  final lights = <ScreenLight>[
    if (screen.base case PlateScreenBase(:final plate))
      ...await lookup.plateLights(plate),
  ];
  for (final f in screen.figures) {
    if (f.isLive) continue;
    final light = await lookup.figureLight(f.figure);
    if (light == null) continue;
    lights.add(PlacedScreenLight(
      figure: f.figure,
      x: f.x,
      y: f.y,
      scale: f.scale,
      facing: f.facing,
      light: light,
    ));
  }
  return lights;
}

/// The figures of [screen] that leave its flat image as cloud layers (plan drawn-clouds,
/// Decision 2): the fixed silent placements whose figure's kind words name a cloud and that are
/// no light (a light layer is played as one).
Future<Set<FigureRef>> cloudFigures(
    StageScreen screen, LightLookup lookup) async {
  final found = <FigureRef>{};
  for (final f in screen.figures) {
    if (f.isLive || found.contains(f.figure)) continue;
    if (await _isCloud(f.figure, lookup)) found.add(f.figure);
  }
  return found;
}

/// The drawn clouds of [screen]: its plate's, then its cloud layers in screen order (back to
/// front).
Future<List<ScreenCloud>> screenClouds(
    StageScreen screen, LightLookup lookup) async {
  final clouds = <ScreenCloud>[
    if (screen.base case PlateScreenBase(:final plate))
      ...await lookup.plateClouds(plate),
  ];
  for (final f in screen.figures) {
    if (f.isLive || !await _isCloud(f.figure, lookup)) continue;
    clouds.add(PlacedScreenCloud(
        figure: f.figure, x: f.x, y: f.y, scale: f.scale, facing: f.facing));
  }
  return clouds;
}

Future<bool> _isCloud(FigureRef figure, LightLookup lookup) async =>
    await lookup.figureSky(figure) == SkyKind.cloud &&
    await lookup.figureLight(figure) == null;
