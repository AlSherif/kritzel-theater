// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/story_script/story_script.dart';

/// One line of a show as the voice gets it (ADR-0021): its text, its language and who speaks it.
///
/// The runner builds it per `SayStep`, with the role's effective voice already applied
/// ([roleVoices]), so every synthesized voice gets the same pitch and speed for a role.
final class SpokenLine {
  const SpokenLine(
      {required this.text, required this.language, required this.speaker});

  final String text;

  /// BCP 47 tag of the line (e.g. "de-DE").
  final String language;

  final LineSpeaker speaker;

  /// The narrator speaks this line (the family may give the narrator its own voice).
  bool get narrator => speaker is NarratorSpeaker;

  /// Pitch and speed multipliers of the line (1.0 = the voice's normal), before the family's tempo.
  Voice get voice => switch (speaker) {
        NarratorSpeaker() => Voice.standard,
        RoleLineSpeaker(:final voice) => voice,
      };

  @override
  bool operator ==(Object other) =>
      other is SpokenLine &&
      other.text == text &&
      other.language == language &&
      other.speaker == speaker;

  @override
  int get hashCode => Object.hash(text, language, speaker);

  @override
  String toString() => 'SpokenLine($speaker, $language, "$text")';
}

/// Who speaks a [SpokenLine]: the narrator or a role with its voice.
sealed class LineSpeaker {
  const LineSpeaker();
}

/// The narrator (not a cast member); always the voice's normal pitch and speed.
final class NarratorSpeaker extends LineSpeaker {
  const NarratorSpeaker();

  @override
  bool operator ==(Object other) => other is NarratorSpeaker;

  @override
  int get hashCode => (NarratorSpeaker).hashCode;

  @override
  String toString() => 'narrator';
}

/// A role of the cast, with the voice it speaks with in this show.
final class RoleLineSpeaker extends LineSpeaker {
  const RoleLineSpeaker(this.role, this.voice);

  final RoleId role;
  final Voice voice;

  @override
  bool operator ==(Object other) =>
      other is RoleLineSpeaker &&
      other.role == role &&
      other.voice.pitch == voice.pitch &&
      other.voice.speed == voice.speed;

  @override
  int get hashCode => Object.hash(role, voice.pitch, voice.speed);

  @override
  String toString() =>
      'role ${role.value} (pitch ${voice.pitch}, speed ${voice.speed})';
}
