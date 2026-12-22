// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'stage_set.dart';

/// A light source a stage set screen shows (plan lights-and-toolkit, Decisions 1 and 2): what
/// [kind] of light it is (its first light word as stored: `sun`, `moon`, `lamp`, … or a word
/// outside the list) and its [glow] words (`optional`, a colour hint). Play-time only, never
/// stored: read from the figures' descriptions (plan glow-tags) each time a show needs it.
sealed class ScreenLight {
  ScreenLight({required this.kind, List<String> glow = const []})
      : glow = List.unmodifiable(glow);

  final String kind;
  final List<String> glow;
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
    required super.kind,
    super.glow,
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
    required super.kind,
    super.glow,
  });

  final double left, top, right, bottom;
}

/// A figure's light words: its first light word and its glow words.
typedef LightWords = ({String kind, List<String> glow});

/// Where the stage set part reads the light words of figures and the light sources of a plate
/// (port; implemented in `data/` over `drawings`' figure catalog).
abstract interface class LightLookup {
  /// [figure]'s light words; null when it is no light (or unknown).
  Future<LightWords?> figureLight(FigureRef figure);

  /// The light sources the background plate [plate] still shows, as 0..1 of a screen it is the
  /// base of; none for an unknown plate or a drawing without a scan record.
  Future<List<PlateScreenLight>> plateLights(FigureRef plate);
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
    final words = await lookup.figureLight(f.figure);
    if (words == null) continue;
    lights.add(PlacedScreenLight(
      figure: f.figure,
      x: f.x,
      y: f.y,
      scale: f.scale,
      facing: f.facing,
      kind: words.kind,
      glow: words.glow,
    ));
  }
  return lights;
}
