// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../domain/screen_lights.dart';

/// [LightLookup] on `drawings`' [FigureCatalog] (plan lights-and-toolkit): a figure's light and
/// glow words and its sky kind (plan drawn-clouds) come from its description's tags (plan
/// glow-tags; the family's words as they stand), a plate's light sources and drawn clouds from
/// what that plate still shows ([FigureCatalog.lights], [FigureCatalog.clouds], per plate),
/// mapped from the drawing into a screen the way the flat image lays the plate: its box contained
/// and centred in the 16:9 screen by `drawings`' one layout rule ([containedInFlat]; plan
/// lighting-part, P1). A `FigureRef` names the drawings `FigureId` with the same string.
final class LibraryLightLookup implements LightLookup {
  const LibraryLightLookup(this._library);

  final FigureCatalog _library;

  @override
  Future<LightTags?> figureLight(FigureRef figure) async => LightTags.of(
      (await _library.figureMetadata(FigureId(figure.id)))?.description?.tags);

  @override
  Future<List<PlateScreenLight>> plateLights(FigureRef plate) async {
    final place = await _plateOf(plate);
    if (place == null) return const [];
    // The lights this plate shows: a stage set's chosen plate keeps the cut-out lights it
    // didn't paint out (review "Lights & stage" H4).
    final lights =
        await _library.lights(place.drawing, plate: FigureId(plate.id));
    return [
      for (final light in lights)
        if (place.toScreen(
                light.box.x0, light.box.y0, light.box.x1, light.box.y1)
            case (:final l, :final t, :final r, :final b)?)
          PlateScreenLight(
              left: l, top: t, right: r, bottom: b, light: light.light),
    ];
  }

  @override
  Future<SkyKind?> figureSky(FigureRef figure) async => SkyTags.of(
      (await _library.figureMetadata(FigureId(figure.id)))?.description?.tags);

  @override
  Future<List<PlateScreenCloud>> plateClouds(FigureRef plate) async {
    final place = await _plateOf(plate);
    if (place == null) return const [];
    // The clouds this plate shows: a stage set's chosen plate keeps the cut-outs it didn't
    // paint out (plan drawn-clouds).
    final clouds =
        await _library.clouds(place.drawing, plate: FigureId(plate.id));
    return [
      for (final cloud in clouds)
        if (place.toScreen(
                cloud.box.x0, cloud.box.y0, cloud.box.x1, cloud.box.y1)
            case (:final l, :final t, :final r, :final b)?)
          PlateScreenCloud(left: l, top: t, right: r, bottom: b),
    ];
  }

  /// The plate [plate]'s drawing and the mapping of a box in the drawing (0..1) into a screen
  /// the plate is the base of (contained and centred), clamped to it; null (the mapping) for a
  /// box outside the plate; null for an unknown plate or a drawing without a size.
  Future<
      ({
        DrawingId drawing,
        ({double l, double t, double r, double b})? Function(
            double x0, double y0, double x1, double y1) toScreen
      })?> _plateOf(FigureRef plate) async {
    final figure = await _library.figure(FigureId(plate.id));
    if (figure == null) return null;
    final drawing = await _library.drawing(figure.drawing);
    if (drawing == null || drawing.widthPx <= 0 || drawing.heightPx <= 0) {
      return null;
    }
    final box = figure.box;
    // The plate's box in the screen (0..1): contained and centred.
    final area = containedInFlat(box.width, box.height);
    final left = area.left, top = area.top;
    final w = area.right - area.left, h = area.bottom - area.top;
    double sx(double nx) =>
        left + (nx * drawing.widthPx - box.x) / box.width * w;
    double sy(double ny) =>
        top + (ny * drawing.heightPx - box.y) / box.height * h;
    return (
      drawing: figure.drawing,
      toScreen: (x0, y0, x1, y1) {
        final (l, t, r, bt) = (sx(x0), sy(y0), sx(x1), sy(y1));
        if (!_inside(l, t, r, bt)) return null;
        return (
          l: l.clamp(0.0, 1.0),
          t: t.clamp(0.0, 1.0),
          r: r.clamp(0.0, 1.0),
          b: bt.clamp(0.0, 1.0),
        );
      },
    );
  }

  /// Whether a box overlaps the screen (a light outside the plate's box is not on it).
  static bool _inside(double l, double t, double r, double b) =>
      r > 0 && b > 0 && l < 1 && t < 1 && r > l && b > t;
}
