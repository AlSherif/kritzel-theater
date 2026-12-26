// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';

import 'stage_geometry.dart';

/// The black frame around the stage opening (plan lights-quick-wins): a stage-sized component
/// that paints `#000000` over the stage outside the union of its [openings] (stage units, set by
/// its host each frame: the pictures of the backdrop views now, moved with a pan or a travel).
/// The host mounts it on top of everything, so the grade, the lights, the weather, the shadows,
/// the figures and the scene changes all end at the picture's edge. One path, no layer and no
/// blur; with no opening, or one covering the whole stage, it paints nothing.
class StageOpeningMask extends PositionComponent {
  StageOpeningMask({super.priority})
      : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  static const ui.Rect _stage =
      ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

  List<ui.Rect> _openings = const [];
  ui.Path? _path;
  final ui.Paint _black = ui.Paint()..color = const ui.Color(0xFF000000);

  /// The openings (stage units); the black is painted outside their union.
  List<ui.Rect> get openings => _openings;
  set openings(List<ui.Rect> value) {
    if (_same(value, _openings)) return;
    _openings = List.unmodifiable(value);
    _path = _maskPath(_openings);
  }

  /// Whether it paints anything now (an opening leaves part of the stage beside it).
  bool get masks => _path != null;

  static bool _same(List<ui.Rect> a, List<ui.Rect> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// The black area: the stage less the openings (clipped to the stage); null for none.
  static ui.Path? _maskPath(List<ui.Rect> openings) {
    final inside = [
      for (final o in openings)
        if (o.intersect(_stage) case final r when r.width > 0 && r.height > 0)
          r,
    ];
    if (inside.isEmpty) return null;
    if (inside.any((r) => _covers(r, _stage))) return null;
    var overlap = false;
    for (var i = 0; i < inside.length && !overlap; i++) {
      for (var j = i + 1; j < inside.length; j++) {
        final r = inside[i].intersect(inside[j]);
        if (r.width > 0 && r.height > 0) {
          overlap = true;
          break;
        }
      }
    }
    if (!overlap) {
      // Separate rectangles: the stage with holes, by the even-odd rule.
      final path = ui.Path()
        ..fillType = ui.PathFillType.evenOdd
        ..addRect(_stage);
      for (final r in inside) {
        path.addRect(r);
      }
      return path;
    }
    final union = ui.Path();
    for (final r in inside) {
      union.addRect(r);
    }
    return ui.Path.combine(
        ui.PathOperation.difference, ui.Path()..addRect(_stage), union);
  }

  /// Whether [r] covers [stage] (to within a fraction of a unit).
  static bool _covers(ui.Rect r, ui.Rect stage) =>
      r.left <= stage.left + 0.5 &&
      r.top <= stage.top + 0.5 &&
      r.right >= stage.right - 0.5 &&
      r.bottom >= stage.bottom - 0.5;

  @override
  void render(ui.Canvas canvas) {
    final path = _path;
    if (path != null) canvas.drawPath(path, _black);
  }
}
