// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import '../../../support/finding.dart';
import 'library_tab_harness.dart';

ResourceUse story(String id, String title) =>
    ResourceUse(ResourceRef(ResourceKind.story, id), title);
ResourceUse stageSet(String id, String? title) =>
    ResourceUse(ResourceRef(ResourceKind.stageSet, id), title);

void main() {
  final h = LibraryTabHarness.install();

  ResourceRef figure(String name) =>
      ResourceRef(ResourceKind.figure, h.figures[name]!.id.value);

  for (final (size, label) in librarySizes) {
    for (final (locale, usedIn, nowhere, notInStory, line) in [
      (
        'en',
        'Used in',
        'Not in a stage set or story yet.',
        'Not in a story',
        'Used in “Meadow”, “Dragon trip” and 2 more.',
      ),
      (
        'de',
        'Verwendet in',
        'Noch in keiner Kulisse und keiner Geschichte.',
        'In keiner Geschichte',
        'Verwendet in „Meadow“, „Dragon trip“ und 2 weiteren.',
      ),
    ]) {
      testWidgets(
          'a figure shows where it is used, the tab groups by story and a '
          'delete names the users ($label, $locale)', (tester) async {
        await h.fillForViews(tester);
        final usage = FakeUsage({
          figure('Fox'): [
            stageSet('meadow', 'Meadow'),
            story('a', 'Dragon trip'),
            story('b', 'Bedtime'),
            stageSet('castle', null),
          ],
          figure('Mia'): [story('a', 'Dragon trip')],
        });
        await h.pump(tester, size, const FiguresTab(),
            locale: locale, figureUsage: usage);

        // The fox's sheet: its stage sets and stories (an untitled one by its label).
        await h.tapKey(tester, 'figure-${h.figures['Fox']!.id.value}');
        await tester.scrollUntilVisible(
            find.byKey(const ValueKey('figureUsedIn')), 100,
            scrollable: find
                .descendant(
                    of: find.byKey(const ValueKey('figureSheet')),
                    matching: find.byType(Scrollable))
                .first);
        expect(find.text(usedIn), findsOneWidget);
        expect(find.byKey(const ValueKey('figureUse-story-a')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureUse-stageSet-meadow')),
            findsOneWidget);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('figureUse-stageSet-castle')),
                matching: find
                    .text(locale == 'en' ? 'My stage set' : 'Meine Kulisse')),
            findsOneWidget);
        await h.closeSheet(tester);

        // The ball is used nowhere.
        await h.tapKey(tester, 'figure-${h.figures['Ball']!.id.value}');
        await tester.scrollUntilVisible(
            find.byKey(const ValueKey('figureUsedNowhere')), 100,
            scrollable: find
                .descendant(
                    of: find.byKey(const ValueKey('figureSheet')),
                    matching: find.byType(Scrollable))
                .first);
        expect(find.text(nowhere), findsOneWidget);
        await h.closeSheet(tester);

        // By story: the stories by title, then the figures in none.
        await groupBy(tester, 'story', settle: h.settle);
        await h.expectIn(tester, 'libraryFigures', 'figureSection-story-b',
            'figure-${h.figures['Fox']!.id.value}');
        await h.expectIn(tester, 'libraryFigures', 'figureSection-story-a',
            'figure-${h.figures['Mia']!.id.value}');
        await h.expectIn(tester, 'libraryFigures', 'figureSection-story-a',
            'figure-${h.figures['Fox']!.id.value}');
        await h.expectIn(tester, 'libraryFigures', 'figureSection-noStory',
            'figure-${h.figures['Ball']!.id.value}');
        expect(find.text(notInStory), findsOneWidget);
        await h.scrollToTop(tester, 'libraryFigures');

        // Deleting the fox names its four users; held long enough it goes.
        await h.tapKey(tester, 'deleteFigure-${h.figures['Fox']!.id.value}');
        expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
        expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
                .data,
            line);
        await h.answerGate(tester);
        await h.figureDeleted(tester, h.figures['Fox']!);
        expect(
            await tester.runAsync(() => h.library.figure(h.figures['Fox']!.id)),
            isNull);
      });
    }
  }

  testWidgets('grouped by story, a story that goes leaves its figures listed',
      (tester) async {
    await h.fillForViews(tester);
    final usage = FakeUsage({
      figure('Fox'): [story('a', 'Dragon trip')],
    });
    await h.pump(tester, const Size(1024, 1366), const FiguresTab(),
        figureUsage: usage);
    await groupBy(tester, 'story', settle: h.settle);
    expect(find.byKey(const ValueKey('figureSection-story-a-items')),
        findsOneWidget);
    usage.change({});
    await h.settle(tester);
    expect(find.byKey(const ValueKey('figureSection-story-a-items')),
        findsNothing);
    await h.expectIn(tester, 'libraryFigures', 'figureSection-noStory',
        'figure-${h.figures['Fox']!.id.value}');
    await h.expectIn(tester, 'libraryFigures', 'figureSection-noStory',
        'figure-${h.figures['Ball']!.id.value}');
  });

  testWidgets('a figure nobody uses is deleted without a users line',
      (tester) async {
    await h.fillForViews(tester);
    final usage = FakeUsage({});
    await h.pump(tester, const Size(390, 844), const FiguresTab(),
        figureUsage: usage);
    await h.tapKey(tester, 'deleteFigure-${h.figures['Ball']!.id.value}');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    expect(find.byKey(const ValueKey('parentGateDetail')), findsNothing);
    expect(usage.asked, [figure('Ball')]);
  });

  for (final (size, label) in librarySizes) {
    testWidgets(
        'deleting a drawing names the users of the drawing and its '
        'figures ($label)', (tester) async {
      await h.fillForViews(tester);
      final usage = FakeUsage({
        ResourceRef(ResourceKind.drawing, h.sheet.id.value): [
          story('a', 'Dragon trip')
        ],
        figure('Fox'): [story('a', 'Dragon trip'), stageSet('m', 'Meadow')],
      });
      await h.pump(tester, size, const ImagesTab(),
          locale: 'en', figureUsage: usage);
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      await h.tapKey(tester, 'drawingDelete');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
              .data,
          'Used in “Dragon trip” and “Meadow”.');
      // The drawing and every figure and plate of it were asked about.
      expect(usage.asked,
          contains(ResourceRef(ResourceKind.drawing, h.sheet.id.value)));
      expect(usage.asked, contains(figure('Fox')));
      expect(usage.asked, contains(figure('Ball')));
      await h.answerGate(tester);
      expect(
          await tester.runAsync(() => h.library.drawing(h.sheet.id)), isNull);
    });
  }
}
