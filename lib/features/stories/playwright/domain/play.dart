// SPDX-License-Identifier: AGPL-3.0-or-later

/// One entry of a play's scene: a spoken line or a piece of stage business.
sealed class PlayItem {
  const PlayItem();
}

/// A spoken line: its [speaker] as the play names it (null: the narrator) and its [text], word
/// for word.
final class PlayLine extends PlayItem {
  const PlayLine(this.speaker, this.text);

  final String? speaker;
  final String text;

  bool get narrator => speaker == null;

  @override
  bool operator ==(Object other) =>
      other is PlayLine && other.speaker == speaker && other.text == text;

  @override
  int get hashCode => Object.hash(speaker, text);

  @override
  String toString() => '${speaker ?? narratorName}: $text';
}

/// Stage business: what the stage shows, in plain words (without its brackets).
final class StageBusiness extends PlayItem {
  const StageBusiness(this.text);

  final String text;

  @override
  String toString() => '[$text]';
}

/// How a play names the narrator.
const narratorName = 'Narrator';

/// The names that mean the narrator before a line's colon, lower case.
const narratorNames = {'narrator', 'erzähler', 'erzählerin', 'erzähler*in'};

/// [name] as a play calls its speaker: without what ends a speaker in a play's text (a colon,
/// a bracket) and at most [maxSpeakerLength] characters, so a line the playwright writes under
/// it is read as that speaker's ("Opa: der Beste" speaks as "Opa der Beste").
String playName(String name) {
  var out = name
      .replaceAll(RegExp(r'[:\[\]]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (out.length > maxSpeakerLength) {
    final cut = out.substring(0, maxSpeakerLength);
    final blank = cut.lastIndexOf(' ');
    out =
        (blank > maxSpeakerLength ~/ 2 ? cut.substring(0, blank) : cut).trim();
  }
  return out;
}

/// The most characters a speaker's name has before its line's colon.
const maxSpeakerLength = 40;

/// The line between a play's scenes.
const sceneBreak = '---';

/// A story as a play (ADR-0038, decision 2): a [title] and [scenes] of spoken lines and stage
/// business, none of the stage grammar. Never stored (decision 6): the script holds every
/// spoken line.
final class Play {
  Play(this.title, List<List<PlayItem>> scenes)
      : scenes = List.unmodifiable([
          for (final scene in scenes) List<PlayItem>.unmodifiable(scene),
        ]);

  final String title;

  /// The scenes in order; never empty for a play that was read.
  final List<List<PlayItem>> scenes;

  /// Every spoken line in order.
  late final List<PlayLine> lines = List.unmodifiable([
    for (final scene in scenes) ...scene.whereType<PlayLine>(),
  ]);

  /// The scene (0 first) of each of [lines].
  late final List<int> sceneOfLine = List.unmodifiable([
    for (final (i, scene) in scenes.indexed)
      for (final _ in scene.whereType<PlayLine>()) i,
  ]);

  /// The spoken words of all lines.
  late final int words =
      lines.fold(0, (sum, line) => sum + wordsOf(line.text).length);

  /// The first spoken line, or null for a play without one.
  PlayLine? get firstLine => lines.firstOrNull;

  /// The play as text, as a playwright writes and reads it.
  late final String text = _write(numbered: false);

  /// The play with every spoken line numbered `L1`, `L2` … (the stager names a line by its
  /// number and never types its words; LLM format 4).
  late final String numberedText = _write(numbered: true);

  String _write({required bool numbered}) {
    final out = <String>['TITLE: $title'];
    var n = 0;
    for (final (i, scene) in scenes.indexed) {
      if (i > 0) out.add(sceneBreak);
      for (final item in scene) {
        switch (item) {
          case PlayLine():
            n++;
            out.add('${numbered ? '${lineRef(n)} ' : ''}$item');
          case StageBusiness():
            out.add('$item');
        }
      }
    }
    return out.join('\n');
  }
}

/// The reference of the [number]th spoken line (1 first).
String lineRef(int number) => 'L$number';

final _word = RegExp(r"[\p{L}\p{N}]+(?:['’][\p{L}]+)*", unicode: true);

/// The words of [text], lower case, without punctuation: what two spoken lines are compared by
/// and what a play's length counts.
List<String> wordsOf(String text) =>
    [for (final m in _word.allMatches(text.toLowerCase())) m[0]!];
