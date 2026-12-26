// SPDX-License-Identifier: AGPL-3.0-or-later

// The stage opening (plan lights-quick-wins): in a scene whose backdrop is a picture, the
// picture's rectangle is the stage opening; everything beside it is black, and the stage's
// grade, lights, weather, shadows, scene changes and figures end at its edge. A scene without a
// picture (a canvas backdrop, plain paper) opens the whole stage. Pure Dart.

import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/stories.dart' show StagePoint;

/// A rectangle in stage units (1600 × 900).
typedef OpeningRect = ({double left, double top, double right, double bottom});

/// The whole stage.
const OpeningRect wholeStage = (left: 0, top: 0, right: 1600, bottom: 900);

/// Where a role rests (Decision 4): [point] moved into [opening] when it lies on the stage
/// (0..1) but beside the picture: x into [left + m, right − m] with m = [margin] × the opening's
/// width (the margin only on a side where the picture ends inside the stage), y into
/// [top, bottom]. A coordinate outside 0..1 (off stage: where an entrance starts, an exit ends)
/// is kept. With [wholeStage] every point is kept.
StagePoint restInOpening(StagePoint point, OpeningRect opening,
    {double margin = 0.04}) {
  const width = 1600.0, height = 900.0;
  final m = margin * (opening.right - opening.left);
  final left = opening.left > 0 ? opening.left + m : 0.0;
  final right = opening.right < width ? opening.right - m : width;
  final x = _rest(point.x, left, right, width);
  final y = _rest(point.y, math.max(0.0, opening.top),
      math.min(height, opening.bottom), height);
  if (x == point.x && y == point.y) return point;
  return StagePoint(x, y, extras: point.extras);
}

/// [v] (0..1 of [size]) moved into [lo]..[hi] (units); kept when off stage or already inside.
double _rest(double v, double lo, double hi, double size) {
  if (v < 0 || v > 1 || hi < lo) return v;
  final units = v * size;
  if (units >= lo && units <= hi) return v;
  return math.min(hi, math.max(lo, units)) / size;
}
