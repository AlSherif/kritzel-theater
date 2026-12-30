// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/audio/audio_model.dart' show Clip;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show ClipRef;

/// The sound clips a show's lines refer to (port, ADR-0021, ADR-0022): a recorded line by its
/// [ClipRef], which names one of the family's recordings in `audio` (ADR-0022 note); the part
/// `performance` provides it from `audio`'s `RecordingCatalog` (`RecordedClips`). The runner
/// plays a line's clip through [AudioPlayback] when one resolves, and the voice otherwise.
abstract interface class TheaterClips {
  /// The clip of [clip]; null when it is gone or unreadable (the line is spoken instead).
  Future<Clip?> clip(ClipRef clip);
}
