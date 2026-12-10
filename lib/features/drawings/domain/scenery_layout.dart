// SPDX-License-Identifier: AGPL-3.0-or-later

import 'figure.dart';
import 'figure_orientation.dart';
import 'ids.dart';

/// Limits for scenery layouts.
abstract final class LayoutLimits {
  static const maxItems = 24;
  static const minScale = 0.1;
  static const maxScale = 3.0;
}

/// One composed backdrop: a fill with background elements placed on it, kept in the library and
/// reusable across stories (`stories` turns it into a `CanvasBackdrop`).
final class SceneryLayout {
  /// Normalizes [name] like a figure name ([normalizeName]). Throws an [ArgumentError] for more
  /// than [LayoutLimits.maxItems] items.
  SceneryLayout({
    required this.id,
    String? name,
    required this.fill,
    required List<LayoutItem> items,
    required this.createdAt,
  })  : name = normalizeName(name),
        items = List.unmodifiable(items) {
    if (items.length > LayoutLimits.maxItems) {
      throw ArgumentError(
          'A layout has at most ${LayoutLimits.maxItems} items, got ${items.length}');
    }
  }

  final LayoutId id;
  final String? name;
  final LayoutFill fill;

  /// Placed figures, painted in list order (back to front). Each refers to a prop or scenery
  /// figure; the library checks that when saving.
  final List<LayoutItem> items;

  final DateTime createdAt;
}

/// How a layout's canvas is filled. Colors are ARGB ints.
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

/// A figure placed in a layout, with the conventions of story_script's `BackdropItem` and
/// `StagePoint`: [x] is the figure's centre and [y] its foot line, both 0..1 of the stage.
final class LayoutItem {
  /// Throws an [ArgumentError] when [x] or [y] is outside 0..1 or [scale] outside
  /// [LayoutLimits.minScale]..[LayoutLimits.maxScale].
  LayoutItem({
    required this.figure,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.facing = StageFacing.right,
  }) {
    if (!(x >= 0 && x <= 1) || !(y >= 0 && y <= 1)) {
      throw ArgumentError('A layout item lies on the stage (0..1): ($x, $y)');
    }
    if (!(scale >= LayoutLimits.minScale && scale <= LayoutLimits.maxScale)) {
      throw ArgumentError(
          'A layout item scale is ${LayoutLimits.minScale}..${LayoutLimits.maxScale}: $scale');
    }
  }

  final FigureId figure;
  final double x;
  final double y;
  final double scale;

  /// The look wanted on stage (the script's `Facing`); the display rule turns the sprite.
  final StageFacing facing;
}
