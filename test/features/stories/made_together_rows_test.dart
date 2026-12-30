// SPDX-License-Identifier: AGPL-3.0-or-later

// The row "Made together" on the four things' pages (plan made-together, T2): a picture's
// and a figure's page open the picture's chain, a story's page its own, a stage set's page
// its story's (without a story its picture's); the row is one tap, at least 48 high, in
// English and German at phone and tablet sizes; without the app's door no page has it.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_usage.dart';
import '../drawings/library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();
  final opened = <ResourceRef>[];

  setUp(opened.clear);

  Future<void> door(BuildContext context, ResourceRef subject) async =>
      opened.add(subject);

  final wired = <Override>[
    drawingsMadeTogetherProvider.overrideWithValue(door),
    storiesMadeTogetherProvider.overrideWithValue(door),
  ];

  /// The stage set "garden", made from the room's Tree, Mia on it.
  Future<void> saveGarden(WidgetTester tester, {bool onPaper = false}) async {
    await tester.runAsync(() => h.stageSets.save(StageSet(
          id: const StageSetId('garden'),
          title: 'Garden',
          screens: [
            StageScreen(
                id: const ScreenId('one'),
                base: const PaperScreenBase(),
                figures: [
                  if (!onPaper)
                    PlacedFigure(
                        figure: FigureRef(h.figures['Mia']!.id.value),
                        x: 0.5,
                        y: 0.8,
                        role: StageRole.actor,
                        makesSounds: true),
                ]),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        )));
  }

  Future<void> saveTrip(WidgetTester tester) async {
    await tester.runAsync(() => h.stories.save(Story(
          id: const StoryId('trip'),
          title: 'Dragon trip',
          language: 'en',
          createdAt: DateTime.utc(2026, 12, 1),
          updatedAt: DateTime.utc(2026, 12, 1),
          sources: [DrawingRef(h.room.id.value)],
          content: ScriptedStory(StoryScript(cast: const [], scenes: [
            Scene(
                id: 'one',
                backdrop: const ScreenBackdrop(ScreenRef('garden/one')),
                timeline: const [SayStep(Narrator(), 'Once.')]),
          ])),
        )));
  }

  final row = find.byKey(const ValueKey('madeTogetherLink'));

  /// Taps the row (scrolled into view) and says what it opened.
  Future<ResourceRef> tapRow(WidgetTester tester, String label) async {
    expect(row, findsOneWidget);
    await tester.ensureVisible(row);
    await h.settle(tester);
    expect(
        find.descendant(of: row, matching: find.text(label)), findsOneWidget);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.tap(row);
    await h.settle(tester);
    expect(tester.takeException(), isNull);
    return opened.single;
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    final text = lookupAppLocalizations(Locale(locale)).madeTogether;

    testWidgets(
        'a picture\'s page opens the picture\'s chain ($label, $locale)',
        (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const ImagesTab(),
          locale: locale, extra: wired);
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      expect(await tapRow(tester, text),
          ResourceRef(ResourceKind.drawing, h.room.id.value));
    });

    testWidgets('a figure\'s page opens its picture\'s chain ($label, $locale)',
        (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const FiguresTab(),
          locale: locale, extra: wired);
      await h.tapKey(tester, 'figure-${h.figures['Ball']!.id.value}');
      expect(await tapRow(tester, text),
          ResourceRef(ResourceKind.drawing, h.sheet.id.value));
    });

    testWidgets('a story\'s page opens the story\'s chain ($label, $locale)',
        (tester) async {
      await h.fill(tester);
      await saveGarden(tester);
      await saveTrip(tester);
      await h.pump(tester, size, const StoriesTab(),
          locale: locale, extra: wired);
      await h.tapKey(tester, 'playStory-trip');
      expect(await tapRow(tester, text),
          const ResourceRef(ResourceKind.story, 'trip'));
    });

    testWidgets(
        'a stage set\'s page opens its story\'s chain, without a story its '
        'picture\'s ($label, $locale)', (tester) async {
      await h.fill(tester);
      await saveGarden(tester);
      Future<void> open(FakeUsage usage) async {
        await h.pump(tester, size, const StageSetsTab(),
            locale: locale, stageSetUsage: usage, extra: wired);
        await h.tapKey(tester, 'stageSet-garden');
      }

      await open(FakeUsage({}));
      expect(await tapRow(tester, text),
          ResourceRef(ResourceKind.drawing, h.room.id.value));
      opened.clear();
      await tester.pumpWidget(const SizedBox());
      await open(FakeUsage({
        const ResourceRef(ResourceKind.stageSet, 'garden'): [
          const ResourceUse(
              ResourceRef(ResourceKind.story, 'trip'), 'Dragon trip'),
        ],
      }));
      expect(await tapRow(tester, text),
          const ResourceRef(ResourceKind.story, 'trip'));
    });
  }

  testWidgets('a stage set on paper alone that no story plays on has no row',
      (tester) async {
    await h.fill(tester);
    await saveGarden(tester, onPaper: true);
    await h.pump(tester, const Size(390, 844), const StageSetsTab(),
        locale: 'en', stageSetUsage: FakeUsage({}), extra: wired);
    await h.tapKey(tester, 'stageSet-garden');
    expect(find.byKey(const ValueKey('stageSetPage')), findsOneWidget);
    expect(row, findsNothing);
  });

  testWidgets('without the app\'s door no page has the row', (tester) async {
    await h.fill(tester);
    await saveGarden(tester);
    await saveTrip(tester);
    await h.pump(tester, const Size(1180, 820), const ImagesTab(),
        locale: 'en');
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
    expect(row, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await h.pump(tester, const Size(1180, 820), const StoriesTab(),
        locale: 'en');
    await h.tapKey(tester, 'playStory-trip');
    expect(find.byKey(const ValueKey('storyPage')), findsOneWidget);
    expect(row, findsNothing);
  });
}
