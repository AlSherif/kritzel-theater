// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../domain/screen_lights.dart';

/// [LightLookup] on `drawings`' [FigureCatalog] (plan lights-and-toolkit): a figure's light and
/// glow words come from its description's tags (plan glow-tags; the family's words as they
/// stand), a plate's light sources from its drawing's plate lights ([FigureCatalog.lights]),
/// mapped from the drawing into a screen the way the flat image lays the plate: its box contained
/// and centred in the 16:9 screen. A `FigureRef` names the drawings `FigureId` with the same
/// string.
final class LibraryLightLookup implements LightLookup {
  const LibraryLightLookup(this._library);

  final FigureCatalog _library;

  /// The screen's aspect (the flat image's 2048 × 1152).
  static const double screenAspect = 16 / 9;

  @override
  Future<LightWords?> figureLight(FigureRef figure) async {
    final tags =
        (await _library.figureMetadata(FigureId(figure.id)))?.description?.tags;
    final light = tags?.words[TagCategory.light];
    if (tags == null || light == null || light.isEmpty) return null;
    return (
      kind: light.first,
      glow: tags.words[TagCategory.glow] ?? const <String>[]
    );
  }

  @override
  Future<List<PlateScreenLight>> plateLights(FigureRef plate) async {
    final figure = await _library.figure(FigureId(plate.id));
    if (figure == null) return const [];
    final drawing = await _library.drawing(figure.drawing);
    if (drawing == null || drawing.widthPx <= 0 || drawing.heightPx <= 0) {
      return const [];
    }
    final lights = await _library.lights(figure.drawing);
    if (lights.isEmpty) return const [];
    final box = figure.box;
    // The plate's box in the screen (0..1): contained and centred.
    final aspect = box.width / box.height;
    final w = math.min(1.0, aspect / screenAspect);
    final h = math.min(1.0, screenAspect / aspect);
    final left = (1 - w) / 2, top = (1 - h) / 2;
    double sx(double nx) =>
        left + (nx * drawing.widthPx - box.x) / box.width * w;
    double sy(double ny) =>
        top + (ny * drawing.heightPx - box.y) / box.height * h;
    return [
      for (final light in lights)
        if (_inside(sx(light.box.x0), sy(light.box.y0), sx(light.box.x1),
            sy(light.box.y1)))
          PlateScreenLight(
            left: sx(light.box.x0).clamp(0.0, 1.0),
            top: sy(light.box.y0).clamp(0.0, 1.0),
            right: sx(light.box.x1).clamp(0.0, 1.0),
            bottom: sy(light.box.y1).clamp(0.0, 1.0),
            kind: light.kind,
            glow: light.glow,
          ),
    ];
  }

  /// Whether a box overlaps the screen (a light outside the plate's box is not on it).
  static bool _inside(double l, double t, double r, double b) =>
      r > 0 && b > 0 && l < 1 && t < 1 && r > l && b > t;
}
