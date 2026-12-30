// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'fake_judges.dart';
import 'judges.dart';
import 'pairs_page.dart';
import 'story_text.dart';

// The owner's pairs page, dry (plan quality-harness, T5): twelve pairs, blind, nothing loaded
// from outside, German and English labels, a layout for a phone and a desktop, and a result
// code that round-trips. The page's own script is checked by hand in a browser (it is the same
// check sum as `checkOf`; the test holds the two texts together).

void main() {
  List<StoryPair> pairs() {
    final ours = fakeTexts(TextGroup.story, ownerPairs,
        writer: 'meta/muse-ember-1.1', words: 60);
    final theirs = [
      for (final (i, text) in fakeTexts(TextGroup.story, ownerPairs,
              writer: 'anthropic/claude-sonnet-5.5', words: 64)
          .indexed)
        JudgedText(
          id: 'new-$i',
          group: text.group,
          language: i.isEven ? 'de' : 'en',
          title: 'Other <$i> & co',
          text:
              'Other <$i> & co\n\nErzähler: Die Katze sagt: Miau.\nKatze: Miau!\n',
          stageText:
              'Other <$i> & co\n\nScene 1 (rain, night)\n[Katze comes in from the left]\nKatze: Miau!\n',
          figures: text.figures,
          writer: text.writer,
          cell: 'tone-funny',
        ),
    ];
    return [for (var i = 0; i < ownerPairs; i++) StoryPair(ours[i], theirs[i])];
  }

  const differs = 'the deck <2> the story was written with';
  List<PairInput> inputsOf(List<StoryPair> pairs) => [
        for (final (i, _) in pairs.indexed)
          PairInput([
            ('Drawing', 'drawing-$i'),
            ('Request', 'A <cake> & a dog'),
            ('Audience', 'child'),
            ('Genre', ''),
          ]),
      ];
  PairsPage pageOf(List<StoryPair> pairs,
          {String round = 'r0', bool staged = true, int samples = 1}) =>
      pairsPage(
          round: round,
          pairs: pairs,
          inputs: inputsOf(pairs),
          differs: differs,
          samples: samples,
          staged: staged);
  String heard0() => pageOf(pairs(), staged: false).html;

  test('the page shows twelve pairs side by side, one tap each', () {
    final page = pageOf(pairs());
    expect('<section class="pair"'.allMatches(page.html), hasLength(12));
    expect('<article class="side"'.allMatches(page.html), hasLength(24));
    expect(RegExp(r'<button type="button" class="pick"').allMatches(page.html),
        hasLength(24));
    expect(() => pageOf(pairs().sublist(1)), throwsArgumentError);
    expect(() => pageOf(pairs(), round: 'r 0'), throwsArgumentError);
  });

  test(
      'the page is blind: no id, writer, cell or group, and the sides alternate',
      () {
    final all = pairs();
    final page = pageOf(all);
    for (final pair in all) {
      for (final text in [pair.a, pair.b]) {
        expect(page.html, isNot(contains(text.id)));
      }
      expect(page.html, isNot(contains(pair.id)));
    }
    for (final word in [
      'muse',
      'sonnet',
      'anthropic',
      'tone-funny',
      'made-up-a',
      'reference',
      'control',
      'story-'
    ]) {
      expect(page.html.toLowerCase(), isNot(contains(word)), reason: word);
    }
    // The pair's `a` stands left on every other pair; which side is which is only in the key.
    expect([for (final p in page.key.pairs) p.left.startsWith('story-')],
        [for (var i = 0; i < 12; i++) i.isEven]);
    expect(
        [for (final p in page.key.pairs) p.pair], [for (final p in all) p.id]);
  });

  test(
      'both sides get the same input: the page shows it above each pair, says '
      'what differs and names single-sample luck (the owner, 2026-12-28)', () {
    final all = pairs();
    final html = pageOf(all).html;
    // Above each pair, once, before its two sides; escaped; an empty value is left out.
    expect('<dl class="input">'.allMatches(html), hasLength(12));
    for (var i = 0; i < 12; i++) {
      final section = html.split('<section class="pair"')[i + 1];
      expect(section.indexOf('<dd><b>Drawing:</b> drawing-$i</dd>'),
          inInclusiveRange(0, section.indexOf('<div class="sides">')),
          reason: 'pair $i');
    }
    expect(
        html, contains('<dd><b>Request:</b> A &lt;cake&gt; &amp; a dog</dd>'));
    expect(html, isNot(contains('<b>Genre:</b>')));
    // What differs, once at the top, and never which side is which.
    expect(html, contains('the deck &lt;2&gt; the story was written with'));
    expect(html.indexOf('id="about"'), lessThan(html.indexOf('class="pair"')));
    expect(html, contains('a single pair can be luck'));
    expect(html, contains('ein einzelnes Paar kann Zufall sein'));
    expect(pageOf(all, samples: 2).html, contains('SAMPLES = 2;'));

    // A page without its inputs or without what differs is not built.
    expect(
        () => pairsPage(
            round: 'r0',
            pairs: all,
            inputs: inputsOf(all).sublist(1),
            differs: differs),
        throwsArgumentError);
    expect(
        () => pairsPage(
            round: 'r0',
            pairs: all,
            inputs: [for (final _ in all) PairInput(const [])],
            differs: differs),
        throwsArgumentError);
    expect(
        () => pairsPage(
            round: 'r0', pairs: all, inputs: inputsOf(all), differs: ' '),
        throwsArgumentError);
    expect(() => pageOf(all, samples: 0), throwsArgumentError);

    // What two texts share by themselves: the audience, the language, the cell.
    final shared = PairInput.ofTexts(all.first.a, all.first.a);
    expect(shared.rows.map((r) => r.$1), containsAll(['Audience', 'Language']));
  });

  test('the page loads nothing from outside', () {
    final html = pageOf(pairs()).html;
    for (final pattern in [
      'http:',
      'https:',
      '//',
      'src=',
      'href=',
      '@import',
      'url(',
      'fetch(',
      'XMLHttpRequest',
      'WebSocket',
      'sendBeacon',
      '<link',
      '<iframe',
      '<img'
    ]) {
      // `//` would also be a comment in the script: there is none.
      expect(html, isNot(contains(pattern)), reason: pattern);
    }
    expect('<script'.allMatches(html), hasLength(1));
  });

  test(
      'the page is escaped, shows the stage business and marks each story\'s language',
      () {
    final html = pageOf(pairs()).html;
    expect(html, contains('<h3>Other &lt;0&gt; &amp; co</h3>'));
    expect(html, isNot(contains('Other <0>')));
    expect(
        html, contains('<p class="stage">[Katze comes in from the left]</p>'));
    expect(html, contains('<p><b>Katze:</b> Miau!</p>'));
    // A sentence with a colon in it is not a speaker's line.
    expect(heard0(), contains('<p><b>Erzähler:</b> Die Katze sagt: Miau.</p>'));
    expect(html, contains('<article class="side" lang="en">'));
    // Without the stage: the story as a listener hears it.
    final heard = heard0();
    expect(heard, isNot(contains('class="stage">')));
    expect(heard, contains('<p><b>Erzähler:</b> Die Katze sagt: Miau.</p>'));
  });

  test(
      'the page has German and English labels and a phone and a desktop layout',
      () {
    final html = pageOf(pairs()).html;
    expect(html, contains('Which story would you rather hear again?'));
    expect(html,
        contains('Welche Geschichte würdest du lieber noch einmal hören?'));
    expect(html, contains('data-lang="de"'));
    expect(html, contains('data-lang="en"'));
    expect(html, contains('name="viewport" content="width=device-width'));
    expect(html, contains('grid-template-columns: 1fr 1fr'));
    expect(
        html,
        contains(
            '@media (max-width: 700px) { .sides { grid-template-columns: 1fr; }'));
    // Big touch targets.
    expect(html, contains('min-height: 52px'));
    expect(html, isNot(contains('{{')));
  });

  test('the result code round-trips, and a wrong one says why', () {
    final page = pageOf(pairs());
    const picked = 'LRLLRRLRLLRL';
    final code = encodePicks('r0', picked);
    expect(code, matches(RegExp(r'^KT-r0-[LR]{12}-[0-9A-Z]{2}$')));
    final picks = decodePicks(code, page.key);
    expect(picks, hasLength(12));
    for (final (i, pick) in picks.indexed) {
      final key = page.key.pairs[i];
      expect(pick.pair, key.pair);
      expect(pick.picked, picked[i] == 'L' ? key.left : key.right);
      expect(pick.other, picked[i] == 'L' ? key.right : key.left);
    }
    // As pasted from a chat: lower case, spaces around.
    expect(decodePicks('  ${code.toLowerCase()} \n', page.key), picks);
    // The key survives its file.
    final dir = Directory.systemTemp.createTempSync('pairs');
    addTearDown(() => dir.deleteSync(recursive: true));
    final files = page.writeTo(dir.path);
    expect(files.page.readAsStringSync(), page.html);
    final key = PairsKey.fromJson(
        jsonDecode(files.key.readAsStringSync()) as Map<String, Object?>);
    expect(decodePicks(code, key), picks);

    // The same page again is fine; another page of the round does not take its key's place
    // (the owner's code would be read against other stories) unless it is said to.
    page.writeTo(dir.path);
    final swapped = pageOf([
      for (final p in pairs()) StoryPair(p.b, p.a, id: p.id),
    ]);
    expect(() => swapped.writeTo(dir.path), throwsStateError);
    expect(files.key.readAsStringSync(),
        const JsonEncoder.withIndent('  ').convert(page.key.toJson()));
    swapped.writeTo(dir.path, replace: true);
    expect(files.page.readAsStringSync(), swapped.html);

    expect(() => decodePicks('hello', page.key), throwsFormatException);
    expect(() => decodePicks(encodePicks('r1', picked), page.key),
        throwsFormatException);
    expect(() => decodePicks(code.replaceFirst('LRLL', 'LRLR'), page.key),
        throwsFormatException);
    expect(() => decodePicks(encodePicks('r0', 'LRL'), page.key),
        throwsFormatException);
    expect(() => decodePicks('KT-r0-$picked', page.key), throwsFormatException);
  });

  test('the page\'s script computes the same check as the harness', () {
    final html = pageOf(pairs()).html;
    expect(html, contains('var h = 7;'));
    expect(html, contains('h = (h * 31 + body.charCodeAt(i)) % 1296;'));
    expect(html,
        contains("var ROUND = 'r0', COUNT = 12, PREFIX = 'KT', SAMPLES = 1;"));
    expect(html, contains("PREFIX + '-' + body + '-' + check(body)"));
    expect(checkOf('r0-LRLLRRLRLLRL'), hasLength(2));
    expect(checkOf(''), '07');
  });

  test('the owner\'s picks are compared with the panel\'s', () {
    final page = pageOf(pairs());
    final picks = decodePicks(encodePicks('r0', 'L' * 12), page.key);
    // The panel preferred the left text in nine pairs and has no answer for two.
    final preferred = {
      for (final (i, p) in page.key.pairs.indexed)
        if (i < 10) p.pair: i < 9 ? p.left : p.right,
    };
    expect(agreementOfPicks(picks, preferred), 0.9);
    expect(agreementOfPicks(picks, const {}), isNull);
  });

  group('the trio page (three writers on the same input)', () {
    TrioPage trio() {
      final a = fakeTexts(TextGroup.story, 3, writer: 'w1', words: 40);
      final b = fakeTexts(TextGroup.story, 3, writer: 'w2', words: 40);
      final c = [
        for (final (i, t)
            in fakeTexts(TextGroup.story, 3, writer: 'w3', words: 40).indexed)
          JudgedText(
            id: 'c-$i',
            group: t.group,
            language: 'de',
            title: 'C <$i>',
            text: 'C <$i>\n\nErzähler: Hallo.\n',
            stageText: 'C <$i>\n\nScene 1 (rain, night)\nErzähler: Hallo.\n',
          ),
      ];
      return trioPage(
        round: 'inputs3',
        trios: [
          for (var i = 0; i < 3; i++)
            (input: 'job-$i', texts: [c[i], a[i], b[i]]),
        ],
        inputs: [
          for (var i = 0; i < 3; i++) PairInput([('Drawing', 'd$i')]),
        ],
        differs: 'the writer',
      );
    }

    test('three stories per input as A, B and C, the input once, blind', () {
      final page = trio();
      expect('<section class="pair"'.allMatches(page.html), hasLength(3));
      expect('<dl class="input">'.allMatches(page.html), hasLength(3));
      expect('class="pick"'.allMatches(page.html), hasLength(9));
      for (final letter in trioLetters) {
        expect(page.html, contains('data-side="$letter"'));
      }
      expect(page.html, contains('grid-template-columns: 1fr 1fr 1fr'));
      expect(page.html, contains('C &lt;0&gt;'));
      for (final writer in ['w1', 'w2', 'w3']) {
        expect(page.html, isNot(contains(writer)));
      }
      // Every label of the pairs page was turned into the trio's, in both languages.
      for (final text in [
        'Story trios inputs3',
        "pair: 'Input'",
        "pair: 'Vorgabe'",
        "blind: 'A, B and C",
        "blind: 'A, B und C",
        'inputs still open',
        'Vorgaben offen',
        "var store = 'trios-' + ROUND;",
        "PREFIX = 'KT-trio'",
        'max-width: 1500px',
        '<p data-t="blind"></p>',
      ]) {
        expect(page.html, contains(text), reason: text);
      }
      expect(page.key.toJson()['trios'], [
        for (var i = 0; i < 3; i++)
          {
            'input': 'job-$i',
            'A': 'c-$i',
            'B': page.key.trios[i].texts[1],
            'C': page.key.trios[i].texts[2],
          },
      ]);
      expect(page.html, isNot(contains('http')));
    });

    test('the code round-trips with its own prefix and the same check', () {
      final page = trio();
      final code = encodeTrioPicks('inputs3', 'ACB');
      expect(code, 'KT-trio-inputs3-ACB-${checkOf('inputs3-ACB')}');
      final picks = decodeTrioPicks(code, page.key);
      expect(picks.map((p) => p.picked),
          ['c-0', page.key.trios[1].texts[2], page.key.trios[2].texts[1]]);
      expect(() => decodeTrioPicks(code.replaceFirst('ACB', 'ACA'), page.key),
          throwsFormatException);
      expect(() => decodeTrioPicks(encodePicks('inputs3', 'LRL'), page.key),
          throwsFormatException);
      expect(() => decodeTrioPicks(encodeTrioPicks('inputs3', 'AB'), page.key),
          throwsFormatException);
    });
  });

  group('the five-way page', () {
    TrioPage five() {
      final texts = [
        for (final w in ['w1', 'w2', 'w3', 'w4', 'w5'])
          fakeTexts(TextGroup.story, 2, writer: w, words: 40),
      ];
      return fivePage(
        round: 'inputs5',
        sets: [
          for (var i = 0; i < 2; i++)
            (input: 'job-$i', texts: [for (final t in texts) t[i]]),
        ],
        inputs: [
          for (var i = 0; i < 2; i++) PairInput([('Drawing', 'd$i')]),
        ],
        differs: 'the writer',
      );
    }

    test('five stories per input as A to E, the input once, blind', () {
      final page = five();
      expect('<section class="pair"'.allMatches(page.html), hasLength(2));
      expect('class="pick"'.allMatches(page.html), hasLength(10));
      for (final letter in fiveLetters) {
        expect(page.html, contains('data-side="$letter"'));
      }
      for (final writer in ['w1', 'w2', 'w3', 'w4', 'w5']) {
        expect(page.html, isNot(contains(writer)));
      }
      for (final text in [
        'Five stories inputs5',
        'five stories for each. Read all five,',
        "same: 'All five were given the same:'",
        "blind: 'A, B, C, D and E",
        'je fünf Geschichten. Lies alle fünf',
        "same: 'Alle fünf bekamen dasselbe:'",
        "blind: 'A, B, C, D und E",
        "var store = 'fives-' + ROUND;",
        "PREFIX = 'KT-five'",
        'repeat(auto-fit, minmax(300px, 1fr))',
      ]) {
        expect(page.html, contains(text), reason: text);
      }
      for (final text in ['three', 'drei', 'Story trios']) {
        expect(page.html, isNot(contains(text)), reason: text);
      }
      expect((page.key.toJson()['trios']! as List).first,
          containsPair('E', page.key.trios.first.texts[4]));
      expect(page.html, isNot(contains('http')));
    });

    test('the reveal: writers and the judge\'s readings per input, hidden', () {
      final texts = [
        for (final w in ['w1', 'w2', 'w3', 'w4', 'w5'])
          fakeTexts(TextGroup.story, 2, writer: w, words: 40),
      ];
      final page = fivePage(
        round: 'inputs5',
        sets: [
          for (var i = 0; i < 2; i++)
            (input: 'job-$i', texts: [for (final t in texts) t[i]]),
        ],
        inputs: [
          for (var i = 0; i < 2; i++) PairInput([('Drawing', 'd$i')]),
        ],
        differs: 'the writer',
        reveal: FiveReveal(
          writers: [
            for (var i = 0; i < 2; i++)
              [
                for (var k = 0; k < 5; k++)
                  (name: 'Writer <$k>', cost: '0.00$k USD'),
              ],
          ],
          readings: [
            [
              (
                shuffle: 1,
                ranking: ['B', 'A', 'C', 'D', 'E'],
                reasons: {'B': 'A turn <here>.'}
              ),
              (
                shuffle: 2,
                ranking: ['A', 'B', 'C', 'D', 'E'],
                reasons: const {}
              ),
            ],
            [],
          ],
          overall: [
            (
              writer: 'Writer <0>',
              meanRank: '2.1',
              firstPlaces: '9',
              usdPerStory: '0.0091',
              qualityPerUsd: '79'
            ),
          ],
        ),
      );
      final html = page.html;
      expect('class="reveal"'.allMatches(html), hasLength(4));
      expect(html, contains('data-r="w"'));
      expect(html,
          contains('<span class="wn"> · Writer &lt;1&gt; · 0.001 USD</span>'));
      expect(
          html,
          contains('<li><b>B</b><span class="wn"> (Writer &lt;1&gt;)</span>: '
              'A turn &lt;here&gt;.</li>'));
      expect('data-t="disagree"'.allMatches(html), hasLength(1));
      expect(html, contains('data-t="noRanking"'));
      expect(html, contains('<div id="overallTable" hidden>'));
      expect(html, contains('.wn, .rank { display: none; }'));
      for (final text in [
        "showWriters: 'Show writers'",
        "showWriters: 'Schreiber zeigen'",
        "showRanking: 'Fables Rangfolge zeigen'",
        "showOverall: 'Show the overall result'",
        "localStorage.setItem(store + '-revealed'",
      ]) {
        expect(html, contains(text), reason: text);
      }
      expect(html, isNot(contains('{{')));
      // Without its reveal the page is the page made without one (web stage, Decision 8).
      expect(withoutReveal(html), five().html);
      expect(withoutReveal(html), isNot(contains('Writer &lt;')));
      expect(five().html, isNot(contains('class="reveal"')));
      expect(five().html, isNot(contains('{{')));
    });

    test(
        'play buttons (web stage): only with the option, only for bundled '
        'stories, blind', () {
      final plain = five().html;
      expect(plain, isNot(contains('data-play')));
      expect(plain, isNot(contains('stage-layer')));
      final texts = [
        for (final w in ['w1', 'w2', 'w3', 'w4', 'w5'])
          fakeTexts(TextGroup.story, 2, writer: w, words: 40),
      ];
      TrioPage withPlay(Set<String>? play) => fivePage(
            round: 'inputs5',
            sets: [
              for (var i = 0; i < 2; i++)
                (input: 'Job-$i', texts: [for (final t in texts) t[i]]),
            ],
            inputs: [
              for (var i = 0; i < 2; i++) PairInput([('Drawing', 'd$i')]),
            ],
            differs: 'the writer',
            play: play,
          );
      // Without the option the page is the page it always was.
      expect(withPlay(null).html, plain);
      final html = withPlay({'job-0-a', 'job-0-e', 'job-1-c'}).html;
      expect('class="play"'.allMatches(html), hasLength(3));
      for (final id in ['job-0-a', 'job-0-e', 'job-1-c']) {
        expect(html, contains('data-play="$id"'));
      }
      expect(html, isNot(contains('data-play="job-1-a"')));
      expect(
          html,
          contains('data-side="E" aria-pressed="false"><span data-t="pick">'
              '</span> E</button><button type="button" class="play" '
              'data-play="job-0-e">'));
      expect('id="stage-layer" hidden'.allMatches(html), hasLength(1));
      expect(html, contains("var PLAYER = 'player/index.html';"));
      expect(
          html, contains("PLAYER + '#story-' + el.getAttribute('data-play')"));
      expect(html, contains('target="_blank"'));
      expect(html, contains('id="stage-close"'));
      for (final writer in ['w1', 'w2', 'w3', 'w4', 'w5']) {
        expect(html, isNot(contains(writer)));
      }
      expect(html, isNot(contains('http')));
      // The rest of the page is untouched: the picks and the key are the same.
      expect('class="pick"'.allMatches(html), hasLength(10));
      expect(withPlay({'job-0-a'}).key.toJson(), withPlay(null).key.toJson());
      expect(() => withPlay({'other-a'}), throwsArgumentError);
      expect(playId('teen-pair-unbearablyBoring-rhyme', 'E'),
          'teen-pair-unbearablyboring-rhyme-e');
    });

    test('the code round-trips with its own prefix', () {
      final page = five();
      final code = encodeFivePicks('inputs5', 'EB');
      expect(code, 'KT-five-inputs5-EB-${checkOf('inputs5-EB')}');
      expect(decodeFivePicks(code, page.key).map((p) => p.picked),
          [page.key.trios[0].texts[4], page.key.trios[1].texts[1]]);
      expect(() => decodeFivePicks(encodeFivePicks('inputs5', 'EF'), page.key),
          throwsFormatException);
      expect(() => decodeFivePicks(encodeTrioPicks('inputs5', 'AB'), page.key),
          throwsFormatException);
    });
  });
}
