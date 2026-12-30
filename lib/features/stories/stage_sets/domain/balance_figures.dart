// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show StageFrame;

import 'stage_set.dart';
import 'stage_set_flats.dart' show PictureArea;

/// What a figure is to the balancing rule ([balanceFigures]): an [actor] decides the sizes, a
/// [prop] follows the cast, [scenery] is left as it stands.
enum BalanceKind { actor, prop, scenery }

/// A figure as the balancing rule sees it: its centre [x] and foot line [y] (0..1 of the
/// stage), its [height] as a share of the stage height, its sprite's [aspect] (width ÷ height),
/// its [kind] and whether its size class is `huge` (an actor that may stand taller).
typedef BalanceFigure = ({
  PlacedFigureId id,
  double x,
  double y,
  double height,
  double aspect,
  BalanceKind kind,
  bool huge,
});

/// The balancing rule's numbers, in one place (plan figure-balancing; the lights round's
/// report, section 6). Heights are shares of the stage height, widths of the picture's width.
abstract final class BalanceTuning {
  /// An actor's height after balancing: at least this …
  static const minHeight = 0.14;

  /// … and at most this …
  static const maxHeight = 0.46;

  /// … or this for a `huge` one.
  static const maxHugeHeight = 0.80;

  /// The cast's middle height (its median) is kept within this and [maxHeight].
  static const minMiddleHeight = 0.20;

  /// How much of the drawn size differences is kept (1: all, 0: none).
  static const keptDifference = 0.6;

  /// The tallest actor (not `huge`) is at most this many times as tall as the smallest: a
  /// balanced cast stays balanced when the rule runs again.
  static const maxSpread = 3.0;

  /// The widest row of actors (foot lines within [rowBand]) takes at most this share of the
  /// picture's width …
  static const maxRowWidth = 0.78;

  /// … and all actors' boxes together at most this share of the picture's area; otherwise all
  /// actors shrink by one factor, …
  static const maxCover = 0.32;

  /// … none under this height.
  static const minShrunkHeight = 0.12;

  /// Foot lines this close together (a share of the stage height) stand in one row.
  static const rowBand = 0.10;

  /// A prop is never shrunk under this height (one drawn smaller keeps its size).
  static const minPropHeight = 0.06;

  /// Kept free at the picture's edges (a share of the stage) …
  static const margin = 0.02;

  /// … and above a figure's head.
  static const headroom = 0.05;

  /// Neighbours in the widest row overlap by at most this share of the narrower one.
  static const maxOverlap = 0.15;

  /// A cast counts as balanced (the rule keeps its sizes) when the row and the cover are within
  /// this share of their limits …
  static const tolerance = 0.1;

  /// … and the heights within this of theirs.
  static const heightTolerance = 0.002;
}

/// The same [figures] with new x, y and heights, so the cast can be seen and fits into
/// [picture] (the picture's rectangle on the stage, 0..1; the whole stage for paper), in the
/// same order (plan figure-balancing):
/// 1. actors only decide; their middle height is the cast's median, kept within
///    [BalanceTuning.minMiddleHeight]..[BalanceTuning.maxHeight];
/// 2. an actor's new height is the middle × (drawn ÷ the drawn median)^[BalanceTuning.keptDifference],
///    within [BalanceTuning.minHeight]..[BalanceTuning.maxHeight] (`huge`:
///    [BalanceTuning.maxHugeHeight]), the tallest at most [BalanceTuning.maxSpread] times the
///    smallest;
/// 3. the widest row takes at most [BalanceTuning.maxRowWidth] of the picture's width and the
///    cast's boxes at most [BalanceTuning.maxCover] of its area, or all actors shrink, none
///    under [BalanceTuning.minShrunkHeight];
/// 4. props change by the cast's mean factor, are never enlarged and never shrunk under
///    [BalanceTuning.minPropHeight]; scenery is left as it stands;
/// 5. actors and props stand inside the picture (margin, headroom); neighbours in the widest row
///    overlap by at most [BalanceTuning.maxOverlap] of the narrower one.
///
/// A cast whose sizes already keep these limits keeps them (steps 1–4 are skipped), so the rule
/// applied twice changes nothing the second time. Without actors nothing changes.
List<BalanceFigure> balanceFigures(
    List<BalanceFigure> figures, PictureArea picture) {
  final all = [for (final f in figures) _Figure(f)];
  final cast = [
    for (final f in all)
      if (f.kind == BalanceKind.actor) f
  ];
  if (cast.isEmpty) return figures;
  final rule = _Rule(picture);
  if (!rule.balanced(cast)) rule.resize(all, cast);
  rule.place(all, cast);
  return [for (final f in all) f.result];
}

/// Step 5 of [balanceFigures] alone: [figures] at their heights, actors and props inside
/// [picture] (margin, headroom), neighbours in the widest row of actors kept apart; scenery
/// stays. For figures whose sizes were balanced elsewhere (the sample pack's stories keep the
/// writer's size steps, each role balanced once per screen).
List<BalanceFigure> placeFigures(
    List<BalanceFigure> figures, PictureArea picture) {
  final all = [for (final f in figures) _Figure(f)];
  _Rule(picture).place(all, [
    for (final f in all)
      if (f.kind == BalanceKind.actor) f
  ]);
  return [for (final f in all) f.result];
}

/// [figures] (the placed figures of one screen) balanced by [balanceFigures] inside [picture]:
/// an actor is a figure whose role is [StageRole.actor], a prop a movable one, scenery a fixed
/// one; a figure whose [aspectOf] is null (its library figure is gone) stays as it stands, and
/// [hugeOf] tells a `huge` one. Heights are [baseHeightShare] × scale; a new scale is kept
/// within the figure's range ([PlacedFigure.scaleRange]). Same order and ids.
List<PlacedFigure> balancePlacedFigures(
  List<PlacedFigure> figures,
  PictureArea picture, {
  required double? Function(PlacedFigure figure) aspectOf,
  bool Function(PlacedFigure figure)? hugeOf,
  double baseHeightShare = StageFrame.figureHeightShare,
}) {
  final asked = [
    for (final f in figures)
      (
        id: f.id,
        x: f.x,
        y: f.y,
        height: f.scale * baseHeightShare,
        aspect: aspectOf(f) ?? 1.0,
        kind: aspectOf(f) == null
            ? BalanceKind.scenery
            : switch (f.role) {
                StageRole.actor => BalanceKind.actor,
                StageRole.movable => BalanceKind.prop,
                StageRole.fixed => BalanceKind.scenery,
              },
        huge: hugeOf?.call(f) ?? false,
      ),
  ];
  final balanced = balanceFigures(asked, picture);
  return [
    for (final (i, f) in figures.indexed)
      if (identical(asked[i], balanced[i]) || asked[i] == balanced[i])
        f
      else
        f.withChanges(
          x: balanced[i].x.clamp(0.0, 1.0),
          y: balanced[i].y.clamp(0.0, 1.0),
          scale: balanced[i].height / baseHeightShare,
        ),
  ];
}

/// A figure being balanced (mutable inside the rule).
final class _Figure {
  _Figure(this.source)
      : x = source.x,
        y = source.y,
        height = source.height;

  final BalanceFigure source;
  double x;
  double y;
  double height;

  BalanceKind get kind => source.kind;

  double get maxHeight =>
      source.huge ? BalanceTuning.maxHugeHeight : BalanceTuning.maxHeight;

  /// Its width as a share of the stage width.
  double get width => height * source.aspect / StageFrame.aspectRatio;

  BalanceFigure get result =>
      x == source.x && y == source.y && height == source.height
          ? source
          : (
              id: source.id,
              x: x,
              y: y,
              height: height,
              aspect: source.aspect,
              kind: source.kind,
              huge: source.huge,
            );
}

final class _Rule {
  _Rule(PictureArea picture)
      : left = picture.left,
        top = picture.top,
        right = picture.right,
        bottom = picture.bottom;

  final double left, top, right, bottom;

  double get width => right - left;
  double get height => bottom - top;

  /// [f]'s foot line inside the picture at its current height (margin below, headroom above).
  double footOf(_Figure f) {
    final low = top + BalanceTuning.headroom + f.height;
    final high = bottom - BalanceTuning.margin;
    return low <= high ? f.y.clamp(low, high) : high;
  }

  /// The actors standing in the widest row (foot lines within [BalanceTuning.rowBand] of one
  /// actor's, inside the picture).
  List<_Figure> widestRow(List<_Figure> cast) {
    List<_Figure>? widest;
    var most = -1.0;
    for (final f in cast) {
      final foot = footOf(f);
      final row = [
        for (final g in cast)
          if ((footOf(g) - foot).abs() <= BalanceTuning.rowBand) g
      ];
      final w = row.fold(0.0, (sum, g) => sum + g.width);
      if (w > most) {
        most = w;
        widest = row;
      }
    }
    return widest!;
  }

  /// How full the widest row and the cast's area are, as shares of their limits (1: full).
  ({double row, double cover}) fill(List<_Figure> cast) {
    final row = widestRow(cast).fold(0.0, (sum, f) => sum + f.width);
    final cover = cast.fold(0.0, (sum, f) => sum + f.width * f.height);
    return (
      row: row / (BalanceTuning.maxRowWidth * width),
      cover: cover / (width * height) / BalanceTuning.maxCover,
    );
  }

  /// Whether [cast]'s sizes keep the rule's limits already: every actor within its heights (the
  /// shrunk minimum only when the row or the area is full), the spread kept, the row and the
  /// area within their limits (unless every actor is at the shrunk minimum).
  bool balanced(List<_Figure> cast) {
    const tol = BalanceTuning.tolerance, eps = BalanceTuning.heightTolerance;
    final (:row, :cover) = fill(cast);
    if ((row > 1 + tol || cover > 1 + tol) &&
        cast.any((f) => f.height > BalanceTuning.minShrunkHeight + eps)) {
      return false;
    }
    final full = row >= 1 - tol || cover >= 1 - tol;
    final low = full ? BalanceTuning.minShrunkHeight : BalanceTuning.minHeight;
    if (cast.any((f) => f.height < low - eps || f.height > f.maxHeight + eps)) {
      return false;
    }
    final usual = [
      for (final f in cast)
        if (!f.source.huge) f.height
    ];
    return usual.isEmpty ||
        usual.reduce(math.max) / usual.reduce(math.min) <=
            BalanceTuning.maxSpread * (1 + eps);
  }

  /// Steps 1 to 4: the actors' new heights, the row and the area, the props after the cast.
  void resize(List<_Figure> all, List<_Figure> cast) {
    final before = {for (final f in all) f: f.height};
    final heights = [for (final f in cast) f.height]..sort();
    final n = heights.length;
    final median = n.isOdd
        ? heights[n ~/ 2]
        : math.sqrt(heights[n ~/ 2 - 1] * heights[n ~/ 2]);
    final middle =
        median.clamp(BalanceTuning.minMiddleHeight, BalanceTuning.maxHeight);
    for (final f in cast) {
      f.height =
          (middle * math.pow(f.height / median, BalanceTuning.keptDifference))
              .clamp(BalanceTuning.minHeight, f.maxHeight);
    }
    final usual = [
      for (final f in cast)
        if (!f.source.huge) f
    ];
    if (usual.isNotEmpty) {
      final least =
          usual.map((f) => f.height).reduce(math.max) / BalanceTuning.maxSpread;
      for (final f in usual) {
        f.height = math.max(f.height, least);
      }
    }
    // The rows as they stand at these heights; shrinking keeps every foot line where it is.
    for (final f in cast) {
      f.y = footOf(f);
    }
    for (var i = 0; i < 8; i++) {
      final (:row, :cover) = fill(cast);
      final k = math.min(1.0, math.min(1 / row, 1 / math.sqrt(cover)));
      if (k >= 1 - 1e-9) break;
      for (final f in cast) {
        if (f.height > BalanceTuning.minShrunkHeight) {
          f.height = math.max(BalanceTuning.minShrunkHeight, f.height * k);
        }
      }
    }
    // Props follow the cast by its mean factor (geometric), never enlarged.
    var factor = 1.0;
    for (final f in cast) {
      factor *= f.height / before[f]!;
    }
    factor = math.min(1.0, math.pow(factor, 1 / cast.length).toDouble());
    for (final f in all) {
      if (f.kind != BalanceKind.prop) continue;
      f.height = math.max(
          math.min(f.height, BalanceTuning.minPropHeight), f.height * factor);
    }
  }

  /// Step 5: actors and props inside the picture; neighbours in the widest row kept apart.
  void place(List<_Figure> all, List<_Figure> cast) {
    for (final f in all) {
      if (f.kind == BalanceKind.scenery) continue;
      f.y = footOf(f);
      f.x = _inside(f);
    }
    if (cast.isEmpty) return;
    final row = widestRow(cast)..sort((a, b) => a.x.compareTo(b.x));
    for (var i = 0; i < 200; i++) {
      var moved = false;
      for (var j = 0; j + 1 < row.length; j++) {
        final a = row[j], b = row[j + 1];
        final need = (a.width + b.width) / 2 -
            BalanceTuning.maxOverlap * math.min(a.width, b.width);
        final gap = b.x - a.x;
        if (gap < need - 1e-4) {
          final d = (need - gap) / 2;
          a.x -= d;
          b.x += d;
          moved = true;
        }
      }
      for (final f in row) {
        f.x = _inside(f);
      }
      if (!moved) break;
    }
  }

  /// [f]'s centre inside the picture (the margins), or the picture's middle when it is wider.
  double _inside(_Figure f) {
    final half = f.width / 2;
    final low = left + BalanceTuning.margin + half;
    final high = right - BalanceTuning.margin - half;
    return low <= high ? f.x.clamp(low, high) : (left + right) / 2;
  }
}
