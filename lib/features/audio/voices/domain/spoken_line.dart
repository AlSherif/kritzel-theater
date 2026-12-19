// SPDX-License-Identifier: AGPL-3.0-or-later

/// One line as a voice gets it (ADR-0021): its text, its language and who speaks it.
///
/// The voices know no scripts: the theater builds it per spoken line, with the role's effective
/// voice shape already applied, so every synthesized voice gets the same pitch and speed for a
/// role.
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
  VoiceShape get shape => switch (speaker) {
        NarratorSpeaker() => VoiceShape.standard,
        RoleLineSpeaker(:final shape) => shape,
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

/// Who speaks a [SpokenLine]: the narrator or a role with its voice shape.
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

/// A role, by its id in the show (opaque to the voices), with the voice shape it speaks with.
final class RoleLineSpeaker extends LineSpeaker {
  const RoleLineSpeaker(this.role, this.shape);

  final String role;
  final VoiceShape shape;

  @override
  bool operator ==(Object other) =>
      other is RoleLineSpeaker && other.role == role && other.shape == shape;

  @override
  int get hashCode => Object.hash(role, shape);

  @override
  String toString() =>
      'role $role (pitch ${shape.pitch}, speed ${shape.speed})';
}

/// How a voice is shaped for a speaker: pitch and speed multipliers (1.0 = the voice's normal),
/// within [VoiceLimits].
final class VoiceShape {
  const VoiceShape({this.pitch = 1.0, this.speed = 1.0});

  /// The voice's normal pitch and speed.
  static const standard = VoiceShape();

  final double pitch;
  final double speed;

  @override
  bool operator ==(Object other) =>
      other is VoiceShape && other.pitch == pitch && other.speed == speed;

  @override
  int get hashCode => Object.hash(pitch, speed);

  @override
  String toString() => 'VoiceShape(pitch $pitch, speed $speed)';
}

/// The bounds of a [VoiceShape]'s pitch and of a line's speed with the family's tempo applied.
/// The same values as the script's voice bounds (a theater test checks that they agree).
abstract final class VoiceLimits {
  static const double minPitch = 0.5;
  static const double maxPitch = 2.0;
  static const double minSpeed = 0.5;
  static const double maxSpeed = 2.0;
}
