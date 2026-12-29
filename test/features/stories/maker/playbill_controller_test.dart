// SPDX-License-Identifier: AGPL-3.0-or-later

// The playbill's timing (plan playbill, T1): which text is due when, from the writer's steps
// and the time each arrived. Pure: a made-up clock, no widget.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_controller.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

final _fact = FactCard(
    id: 'octopus-hearts',
    subjects: const ['octopus'],
    texts: const {'en': 'An octopus has three hearts.'});

void main() {
  List<String> kinds(PlaybillController c, num at) =>
      [for (final e in c.entries(s(at))) e.kind.name];

  test(
      'the title is written when the story is planned, the first line after it',
      () {
    final c = PlaybillController()
      ..add(ProgressDealt(DealtCards()), s(0))
      ..add(const ProgressPlanned('The lost ball'), s(3));
    expect(kinds(c, 2.9), isEmpty);
    final [title] = c.entries(s(3));
    expect((title.kind, title.text, title.at),
        (PlaybillKind.title, 'The lost ball', s(3)));
    // 13 characters at 12 a second.
    expect(title.writing, const Duration(milliseconds: 1083));

    c.add(const ProgressPlayed('Where is my ball?', speaker: 'Mia'), s(10));
    expect(kinds(c, 9.9), ['title']);
    final line = c.entries(s(10)).last;
    expect((line.kind, line.text, line.speaker, line.at),
        (PlaybillKind.firstLine, 'Where is my ball?', 'Mia', s(10)));
    expect(line.done, s(10) + const Duration(milliseconds: 1417));
  });

  test(
      'the first line waits until the title is written (one answer brings both)',
      () {
    final c = PlaybillController()
      ..add(const ProgressPlanned('The lost ball'), s(20))
      ..add(const ProgressPlayed('Once upon a time.'), s(20));
    expect(kinds(c, 20), ['title']);
    expect(kinds(c, 21), ['title']);
    final line = c.entries(s(21.1)).last;
    expect(line.kind, PlaybillKind.firstLine);
    expect(line.speaker, isNull, reason: 'the narrator');
    expect(line.at, s(20) + const Duration(milliseconds: 1083));
  });

  test('a long title takes at most the theme\'s limit', () {
    final c = PlaybillController()..add(ProgressPlanned('a' * 200), s(0));
    expect(c.entries(s(0)).single.writing, PlaybillController.longestTitle);
  });

  test('a step in another order: the first line without a title, a title late',
      () {
    final c = PlaybillController()
      ..add(const ProgressPlayed('Hello!', speaker: 'Fox'), s(4));
    expect(kinds(c, 4), ['firstLine']);
    // The title that comes after it is still shown, above; the line stays where it started.
    c.add(const ProgressPlanned('Late'), s(5));
    final entries = c.entries(s(5));
    expect([for (final e in entries) e.kind.name], ['title', 'firstLine']);
    expect(entries.last.at, s(4));
  });

  test('a step that comes twice counts once; empty texts are not shown', () {
    final c = PlaybillController()
      ..add(const ProgressPlanned(null), s(1))
      ..add(const ProgressPlanned('  '), s(1))
      ..add(const ProgressPlayed(null), s(2))
      ..add(const ProgressPlanned('One'), s(3))
      ..add(const ProgressPlanned('Two'), s(4));
    expect(c.entries(s(5)).single.text, 'One');
  });

  test('quiet for 8 s: the wish, then a fact, then the stage, each once', () {
    final c = PlaybillController(wish: 'A story about the moon')
      ..add(ProgressDealt(DealtCards(facts: [_fact])), s(0))
      ..add(const ProgressPlanned('Moon'), s(1))
      ..add(const ProgressPlayed('Look!', speaker: 'Mia'), s(2));
    // The line is complete at 2 s + 5/12 s; 8 s later the wish.
    final quietFrom = s(2) + const Duration(milliseconds: 417);
    expect(kinds(c, 10.4), ['title', 'firstLine']);
    final wish = c.entries(s(10.5)).last;
    expect((wish.kind, wish.text, wish.at),
        (PlaybillKind.wish, 'A story about the moon', quietFrom + s(8)));
    expect(kinds(c, 18.4), ['title', 'firstLine', 'wish']);
    final fact = c.entries(s(18.5)).last;
    expect((fact.kind, fact.fact), (PlaybillKind.fact, _fact));
    expect(kinds(c, 26.5), ['title', 'firstLine', 'wish', 'fact', 'stage']);
    expect(kinds(c, 100), ['title', 'firstLine', 'wish', 'fact', 'stage']);
  });

  test(
      'without a wish or a fact only the stage follows, once the play is written',
      () {
    final c = PlaybillController()..add(ProgressDealt(DealtCards()), s(0));
    expect(kinds(c, 60), isEmpty, reason: 'nothing fits yet');
    c
      ..add(const ProgressPlanned('Moon'), s(60))
      ..add(const ProgressPlayed('Look!'), s(60));
    expect(kinds(c, 68), ['title', 'firstLine']);
    expect(kinds(c, 69), ['title', 'firstLine', 'stage']);
  });

  test('the fallback writer (no steps): only the extra texts, every 8 s', () {
    final c = PlaybillController(wish: 'A story about the moon');
    expect(kinds(c, 7.9), isEmpty);
    expect(kinds(c, 8), ['wish']);
    // No fact was dealt and no play is written: nothing more.
    expect(kinds(c, 100), ['wish']);
  });

  test('the wish and a fact fill the long wait before the title', () {
    final c = PlaybillController(wish: 'A story about the moon')
      ..add(ProgressDealt(DealtCards(facts: [_fact])), s(0.1));
    expect(kinds(c, 8), ['wish']);
    expect(kinds(c, 16), ['wish', 'fact']);
    // The one answer with the plan and the play arrives at 25 s.
    c
      ..add(const ProgressPlanned('Moon'), s(25))
      ..add(const ProgressPlayed('Look!'), s(25));
    expect(kinds(c, 26), ['title', 'firstLine', 'wish', 'fact']);
    // Quiet again 8 s after the line is complete.
    expect(kinds(c, 33), ['title', 'firstLine', 'wish', 'fact']);
    expect(kinds(c, 34), ['title', 'firstLine', 'wish', 'fact', 'stage']);
  });

  test('a text that is due is never moved by a step arriving at that moment',
      () {
    final c = PlaybillController(wish: 'Moon');
    expect(kinds(c, 8), ['wish']);
    c.add(const ProgressPlanned('Moon'), s(8));
    final entries = c.entries(s(8));
    expect([for (final e in entries) (e.kind.name, e.at)],
        [('title', s(8)), ('wish', s(8))]);
  });

  test('an extra text never starts while the title or the line is written', () {
    final c = PlaybillController(wish: 'Moon')
      ..add(const ProgressPlanned('A title of some length'), s(7.5));
    // Due at 8 s, but the title is being written: 8 s after it is complete.
    expect(kinds(c, 8), ['title']);
    final done = c.entries(s(8)).single.done;
    expect(c.entries(done + s(7.9)).last.kind, PlaybillKind.title);
    expect(c.entries(done + s(8)).last.kind, PlaybillKind.wish);
  });

  test('staged or stopped: nothing new starts', () {
    final staged = PlaybillController(wish: 'Moon')
      ..add(const ProgressPlanned('Moon'), s(1))
      ..add(const ProgressStaged(), s(2));
    expect(kinds(staged, 100), ['title']);
    staged.add(const ProgressPlayed('Too late'), s(3));
    expect(kinds(staged, 100), ['title']);

    final stopped = PlaybillController(wish: 'Moon')..end(s(5));
    expect(kinds(stopped, 100), isEmpty);
    final later = PlaybillController(wish: 'Moon')..end(s(9));
    expect(kinds(later, 100), ['wish']);
  });

  test('the change round: the title the story has, whole, and nothing else',
      () {
    final c = PlaybillController.changing(title: 'The lost ball')
      ..wish = 'ignored'
      ..add(const ProgressPlanned('Another'), s(1));
    final [title] = c.entries(s(0));
    expect((title.kind, title.text, title.writing),
        (PlaybillKind.title, 'The lost ball', Duration.zero));
    expect(kinds(c, 100), ['title']);
    expect(PlaybillController.changing().entries(s(100)), isEmpty,
        reason: 'a round that only restages');
  });

  test('reduced motion: nothing takes time to write', () {
    final c = PlaybillController()
      ..still = true
      ..add(const ProgressPlanned('The lost ball'), s(1))
      ..add(const ProgressPlayed('Where is my ball?'), s(1));
    final entries = c.entries(s(1));
    expect([
      for (final e in entries) (e.kind.name, e.at, e.writing)
    ], [
      ('title', s(1), Duration.zero),
      ('firstLine', s(1), Duration.zero),
    ]);
  });

  test('the wish arrives after the wait began', () {
    final c = PlaybillController();
    expect(kinds(c, 9), isEmpty);
    c.wish = 'Moon';
    expect(kinds(c, 9), ['wish']);
  });

  group('the wish as shown', () {
    test('whole up to 120 characters, its spaces tidied', () {
      expect(PlaybillController.wishShown('  The fox\nlooks  for his ball. '),
          'The fox looks for his ball.');
      final exact = ('word ' * 24).trim();
      expect(exact.length, 119);
      expect(PlaybillController.wishShown(exact), exact);
    });

    test('cut at a word with "…"', () {
      final long = 'The fox looks for his ball, ' * 6;
      final shown = PlaybillController.wishShown(long);
      expect(shown.length, lessThanOrEqualTo(121));
      expect(shown, endsWith('…'));
      expect(long, startsWith(shown.substring(0, shown.length - 1)));
      expect(shown[shown.length - 2], isNot(anyOf(' ', ',')));
    });

    test('one long word is cut where the room ends', () {
      final shown = PlaybillController.wishShown('a' * 300);
      expect(shown, '${'a' * 120}…');
    });
  });
}
