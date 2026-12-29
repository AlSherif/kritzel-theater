// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math';

// The blind critic's reading file and its answer (plan new-cards, Decision 12). A fresh Fable
// subagent that has seen no card, prompt or arm name reads stories of the made-up set, numbered
// in a seeded shuffled order, each with its audience and language and nothing else, and writes
// a ranked critique with scores and, where pairs are listed, its picks. This file builds what
// the critic reads (the brief and the reading file), keeps the key (number → story) for the
// executing session, and reads the critic's numbers back. Run by hand through the test file
// (`dart run` would build the native libraries for the host first):
//
//     CRITIC_SELECTION=<selection.json> CRITIC_DIR=<out dir> flutter test \
//         test/eval/story_quality/critic_brief_test.dart --plain-name "by hand"
//     CRITIC_DIR=<out dir> flutter test … --plain-name "by hand"     (the numbers, once
//                                                                     scores.json is there)
//
// `selection.json` is local (below build/): `{"round": "...", "questions": {"little": "..."},
// "stories": [{"id", "file", "audience", "language", "arm"?}], "pairs": [["id", "id"]]}`.
// Everything written stays below build/ and is never committed; only numbers and short findings
// in our own words are.

/// The heads the critic scores, 1 to 5 each, in this order.
const criticHeads = [
  'suspense',
  'stakes',
  'change',
  'twistSetUp',
  'voice',
  'comicTiming',
  'stageUse',
];

/// One story handed to the critic. [id] and [arm] stay in the key; the critic sees only
/// [audience], [language] and [text].
final class CriticStory {
  const CriticStory({
    required this.id,
    required this.audience,
    required this.language,
    required this.text,
    this.arm,
    this.narrated = false,
    this.picture,
    this.order,
  });

  /// The whole order the play was written to (plan eval-inputs, `orderOf`): the family's wish
  /// or idea, its own lines with their speakers, the picture and who may speak. The audience
  /// and the language are told either way. Null: not told (the readings before the input
  /// check).
  final String? order;

  /// What the picture shows the play was written from, in a sentence (made-up drawings only);
  /// the critic reads it where a head asks about the picture ([buildCriticBrief]'s
  /// `moreHeads`). Null: not told.
  final String? picture;

  /// The play is a narrated play by its form (the owner, 2026-12-27): the narrator tells and
  /// the figures act without words. The critic is told so, as it is told the audience: a
  /// narrator who tells alone is a weakness only where figures who could speak stand silent.
  final bool narrated;

  final String id;
  final String audience;
  final String language;
  final String text;
  final String? arm;
}

/// What the critic gets ([brief], [reading]) and what stays with the executing session ([key]:
/// the critic's number of each story id).
final class CriticBrief {
  const CriticBrief(this.brief, this.reading, this.key, this.pairs,
      {this.moreHeads = const []});

  /// The heads asked beside [criticHeads] ([buildCriticBrief]'s `moreHeads`).
  final List<String> moreHeads;

  final String brief;
  final String reading;
  final Map<int, CriticStory> key;

  /// The listed pairs, by number, the lower number first.
  final List<(int, int)> pairs;

  Map<String, Object?> keyJson() => {
        'stories': {
          for (final e in key.entries)
            '${e.key}': {
              'id': e.value.id,
              if (e.value.arm != null) 'arm': e.value.arm,
              'audience': e.value.audience,
              'language': e.value.language,
              if (e.value.narrated) 'narrated': true,
            },
        },
        'pairs': [
          for (final (a, b) in pairs) [a, b],
        ],
      };
}

const _audienceWords = {
  'little': 'a very young child (about two to five) on a lap',
  'child': 'a child and the grown-up beside them',
  'teen': 'older children and teenagers',
  'adult': 'grown-ups',
};

/// The brief and the reading file for [stories], shuffled by [seed]. [pairs] lists stories that
/// answer the same request, by id. [questions] adds one plain question per audience to the
/// brief. Nothing of a story's id or arm reaches either text.
///
/// [moreHeads] are heads scored beside the seven, each with what it asks (the names check: the
/// seven read a play alone and have no place for a figure nobody can tell from the next, a
/// name left in another language, or the story every play of one picture tells). The seven
/// stay as they are, so their numbers compare with earlier readings.
CriticBrief buildCriticBrief(
  List<CriticStory> stories, {
  List<(String, String)> pairs = const [],
  Map<String, String> questions = const {},
  Map<String, String> moreHeads = const {},
  required int seed,
  required String critiquePath,
  required String scoresPath,
  required String readingPath,
}) {
  final ids = {for (final s in stories) s.id};
  if (ids.length != stories.length) throw ArgumentError('a story id twice');
  final order = [...stories]..shuffle(Random(seed));
  final key = {for (final (i, s) in order.indexed) i + 1: s};
  final number = {for (final e in key.entries) e.value.id: e.key};
  final numbered = <(int, int)>[];
  for (final (a, b) in pairs) {
    final x = number[a], y = number[b];
    if (x == null || y == null) throw ArgumentError('a pair names no story');
    numbered.add(x < y ? (x, y) : (y, x));
  }
  numbered.sort((p, q) => p.$1.compareTo(q.$1));

  final reading = StringBuffer()
    ..writeln('# Stories to read')
    ..writeln();
  for (final e in key.entries) {
    final s = e.value;
    reading
      ..writeln('## Story ${e.key}')
      ..writeln('Audience: ${_audienceWords[s.audience] ?? s.audience}. '
          'Language: ${s.language == 'de' ? 'German' : 'English'}.'
          '${s.narrated ? ' Form: a narrated play.' : ''}'
          '${s.picture == null ? '' : ' The picture it was written from: '
              '${s.picture}'}')
      ..writeln(
          s.order == null ? '' : '\nThe order it was written to:\n${s.order}')
      ..writeln()
      ..writeln(s.text.trim())
      ..writeln();
  }
  if (numbered.isNotEmpty) {
    reading
      ..writeln('# Pairs')
      ..writeln('Each of these two stories answers the same request:')
      ..writeln();
    for (final (a, b) in numbered) {
      reading.writeln('- Story $a and Story $b');
    }
  }

  final brief = StringBuffer()
    ..writeln('You are a critic of short plays for a paper-puppet theatre.')
    ..writeln()
    ..writeln('The theatre: cut-out figures from a child\'s drawing act on a '
        'small stage, with a narrator and spoken lines, while a family '
        'watches together. A play lasts 60 to 90 seconds; a few last two to '
        'three minutes. Lines in square brackets are stage business.')
    ..writeln()
    ..writeln('Read the file $readingPath and nothing else: no repository, no '
        'other file, no web. It holds ${stories.length} plays, each with its '
        'audience and language. Judge each as a piece for that audience, the '
        'German ones as German writing. Be a demanding reader: say plainly '
        'what works and what is weak, and why.')
    ..writeln()
    ..writeln('A narrator who explains while figures who could speak stand '
        'silent is a weakness. A play marked "Form: a narrated play" is '
        'different by design: there the narrator tells and the figures act '
        'without words, through movement, sounds and the stage. Do not count '
        'the narrator\'s share against such a play; judge whether the stage '
        'shows the story, whether the trouble, the stakes and the turn can '
        'be seen, and whether the narrator stays a step behind what the '
        'audience sees.')
    ..writeln();
  if (stories.any((s) => s.order != null)) {
    brief
      ..writeln('Each play has its order above it: who it was written for, '
          'what the family asked, the picture and who may speak. Judge the '
          'play as an answer to that order. Lines the family wrote itself '
          'had to be kept word for word and said by their speaker: do not '
          'count their wording against the writer. A figure the writer was '
          'told never speaks could not be given lines; say so where it '
          'costs the play, and do not blame the writer for it.')
      ..writeln();
  }
  brief
    ..writeln('Write two files.')
    ..writeln()
    ..writeln('1. $critiquePath, in English:')
    ..writeln('   - a ranking of all plays from best to weakest;')
    ..writeln('   - for each play two to four sentences on why it works or is '
        'weak, under these heads where they apply: suspense, stakes, the '
        'character\'s change, the twist\'s set-up, voice, comic timing, use '
        'of the stage; and a score from 1 (weak) to 5 (strong) per head;');
  if (moreHeads.isNotEmpty) {
    brief.writeln('   - for each play also a score from 1 to 5 under each of '
        'these heads, with a sentence where it is 1 or 2:');
    for (final MapEntry(key: head, value: asks) in moreHeads.entries) {
      brief.writeln('     - $head: $asks');
    }
  }
  if (numbered.isNotEmpty) {
    brief.writeln('   - for each listed pair, which play is the better one, '
        'with one reason;');
  }
  brief.writeln('   - at the end the three weaknesses you saw most often, each '
      'with how many plays show it, and the three best moments.');
  for (final audience in _audienceWords.keys) {
    if (questions[audience] case final q?) {
      if (stories.any((s) => s.audience == audience)) {
        brief.writeln('   - for the plays for ${_audienceWords[audience]}: $q');
      }
    }
  }
  brief
    ..writeln()
    ..writeln('2. $scoresPath, the same numbers as JSON and nothing else:')
    ..writeln('   {"ranking": [numbers, best first], "stories": [{"n": 1, '
        '"scores": {${[
      ...criticHeads,
      ...moreHeads.keys
    ].map((h) => '"$h": 3').join(', ')}}}], '
        '"pairs": [{"a": 1, "b": 2, "pick": 1}], "weaknesses": [{"what": '
        '"…", "stories": [numbers]}], "bestMoments": [{"n": 1, "what": "…"}]}')
    ..writeln('   Every play has an entry with all '
        '${moreHeads.isEmpty ? 'seven' : criticHeads.length + moreHeads.length} '
        'scores; "pairs" is empty when no pair is listed.');
  return CriticBrief(brief.toString(), reading.toString(), key, numbered,
      moreHeads: moreHeads.keys.toList());
}

/// The critic's numbers, read back from its scores file and the key.
final class Critique {
  /// The critic's `scores.json` against [brief]'s key: every story must be ranked once and
  /// carry all seven scores from 1 to 5; every listed pair must have a pick of one of its two.
  factory Critique.read(String json, CriticBrief brief) {
    final data = jsonDecode(json) as Map<String, Object?>;
    final ranking = [...data['ranking']! as List].cast<int>();
    if (ranking.toSet().length != ranking.length ||
        !ranking.toSet().containsAll(brief.key.keys) ||
        ranking.length != brief.key.length) {
      throw const FormatException('the ranking does not hold every story once');
    }
    final scores = <int, Map<String, int>>{};
    for (final entry in (data['stories']! as List).cast<Map>()) {
      final n = entry['n'] as int;
      final given = (entry['scores']! as Map).cast<String, Object?>();
      scores[n] = {
        for (final head in [...criticHeads, ...brief.moreHeads])
          head: switch (given[head]) {
            final int v when v >= 1 && v <= 5 => v,
            _ => throw FormatException('story $n: no score 1..5 for $head'),
          },
      };
    }
    if (!scores.keys.toSet().containsAll(brief.key.keys)) {
      throw const FormatException('a story has no scores');
    }
    final picks = <(int, int), int>{};
    for (final entry in (data['pairs'] as List? ?? const []).cast<Map>()) {
      final a = entry['a'] as int, b = entry['b'] as int;
      final pair = a < b ? (a, b) : (b, a);
      final pick = entry['pick'] as int;
      if (!brief.pairs.contains(pair) || (pick != a && pick != b)) {
        throw FormatException('no such pair or pick: $a, $b, $pick');
      }
      picks[pair] = pick;
    }
    if (picks.length != brief.pairs.length) {
      throw const FormatException('a listed pair has no pick');
    }
    final weaknesses = [
      for (final w in (data['weaknesses'] as List? ?? const []).cast<Map>())
        (
          what: w['what']! as String,
          stories: [...w['stories'] as List? ?? const []].cast<int>(),
        ),
    ];
    return Critique._(ranking, scores, picks, weaknesses, brief);
  }

  Critique._(
      this.ranking, this.scores, this.picks, this.weaknesses, CriticBrief brief)
      : _brief = brief;

  final CriticBrief _brief;

  /// The story numbers from best to weakest.
  final List<int> ranking;
  final Map<int, Map<String, int>> scores;

  /// The picked story number of each listed pair.
  final Map<(int, int), int> picks;
  final List<({String what, List<int> stories})> weaknesses;

  /// The mean score per head over the stories [where] keeps (all by default), two decimals.
  Map<String, double> means([bool Function(CriticStory)? where]) {
    final kept = [
      for (final e in _brief.key.entries)
        if (where == null || where(e.value)) scores[e.key]!,
    ];
    return {
      for (final head in [...criticHeads, ..._brief.moreHeads])
        head: kept.isEmpty
            ? double.nan
            : (kept.fold<int>(0, (a, s) => a + s[head]!) / kept.length * 100)
                    .round() /
                100,
    };
  }

  /// The mean rank (1 is best) of the stories [where] keeps.
  double meanRank(bool Function(CriticStory) where) {
    final ranks = [
      for (final (i, n) in ranking.indexed)
        if (where(_brief.key[n]!)) i + 1,
    ];
    return ranks.isEmpty
        ? double.nan
        : (ranks.fold<int>(0, (a, b) => a + b) / ranks.length * 10).round() /
            10;
  }

  /// How many listed pairs each arm won, by the arm of the picked story.
  Map<String, int> picksByArm() {
    final out = <String, int>{};
    for (final pick in picks.values) {
      final arm = _brief.key[pick]!.arm ?? '?';
      out[arm] = (out[arm] ?? 0) + 1;
    }
    return out;
  }

  /// The numbers that may be committed: no story's text, title or figure names.
  Map<String, Object?> numbers() => {
        'stories': _brief.key.length,
        'means': means(),
        'meansByArm': {
          for (final a in {for (final s in _brief.key.values) s.arm ?? '?'})
            a: means((s) => (s.arm ?? '?') == a),
        },
        'meansByAudience': {
          for (final a in {for (final s in _brief.key.values) s.audience})
            a: means((s) => s.audience == a),
        },
        'meanRankByArm': {
          for (final a in {for (final s in _brief.key.values) s.arm ?? '?'})
            a: meanRank((s) => (s.arm ?? '?') == a),
        },
        'meanRankByAudience': {
          for (final a in {for (final s in _brief.key.values) s.audience})
            a: meanRank((s) => s.audience == a),
        },
        'picksByArm': picksByArm(),
        'weaknessCounts': [for (final w in weaknesses) w.stories.length],
      };
}

/// Reads the selection file and its stories.
({
  List<CriticStory> stories,
  List<(String, String)> pairs,
  Map<String, String> questions,
  Map<String, String> moreHeads
}) readSelection(String path) {
  final data =
      jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
  return (
    stories: [
      for (final s in (data['stories']! as List).cast<Map>())
        CriticStory(
          id: s['id']! as String,
          audience: s['audience']! as String,
          language: s['language']! as String,
          arm: s['arm'] as String?,
          narrated: s['narrated'] as bool? ?? false,
          picture: s['picture'] as String?,
          order: s['order'] as String?,
          text: File(s['file']! as String).readAsStringSync(),
        ),
    ],
    pairs: [
      for (final p in (data['pairs'] as List? ?? const []).cast<List>())
        (p[0] as String, p[1] as String),
    ],
    questions: ((data['questions'] as Map?) ?? const {}).cast<String, String>(),
    moreHeads: ((data['moreHeads'] as Map?) ?? const {}).cast<String, String>(),
  );
}

/// Writes the brief, the reading file and the key of the selection at [selectionPath] below
/// [dir] (which must lie below build/: nothing of it is ever committed).
CriticBrief writeCriticFiles(String selectionPath, String dir,
    {int seed = 20261227}) {
  if (!dir.contains('build/')) {
    throw ArgumentError('the critic\'s files stay below build/');
  }
  final brief = _build(readSelection(selectionPath), dir, seed);
  Directory(dir).createSync(recursive: true);
  if (File(selectionPath).absolute.path !=
      File('$dir/selection.json').absolute.path) {
    File(selectionPath).copySync('$dir/selection.json');
  }
  File('$dir/brief.md').writeAsStringSync(brief.brief);
  File('$dir/reading.md').writeAsStringSync(brief.reading);
  File('$dir/key.json').writeAsStringSync(const JsonEncoder.withIndent(' ')
      .convert({'seed': seed, ...brief.keyJson()}));
  return brief;
}

/// The numbers of the critique in [dir] (its `scores.json` against its key).
Map<String, Object?> criticNumbers(String dir) {
  final seed = (jsonDecode(File('$dir/key.json').readAsStringSync())
      as Map<String, Object?>)['seed']! as int;
  final brief = _build(readSelection('$dir/selection.json'), dir, seed);
  return Critique.read(File('$dir/scores.json').readAsStringSync(), brief)
      .numbers();
}

CriticBrief _build(
        ({
          List<CriticStory> stories,
          List<(String, String)> pairs,
          Map<String, String> questions,
          Map<String, String> moreHeads
        }) selection,
        String dir,
        int seed) =>
    buildCriticBrief(selection.stories,
        pairs: selection.pairs,
        questions: selection.questions,
        moreHeads: selection.moreHeads,
        seed: seed,
        critiquePath: '$dir/critique.md',
        scoresPath: '$dir/scores.json',
        readingPath: '$dir/reading.md');
