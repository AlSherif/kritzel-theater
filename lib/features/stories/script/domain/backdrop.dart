// SPDX-License-Identifier: AGPL-3.0-or-later

import 'json_extras.dart';
import 'script_limits.dart';
import 'story_script.dart';
import 'timeline_step.dart';

/// The static backdrop of a scene (or the repeating tile of a travel).
sealed class Backdrop {
  const Backdrop({this.extras = JsonExtras.empty});

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// Empty paper: a canvas with the paper fill and no items.
  static final paper = CanvasBackdrop();
}

/// A whole scanned drawing filling the stage.
final class ImageBackdrop extends Backdrop {
  const ImageBackdrop(this.drawing, {super.extras});

  final DrawingRef drawing;

  /// Value equality (review D5), as for every backdrop.
  @override
  bool operator ==(Object other) =>
      other is ImageBackdrop &&
      other.drawing == drawing &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(ImageBackdrop, drawing, extras);
}

/// A screen of a stage set, by reference (ADR-0022). `stories` resolves it before validating and
/// playing (into an [ImageBackdrop] of the screen's current flat image, or paper when the screen
/// is gone); a screen that reaches the theater unresolved plays paper.
final class ScreenBackdrop extends Backdrop {
  const ScreenBackdrop(this.screen, {super.extras});

  final ScreenRef screen;

  @override
  bool operator ==(Object other) =>
      other is ScreenBackdrop &&
      other.screen == screen &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(ScreenBackdrop, screen, extras);
}

/// A canvas: a fill, optionally composed of placed figures. No items = empty canvas.
final class CanvasBackdrop extends Backdrop {
  CanvasBackdrop(
      {this.fill = Fill.paper,
      List<BackdropItem> items = const [],
      super.extras})
      : items = List.unmodifiable(items);

  final Fill fill;

  /// Static scenery, painted in list order (back to front).
  final List<BackdropItem> items;

  @override
  bool operator ==(Object other) =>
      other is CanvasBackdrop &&
      other.fill == fill &&
      _sameList(other.items, items) &&
      other.extras == extras;

  @override
  int get hashCode =>
      Object.hash(CanvasBackdrop, fill, Object.hashAll(items), extras);
}

/// How a canvas is filled. Colors are ARGB ints (domain code can't use `dart:ui`).
sealed class Fill {
  const Fill({this.extras = JsonExtras.empty});

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  static const paper = SolidFill(0xFFFFF8E7);
}

/// One color.
final class SolidFill extends Fill {
  const SolidFill(this.argb, {super.extras});

  final int argb;

  /// Value equality (review D5), as for every fill.
  @override
  bool operator ==(Object other) =>
      other is SolidFill && other.argb == argb && other.extras == extras;

  @override
  int get hashCode => Object.hash(SolidFill, argb, extras);
}

/// A vertical gradient from top to bottom.
final class GradientFill extends Fill {
  const GradientFill(
      {required this.topArgb, required this.bottomArgb, super.extras});

  final int topArgb;
  final int bottomArgb;

  @override
  bool operator ==(Object other) =>
      other is GradientFill &&
      other.topArgb == topArgb &&
      other.bottomArgb == bottomArgb &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(GradientFill, topArgb, bottomArgb, extras);
}

/// A figure placed on a canvas as static scenery: not a cast member, never animated.
class BackdropItem {
  const BackdropItem({
    required this.figure,
    required this.at,
    this.scale = 1.0,
    this.facing = Facing.right,
    this.extras = JsonExtras.empty,
  });

  final FigureRef figure;
  final StagePoint at;

  /// Size relative to the figure's base size.
  final double scale;

  final Facing facing;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  /// Value equality, so two canvases with the same scenery compare equal (review D5).
  @override
  bool operator ==(Object other) =>
      other is BackdropItem &&
      other.figure == figure &&
      other.at == at &&
      other.scale == scale &&
      other.facing == facing &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(figure, at, scale, facing, extras);
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// How a scene is entered.
sealed class SceneTransition {
  const SceneTransition({this.extras = JsonExtras.empty});

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;

  Duration get duration;
}

/// Switches the view at once.
final class Cut extends SceneTransition {
  const Cut({super.extras});

  @override
  Duration get duration => Duration.zero;
}

/// Fades through the paper color.
final class Fade extends SceneTransition {
  const Fade({this.duration = TimingDefaults.fade, super.extras});

  @override
  final Duration duration;
}

/// The stage curtain closes and opens.
final class Curtain extends SceneTransition {
  const Curtain({this.duration = TimingDefaults.curtain, super.extras});

  @override
  final Duration duration;
}

/// The camera moves [toward] the given direction: the old view slides out, the new view slides
/// in (along x for left and right, along y for up and down).
///
/// Roles on stage at the end of the previous scene that are also in the new scene's `onStage`
/// stay visible and glide to their new placement; other old roles leave with the old view, other
/// new roles arrive with the new view. Not allowed on the first scene. A pan into a scene with a
/// travel pans to the travel's tile.
final class Pan extends SceneTransition {
  const Pan(
      {this.toward = StageDirection.right,
      this.duration = TimingDefaults.pan,
      super.extras});

  final StageDirection toward;

  @override
  final Duration duration;
}

/// A scrolling travel that opens a scene.
///
/// The scene opens on [tile]; the backdrop scrolls (figures appear to move [toward] the given
/// direction) through [screens] repeats of the tile and stops on the scene's own backdrop. The
/// [travellers] (roles of the scene's `onStage`) journey: they stay at their placements, walking
/// in place, while the backgrounds move; the scene's other placements arrive with its backdrop.
/// The [during] steps start with the scroll; the travel ends when both the scroll and the
/// [during] steps have ended.
class Travel {
  Travel({
    required this.tile,
    required this.screens,
    this.toward = StageDirection.right,
    Duration? duration,
    List<TimelineStep> during = const [],
    List<RoleId> travellers = const [],
    this.extras = JsonExtras.empty,
  })  : duration = duration ?? TimingDefaults.travelPerScreen * screens,
        during = List.unmodifiable(during),
        travellers = List.unmodifiable(travellers);

  final Backdrop tile;

  /// Number of tile repeats that scroll by.
  final int screens;

  final StageDirection toward;

  /// The roles that journey (each placed in the scene's `onStage`); during the travel only they
  /// are on stage.
  final List<RoleId> travellers;

  /// Duration of the scroll (default: [screens] × [TimingDefaults.travelPerScreen]).
  final Duration duration;

  /// Steps that start with the scroll.
  final List<TimelineStep> during;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;
}
