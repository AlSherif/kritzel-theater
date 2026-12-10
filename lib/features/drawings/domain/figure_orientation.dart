// SPDX-License-Identifier: AGPL-3.0-or-later

/// How a figure is drawn (ADR-0012).
enum FigureView {
  /// From the side, looking left or right: mirrored on stage to look where it walks.
  side,

  /// From above (a boat, a spaceship): rotated on stage to point where it moves.
  top,

  /// From the front: never turned.
  front,

  /// Without a direction (a ball, a cloud): never turned.
  none,
}

/// The look wanted on stage: the side a figure looks to there, independent of how it is drawn
/// (the script's `Facing`).
enum StageFacing { left, right }

/// How a figure is drawn: its [view] and, for side and top views, the [headingDeg] it is drawn
/// pointing at (ADR-0012).
///
/// The heading is in whole degrees, counter-clockwise, 0° = pointing right, 90° = up, as drawn.
/// Side view: 0 (looks right) or 180 (looks left) only; top view: 0..359; front and none: null.
final class FigureOrientation {
  const FigureOrientation._(this.view, this.headingDeg);

  /// A side view looking right.
  static const sideRight = FigureOrientation._(FigureView.side, 0);

  /// A side view looking left.
  static const sideLeft = FigureOrientation._(FigureView.side, 180);

  /// A front view.
  static const front = FigureOrientation._(FigureView.front, null);

  /// Without a direction.
  static const none = FigureOrientation._(FigureView.none, null);

  /// A side view looking to [look].
  static FigureOrientation side(StageFacing look) =>
      look == StageFacing.left ? sideLeft : sideRight;

  /// A top view pointing at [headingDeg] (any whole number of degrees, kept as 0..359).
  factory FigureOrientation.top(int headingDeg) =>
      FigureOrientation._(FigureView.top, headingDeg % 360);

  /// The orientation of [view] with [headingDeg]. Throws an [ArgumentError] for a heading the
  /// view can't have (side: 0 or 180; top: any, kept as 0..359; front and none: null).
  factory FigureOrientation.of(FigureView view, int? headingDeg) =>
      switch (view) {
        FigureView.side when headingDeg == 0 => sideRight,
        FigureView.side when headingDeg == 180 => sideLeft,
        FigureView.top when headingDeg != null =>
          FigureOrientation.top(headingDeg),
        FigureView.front when headingDeg == null => front,
        FigureView.none when headingDeg == null => none,
        _ => throw ArgumentError('No heading $headingDeg for a $view view'),
      };

  final FigureView view;

  /// The heading as drawn, 0..359; null for front and none.
  final int? headingDeg;

  /// The look it has as drawn: a side view's own look, right for the other views (so a figure
  /// placed with its drawn look shows a front or undirected figure as drawn).
  StageFacing get drawnLook => view == FigureView.side && headingDeg == 180
      ? StageFacing.left
      : StageFacing.right;

  @override
  bool operator ==(Object other) =>
      other is FigureOrientation &&
      other.view == view &&
      other.headingDeg == headingDeg;

  @override
  int get hashCode => Object.hash(view, headingDeg);

  @override
  String toString() => 'FigureOrientation($view, $headingDeg)';
}

/// How a sprite is shown for a look: mirrored horizontally, then rotated counter-clockwise by
/// [rotationDeg] (-179..180).
typedef DisplayPose = ({bool mirrored, int rotationDeg});

/// The display rule (ADR-0012): how a figure drawn as [orientation] is shown to look [wanted].
///
/// - side: mirrored iff the drawn look differs from [wanted];
/// - top: rotated by (wanted angle − heading), the wanted angle 0° for right and 180° for left;
/// - front, none: mirrored iff [wanted] is left.
///
/// The theater has the same rule for the stage (`theater/domain`); both are tested against one
/// case table.
DisplayPose displayPose(FigureOrientation orientation, StageFacing wanted) =>
    switch (orientation.view) {
      FigureView.side => (
          mirrored: orientation.drawnLook != wanted,
          rotationDeg: 0
        ),
      FigureView.top => (
          mirrored: false,
          rotationDeg: _normalized(
              (wanted == StageFacing.left ? 180 : 0) - orientation.headingDeg!)
        ),
      FigureView.front || FigureView.none => (
          mirrored: wanted == StageFacing.left,
          rotationDeg: 0
        ),
    };

/// [deg] in -179..180.
int _normalized(int deg) {
  final d = deg % 360;
  return d > 180 ? d - 360 : d;
}
