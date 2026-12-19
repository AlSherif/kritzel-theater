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

/// A figure's sprite PNG (cut out, transparent background) and how it is drawn.
final class FigureImage {
  const FigureImage(this.bytes,
      {this.orientation = SpriteOrientation.sideRight});

  final Uint8List bytes;
  final SpriteOrientation orientation;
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
