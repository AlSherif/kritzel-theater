// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../playback/playback_model.dart' show Clip;
import 'recording.dart';

/// The family's recordings, to read (port; plan record-in-place): what the theater plays a
/// recorded line from and what the editor shows. Implemented over `audio.sqlite` and
/// `<app documents>/audio/` in `data/`.
abstract interface class RecordingCatalog {
  /// Emits after every change, so views can reload.
  Stream<void> get changes;

  /// Every recording, newest first.
  Future<List<Recording>> recordings();

  /// The recording [id]; null when there is none.
  Future<Recording?> recording(RecordingId id);

  /// The clip of recording [id] with its trim points; null when the recording or its file is
  /// gone (a line then speaks with the voice, ADR-0022).
  Future<Clip?> clipOf(RecordingId id);
}

/// The family's recordings, to keep and change (the store behind [RecordingCatalog]); used by
/// the record sheet and the Sounds tab inside `audio`.
abstract interface class RecordingLibrary implements RecordingCatalog {
  /// A new path for a take the recorder writes (in a folder of takes; nothing refers to it
  /// until [add] keeps it).
  Future<String> newTakePath();

  /// Deletes a take that isn't kept. A path outside the takes folder is ignored.
  Future<void> discardTake(String path);

  /// Keeps the take at [takePath] as a new recording (its file moves into the recordings
  /// folder); returns it as stored.
  Future<Recording> add(
    String takePath, {
    required String name,
    required Duration duration,
    RecordingKind kind = RecordingKind.line,
    Duration trimStart = Duration.zero,
    Duration? trimEnd,
  });

  /// Stores [recording]'s name, tags and trim points (its id must exist; other fields stay).
  Future<Recording> update(Recording recording);

  /// Keeps a copy of recording [id] (its file copied) with new trim points: same name, tags and
  /// kind, a new id. Throws when [id] or its file is gone.
  Future<Recording> duplicate(RecordingId id,
      {required Duration trimStart, Duration? trimEnd});

  /// Deletes the recording and its file. Unknown ids are ignored. Asking who uses it is the
  /// caller's part (`ResourceUsage`, behind the parent gate).
  Future<void> delete(RecordingId id);
}
