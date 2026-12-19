// SPDX-License-Identifier: AGPL-3.0-or-later

/// A sound file the theater plays as it is (ADR-0010, ADR-0021): a line the own voice rendered, and
/// later a recorded line. A clip is never changed in pitch or speed when played.
final class Clip {
  const Clip(
      {required this.path, required this.format, required this.duration});

  /// Absolute path of the file on this device.
  final String path;

  final ClipFormat format;

  /// Length of the sound.
  final Duration duration;

  @override
  String toString() => 'Clip(${format.name}, $duration)';
}

/// The file formats a [Clip] can have.
enum ClipFormat { wav, m4a }

/// Plays clips (port of the theater; one adapter in `data/`).
abstract interface class AudioPlayback {
  /// Plays [clip] from its start, unchanged. Completes at the clip's end, or at once after
  /// [stop]. Throws [PlaybackUnavailable] when the clip can't be played.
  Future<void> play(Clip clip);

  /// Ends the current clip at once; a pending [play] completes normally.
  Future<void> stop();
}

/// The clip can't be played (no audio output, unreadable file, the player reported an error).
final class PlaybackUnavailable implements Exception {
  const PlaybackUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'PlaybackUnavailable: $reason';
}
