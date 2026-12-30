// SPDX-License-Identifier: AGPL-3.0-or-later

// Where the lights read a scene drawing's setting words (plan light-sources-and-shapes,
// "Rooms"; review "Lights & stage" H1: the room decision lives in `StageLighting`). Pure Dart.

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show DrawingRef;

/// The setting words of a scene drawing (plan light-sources-and-shapes, "Rooms"): the stage's
/// image port `TheaterImages` is one, so the part `lighting` decides whether a scene plays in a
/// room without knowing it.
abstract interface class StageSettingReader {
  /// The setting words of [drawing]; empty when unknown.
  Future<List<String>> setting(DrawingRef drawing);
}
