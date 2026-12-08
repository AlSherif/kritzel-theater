// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/story_script/story_script.dart';

/// Image bytes for the stage (port; the drawings library will provide them, the sample show
/// provides none).
///
/// Null means not found: the stage then shows a placeholder, so a show never fails for a missing
/// image.
abstract interface class TheaterImages {
  /// The sprite PNG of [figure] (cut out, transparent background, facing right).
  Future<Uint8List?> figure(FigureRef figure);

  /// The whole cropped drawing [drawing] (for image backdrops).
  Future<Uint8List?> drawing(DrawingRef drawing);
}
