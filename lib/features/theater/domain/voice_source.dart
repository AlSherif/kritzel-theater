// SPDX-License-Identifier: AGPL-3.0-or-later

/// Speaks the lines of a show (port of the timeline runner; text-to-speech today, recorded lines
/// later).
abstract interface class VoiceSource {
  /// Speaks [text] in [language] (BCP 47, e.g. "de-DE") with the given [pitch] and [speed]
  /// multipliers (1.0 = device default); [narrator] marks the narrator's lines (the family may
  /// give the narrator its own voice).
  ///
  /// Completes when the line has been spoken, or at once after [stop]. Throws [VoiceUnavailable]
  /// when it can't speak at all (no engine, language not available).
  Future<void> speak(
    String text, {
    required String language,
    required double pitch,
    required double speed,
    bool narrator = false,
  });

  /// Ends the current line at once; a pending [speak] completes normally.
  Future<void> stop();
}

/// The voice source can't speak (no engine, language not available, the engine reported an error).
final class VoiceUnavailable implements Exception {
  const VoiceUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'VoiceUnavailable: $reason';
}
