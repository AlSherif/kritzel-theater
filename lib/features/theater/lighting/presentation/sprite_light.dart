// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../effects/effects.dart'
    show ContourGlow, FigureLight, FigureLightDetail, SpriteLightMap;
import 'figure_light_glow.dart';

/// What draws a figure, as the lights read it (plan figure-light-owned-by-lighting): its art
/// component, anchored at its centre at 0,0 (it may have children: a figure in parts), the art's
/// size at size 1 (stage units) and the components drawn over it as part of the picture (the
/// mouth). Read-only for everyone but [SpriteLight]'s night lift.
final class SpriteArt {
  const SpriteArt(this.component, this.size, {this.overlays = const []});

  /// The art drawn (a sprite or a placeholder).
  final PositionComponent component;

  /// Its size at size 1 (stage units).
  final Vector2 size;

  /// What is drawn over the art as part of the picture (the mouth).
  final List<PositionComponent> overlays;

  /// Draws the art in its own box (0,0)–([size]), children included: its tree after a
  /// translation by half its size, as the bakes of the light map, the contour glow and the
  /// shadow's silhouette do.
  void paint(ui.Canvas canvas) {
    canvas
      ..save()
      ..translate(size.x / 2, size.y / 2);
    component.renderTree(canvas);
    canvas.restore();
  }
}

/// The light on one figure (plan figure-light-owned-by-lighting, review "Lights & stage" H5):
/// the key's light map (the lit edge and halves), the glow behind the art, the contour glow's
/// strength and bake, the night lift on the art's paint and how much of a sky body shows. The
/// part `lighting` writes it; the figure builds it from its art and only mounts it: [behind]
/// under the art and [over] over the art and its overlays, both in the layer that turns and
/// mirrors the art, and fades by [visibility].
final class SpriteLight {
  SpriteLight(this.art, {required double Function() mirror})
      : _mirror = mirror {
    _behind = FigureLightGlow(art);
    _over = _LightMapLayer(this);
  }

  /// The art the light falls on.
  final SpriteArt art;

  /// The figure's horizontal mirror factor now (the map's left and right swap below 0).
  final double Function() _mirror;

  late final FigureLightGlow _behind;
  late final _LightMapLayer _over;

  // --- The hook: what the figure mounts and reads ----------------------------------------

  /// The glow behind the art (a figure with a light word, a role a glow step lights).
  PositionComponent get behind => _behind;

  /// The light map over the art and its overlays.
  Component get over => _over;

  /// How much of the figure shows (0..1): a sky body fades by the time of day.
  double get visibility => _visibility;
  double _visibility = 1;

  // --- Written by `lighting` only -----------------------------------------------------------

  /// Sets how much of the figure shows, clamped to 0..1 (the stage's lights).
  set visibility(double value) => _visibility = value.clamp(0.0, 1.0);

  /// The rig's key on the figure (plan lit-figures-and-shadows): a lit edge on the key's side,
  /// a brighter and a darker half; null: none (no key, dull weather, a sky body).
  FigureLight? key;

  /// How much of [key] the figure draws at the stage's detail level (the light map's size and
  /// passes; none: no map). A change releases the map, baked again at the next lit draw.
  FigureLightDetail get detail => _detail;
  FigureLightDetail _detail = FigureLightDetail.edgeAndHalves;
  set detail(FigureLightDetail value) {
    if (value == _detail) return;
    _detail = value;
    _releaseMap();
  }

  /// How much brighter than the backdrop the figure is drawn (1 by day, up to 1.08 from blue
  /// hour on): a colour scale on the paints of the art, its overlays and their descendants, no
  /// extra draw.
  double get nightLift => _nightLift;
  double _nightLift = 1;
  set nightLift(double lift) {
    // Tiny steps are skipped, but reaching 1 always drops the filter.
    if (lift == _nightLift ||
        (lift != 1 && (lift - _nightLift).abs() < 0.001)) {
      return;
    }
    _nightLift = lift;
    final filter = lift == 1
        ? null
        : ui.ColorFilter.matrix(<double>[
            lift, 0, 0, 0, 0, //
            0, lift, 0, 0, 0, //
            0, 0, lift, 0, 0, //
            0, 0, 0, 1, 0, //
          ]);
    for (final part in [art.component, ...art.overlays]) {
      for (final painted
          in part.descendants(includeSelf: true).whereType<HasPaint>()) {
        painted.paint.colorFilter = filter;
      }
    }
  }

  /// The soft glow along the figure's contour in the dark (plan light-sources-and-shapes, pitch
  /// black): its strength (0..1; the stage's lights set it each frame), null: none.
  double? contourGlow;

  /// The glow wanted behind the art now; null fades it out.
  FigureGlow? get glow => _behind.glow;
  set glow(FigureGlow? value) => _behind.glow = value;

  /// A factor on a magic glow's strength now (a drawn rainbow's glow while a story asks for a
  /// rainbow); 1 as looked.
  double get glowBoost => _behind.boost;
  set glowBoost(double value) => _behind.boost = value;

  /// Whether the glow holds still (reduced motion): no colour cycle, no breathing.
  bool get reduceMotion => _behind.reduceMotion;
  set reduceMotion(bool value) => _behind.reduceMotion = value;

  // --- Read by the probe and tests ----------------------------------------------------------

  /// Whether a baked light map is held now.
  bool get mapped => _map != null;

  /// The glow layer (its fade level, the strength and colour drawn now).
  FigureLightGlow get glowLayer => _behind;

  /// The contour glow baked now, if any.
  ContourGlow? get contourBake => _contour?.glow;

  // --- The bakes ----------------------------------------------------------------------------

  SpriteLightMap? _map;
  ({double scale, ContourGlow glow})? _contour;

  /// The contour glow's bake at [scale] (with blur [sigma], stage units): baked from the art on
  /// first use, again when the scale changes; released with the figure.
  ContourGlow contour({required double sigma, required double scale}) {
    final held = _contour;
    if (held != null && held.scale == scale) return held.glow;
    held?.glow.dispose();
    final glow =
        ContourGlow.ofArt(art.component, art.size, sigma: sigma, scale: scale);
    _contour = (scale: scale, glow: glow);
    return glow;
  }

  void _releaseMap() {
    _map?.dispose();
    _map = null;
  }

  /// Releases every bake (the figure left the stage; baked again if it comes back).
  void _release() {
    _releaseMap();
    _contour?.glow.dispose();
    _contour = null;
  }
}

/// The figure's light map over its art (plan lit-figures-and-shadows): baked once per detail
/// level when the figure is first drawn with a key, drawn with the key's colour matrices,
/// mirrored with the figure (the map's left and right swap). Its removal releases the bakes.
class _LightMapLayer extends Component {
  _LightMapLayer(this._light);

  final SpriteLight _light;

  @override
  void render(ui.Canvas canvas) {
    final key = _light.key;
    final detail = _light._detail;
    if (key == null || detail == FigureLightDetail.none) return;
    final art = _light.art;
    final size = art.size;
    final halves = detail == FigureLightDetail.edgeAndHalves;
    final map = _light._map ??= SpriteLightMap.bake(art.component, size,
        scale: halves ? 0.5 : 0.25, halves: halves);
    map.draw(
        canvas,
        ui.Rect.fromCenter(
            center: ui.Offset.zero, width: size.x, height: size.y),
        key,
        mirrored: _light._mirror() < 0);
  }

  @override
  void onRemove() {
    _light._release();
    super.onRemove();
  }
}
