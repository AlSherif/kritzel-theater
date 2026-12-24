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

/// How a scene is entered (format v5: [Cut], [Pan] or a [Change]; the curtain is gone).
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

  @override
  bool operator ==(Object other) => other is Cut && other.extras == extras;

  @override
  int get hashCode => Object.hash(Cut, extras);
}

/// A change through a cover (the lighting spike's transitions, format v5): between scenes (a
/// scene's transition), and as the story's opening (from dark) and closing (to dark).
///
/// [kind] shapes the cover, [pace] sets its length, [colour] what it fades through, [edge] how
/// soft a dissolve's, iris's or wipe's edge is. An [iris] opens from and closes into [at] (null:
/// the stage's middle); a [paperWipe] goes [toward] a direction (null: to the right). A
/// [ChangeKind.crossFade] shows the new scene through the old one and is only allowed between
/// scenes. Under reduced motion every change plays as a plain fade at the quick pace.
///
/// Stored as a `fade` transition with a `change` object, so an app of format v4 plays it as a
/// fade of [duration] (Decision 11 of plan script-format-v5). [changeExtras] are the unknown keys
/// of that `change` object (and the raw value of a kind, pace, colour or edge this version
/// doesn't know, which plays as its fallback).
final class Change extends SceneTransition {
  const Change({
    this.kind = ChangeKind.fade,
    this.pace = ChangePace.normal,
    this.colour = ChangeColour.night,
    this.edge = ChangeEdge.soft,
    this.at,
    this.toward,
    this.changeExtras = JsonExtras.empty,
    super.extras,
  });

  /// The show opens from dark with a soft paper dissolve (the lighting spike's default).
  static const opening = Change(kind: ChangeKind.paperDissolve);

  /// The show ends with a slow fade to dark and stays dark.
  static const closing = Change(pace: ChangePace.slow);

  /// Scenes change with a fade through the night colour.
  static const between = Change();

  final ChangeKind kind;
  final ChangePace pace;
  final ChangeColour colour;
  final ChangeEdge edge;

  /// Where an iris opens and closes; null = the stage's middle.
  final StagePoint? at;

  /// Where a paper wipe goes; null = to the right.
  final StageDirection? toward;

  /// Unknown keys of the stored `change` object, written back unchanged (ADR-0026).
  final JsonExtras changeExtras;

  /// The whole change, its pace's length.
  @override
  Duration get duration => pace.duration;

  @override
  bool operator ==(Object other) =>
      other is Change &&
      other.kind == kind &&
      other.pace == pace &&
      other.colour == colour &&
      other.edge == edge &&
      other.at == at &&
      other.toward == toward &&
      other.changeExtras == changeExtras &&
      other.extras == extras;

  @override
  int get hashCode =>
      Object.hash(kind, pace, colour, edge, at, toward, changeExtras, extras);
}

/// The shape of a [Change]'s cover: an even [fade]; a [crossFade] (the new scene shows through
/// the old one; between scenes only); a [paperDissolve] (the cover breaks up in paper grain); an
/// [iris] (a soft circle opens from a point); a [paperWipe] (a torn edge wipes across).
enum ChangeKind { fade, crossFade, paperDissolve, iris, paperWipe }

/// How fast a [Change] plays (the whole change).
enum ChangePace {
  quick(Duration(milliseconds: 600)),
  normal(Duration(milliseconds: 1100)),
  slow(Duration(milliseconds: 1800));

  const ChangePace(this.duration);

  final Duration duration;

  /// The pace whose length is nearest to [duration] (the migration of a v4 fade).
  static ChangePace nearest(Duration duration) {
    var best = normal;
    for (final pace in values) {
      if ((pace.duration - duration).abs() < (best.duration - duration).abs()) {
        best = pace;
      }
    }
    return best;
  }
}

/// What a [Change] fades through: [black], the stage's [night] (the drawing's darkest colour,
/// darkened; else a night blue), warm [paper], or (format v6) a bright [day] sky or the warm
/// colours of a [sunset].
enum ChangeColour { black, night, paper, day, sunset }

/// How soft the edge of a dissolve, an iris or a wipe is.
enum ChangeEdge { crisp, soft, dreamy }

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

  @override
  bool operator ==(Object other) =>
      other is Pan &&
      other.toward == toward &&
      other.duration == duration &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(Pan, toward, duration, extras);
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
