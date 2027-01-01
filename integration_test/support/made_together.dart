// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show MadeTogetherScreen;
import 'package:material_ui/material_ui.dart';

import 'tapping.dart';

/// Helpers for "Made together" (plan made-together): a one-tap run ends on the page of its
/// first picture (without one, of the story it wrote), where the story's row leads to the
/// review.

bool _shows(Finder finder) => finder.evaluate().isNotEmpty;

Future<void> _waitFor(
    WidgetTester tester, Finder finder, Duration limit) async {
  final clock = Stopwatch()..start();
  while (!_shows(finder)) {
    expect(clock.elapsed, lessThan(limit), reason: '$finder');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await tester.pump();
  }
}

/// The row of [step] on the "Made together" page on top (a page below another screen is
/// offstage and not found).
Finder chainRow(String step) => find.descendant(
    of: find.byType(MadeTogetherScreen),
    matching: find.byKey(ValueKey('chainRow-$step')));

/// The tappable row of [step], there when the step has made something that it opens: the one
/// thing, or for several things of a picture their library tab filtered by it.
Finder chainRowOpen(String step) => find.descendant(
    of: chainRow(step), matching: find.byKey(const ValueKey('stepRowOpen')));

/// The button of [action] (a `ChainAction`'s name) on the "Made together" page on top.
Finder chainAction(String action) => find.descendant(
    of: find.byType(MadeTogetherScreen),
    matching: find.byKey(ValueKey('chainAction-$action')));

/// Waits until the "Made together" page on top shows one story as made (a one-tap run's
/// end; at most [limit]).
Future<void> waitForChainStory(WidgetTester tester,
    {Duration limit = const Duration(seconds: 240)}) async {
  await _waitFor(tester, find.byType(MadeTogetherScreen), limit);
  await _waitFor(tester, chainRowOpen('story'), limit);
  await tester.pumpAndSettle();
}

/// Waits for a one-tap run to end on "Made together" with its story (at most [limit]), then
/// opens the story from its row: a draft opens in its review, which is waited for.
Future<void> reviewFromChain(WidgetTester tester,
    {Duration limit = const Duration(seconds: 240)}) async {
  await waitForChainStory(tester, limit: limit);
  await tapWhenFree(tester, chainRowOpen('story').first);
  await _waitFor(tester, find.byKey(const ValueKey('storyReview')),
      const Duration(seconds: 60));
}
