// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library_model.dart'
    show FigureSpeaks, NarratorSpeaks, OwnLine;
import '../../playwright/playwright_model.dart' show linesSaidAt;
import '../../script/script.dart';

/// Somebody who may say an own line: the [name] a play calls it by and its [figure] in the
/// request (null for a name the request has no figure for).
typedef AskedSpeaker = ({String name, FigureRef? figure});

/// One of the family's own lines as the writer is asked for it (ADR-0044): said by the one of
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

  /// The names only the line itself brings into the request: a speaker with a figure there
  /// goes by the figure's own name, which the figure's facts carry.
  List<String> get writtenNames => [
        for (final s in speakers)
          if (s.figure == null) s.name,
      ];
}

/// A spoken line of a script and whether no role is on stage while it is said.
typedef _Spoken = ({SayStep say, bool emptyStage});

/// The spoken lines of [script] (narrator and roles, in play order, together groups included).
List<_Spoken> _spoken(StoryScript script) {
  final spoken = <_Spoken>[];
  void visit(TimelineStep step, Set<RoleId> onStage) {
    switch (step) {
      case SayStep():
        spoken.add((say: step, emptyStage: onStage.isEmpty));
      // A peek goes back off stage.
      case EnterStep(:final role, peek: false):
        onStage.add(role);
      case ExitStep(:final role):
        onStage.remove(role);
      case TogetherStep(:final steps):
        for (final s in steps) {
          visit(s, onStage);
        }
      default:
        break;
    }
  }

  for (final scene in script.scenes) {
    if (scene.travel case final travel?) {
      final travellers = {...travel.travellers};
      for (final step in travel.during) {
        visit(step, travellers);
      }
    }
    final onStage = {for (final placement in scene.onStage) placement.role};
    for (final step in scene.timeline) {
      visit(step, onStage);
    }
  }
  return spoken;
}

/// The own lines of [lines] that [script] doesn't say word for word in their order. Empty when
/// every line is kept.
List<OwnLine> lostOwnLines(StoryScript script, List<OwnLine> lines) {
  final found = linesSaidAt([for (final line in lines) line.text],
      [for (final s in _spoken(script)) s.say.text]);
  return [
    for (final (i, line) in lines.indexed)
      if (found[i] == null) line,
  ];
}

/// Who says each of [lines] in [script] though it was not given to them (ADR-0044); null for a
/// line its own speaker says, and for a lost one.
List<Speaker?> _wrongSpeakers(StoryScript script, List<AskedLine> lines) {
  final cast = {for (final member in script.cast) member.id: member};
  final names = {for (final m in script.cast) m.name.trim().toLowerCase()};
  final spoken = _spoken(script);
  bool fits(int i, int at) {
    final line = lines[i];
    final by = spoken[at].say.speaker;
    if (by is! RoleSpeaker) {
      return line.narrator || (line.anyone && spoken[at].emptyStage);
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

  final found = linesSaidAt(
      [for (final l in lines) l.text], [for (final s in spoken) s.say.text],
      fits: fits);
  return [
    for (final (i, at) in found.indexed)
      at == null || fits(i, at) ? null : spoken[at].say.speaker,
  ];
}

/// The own lines of [lines] that [script] says word for word, but by somebody they were not
/// given to (ADR-0044): the narrator's line by a role or a figure's by the narrator, a line
/// by a role whose figure is none of its speakers', a line for anyone by the narrator while
/// a role is on stage. A speaker the request has no figure for is matched by the role's
/// name, and any role may say its line when no role carries that name.
List<AskedLine> misgivenOwnLines(StoryScript script, List<AskedLine> lines) {
  final wrong = _wrongSpeakers(script, lines);
  return [
    for (final (i, line) in lines.indexed)
      if (wrong[i] != null) line,
  ];
}

/// The own lines as [script] says them: a line somebody else says than it was given to (the
/// family kept the story so, or changed it) is theirs from now on. A change round asks with
/// these, so what the family accepted is no mistake again.
List<OwnLine> ownLinesAsSaid(StoryScript script, List<AskedLine> lines) {
  final cast = {for (final member in script.cast) member.id: member};
  final wrong = _wrongSpeakers(script, lines);
  return [
    for (final (i, line) in lines.indexed)
      switch (wrong[i]) {
        null => line.line,
        RoleSpeaker(:final role) => switch (cast[role]) {
            final member? => line.line
                .withSpeaker(FigureSpeaks(member.name, ref: member.figure)),
            null => line.line,
          },
        _ => line.line.withSpeaker(const NarratorSpeaks()),
      },
  ];
}
