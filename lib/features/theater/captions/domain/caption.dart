// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show RoleId;

/// A spoken line on screen.
final class Caption {
  const Caption(
      {required this.speakerName, required this.text, this.role, this.length});

  /// Cast name of the speaking role; null for the narrator.
  final String? speakerName;

  /// The speaking role (its figure gets the speaker cue); null for the narrator.
  final RoleId? role;

  final String text;

  /// How long the line is expected to be on screen (a recording's played length, else the
  /// line's estimated speaking time): a long line's pages share it (plan
  /// design-settings-theater, Decision 8). Null: unknown, a long line shows its first page.
  final Duration? length;

  @override
  bool operator ==(Object other) =>
      other is Caption &&
      other.speakerName == speakerName &&
      other.text == text &&
      other.role == role &&
      other.length == length;

  @override
  int get hashCode => Object.hash(speakerName, text, role, length);

  @override
  String toString() => 'Caption(${speakerName ?? 'narrator'}: $text)';
}
