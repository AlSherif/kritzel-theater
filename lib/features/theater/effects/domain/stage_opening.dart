// SPDX-License-Identifier: AGPL-3.0-or-later

// The stage opening (plan lights-quick-wins): in a scene whose backdrop is a picture, the
// picture's rectangle is the stage opening; everything beside it is black, and the stage's
// grade, lights, weather, shadows, scene changes and figures end at its edge. A scene without a
// picture (a canvas backdrop, plain paper) opens the whole stage. Pure Dart.

import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show StagePoint;

/// A rectangle in stage units (1600 × 900).
typedef OpeningRect = ({double left, double top, double right, double bottom});

/// The whole stage.
const OpeningRect wholeStage = (left: 0, top: 0, right: 1600, bottom: 900);

/// Where a role rests (Decision 4): [point] moved into [opening] when it lies on the stage
/// (0..1) but beside the picture: x into [left + i, right − i] and y into [top + h, bottom],
/// each inset only on a side where the picture ends inside the stage. i is the larger of
/// [margin] × the opening's width and [halfWidth], h is [height] (stage units: a figure's half
/// width and its height, so it stands inside with its whole size; plan lighting-part, P4; 0 =
/// the foot point only). An opening narrower than that takes its middle (x) or its bottom (y).
/// A coordinate outside 0..1 (off stage: where an entrance starts, an exit ends) is kept. With
/// [wholeStage] every point is kept.
StagePoint restInOpening(StagePoint point, OpeningRect opening,
    {double margin = 0.04, double halfWidth = 0, double height = 0}) {
  const stageWidth = 1600.0, stageHeight = 900.0;
  final inset = math.max(
      margin * (opening.right - opening.left), math.max(0.0, halfWidth));
  final left = opening.left > 0 ? opening.left + inset : 0.0;
  final right = opening.right < stageWidth ? opening.right - inset : stageWidth;
  final x = _rest(point.x, left, right, stageWidth,
      narrow: (opening.left + opening.right) / 2);
  final bottom = math.min(stageHeight, opening.bottom);
  final top = opening.top > 0 ? opening.top + math.max(0.0, height) : 0.0;
  final y = _rest(point.y, top, bottom, stageHeight, narrow: bottom);
  if (x == point.x && y == point.y) return point;
  return StagePoint(x, y, extras: point.extras);
}

/// [v] (0..1 of [size]) moved into [lo]..[hi] (units), or to [narrow] when that range is
/// empty; kept when off stage or already inside.
double _rest(double v, double lo, double hi, double size,
    {required double narrow}) {
  if (v < 0 || v > 1) return v;
  final units = v * size;
  if (hi < lo) return units == narrow ? v : narrow / size;
  if (units >= lo && units <= hi) return v;
  return math.min(hi, math.max(lo, units)) / size;
}
