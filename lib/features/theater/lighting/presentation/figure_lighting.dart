// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

import '../../effects/effects.dart'
    show DetailBudget, FigureLight, LightRig, figureLightOf, nightLiftOf;
import 'lit_sprite.dart';

/// The rig's light on the figures (plan lit-figures-and-shadows): every frame each figure on
/// stage gets the key's [FigureLight] (its lit edge and halves; none in dull weather, at night
/// without a moon, for a sky body or a light figure glowing by itself), the detail it draws it
/// at, and the lift from blue hour on that keeps thin pencil figures readable at night, all
/// written to the figure's [LitSprite.light]. The light compares and redraws only what changed,
/// so the moving sun costs two matrices.
/// Figures on the plate are part of the picture: the grade lights them.
class FigureLighting extends Component {
  FigureLighting({
    required this.figures,
    required this.rig,
    required this.castsNone,
  });

  /// The roles on stage now.
  final Map<RoleId, LitSprite> Function() figures;

  /// The rig the grade shows now (eased).
  final LightRig Function() rig;

  /// Whether a role is never lit by the key (a sky body, a light figure glowing by itself).
  final bool Function(RoleId role) castsNone;

  /// The stage's detail level's budget.
  DetailBudget detail = DetailBudget.full;

  /// The key's light on a figure now (null: none).
  FigureLight? get light => _light;
  FigureLight? _light;

  @override
  void update(double dt) {
    final rig = this.rig();
    final light = _light = figureLightOf(rig);
    final lift = nightLiftOf(rig.darkness);
    figures().forEach((role, figure) {
      final none = castsNone(role);
      figure.light
        ..detail = detail.figureLight
        ..key = none ? null : light
        ..nightLift = none ? 1 : lift;
    });
  }
}
