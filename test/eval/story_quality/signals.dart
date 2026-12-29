// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart';

import 'story_text.dart';

// The story-quality harness's free signals (plan quality-harness, T1): what code alone can say
// about a story, with no AI and no cost. They don't say a story is good; they count the habits
// the diagnosis of 2026-12-26 found in the boring ones (the cheer at the end, lines that
// announce the next stage direction, a narrator who tells it all, stories of one cell that
// echo each other) and what a stage needs (something to watch near a line). Read next to the
// judges' verdicts, never alone.

/// One of the last three lines cheers: the group ending the diagnosis found in 23 of the 39
/// committed stories. The plan's words plus `happily` ("happily ever after"), which the
/// diagnosis counted: without it the sample stories give 11, not its 12.
final cheerPattern = RegExp(
    r'hurra|hooray|hurray|zusammen|together|feiern|celebrate|glücklich|happy|happily',
    caseSensitive: false);

final _announceTimeDe = RegExp(r'\b(jetzt|nun|zuerst|dann)\b');
final _announceVerbDe =
    RegExp(r'\b(ich|wir)\s+(gehe|gehen|werde|werden|mache|machen)\b|'
        r'\b(gehe|gehen|werde|werden|mache|machen)\s+(ich|wir)\b');
final _announceEn = RegExp(
    r"(^|[.!?]\s+)(i['’]ll|i will|i am going to|i['’]m going to|let['’]s)\b");

/// Whether a role's line announces what it is about to do instead of doing it: German "Ich gehe
/// jetzt …", "Zuerst gehe ich …", "Wir machen dann …" (a first-person `gehen`, `werden` or
/// `machen` with `jetzt`, `nun`, `zuerst` or `dann`), English a sentence that starts with
/// "I'll", "I will", "I am going to" or "Let's".
bool isAnnounceLine(String text) {
  final lower = text.toLowerCase();
  return (_announceVerbDe.hasMatch(lower) && _announceTimeDe.hasMatch(lower)) ||
      _announceEn.hasMatch(lower);
}

/// English words that mark an English phrase in a German text ("Happy Birthday! Der Kuchen ist
/// gerettet."): everyday words and function words with no German word of the same spelling,
/// without the ones the Duden has taken in (okay, cool, wow, happy, sorry, hi, hey, bye, yeah,
/// super, party, baby, team, star, fair, fit, top), which are German by now.
const englishMarkers = {
  'birthday', 'hello', 'please', 'thanks', 'thank', 'yes', 'surprise', //
  'friend', 'friends', 'together', 'hooray', 'hurray', 'great', 'awesome',
  'welcome', 'goodbye', 'good', 'morning', 'night', 'everybody', 'everyone',
  'love', 'little', 'look', 'come', 'what', 'where', 'the', 'and', 'you',
  'we', 'with', 'this', 'that', 'is', 'are', 'my', 'your', 'let', 'go',
};

final _word = RegExp(r"[\p{L}]+(?:['’][\p{L}]+)?", unicode: true);

/// The words of [text], lower case, without punctuation.
List<String> tokensOf(String text) =>
    [for (final m in _word.allMatches(text.toLowerCase())) m[0]!];

/// Words that carry no plot (articles, pronouns, auxiliaries; German and English): left out of
/// the repeated-token ratio and the plot echo.
const stopWords = {
  // German
  'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem',
  'einer', 'und', 'oder', 'aber', 'ich', 'du', 'er', 'sie', 'es', 'wir',
  'ihr', 'mich', 'dich', 'sich', 'uns', 'euch', 'mir', 'dir', 'ihm', 'ihn',
  'ist', 'sind', 'bin', 'bist', 'war', 'hat', 'habe', 'haben', 'hast',
  'wird', 'werden', 'nicht', 'kein', 'keine', 'in', 'im', 'an', 'am', 'auf',
  'zu', 'zum', 'zur', 'mit', 'von', 'vom', 'für', 'aus', 'bei', 'nach',
  'so', 'da', 'dann', 'jetzt', 'nun', 'noch', 'schon', 'auch', 'nur', 'ja',
  'nein', 'oh', 'ach', 'wie', 'was', 'wer', 'wo', 'wenn', 'dass', 'als',
  'mein', 'meine', 'dein', 'deine', 'sein', 'seine', 'unser', 'unsere',
  'hier', 'dort', 'sehr', 'ganz', 'mal', 'doch', 'denn', 'man', 'alle',
  // English
  'the', 'a', 'and', 'or', 'but', 'i', 'you', 'he', 'she', 'it', 'we',
  'they', 'me', 'him', 'her', 'us', 'them', 'is', 'are', 'were',
  'be', 'been', 'has', 'have', 'had', 'do', 'does', 'did', 'will', 'not',
  'no', 'yes', 'of', 'to', 'at', 'on', 'with', 'for', 'from', 'by', 'now',
  'then', 'there', 'here', 'this', 'that', 'what', 'who', 'where', 'when',
  'my', 'your', 'his', 'its', 'our', 'their', 'very', 'too', 'just', 'all',
  "i'll", "i'm", "it's", "let's", "don't", "can't", 'can',
};

/// The words of [text] that carry plot ([tokensOf] without [stopWords]).
List<String> contentWords(String text) => [
      for (final t in tokensOf(text))
        if (!stopWords.contains(t)) t,
    ];

/// What the code says about one story.
final class StorySignals {
  StorySignals({
    required this.id,
    required this.language,
    required this.valid,
    required this.playSeconds,
    required this.scenes,
    required this.lines,
    required this.spokenWords,
    required this.narratorLines,
    required this.linesPerRole,
    required this.linesWithAction,
    required this.cheerEnding,
    required this.announceLines,
    required this.repeatedTokenRatio,
    required this.englishWords,
    required this.verse,
  });

  final String id;
  final String language;

  /// The script passes `validateScript`: the theater would play it.
  final bool valid;

  /// Estimated play time (`estimateLength`).
  final double playSeconds;
  final int scenes;

  /// Spoken lines, the narrator's included.
  final int lines;

  /// Words of the spoken lines, split at white space (as the play-time estimate counts them).
  final int spokenWords;
  final int narratorLines;

  /// Lines per speaking role, by the role's name.
  final Map<String, int> linesPerRole;

  /// Lines with a stage action within one step (the step before or after, or in the same
  /// group).
  final int linesWithAction;

  /// One of the last three lines matches [cheerPattern].
  final bool cheerEnding;

  /// Role lines that announce the next action ([isAnnounceLine]).
  final int announceLines;

  /// The share of content words that repeat an earlier one: 1 − distinct ÷ all.
  final double repeatedTokenRatio;

  /// In a German story, the [englishMarkers] found (each once, in order); empty for an English
  /// story.
  final List<String> englishWords;

  /// The rough verse check over the lines.
  final VerseSignals verse;

  int get speakingRoles => linesPerRole.length;
  double get narratorShare => lines == 0 ? 0 : narratorLines / lines;
  double get actionShare => lines == 0 ? 0 : linesWithAction / lines;

  Map<String, Object?> toJson() => {
        'id': id,
        'language': language,
        'valid': valid,
        'playSeconds': _round(playSeconds, 1),
        'scenes': scenes,
        'lines': lines,
        'spokenWords': spokenWords,
        'narratorLines': narratorLines,
        'speakingRoles': speakingRoles,
        'linesWithAction': linesWithAction,
        'cheerEnding': cheerEnding,
        'announceLines': announceLines,
        'repeatedTokenRatio': _round(repeatedTokenRatio, 3),
        'englishWords': englishWords,
        'rhymeShare': _round(verse.rhymeShare, 3),
        'beatShare': _round(verse.beatShare, 3),
      };
}

double _round(double value, int digits) =>
    double.parse(value.toStringAsFixed(digits));

/// A rough rhyme and beat check: of the verse lines (each spoken line split at line breaks and
/// " / "), the share whose end sound comes back within two lines before or after
/// ([rhymeShare]), and the share of neighbouring lines whose syllable counts differ by at most
/// one ([beatShare]). Rough on purpose: prose scores low on both, clapped verse high; it can't
/// tell good verse from doggerel.
final class VerseSignals {
  const VerseSignals(this.verseLines, this.rhymeShare, this.beatShare);

  final int verseLines;
  final double rhymeShare;
  final double beatShare;
}

const _vowels = 'aeiouyäöü';

/// The end sound of a verse line: its last word from the last vowel group on, or from the vowel
/// group before a weak last syllable (`e`, `en`, `er`, `el`, `es`), so that `Ameisen` and
/// `reisen` rhyme (`eisen`) and `reisen` and `laufen` don't.
String endSound(String line) {
  final words = tokensOf(line);
  if (words.isEmpty) return '';
  final word = words.last.replaceAll('ß', 'ss').replaceAll('y', 'i');
  // Vowel group starts, last first.
  final starts = <int>[];
  for (var i = 0; i < word.length; i++) {
    final vowel = _vowels.contains(word[i]);
    final before = i > 0 && _vowels.contains(word[i - 1]);
    if (vowel && !before) starts.add(i);
  }
  if (starts.isEmpty) return word;
  var at = starts.last;
  final tail = word.substring(at);
  // A weak last syllable rhymes from the syllable before it.
  if (starts.length > 1 && const {'e', 'en', 'er', 'el', 'es'}.contains(tail)) {
    at = starts[starts.length - 2];
  }
  return word.substring(at);
}

/// The syllables of [line], counted as vowel groups.
int syllablesOf(String line) {
  var count = 0;
  for (final word in tokensOf(line)) {
    var inGroup = false;
    var groups = 0;
    for (var i = 0; i < word.length; i++) {
      final vowel = _vowels.contains(word[i]);
      if (vowel && !inGroup) groups++;
      inGroup = vowel;
    }
    count += groups == 0 ? 1 : groups;
  }
  return count;
}

/// The verse check over spoken [lines].
VerseSignals verseSignals(Iterable<String> lines) {
  final verse = [
    for (final line in lines)
      for (final part in line.split(RegExp(r'\n|\s/\s')))
        if (part.trim().isNotEmpty) part.trim(),
  ];
  if (verse.length < 2) return VerseSignals(verse.length, 0, 0);
  final sounds = [for (final v in verse) endSound(v)];
  final ends = [for (final v in verse) tokensOf(v).lastOrNull ?? ''];
  var rhymed = 0;
  for (var i = 0; i < verse.length; i++) {
    for (var j = i - 2; j <= i + 2; j++) {
      if (j == i || j < 0 || j >= verse.length) continue;
      // The same word twice is a repeat, not a rhyme.
      if (sounds[i].length >= 2 &&
          sounds[i] == sounds[j] &&
          ends[i] != ends[j]) {
        rhymed++;
        break;
      }
    }
  }
  final syllables = [for (final v in verse) syllablesOf(v)];
  var even = 0;
  for (var i = 1; i < verse.length; i++) {
    if ((syllables[i] - syllables[i - 1]).abs() <= 1) even++;
  }
  return VerseSignals(
      verse.length, rhymed / verse.length, even / (verse.length - 1));
}

/// The signals of [story].
StorySignals signalsOf(StoryFile story) {
  final script = story.script;
  final lines = spokenLines(script, language: story.language);
  final perRole = <String, int>{};
  for (final line in lines) {
    if (!line.narrator) {
      perRole[line.speaker] = (perRole[line.speaker] ?? 0) + 1;
    }
  }
  var withAction = 0;
  void count(List<TimelineStep> steps) {
    for (final (i, step) in steps.indexed) {
      final near = (i > 0 && isStageAction(steps[i - 1])) ||
          (i + 1 < steps.length && isStageAction(steps[i + 1]));
      switch (step) {
        case SayStep():
          if (near) withAction++;
        case TogetherStep(steps: final children):
          final inGroup = children.any(isStageAction);
          for (final child in children) {
            if (child is SayStep && (near || inGroup)) withAction++;
          }
        default:
      }
    }
  }

  for (final scene in script.scenes) {
    count(scene.travel?.during ?? const []);
    count(scene.timeline);
  }
  final content = [for (final l in lines) ...contentWords(l.text)];
  final english = <String>[];
  if (story.language == 'de') {
    for (final l in lines) {
      for (final t in tokensOf(l.text)) {
        if (englishMarkers.contains(t) && !english.contains(t)) english.add(t);
      }
    }
  }
  return StorySignals(
    id: story.id,
    language: story.language,
    valid: validateScript(script) is ValidScript,
    playSeconds:
        estimateLength(script).inMilliseconds / Duration.millisecondsPerSecond,
    scenes: script.scenes.length,
    lines: lines.length,
    spokenWords: lines.fold(
        0,
        (n, l) =>
            n +
            (l.text.trim().isEmpty
                ? 0
                : l.text.trim().split(RegExp(r'\s+')).length)),
    narratorLines: lines.where((l) => l.narrator).length,
    linesPerRole: perRole,
    linesWithAction: withAction,
    cheerEnding: lines
        .skip(lines.length > 3 ? lines.length - 3 : 0)
        .any((l) => cheerPattern.hasMatch(l.text)),
    announceLines:
        lines.where((l) => !l.narrator && isAnnounceLine(l.text)).length,
    repeatedTokenRatio:
        content.isEmpty ? 0 : 1 - content.toSet().length / content.length,
    englishWords: english,
    verse: verseSignals(lines.map((l) => l.text)),
  );
}

/// The content-word bigrams of a story's spoken text.
Set<String> plotBigrams(StoryFile story) {
  final words = [
    for (final l in spokenLines(story.script)) ...contentWords(l.text),
  ];
  return {
    for (var i = 0; i + 1 < words.length; i++) '${words[i]} ${words[i + 1]}',
  };
}

/// How alike two stories' wording is: the Jaccard index of their [plotBigrams] (0 = nothing
/// shared, 1 = the same text).
double wordOverlap(StoryFile a, StoryFile b) {
  final x = plotBigrams(a), y = plotBigrams(b);
  if (x.isEmpty && y.isEmpty) return 0;
  final shared = x.intersection(y).length;
  return shared / (x.length + y.length - shared);
}

/// The plot echo of [stories] of one cell (the same tone, genre or idea on different drawings,
/// or several answers to one request): the mean [wordOverlap] over every pair; 0 for fewer
/// than two. Stories in different languages share no words, so a cell is compared per language.
double plotEcho(List<StoryFile> stories) {
  var sum = 0.0, pairs = 0;
  for (var i = 0; i < stories.length; i++) {
    for (var j = i + 1; j < stories.length; j++) {
      if (stories[i].language != stories[j].language) continue;
      sum += wordOverlap(stories[i], stories[j]);
      pairs++;
    }
  }
  return pairs == 0 ? 0 : sum / pairs;
}

/// The middle value of [values] (the mean of the two middle ones for an even count); 0 for none.
double median(Iterable<num> values) {
  final sorted = [...values]..sort();
  if (sorted.isEmpty) return 0;
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid].toDouble()
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// The signals of a set of stories, as the report shows them.
final class SetSignals {
  SetSignals(List<StorySignals> stories) : stories = List.unmodifiable(stories);

  final List<StorySignals> stories;

  int get count => stories.length;
  int get valid => stories.where((s) => s.valid).length;
  double get medianSpokenWords => median(stories.map((s) => s.spokenWords));
  int get minSpokenWords =>
      stories.map((s) => s.spokenWords).reduce((a, b) => a < b ? a : b);
  int get maxSpokenWords =>
      stories.map((s) => s.spokenWords).reduce((a, b) => a > b ? a : b);
  double get medianLines => median(stories.map((s) => s.lines));
  double get medianRoles => median(stories.map((s) => s.speakingRoles));
  double get medianPlaySeconds => median(stories.map((s) => s.playSeconds));

  /// The mean of the stories' narrator shares.
  double get narratorShare => _mean(stories.map((s) => s.narratorShare));
  double get actionShare => _mean(stories.map((s) => s.actionShare));
  int get cheerEndings => stories.where((s) => s.cheerEnding).length;
  int get withAnnounceLines => stories.where((s) => s.announceLines > 0).length;
  int get announceLines => stories.fold(0, (n, s) => n + s.announceLines);
  double get repeatedTokenRatio =>
      _mean(stories.map((s) => s.repeatedTokenRatio));
  int get germanWithEnglish =>
      stories.where((s) => s.englishWords.isNotEmpty).length;

  Map<String, Object?> toJson() => {
        'stories': count,
        'valid': valid,
        'medianSpokenWords': medianSpokenWords,
        'minSpokenWords': minSpokenWords,
        'maxSpokenWords': maxSpokenWords,
        'medianLines': medianLines,
        'medianSpeakingRoles': medianRoles,
        'medianPlaySeconds': _round(medianPlaySeconds, 1),
        'narratorShare': _round(narratorShare, 3),
        'actionShare': _round(actionShare, 3),
        'cheerEndings': cheerEndings,
        'storiesWithAnnounceLines': withAnnounceLines,
        'announceLines': announceLines,
        'repeatedTokenRatio': _round(repeatedTokenRatio, 3),
        'germanStoriesWithEnglish': germanWithEnglish,
      };
}

double _mean(Iterable<double> values) {
  final list = values.toList();
  return list.isEmpty ? 0 : list.reduce((a, b) => a + b) / list.length;
}

// ---------------------------------------------------------------------------------------------
// Per drawing (plan eval-inputs, after the input check of 2026-12-29): what a judge who reads
// one play at a time cannot see. A count that is the same in every arm of a run points at the
// input, not at the writer.

/// Whether only the narrator speaks in [story] (a story without any line is none).
bool narratorOnly(StoryFile story) {
  final lines = spokenLines(story.script, language: story.language);
  return lines.isNotEmpty && lines.every((l) => l.narrator);
}

/// The roles of [story] that speak although their figure is a thing: a cast member with a line
/// whose figure id is in [things] (the drawing's figures that are no actors), by role name.
List<String> thingsWithLines(StoryFile story, Set<String> things) {
  final speaking = <RoleId>{};
  void walk(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case SayStep(speaker: RoleSpeaker(:final role)):
          speaking.add(role);
        case TogetherStep(:final steps):
          walk(steps);
        default:
      }
    }
  }

  for (final scene in story.script.scenes) {
    walk(scene.travel?.during ?? const []);
    walk(scene.timeline);
  }
  return [
    for (final member in story.script.cast)
      if (speaking.contains(member.id) &&
          things.contains(member.figure.toString()))
        member.name,
  ];
}

/// How alike the plays of one drawing in one language are: the three plot words most of them
/// share, and the share of plays that have all three.
final class Sameness {
  const Sameness(this.stories, this.marks, this.withAllMarks);

  final int stories;

  /// The three commonest plot words with the number of plays each stands in.
  final List<(String word, int plays)> marks;

  /// The plays that have all of [marks].
  final int withAllMarks;

  /// [withAllMarks] of [stories]; 0 for fewer than three plays (no sameness to speak of).
  double get share => stories < 3 ? 0 : withAllMarks / stories;
}

/// The sameness of [texts] (the plays of one drawing in one language, spoken lines and stage
/// business). [given] are words the order itself brings (the figures' names and kinds, the
/// title, the setting, a typed wish): they are in every play by right and are no mark. A word
/// counts as its first six letters, so "candle" and "candles", "Kerze" and "Kerzen" are one.
Sameness samenessOf(Iterable<String> texts,
    {Iterable<String> given = const []}) {
  String stem(String word) => word.length > 6 ? word.substring(0, 6) : word;
  final skip = {
    for (final text in given) ...contentWords(text).map(stem),
  };
  final plays = [
    for (final text in texts)
      {
        for (final word in contentWords(text))
          if (word.length > 3 && !skip.contains(stem(word))) stem(word),
      },
  ];
  final counts = <String, int>{};
  for (final play in plays) {
    for (final word in play) {
      counts[word] = (counts[word] ?? 0) + 1;
    }
  }
  final top = counts.entries.toList()
    ..sort((a, b) => b.value != a.value
        ? b.value.compareTo(a.value)
        : a.key.compareTo(b.key));
  final marks = [for (final e in top.take(3)) (e.key, e.value)];
  return Sameness(
      plays.length,
      marks,
      marks.length < 3
          ? 0
          : plays
              .where((play) => marks.every((m) => play.contains(m.$1)))
              .length);
}
