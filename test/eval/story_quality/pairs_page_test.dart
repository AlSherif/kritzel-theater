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

  String heard0() => pairsPage(round: 'r0', pairs: pairs(), staged: false).html;

  test('the page shows twelve pairs side by side, one tap each', () {
    final page = pairsPage(round: 'r0', pairs: pairs());
    expect('<section class="pair"'.allMatches(page.html), hasLength(12));
    expect('<article class="side"'.allMatches(page.html), hasLength(24));
    expect(RegExp(r'<button type="button" class="pick"').allMatches(page.html),
        hasLength(24));
    expect(() => pairsPage(round: 'r0', pairs: pairs().sublist(1)),
        throwsArgumentError);
    expect(() => pairsPage(round: 'r 0', pairs: pairs()), throwsArgumentError);
  });

  test(
      'the page is blind: no id, writer, cell or group, and the sides alternate',
      () {
    final all = pairs();
    final page = pairsPage(round: 'r0', pairs: all);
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

  test('the page loads nothing from outside', () {
    final html = pairsPage(round: 'r0', pairs: pairs()).html;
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
    final html = pairsPage(round: 'r0', pairs: pairs()).html;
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
    final html = pairsPage(round: 'r0', pairs: pairs()).html;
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
    final page = pairsPage(round: 'r0', pairs: pairs());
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
    final html = pairsPage(round: 'r0', pairs: pairs()).html;
    expect(html, contains('var h = 7;'));
    expect(html, contains('h = (h * 31 + body.charCodeAt(i)) % 1296;'));
    expect(html, contains("var ROUND = 'r0', COUNT = 12, PREFIX = 'KT';"));
    expect(html, contains("PREFIX + '-' + body + '-' + check(body)"));
    expect(checkOf('r0-LRLLRRLRLLRL'), hasLength(2));
    expect(checkOf(''), '07');
  });

  test('the owner\'s picks are compared with the panel\'s', () {
    final page = pairsPage(round: 'r0', pairs: pairs());
    final picks = decodePicks(encodePicks('r0', 'L' * 12), page.key);
    // The panel preferred the left text in nine pairs and has no answer for two.
    final preferred = {
      for (final (i, p) in page.key.pairs.indexed)
        if (i < 10) p.pair: i < 9 ? p.left : p.right,
    };
    expect(agreementOfPicks(picks, preferred), 0.9);
    expect(agreementOfPicks(picks, const {}), isNull);
  });
}
