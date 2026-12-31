// SPDX-License-Identifier: AGPL-3.0-or-later

/// A sound file the theater plays as it is (ADR-0010, ADR-0021): a line the own voice rendered, or
/// a recorded line. A clip is never changed in pitch or speed when played; a recording's trim
/// points ([start], [end]) choose the part that plays, the file stays as it is (plan
/// record-in-place, Decision 5).
final class Clip {
  const Clip(
      {required this.path,
      required this.format,
      required this.duration,
      this.start = Duration.zero,
      this.end});

  /// Absolute path of the file on this device.
  final String path;

  final ClipFormat format;

  /// Length of the whole sound file.
  final Duration duration;

  /// Where playing starts (zero: the file's start).
  final Duration start;

  /// Where playing ends; null: the file's end.
  final Duration? end;

  /// How long the clip plays: from [start] to [end] (or the file's end), never negative.
  Duration get playedLength {
    final stop = end ?? duration;
    return stop > start ? stop - start : Duration.zero;
  }

  @override
  String toString() => 'Clip(${format.name}, $duration'
      '${start == Duration.zero && end == null ? '' : ', $start..${end ?? duration}'})';
}

/// The file formats a [Clip] can have.
enum ClipFormat { wav, m4a }

/// Plays clips (port of the theater; one adapter in `data/`).
abstract interface class AudioPlayback {
  /// Plays [clip] from its [Clip.start] to its [Clip.end], unchanged. Completes at the clip's
  /// end, or at once after [stop]. Throws [PlaybackUnavailable] when the clip can't be played.
  Future<void> play(Clip clip);

  /// Ends the current clip at once; a pending [play] completes normally. A paused player is no
  /// longer paused after it.
  Future<void> stop();

  /// Holds the current clip where it is, and a clip asked for meanwhile, until [resume] (plan
  /// player-pause): a pending [play] doesn't complete while paused. Never throws; a second call
  /// does nothing.
  Future<void> pause();

  /// Goes on with the clip held by [pause]; nothing when not paused. Never throws.
  Future<void> resume();
}

/// The clip can't be played (no audio output, unreadable file, the player reported an error).
final class PlaybackUnavailable implements Exception {
  const PlaybackUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'PlaybackUnavailable: $reason';
}
