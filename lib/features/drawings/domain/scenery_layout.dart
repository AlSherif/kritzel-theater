// SPDX-License-Identifier: AGPL-3.0-or-later

import 'figure_orientation.dart';
import 'ids.dart';

/// Limits for the placed figures of a saved backdrop.
abstract final class LayoutLimits {
  static const maxItems = 24;
  static const minScale = 0.1;
  static const maxScale = 3.0;
}

/// How a paper backdrop's canvas is filled. Colors are ARGB ints.
sealed class LayoutFill {
  const LayoutFill();
}

/// One color.
final class SolidLayoutFill extends LayoutFill {
  const SolidLayoutFill(this.argb);

  final int argb;

  @override
  bool operator ==(Object other) =>
      other is SolidLayoutFill && other.argb == argb;

  @override
  int get hashCode => argb.hashCode;
}

/// A vertical gradient from top to bottom.
final class GradientLayoutFill extends LayoutFill {
  const GradientLayoutFill({required this.topArgb, required this.bottomArgb});

  final int topArgb;
  final int bottomArgb;

  @override
  bool operator ==(Object other) =>
      other is GradientLayoutFill &&
      other.topArgb == topArgb &&
      other.bottomArgb == bottomArgb;

  @override
  int get hashCode => Object.hash(topArgb, bottomArgb);
}

/// A figure placed in a saved backdrop, with the conventions of story_script's `BackdropItem`
/// and `StagePoint`: [x] is the figure's centre and [y] its foot line, both 0..1 of the stage.
final class LayoutItem {
  /// A new item gets a random [id]. Throws an [ArgumentError] when [x] or [y] is outside 0..1 or
  /// [scale] outside [LayoutLimits.minScale]..[LayoutLimits.maxScale].
  LayoutItem({
    BackdropItemId? id,
    required this.figure,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.facing = StageFacing.right,
  }) : id = id ?? BackdropItemId(newRandomId()) {
    if (!(x >= 0 && x <= 1) || !(y >= 0 && y <= 1)) {
      throw ArgumentError('A layout item lies on the stage (0..1): ($x, $y)');
    }
    if (!(scale >= LayoutLimits.minScale && scale <= LayoutLimits.maxScale)) {
      throw ArgumentError(
          'A layout item scale is ${LayoutLimits.minScale}..${LayoutLimits.maxScale}: $scale');
    }
  }

  /// Stable across edits ([withChanges]); a copy gets a new one ([copied]).
  final BackdropItemId id;

  final FigureId figure;
  final double x;
  final double y;
  final double scale;

  /// The look wanted on stage (the script's `Facing`); the display rule turns the sprite.
  final StageFacing facing;

  /// This item with the given fields changed, keeping its [id].
  LayoutItem withChanges(
          {double? x, double? y, double? scale, StageFacing? facing}) =>
      LayoutItem(
        id: id,
        figure: figure,
        x: x ?? this.x,
        y: y ?? this.y,
        scale: scale ?? this.scale,
        facing: facing ?? this.facing,
      );

  /// The same placement under a new id (for a copied backdrop).
  LayoutItem copied() =>
      LayoutItem(figure: figure, x: x, y: y, scale: scale, facing: facing);
}
