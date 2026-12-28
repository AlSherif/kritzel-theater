// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../domain/seeded.dart';

/// The paper's tooth (plan media-painter, T1 and Decision 3): four tiling noise tiles, built
/// once, through which the dry media are bitten and the ground is toned. A tile is laid out in
/// screen points, not device pixels ([pointsPerTile]), so the grain is the same size at every
/// pixel ratio; it is rotated and shifted per element and never seen as a tile.
final class PaperTooth {
  PaperTooth._(this._tiles);

  final Map<String, ui.Image> _tiles;

  /// Builds the tiles: the noise off the UI thread (unless [inBackground] is false), then one
  /// decode each.
  static Future<PaperTooth> build({bool inBackground = true}) async {
    final kinds = toothKinds.keys.toList();
    final alphas =
        inBackground ? await compute(_alphas, kinds) : _alphas(kinds);
    final tiles = <String, ui.Image>{};
    for (var i = 0; i < kinds.length; i++) {
      tiles[kinds[i]] = await _image(alphas[i]);
    }
    return PaperTooth._(tiles);
  }

  static List<Uint8List> _alphas(List<String> kinds) =>
      [for (final kind in kinds) toothAlpha(kind)];

  static Future<ui.Image> _image(Uint8List alpha) {
    const n = toothTileTexels;
    final rgba = Uint8List(n * n * 4);
    for (var i = 0; i < n * n; i++) {
      rgba[i * 4 + 3] = alpha[i];
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
        rgba, n, n, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  /// A tile's side in screen points at [scale], whatever the pixel ratio.
  static double pointsPerTile(double scale) => toothTileTexels * scale;

  /// The tile [kind] (an unknown kind: `fine`) as a repeating shader in the canvas's own
  /// (screen point) coordinates: [scale] 0.5 makes a texel half a point, shifted by ([ox], [oy])
  /// and turned by [degrees].
  ui.Shader shader(
      String kind, double scale, double ox, double oy, double degrees) {
    final a = degrees * math.pi / 180,
        cs = math.cos(a) * scale,
        sn = math.sin(a) * scale;
    final m = Float64List.fromList(
        [cs, sn, 0, 0, -sn, cs, 0, 0, 0, 0, 1, 0, ox, oy, 0, 1]);
    return ui.ImageShader(
      _tiles[kind] ?? _tiles['fine']!,
      ui.TileMode.repeated,
      ui.TileMode.repeated,
      m,
      filterQuality: ui.FilterQuality.low,
    );
  }

  /// Tones [rect] like paper: a faint tooth and blotches, dark on a light ground and light on a
  /// [dark] one (the themes' grounds; painted directly, never kept as a picture).
  void paintGround(ui.Canvas canvas, ui.Rect rect, {required bool dark}) {
    final tint = dark ? const ui.Color(0xFFFFFFFF) : const ui.Color(0xFF000000);
    final a = dark ? 0.025 : 0.028;
    ui.Paint grain(ui.Shader s, double alpha) => ui.Paint()
      ..shader = s
      ..colorFilter = ui.ColorFilter.mode(tint, ui.BlendMode.srcIn)
      ..color = ui.Color.fromRGBO(0, 0, 0, alpha);
    canvas.drawRect(rect, grain(shader('tooth', 0.9, 37, 91, 23), a));
    canvas.drawRect(
        rect, grain(shader('blotch', 1.6, 91, 37, 53), dark ? a : a * 0.8));
  }

  void dispose() {
    for (final image in _tiles.values) {
      image.dispose();
    }
    _tiles.clear();
  }
}
