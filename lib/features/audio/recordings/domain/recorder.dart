// SPDX-License-Identifier: AGPL-3.0-or-later

/// Records the microphone into a file (port; plan record-in-place, Decision 4): AAC-LC in an
/// `.m4a` file, mono, 44.1 kHz. One adapter in `data/` over the `record` package; tests use a
/// fake. Nothing it records is logged or sent.
abstract interface class Recorder {
  /// Asks for the microphone (the system's own prompt, first time only) and starts recording
  /// into [path]. Throws [RecorderFailure] when the microphone is refused or can't record.
  Future<void> start(String path);

  /// Ends the take; the file at the path given to [start] is complete afterwards.
  Future<void> stop();

  /// Ends the take and deletes its file.
  Future<void> cancel();

  /// The input level while recording, 0 (silence) to 1, a few times a second.
  Stream<double> get levels;

  /// Fires when the system ended the take by itself (a call, another app took the microphone);
  /// the file is complete then, as after [stop].
  Stream<void> get interrupted;

  /// Frees the recorder.
  Future<void> dispose();
}

/// Why recording didn't start.
enum RecorderProblem {
  /// The family (or a parent) refused the microphone; it can be allowed in the system settings.
  permissionDenied,

  /// The device can't record now (no microphone, used by another app, or an error).
  unavailable,
}

/// Recording didn't start, for [problem].
final class RecorderFailure implements Exception {
  const RecorderFailure(this.problem);

  final RecorderProblem problem;

  @override
  String toString() => 'RecorderFailure(${problem.name})';
}
