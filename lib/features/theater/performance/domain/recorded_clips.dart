// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/audio/audio_model.dart'
    show Clip, RecordingCatalog, RecordingId;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show ClipRef;

import '../../stage/stage_model.dart' show TheaterClips;

/// The theater's [TheaterClips] from `audio`'s recordings (plan record-in-place): a line's
/// [ClipRef] is a recording's id (ADR-0022 note); the clip comes with the recording's trim
/// points. A recording that is gone, or a failing catalog, gives no clip: the line is spoken.
final class RecordedClips implements TheaterClips {
  const RecordedClips(this._catalog);

  final RecordingCatalog _catalog;

  @override
  Future<Clip?> clip(ClipRef clip) async {
    try {
      return await _catalog.clipOf(RecordingId(clip.id));
    } catch (_) {
      return null;
    }
  }
}
