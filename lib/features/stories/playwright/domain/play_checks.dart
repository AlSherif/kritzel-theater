// SPDX-License-Identifier: AGPL-3.0-or-later

import 'play.dart';
import 'play_commission.dart';

/// How far a play may go over its length band's words before it is asked shorter, in percent.
const lengthTolerance = 15;

/// Below which share of its length band's fewest words a play is asked again, in percent: a
/// play of two lines is no story (the live check of plan writer-pipeline met one).
const leastLength = 50;

/// The most roles a stage holds (the script's limit).
const maxSpeakers = 6;

/// The most scenes a stage plays (the script's limit).
const maxPlayScenes = 6;

/// [play] as the stage can take it, every spoken word kept (a play is asked again once and then
/// kept, so one beyond the script's limits would be paid for and never staged): the scenes
/// after the last the stage plays join that one, and the lines of the figures beyond
/// [maxSpeakers] (those with the fewest lines; the later one of two) are told by the narrator,
/// as the stage does with a role over its cast's limit. [play] itself when it fits.
Play stageable(Play play) {
  final speakers = speakersOf(play);
  if (play.scenes.length <= maxPlayScenes && speakers.length <= maxSpeakers) {
    return play;
  }
  final count = <String, int>{};
  for (final line in play.lines) {
    if (line.speaker case final speaker?) {
      count.update(speaker, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  final ranked = [...speakers.indexed]..sort((a, b) {
      final byLines = count[b.$2]!.compareTo(count[a.$2]!);
      return byLines != 0 ? byLines : a.$1.compareTo(b.$1);
    });
  final keeps = {for (final (_, name) in ranked.take(maxSpeakers)) name};
  final scenes = <List<PlayItem>>[];
  for (final scene in play.scenes) {
    final items = <PlayItem>[
      for (final item in scene)
        if (item case PlayLine(:final speaker?, :final text)
            when !keeps.contains(speaker))
          PlayLine(null, text)
        else
          item,
    ];
    if (scenes.length < maxPlayScenes) {
      scenes.add(items);
    } else {
      scenes.last.addAll(items);
    }
  }
  return Play(play.title, scenes);
}

/// Where each of [lines] is among the [spoken] texts, word for word (blanks around them aside)
/// and in their order; null where a line is missing. A line is looked for after the one before
/// it. The same words can be said more than once ("Hello!"): a place where [fits] (by the
/// line's and the spoken text's index) is taken before one where it doesn't, as long as the
/// lines after it still have theirs.
List<int?> linesSaidAt(List<String> lines, List<String> spoken,
    {bool Function(int line, int at)? fits}) {
  bool same(int line, int at) => spoken[at].trim() == lines[line].trim();
  final found = <int?>[];
  var from = 0;
  for (var line = 0; line < lines.length; line++) {
    var at = from;
    while (at < spoken.length && !same(line, at)) {
      at++;
    }
    found.add(at < spoken.length ? at : null);
    if (at < spoken.length) from = at + 1;
  }
  if (fits == null) return found;
  // The last place each found line can have, seen from the end.
  final last = [...found];
  var before = spoken.length;
  for (var line = lines.length - 1; line >= 0; line--) {
    if (found[line] == null) continue;
    var at = before - 1;
    while (!same(line, at)) {
      at--;
    }
    last[line] = before = at;
  }
  from = 0;
  for (var line = 0; line < lines.length; line++) {
    if (last[line] case final end?) {
      final places = [
        for (var at = from; at <= end; at++)
          if (same(line, at)) at,
      ];
      final at =
          places.firstWhere((at) => fits(line, at), orElse: () => places.first);
      found[line] = at;
      from = at + 1;
    }
  }
  return found;
}

/// The own lines of [commission] that [play] doesn't say word for word in their order. Empty
/// when every line is kept.
List<CommissionLine> lostOwnLines(Play play, PlayCommission commission) {
  final found = linesSaidAt([for (final l in commission.ownLines) l.text],
      [for (final l in play.lines) l.text]);
  return [
    for (final (i, line) in commission.ownLines.indexed)
      if (found[i] == null) line,
  ];
}

/// The own lines of [commission] that [play] says word for word, but by somebody they were
/// not given to (ADR-0044): the narrator's line by a figure, a figure's line by the narrator,
/// a line by another figure of the commission than its speakers, a line for anyone by the
/// narrator in a scene where a figure speaks (one without may have nobody on stage). A speaker
/// the commission doesn't list is no problem here (a figure's name may be said in the story's
/// language); the staged script is checked by the figures themselves.
List<CommissionLine> misgivenOwnLines(Play play, PlayCommission commission) {
  final known = {for (final f in commission.figures) f.name.toLowerCase()};
  final lines = commission.ownLines;
  final spoken = play.lines;
  final figuresSpeakIn = {
    for (final (at, line) in spoken.indexed)
      if (line.speaker != null) play.sceneOfLine[at],
  };
  bool fits(int i, int at) {
    final line = lines[i];
    final by = spoken[at].speaker;
    if (by == null) {
      return line.narrator ||
          (line.anyone &&
              (commission.figures.isEmpty ||
                  !figuresSpeakIn.contains(play.sceneOfLine[at])));
    }
    if (line.anyone) return true;
    if (line.narrator) return false;
    final name = by.toLowerCase();
    return line.speakers.any((s) => s.toLowerCase() == name) ||
        !known.contains(name);
  }

  final found = linesSaidAt(
      [for (final l in lines) l.text], [for (final l in spoken) l.text],
      fits: fits);
  return [
    for (final (i, line) in lines.indexed)
      if (found[i] case final at? when !fits(i, at)) line,
  ];
}

/// The most words a play of [commission] may have before it is asked shorter: its length
/// band's, plus [lengthTolerance].
int maxWordsOf(PlayCommission commission) =>
    commission.askedLength.maxWords * (100 + lengthTolerance) ~/ 100;

/// The fewest words a play of [commission] may have before it is asked again: half its
/// length band's. A play around the family's own lines is as long as they make it.
int minWordsOf(PlayCommission commission) => commission.ownLines.isNotEmpty
    ? 0
    : commission.askedLength.minWords * leastLength ~/ 100;

/// Who speaks in [play] besides the narrator, each name once, in order.
List<String> speakersOf(Play play) => {
      for (final line in play.lines)
        if (line.speaker case final speaker?) speaker,
    }.toList();

/// What is wrong with [play] for [commission], as short English sentences a repair request
/// names; empty when nothing is. None of them makes the play unusable: a play with a problem is
/// asked again once, and kept when the second answer is no better.
/// - an own line of the family's is missing or changed, or said by somebody it was not given
///   to;
/// - the play is longer than its length band allows, or far shorter;
/// - who speaks: more than [maxSpeakers] speak, or a figure speaks although the commission
///   has none. A speaker the commission doesn't list by name is not a problem: a figure's name
///   that is a word of another language is said in the story's language ("Igel" plays
///   "Hedgehog"). Nor is a thing or the scenery that speaks: any figure may be given lines
///   (ADR-0015 as amended 2026-12-29, the reversal).
///
/// In a change round ([revising]) nothing is said about who says an own line: the family may
/// have asked for somebody else, and a repair would undo it.
List<String> playProblems(Play play, PlayCommission commission,
    {bool revising = false}) {
  final problems = <String>[];
  for (final line in lostOwnLines(play, commission)) {
    problems.add('the family\'s line "${line.text}" '
        '(${line.saidBy(narratorName)}) is missing or changed: say it word '
        'for word, in its order');
  }
  if (!revising) {
    for (final line in misgivenOwnLines(play, commission)) {
      problems.add(misgivenProblem(line.text, line.saidBy(narratorName)));
    }
  }
  final most = maxWordsOf(commission);
  if (play.words > most) {
    problems.add('the play has ${play.words} spoken words: at most '
        '${commission.askedLength.maxWords}; cut lines, keep the turn and the '
        'ending');
  }
  if (play.words < minWordsOf(commission)) {
    problems.add('the play has only ${play.words} spoken words: write the '
        'whole play, ${commission.askedLength.minWords} to '
        '${commission.askedLength.maxWords} spoken words');
  }
  if (play.scenes.length > maxPlayScenes) {
    problems.add('${play.scenes.length} scenes: at most $maxPlayScenes');
  }
  final speakers = speakersOf(play);
  if (commission.figures.isEmpty && speakers.isNotEmpty) {
    problems.add('there are no figures: only the narrator speaks');
  }
  if (speakers.length > maxSpeakers) {
    problems.add('${speakers.length} figures speak: at most $maxSpeakers');
  }
  return problems;
}

/// The repair's sentence for an own line said by somebody else than [saidBy].
String misgivenProblem(String text, String saidBy) =>
    'the family\'s line "$text" is said by the wrong speaker: it is said by '
    '$saidBy';
