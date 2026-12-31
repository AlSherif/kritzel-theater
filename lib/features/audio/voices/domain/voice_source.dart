// SPDX-License-Identifier: AGPL-3.0-or-later

import 'spoken_line.dart';

/// Speaks the lines of a show (port of the timeline runner, ADR-0021): the app's own voices, the
/// device's text-to-speech, later recorded lines.
abstract interface class VoiceSource {
  /// Gets ready for a show's [lines], in the order they will be spoken (e.g. renders them in the
  /// background). Called once at the start of a show; a source that needs no preparation does
  /// nothing. Never throws: a line that can't be prepared fails in [speak].
  Future<void> prepare(Iterable<SpokenLine> lines);

  /// Speaks [line] with its speaker's pitch and speed (the family's tempo applied by the source).
  ///
  /// Completes when the line has been spoken, or at once after [stop]. Throws [VoiceUnavailable]
  /// when it can't speak at all (no engine, language not available).
  Future<void> speak(SpokenLine line);

  /// Ends the current line at once; a pending [speak] completes normally. Pending preparation
  /// is dropped. A paused source is no longer paused after it.
  Future<void> stop();

  /// Holds the current line where it is, and a line asked for meanwhile, until [resume] (plan
  /// player-pause): a pending [speak] doesn't complete while the source is paused. A source
  /// whose engine can't hold a line ends it and speaks it again on [resume], from where its
  /// engine can (at worst the line's beginning). Never throws; a second call does nothing.
  Future<void> pause();

  /// Goes on with the line held by [pause]; nothing when not paused. Never throws.
  Future<void> resume();
}

/// The voice source can't speak (no engine, language not available, the engine reported an error).
final class VoiceUnavailable implements Exception {
  const VoiceUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'VoiceUnavailable: $reason';
}
