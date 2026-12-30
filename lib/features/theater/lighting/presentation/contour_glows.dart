// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

import '../../effects/effects.dart'
    show ContourGlow, DetailBudget, LightRig, StageDetail, StageGeometry;
import 'lit_sprite.dart';
import 'sprite_light.dart';

/// The figures' contour glows in the dark (plan light-sources-and-shapes, pitch black): above
/// the grade, where the things that give light themselves are drawn, one image draw per figure
/// whose light's [SpriteLight.contourGlow] is set, in the rig's `dark.glowColour`. Each
/// figure's light bakes its glow the first time it is drawn ([SpriteLight.contour]; a story
/// without pitch black never bakes one) and releases it with the figure (plan
/// figure-light-owned-by-lighting: this layer only draws).
class ContourGlows extends Component {
  ContourGlows({required this.figures, required this.rig});

  /// The figures on stage.
  final Map<RoleId, LitSprite> Function() figures;

  /// The rig shown now (its `dark` block: the glow's colour and width).
  final LightRig Function() rig;

  /// The detail level's budget: the bake's scale (a quarter at full, an eighth below).
  DetailBudget detail = DetailBudget.full;

  /// The baked glows now, by role (tests).
  Map<RoleId, ContourGlow> get baked => {
        for (final MapEntry(:key, :value) in figures().entries)
          if (value.light.contourBake case final glow?) key: glow,
      };

  @override
  void render(ui.Canvas canvas) {
    final dark = rig().dark;
    final scale = detail.level == StageDetail.full
        ? ContourGlow.fullScale
        : ContourGlow.leanScale;
    figures().forEach((role, figure) {
      final light = figure.light;
      final strength = light.contourGlow;
      if (strength == null || strength <= 0 || !figure.isMounted) return;
      final glow = light.contour(
          sigma: dark.glowWidth * StageGeometry.height, scale: scale);
      // The art's corners on the stage: its turn, tilt, size and mirror (code review).
      final art = figure.art.component, size = figure.art.size;
      final o = art.absolutePositionOf(Vector2.zero());
      final x = art.absolutePositionOf(Vector2(size.x, 0)) - o;
      final y = art.absolutePositionOf(Vector2(0, size.y)) - o;
      glow.draw(canvas,
          origin: ui.Offset(o.x, o.y),
          xAxis: ui.Offset(x.x, x.y),
          yAxis: ui.Offset(y.x, y.y),
          colour: dark.glowColour,
          strength: strength * light.visibility);
    });
  }
}
