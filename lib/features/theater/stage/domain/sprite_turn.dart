// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show Facing, StageDirection;

import 'theater_images.dart';

/// How a sprite is shown: mirrored horizontally, then rotated counter-clockwise by
/// [rotationDeg] (-180 < rotationDeg ≤ 180).
typedef SpritePose = ({bool mirrored, double rotationDeg});

/// The display rule (ADR-0012): how a sprite drawn as [orientation] is shown to look [wanted]
/// (the script's `Facing`, the look on stage).
///
/// - side: mirrored iff the drawn look (heading 180 → left) differs from [wanted];
/// - top: rotated by (wanted angle − heading), the wanted angle 0° for right and 180° for left;
/// - front, none: mirrored iff [wanted] is left;
/// - [Facing.asDrawn], any view: as drawn (not mirrored, not rotated).
///
/// `drawings` has the same rule for its previews; both are tested against one case table.
SpritePose spritePose(SpriteOrientation orientation, Facing wanted) =>
    switch (orientation.view) {
      _ when wanted == Facing.asDrawn => (mirrored: false, rotationDeg: 0),
      SpriteView.side => (
          mirrored: _drawnLook(orientation) != wanted,
          rotationDeg: 0
        ),
      SpriteView.top => (
          mirrored: false,
          rotationDeg: normalizedDeg(
              (wanted == Facing.left ? 180 : 0) - (orientation.headingDeg ?? 0))
        ),
      SpriteView.front || SpriteView.none => (
          mirrored: wanted == Facing.left,
          rotationDeg: 0
        ),
    };

/// The look (left or right) of a figure shown [Facing.asDrawn]: a side or top view's drawn look
/// (left for a heading pointing left of the vertical), right for front and undirected figures.
/// A flip or a figure effect's side starts from it.
Facing drawnFacing(SpriteOrientation orientation) => switch (orientation.view) {
      SpriteView.side || SpriteView.top => _drawnLook(orientation),
      SpriteView.front || SpriteView.none => Facing.right,
    };

/// A side view's look as drawn: left for a heading pointing left of the vertical.
Facing _drawnLook(SpriteOrientation orientation) {
  final heading = orientation.headingDeg ?? 0;
  return math.cos(heading * math.pi / 180) < 0 ? Facing.left : Facing.right;
}

/// The look a figure enters with from [from]: side and top views look where they walk (away
/// from a side they enter from); from above or below, a straight vertical walk doesn't turn a
/// side view, so side and top views keep their drawn look (a top view's walk then points it
/// along the move); front and undirected figures enter as drawn (they never turn).
Facing enterFacing(SpriteOrientation orientation, StageDirection from) =>
    switch (orientation.view) {
      SpriteView.side || SpriteView.top => switch (from) {
          StageDirection.left => Facing.right,
          StageDirection.right => Facing.left,
          StageDirection.up || StageDirection.down => drawnFacing(orientation),
        },
      SpriteView.front || SpriteView.none => Facing.right,
    };

/// The rotation (counter-clockwise degrees) that points a top-view sprite drawn as
/// [orientation] along a move by ([dx], [dy]) in stage units (y down, as on the stage); null
/// for other views and for a move without distance.
double? moveRotationDeg(SpriteOrientation orientation, double dx, double dy) {
  if (orientation.view != SpriteView.top || (dx == 0 && dy == 0)) return null;
  final motion = math.atan2(-dy, dx) * 180 / math.pi;
  return normalizedDeg(motion - (orientation.headingDeg ?? 0));
}

/// The signed turn from [fromDeg] to [toDeg] the shortest way (-180 < turn ≤ 180).
double shortestTurnDeg(double fromDeg, double toDeg) =>
    normalizedDeg(toDeg - fromDeg);

/// How long a top-view sprite takes to turn at the start of a move of [move]: a quarter of the
/// move, at most 250 ms.
Duration turnDuration(Duration move) {
  const most = Duration(milliseconds: 250);
  final quarter = move ~/ 4;
  return quarter < most ? quarter : most;
}

/// Whether a figure drawn as [orientation] bobs while it walks (a hop seen from above looks
/// wrong, so top views glide).
bool bobsWhenWalking(SpriteOrientation orientation) =>
    orientation.view != SpriteView.top;

/// [deg] in -180 < deg ≤ 180.
double normalizedDeg(num deg) {
  final d = deg.toDouble() % 360;
  return d > 180 ? d - 360 : d;
}
