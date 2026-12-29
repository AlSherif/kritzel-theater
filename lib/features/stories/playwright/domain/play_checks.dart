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

/// The own lines of [commission] that [play] doesn't say word for word in their order: looked
/// for one after the other among the play's lines (a line is found when a spoken text equals
/// it, blanks around it aside). Empty when every line is kept.
List<CommissionLine> lostOwnLines(Play play, PlayCommission commission) {
  final spoken = [for (final line in play.lines) line.text.trim()];
  final lost = <CommissionLine>[];
  var at = 0;
  for (final line in commission.ownLines) {
    final found = spoken.indexWhere((s) => s == line.text.trim(), at);
    if (found < 0) {
      lost.add(line);
    } else {
      at = found + 1;
    }
  }
  return lost;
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
/// - an own line of the family's is missing or changed;
/// - the play is longer than its length band allows, or far shorter;
/// - who speaks: a thing without a voice speaks, more than [maxSpeakers] speak, or a figure speaks
///   although the commission has none. A speaker the commission doesn't list by name is not a
///   problem: a figure's name that is a word of another language is said in the story's
///   language ("Igel" plays "Hedgehog").
List<String> playProblems(Play play, PlayCommission commission) {
  final problems = <String>[];
  for (final line in lostOwnLines(play, commission)) {
    problems.add('the family\'s line "${line.text}" '
        '(${line.speaker ?? narratorName}) is missing or changed: say it word '
        'for word, in its order');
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
  final things = {
    for (final figure in commission.figures)
      if (!figure.speaks) figure.name.toLowerCase(),
  };
  for (final speaker in speakers) {
    if (things.contains(speaker.toLowerCase())) {
      problems.add('"$speaker" is a thing and has no lines: it acts, and the '
          'narrator says what it does');
    }
  }
  return problems;
}
