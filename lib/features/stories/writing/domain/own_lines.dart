// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library_model.dart' show OwnLine;
import '../../script/script.dart';

/// Somebody who may say an own line: the [name] a play calls it by and its [figure] in the
/// request (null for a name the request has no figure for).
typedef AskedSpeaker = ({String name, FigureRef? figure});

/// One of the family's own lines as the writer is asked for it (ADR-0043): said by the one of
/// [speakers], by one of several (the writer chooses), by any figure ([anyone]), or, with
/// neither, by the narrator.
final class AskedLine {
  AskedLine(this.line,
      {List<AskedSpeaker> speakers = const [], this.anyone = false})
      : speakers = List.unmodifiable(speakers);

  final OwnLine line;
  final List<AskedSpeaker> speakers;
  final bool anyone;

  bool get narrator => speakers.isEmpty && !anyone;
  String get text => line.text;
  List<String> get names => [for (final s in speakers) s.name];
}

/// Where [script] says each of [texts] word for word, in their order: the texts are looked
/// for one after the other among the script's spoken lines (narrator and roles, in play
/// order, together groups included); a text is found at the first line after the one before
/// it that equals it (blanks around it aside), null when there is none.
List<SayStep?> _found(StoryScript script, Iterable<String> texts) {
  final spoken = [
    for (final scene in script.scenes)
      for (final step in [...?scene.travel?.during, ...scene.timeline])
        for (final s in step is TogetherStep ? step.steps : [step])
          if (s is SayStep) s,
  ];
  final found = <SayStep?>[];
  var at = 0;
  for (final text in texts) {
    final i = spoken.indexWhere((s) => s.text.trim() == text.trim(), at);
    found.add(i < 0 ? null : spoken[i]);
    if (i >= 0) at = i + 1;
  }
  return found;
}

/// The own lines of [lines] that [script] doesn't say word for word in their order. Empty when
/// every line is kept.
List<OwnLine> lostOwnLines(StoryScript script, List<OwnLine> lines) {
  final found = _found(script, [for (final line in lines) line.text]);
  return [
    for (final (i, line) in lines.indexed)
      if (found[i] == null) line,
  ];
}

/// The own lines of [lines] that [script] says word for word, but by somebody they were not
/// given to (ADR-0043): the narrator's line by a role or a figure's by the narrator, a line
/// by a role whose figure is none of its speakers', a line for anyone by the narrator while
/// the story has a cast. A speaker the request has no figure for is matched by the role's
/// name, and any role may say its line when no role carries that name.
List<OwnLine> misgivenOwnLines(StoryScript script, List<AskedLine> lines) {
  final cast = {for (final member in script.cast) member.id: member};
  final names = {for (final m in script.cast) m.name.trim().toLowerCase()};
  bool fits(AskedLine line, Speaker by) {
    if (by is! RoleSpeaker) {
      return line.narrator || (line.anyone && cast.isEmpty);
    }
    if (line.anyone) return true;
    if (line.narrator) return false;
    final member = cast[by.role];
    if (member == null) return true;
    final name = member.name.trim().toLowerCase();
    return line.speakers.any((s) => switch (s.figure) {
          final figure? => figure == member.figure,
          null => s.name.toLowerCase() == name ||
              !names.contains(s.name.toLowerCase()),
        });
  }

  final found = _found(script, [for (final line in lines) line.text]);
  return [
    for (final (i, line) in lines.indexed)
      if (found[i] case final said? when !fits(line, said.speaker)) line.line,
  ];
}
