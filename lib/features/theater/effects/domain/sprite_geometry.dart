// SPDX-License-Identifier: AGPL-3.0-or-later

// Sprite geometry (plan lighting-part, T1): how a sprite is drawn and a box on it, pure values
// the stage and the lights both read. Pure Dart.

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
