// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart';

/// One of the family's own lines (simple script mode, FIRST_DRAFT Q10): who says it
/// ([speaker], null for the narrator) and the [text], kept word for word.
final class OwnLine {
  const OwnLine(this.speaker, this.text);

  /// The name the family wrote before the colon; null for the narrator.
  final String? speaker;
  final String text;

  bool get narrator => speaker == null;

  @override
  bool operator ==(Object other) =>
      other is OwnLine && other.speaker == speaker && other.text == text;

  @override
  int get hashCode => Object.hash(speaker, text);

  @override
  String toString() => '${speaker ?? 'narrator'}: $text';
}

/// The names that mean the narrator, lower case (German and English).
const narratorNames = {'erzähler', 'erzählerin', 'narrator', 'erzähler*in'};

final _line = RegExp(r'^([^:]{1,40}):\s*(.+)$');

/// The family's own lines in [text], one per non-blank line, in order (plan script-author,
/// Decision 4): `Name: text` is a line of that name (`Erzähler:` or `Narrator:` the narrator's);
/// a line without a name before a colon is the narrator's. Texts are kept as written (only the
/// surrounding blanks and a pair of quotes around the whole text are taken off).
List<OwnLine> parseOwnLines(String text) => [
      for (final raw in text.split('\n'))
        if (raw.trim() case final line when line.isNotEmpty) _parse(line),
    ];

/// The own lines of a brief's [lines] (each `Name: text`, as the brief stores them).
List<OwnLine> ownLinesOf(Iterable<String> lines) =>
    [for (final l in lines) ...parseOwnLines(l)];

OwnLine _parse(String line) {
  final match = _line.firstMatch(line);
  if (match == null) return OwnLine(null, _unquoted(line));
  final name = match.group(1)!.trim();
  final text = _unquoted(match.group(2)!.trim());
  return narratorNames.contains(name.toLowerCase())
      ? OwnLine(null, text)
      : OwnLine(name, text);
}

String _unquoted(String text) {
  const pairs = {'"': '"', '„': '“', '“': '”', '»': '«', '«': '»'};
  if (text.length >= 2) {
    final close = pairs[text[0]];
    if (close != null && text.endsWith(close)) {
      return text.substring(1, text.length - 1).trim();
    }
  }
  return text;
}

/// The own lines of [lines] that [script] doesn't say word for word in their order: the lines
/// are looked for one after the other among the script's spoken lines (narrator and roles, in
/// play order, together groups included); a line is found when a spoken text equals it (blanks
/// around it aside). Empty when every line is kept.
List<OwnLine> lostOwnLines(StoryScript script, List<OwnLine> lines) {
  final spoken = [
    for (final scene in script.scenes)
      for (final step in [...?scene.travel?.during, ...scene.timeline])
        for (final s in step is TogetherStep ? step.steps : [step])
          if (s is SayStep) s.text.trim(),
  ];
  final lost = <OwnLine>[];
  var at = 0;
  for (final line in lines) {
    final found = spoken.indexWhere((s) => s == line.text.trim(), at);
    if (found < 0) {
      lost.add(line);
    } else {
      at = found + 1;
    }
  }
  return lost;
}
