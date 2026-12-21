// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/stories/stories.dart'
    show DrawingRef, FigureRef;

/// How a sprite is drawn (ADR-0012): the theater's own mirror of the figure orientation that
/// the drawings library keeps.
enum SpriteView {
  /// From the side, looking left or right: mirrored to look where it walks.
  side,

  /// From above: rotated to point where it moves.
  top,

  /// From the front: never turned.
  front,

  /// Without a direction: never turned.
  none,
}

/// A sprite's [view] and the [headingDeg] it is drawn pointing at: whole degrees,
/// counter-clockwise, 0° = pointing right, 90° = up (side: 0 or 180; top: 0..359; front and
/// none: null).
final class SpriteOrientation {
  const SpriteOrientation(this.view, [this.headingDeg]);

  /// A side view looking right: how the stage shows a sprite without other information.
  static const sideRight = SpriteOrientation(SpriteView.side, 0);

  /// A side view looking left.
  static const sideLeft = SpriteOrientation(SpriteView.side, 180);

  final SpriteView view;
  final int? headingDeg;

  @override
  bool operator ==(Object other) =>
      other is SpriteOrientation &&
      other.view == view &&
      other.headingDeg == headingDeg;

  @override
  int get hashCode => Object.hash(view, headingDeg);

  @override
  String toString() => 'SpriteOrientation($view, $headingDeg)';
}

/// A box on a sprite as fractions of its width and height (0..1, from the top-left corner):
/// the theater's own copy of a box the drawings library keeps, such as a figure's mouth.
final class SpriteBox {
  const SpriteBox(this.left, this.top, this.right, this.bottom);

  final double left, top, right, bottom;

  double get width => right - left;
  double get height => bottom - top;

  /// Whether the box has an area inside the sprite (one that hasn't is not drawn).
  bool get usable =>
      left >= 0 &&
      top >= 0 &&
      right <= 1 &&
      bottom <= 1 &&
      width > 0 &&
      height > 0;

  @override
  bool operator ==(Object other) =>
      other is SpriteBox &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'SpriteBox($left, $top, $right, $bottom)';
}

/// A figure's sprite PNG (cut out, transparent background), how it is drawn and where its
/// [mouth] is (plan mouths; null: none found, the figure wobbles a little when it speaks).
final class FigureImage {
  const FigureImage(this.bytes,
      {this.orientation = SpriteOrientation.sideRight, this.mouth});

  final Uint8List bytes;
  final SpriteOrientation orientation;
  final SpriteBox? mouth;
}

/// Images for the stage (port; the drawings library provides them, the sample show its own).
///
/// Null means not found: the stage then shows a placeholder, so a show never fails for a missing
/// image.
abstract interface class TheaterImages {
  /// The sprite of [figure] with its orientation; the stage turns it by the display rule
  /// (`sprite_turn.dart`), so a script's `Facing` is the look on stage however it is drawn.
  Future<FigureImage?> figure(FigureRef figure);

  /// The whole cropped drawing [drawing] (for image backdrops).
  Future<Uint8List?> drawing(DrawingRef drawing);

  /// The main colours of [drawing] as ARGB, most important first (the stage effects take theirs
  /// from it, ADR-0022); null or empty = unknown (the effects' fallback colours).
  Future<List<int>?> palette(DrawingRef drawing);
}
