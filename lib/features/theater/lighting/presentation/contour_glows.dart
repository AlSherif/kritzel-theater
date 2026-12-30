// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

import '../../effects/effects.dart'
    show ContourGlow, DetailBudget, LightRig, StageDetail, StageGeometry;
import 'lit_sprite.dart';

/// The figures' contour glows in the dark (plan light-sources-and-shapes, pitch black): above
/// the grade, where the things that give light themselves are drawn, one image draw per figure
/// whose [LitSprite.contourGlow] is set, in the rig's `dark.glowColour`. Each figure's glow is
/// baked the first time it is drawn ([ContourGlow]; a story without pitch black never bakes
/// one) and released with the figure.
class ContourGlows extends Component {
  ContourGlows({required this.figures, required this.rig});

  /// The figures on stage.
  final Map<RoleId, LitSprite> Function() figures;

  /// The rig shown now (its `dark` block: the glow's colour and width).
  final LightRig Function() rig;

  /// The detail level's budget: the bake's scale (a quarter at full, an eighth below).
  DetailBudget detail = DetailBudget.full;

  final Map<RoleId, ({PositionComponent art, double scale, ContourGlow glow})>
      _baked = {};

  /// The baked glows now, by role (tests).
  Map<RoleId, ContourGlow> get baked =>
      {for (final MapEntry(:key, :value) in _baked.entries) key: value.glow};

  @override
  void update(double dt) {
    final on = figures();
    _baked.removeWhere((role, b) {
      final gone =
          !on.containsKey(role) || !identical(on[role]!.artComponent, b.art);
      if (gone) b.glow.dispose();
      return gone;
    });
  }

  @override
  void render(ui.Canvas canvas) {
    final dark = rig().dark;
    final scale = detail.level == StageDetail.full
        ? ContourGlow.fullScale
        : ContourGlow.leanScale;
    figures().forEach((role, figure) {
      final strength = figure.contourGlow;
      if (strength == null || strength <= 0 || !figure.isMounted) return;
      var b = _baked[role];
      if (b == null || b.scale != scale) {
        b?.glow.dispose();
        b = (
          art: figure.artComponent,
          scale: scale,
          glow: ContourGlow.ofArt(figure.artComponent, figure.artSize,
              sigma: dark.glowWidth * StageGeometry.height, scale: scale),
        );
        _baked[role] = b;
      }
      // The art's corners on the stage: its turn, tilt, size and mirror (code review).
      final art = figure.artComponent, size = figure.artSize;
      final o = art.absolutePositionOf(Vector2.zero());
      final x = art.absolutePositionOf(Vector2(size.x, 0)) - o;
      final y = art.absolutePositionOf(Vector2(0, size.y)) - o;
      b.glow.draw(canvas,
          origin: ui.Offset(o.x, o.y),
          xAxis: ui.Offset(x.x, x.y),
          yAxis: ui.Offset(y.x, y.y),
          colour: dark.glowColour,
          strength: strength * figure.visibility);
    });
  }

  @override
  void onRemove() {
    for (final b in _baked.values) {
      b.glow.dispose();
    }
    _baked.clear();
    super.onRemove();
  }
}
