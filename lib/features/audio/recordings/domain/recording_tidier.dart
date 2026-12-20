// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef, ResourceUsage;

import 'recording.dart';
import 'recording_catalog.dart';

/// Deletes recordings an editor made but nothing kept (plan record-in-place): after the story
/// editor saves or is left, the takes it kept that no stored story uses (asked through
/// [ResourceUsage]) are deleted, so recording a line again leaves no stray sounds. A recording
/// whose users can't be asked is kept.
final class RecordingTidier {
  const RecordingTidier(this._library, this._usage);

  final RecordingLibrary _library;
  final ResourceUsage _usage;

  /// Deletes those of [recordings] that nothing uses.
  Future<void> deleteUnused(Iterable<RecordingId> recordings) async {
    for (final id in {...recordings}) {
      try {
        final uses =
            await _usage.usesOf(ResourceRef(ResourceKind.recording, id.value));
        if (uses.isEmpty) await _library.delete(id);
      } catch (_) {
        // Unknown users, or the delete failed: kept (listed in the Sounds tab).
      }
    }
  }
}
