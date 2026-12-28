// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'critic_brief.dart';
import 'matrix.dart';

// The blind critic's reading file (plan new-cards, Decision 12): what the critic reads holds no
// cell, arm, card or model word, the order is seeded, and its numbers read back through the key.

List<CriticStory> _stories() => [
      for (final (i, id) in [
        'C-flash~tone-unbearablyBoring__birthday-table',
        'N~pair-serious-detective__night-camp-with-moon',
        'R~pair-serious-detective__night-camp-with-moon',
        'C-full~genre-slapstick__sea-animals-in-tanks',
        'N~idea-hideAndSeek__tadpole-family',
        'R~idea-hideAndSeek__tadpole-family',
      ].indexed)
        CriticStory(
          id: id,
          arm: id.split('~').first,
          audience: ['child', 'teen', 'teen', 'adult', 'little', 'little'][i],
          language: i.isEven ? 'de' : 'en',
          // One play is a narrated play by its form (plan new-cards, Decision 15).
          narrated: i == 3,
          text: 'Title $i\n\nScene 1\nNarrator: Line $i.\n[the cat hides]\n',
        ),
    ];

CriticBrief _brief({int seed = 7}) => buildCriticBrief(_stories(),
    pairs: [
      (
        'R~pair-serious-detective__night-camp-with-moon',
        'N~pair-serious-detective__night-camp-with-moon'
      ),
      (
        'N~idea-hideAndSeek__tadpole-family',
        'R~idea-hideAndSeek__tadpole-family'
      ),
    ],
    questions: {
      'little': 'could a three-year-old follow it and laugh?',
      'child': 'never asked: no question for an audience without one',
    }..remove('child'),
    seed: seed,
    critiquePath: 'build/x/critique.md',
    scoresPath: 'build/x/scores.json',
    readingPath: 'build/x/reading.md');

void main() {
  test('the brief and the reading file hold no cell, arm, card or model word',
      () {
    final brief = _brief();
    final matrix = Matrix.load();
    final cards = (jsonDecode(
            File('test/eval/story_quality/cards/cards.json').readAsStringSync())
        as Map<String, Object?>)['cards']! as List;
    final words = {
      // Every tone, genre and idea id, every cell id, every draft card id.
      ...matrix.tones, ...matrix.genres, ...matrix.ideas,
      for (final cell in matrix.cells) cell.id,
      for (final card in cards.cast<Map>()) card['id'] as String,
      // Arms, decks, drawings, models, rounds.
      'C-flash', 'C-full', 'N~', 'R~', 'arm', 'deck', 'cards-2', 'pass-1',
      'pipeline', 'round', 'prompt', 'Gemini', 'Flash', 'muse', 'model',
      'birthday-table', 'night-camp-with-moon', 'sea-animals-in-tanks',
      'tadpole-family', 'craft', 'card',
    }..removeAll(
        {'plan', 'play', 'stage', 'child', 'teen', 'adult', 'de', 'en'});
    for (final text in [brief.brief, brief.reading]) {
      for (final word in words) {
        expect(
            RegExp('(?<![A-Za-z])${RegExp.escape(word)}(?![a-z])')
                .hasMatch(text),
            isFalse,
            reason: word);
      }
    }
    // What it does hold: each story once, with its audience and language, and the pairs.
    expect(RegExp(r'^## Story \d+$', multiLine: true).allMatches(brief.reading),
        hasLength(6));
    expect(brief.reading, contains('a very young child'));
    expect(brief.reading, contains('Language: German.'));
    expect(
        RegExp(r'^- Story \d+ and Story \d+$', multiLine: true)
            .allMatches(brief.reading),
        hasLength(2));
    expect(brief.brief, contains('could a three-year-old follow it'));
    expect(brief.brief, contains('nothing else'));
    // A narrated play is marked as one, and the brief says how to read it: the narrator's
    // share is a weakness only where figures who could speak stand silent.
    expect('Form: a narrated play.'.allMatches(brief.reading), hasLength(1));
    expect(brief.brief, contains('figures who could speak stand silent'));
    expect(brief.brief, contains('Do not count the narrator\'s share'));
    final marked = (brief.keyJson()['stories']! as Map)
        .values
        .where((s) => (s as Map)['narrated'] == true);
    expect(marked, hasLength(1));
  });

  test('the order is seeded, and the key maps every number to its story', () {
    final a = _brief(), b = _brief(), c = _brief(seed: 8);
    expect(a.reading, b.reading);
    expect(a.reading, isNot(c.reading));
    expect({for (final s in a.key.values) s.id},
        {for (final s in _stories()) s.id});
    expect(a.key.keys, [1, 2, 3, 4, 5, 6]);
    final key = a.keyJson();
    expect((key['stories']! as Map)['1'], containsPair('arm', isNotNull));
    for (final (x, y) in a.pairs) {
      expect(x, lessThan(y));
      expect(a.key[x]!.id.split('~').last, a.key[y]!.id.split('~').last);
    }
  });

  test('the critic\'s numbers read back through the key', () {
    final brief = _brief();
    final scores = {
      'ranking': [for (var n = 6; n >= 1; n--) n],
      'stories': [
        for (var n = 1; n <= 6; n++)
          {
            'n': n,
            'scores': {for (final head in criticHeads) head: n.clamp(1, 5)},
          },
      ],
      'pairs': [
        for (final (a, b) in brief.pairs)
          {'a': a, 'b': b, 'pick': brief.key[a]!.arm == 'N' ? a : b},
      ],
      'weaknesses': [
        {
          'what': 'the turn is announced early',
          'stories': [1, 2, 3]
        },
      ],
    };
    final critique = Critique.read(jsonEncode(scores), brief);
    expect(critique.picksByArm(), {'N': 2});
    expect(critique.means()['suspense'], closeTo(3.33, 0.01));
    final numbers = critique.numbers();
    expect(numbers['stories'], 6);
    expect((numbers['meansByAudience']! as Map).keys,
        containsAll(['little', 'child', 'teen', 'adult']));
    expect(numbers['weaknessCounts'], [3]);
    // Nothing of a story's text is in the numbers.
    expect(jsonEncode(numbers), isNot(contains('Title')));
  });

  test('more heads are asked, scored and read back; the seven stay', () {
    final brief = buildCriticBrief([
      for (final s in _stories())
        CriticStory(
            id: s.id,
            audience: s.audience,
            language: s.language,
            text: s.text,
            arm: s.arm,
            picture: 'a table and a dog.'),
    ],
        moreHeads: const {
          'names': 'can you tell the figures apart?'
        },
        seed: 7,
        critiquePath: 'build/x/critique.md',
        scoresPath: 'build/x/scores.json',
        readingPath: 'build/x/reading.md');
    expect(brief.brief, contains('- names: can you tell the figures apart?'));
    expect(brief.brief, contains('"stageUse": 3, "names": 3'));
    expect(brief.brief, contains('all 8 scores'));
    expect(brief.reading,
        contains('The picture it was written from: a table and a dog.'));
    Map<String, Object?> scores({bool names = true}) => {
          'ranking': [for (final n in brief.key.keys) n],
          'stories': [
            for (final n in brief.key.keys)
              {
                'n': n,
                'scores': {
                  for (final head in criticHeads) head: 3,
                  if (names) 'names': n.isEven ? 1 : 5,
                },
              },
          ],
          'pairs': const <Object>[],
        };
    final critique = Critique.read(jsonEncode(scores()), brief);
    expect(critique.means()['names'], 3);
    expect(critique.means()['voice'], 3);
    expect(() => Critique.read(jsonEncode(scores(names: false)), brief),
        throwsFormatException);
    // Without more heads the brief is the one of the rounds before.
    expect(_brief().brief, contains('all seven scores'));
    expect(_brief().reading, isNot(contains('The picture')));
  });

  test('a critique that skips a story, a score or a pick is refused', () {
    final brief = _brief();
    Map<String, Object?> good() => {
          'ranking': [1, 2, 3, 4, 5, 6],
          'stories': [
            for (var n = 1; n <= 6; n++)
              {
                'n': n,
                'scores': {for (final head in criticHeads) head: 3},
              },
          ],
          'pairs': [
            for (final (a, b) in brief.pairs) {'a': a, 'b': b, 'pick': a},
          ],
        };
    expect(Critique.read(jsonEncode(good()), brief).picks, hasLength(2));
    expect(
        () => Critique.read(
            jsonEncode(good()..['ranking'] = [1, 2, 3, 4, 5]), brief),
        throwsFormatException);
    expect(() => Critique.read(jsonEncode(good()..['pairs'] = []), brief),
        throwsFormatException);
    final noScore = good();
    ((noScore['stories']! as List)[2] as Map)['scores'] = {'suspense': 9};
    expect(
        () => Critique.read(jsonEncode(noScore), brief), throwsFormatException);
  });

  // By hand: the reading files of a selection, or the numbers of a critique (see
  // critic_brief.dart). Everything stays below build/.
  final dir = Platform.environment['CRITIC_DIR'];
  test('by hand: the critic\'s files, or its numbers', () {
    final selection = Platform.environment['CRITIC_SELECTION'];
    if (selection != null) {
      final brief = writeCriticFiles(selection, dir!);
      // ignore: avoid_print
      print('${brief.key.length} stories, ${brief.pairs.length} pairs in $dir');
    } else {
      // ignore: avoid_print
      print(const JsonEncoder.withIndent(' ').convert(criticNumbers(dir!)));
    }
  }, skip: dir == null ? 'needs CRITIC_DIR' : false);
}
