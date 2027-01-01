// SPDX-License-Identifier: AGPL-3.0-or-later

// The one door into "Made together" (plan made-together): it opens the page of a picture or
// a story, and a page that is already open below is returned to instead of opened twice
// (like a thing's page, ADR-0033).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/item_links.dart';
import 'package:kritzel_theater/app/library_home_screen.dart'
    show openThingsOfPicture;
import 'package:kritzel_theater/app/made_together_wiring.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/one_tap/presentation/one_tap_providers.dart'
    show oneTapRunsProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../features/drawings/library_tabs/library_tab_harness.dart';
import '../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();

  test('the page\'s route is named like a thing\'s page, by its subject', () {
    const picture = ResourceRef(ResourceKind.drawing, 'd1');
    const story = ResourceRef(ResourceKind.story, 'd1');
    expect(
        ItemLinks.isItemRoute(
            RouteSettings(name: madeTogetherRouteName(picture))),
        isTrue);
    expect(madeTogetherRouteName(picture), isNot(madeTogetherRouteName(story)));
    // Never the picture's own page.
    expect(madeTogetherRouteName(picture), isNot(ItemLinks.routeName(picture)));
  });

  testWidgets(
      'it opens the page; from a page above, the open one is returned to',
      (tester) async {
    await h.fill(tester);
    final routes = ItemRoutes();
    final subject = ResourceRef(ResourceKind.drawing, h.room.id.value);
    final other = ResourceRef(ResourceKind.drawing, h.sheet.id.value);
    await h.pump(tester, const Size(1180, 820), const Text('home'),
        locale: 'en',
        observers: [routes],
        extra: [itemRoutesProvider.overrideWithValue(routes)]);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    openMadeTogetherPage(tester.element(saying('home')), subject);
    await h.settle(tester);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);
    expect(routes.isOpen(madeTogetherRouteName(subject)), isTrue);

    // A thing's page above it, and from there "Made together" again.
    navigator.push(MaterialPageRoute<void>(
        settings: ItemLinks.routeOf(subject),
        builder: (_) => const Scaffold(body: Text('picture page'))));
    await h.settle(tester);
    openMadeTogetherPage(tester.element(saying('picture page')), subject);
    await h.settle(tester);
    expect(saying('picture page'), findsNothing);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);
    navigator.pop();
    await h.settle(tester);
    expect(saying('home'), findsOneWidget,
        reason: 'one page was open, not two');

    // Another subject's page is its own page.
    openMadeTogetherPage(tester.element(saying('home')), subject);
    await h.settle(tester);
    openMadeTogetherPage(
        tester.element(find.byType(MadeTogetherScreen)), other);
    await h.settle(tester);
    expect(
        tester
            .widget<MadeTogetherScreen>(find.byType(MadeTogetherScreen).last)
            .subject,
        other);
    expect(routes.isOpen(madeTogetherRouteName(subject)), isTrue);
    expect(routes.isOpen(madeTogetherRouteName(other)), isTrue);
    expect(tester.takeException(), isNull);
  });

  test(
      'no door to the filtered library on a trip from the story maker, nor '
      'while a one-tap run goes on', () {
    final container = ProviderContainer(overrides: madeTogetherOverrides());
    addTearDown(container.dispose);
    Object? door() => container.read(thingsOfPictureProvider);
    expect(door(), isNotNull);
    final runs = container.read(oneTapRunsProvider.notifier)
      ..goesOn(1, const {});
    expect(door(), isNull);
    runs.ended(1);
    expect(door(), isNotNull);
    container
        .read(libraryDoorsProvider.notifier)
        .use(LibraryStoryDoors.trip(LibraryTripCollector()));
    expect(door(), isNull);
  });

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'de' : 'en';
    testWidgets(
        'several figures, stage sets and stories of a picture: each row opens '
        'its library tab with only those, and the family\'s own filters stay '
        '($label, $locale)', (tester) async {
      await h.fill(tester);
      await tester.runAsync(() async {
        for (final (drawing, name) in [(h.room, 'room'), (h.sheet, 'sheet')]) {
          final plate =
              await BackgroundPlates(h.library, h.remover).refresh(drawing.id);
          for (final n in [1, 2]) {
            await h.stageSets.save(StageSet(
              id: StageSetId('$name-$n'),
              screens: [
                StageScreen(base: PlateScreenBase(FigureRef(plate!.id.value))),
              ],
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ));
            await h.stories.save(Story(
              id: StoryId('$name-$n'),
              title: '$name $n',
              language: 'en',
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
              sources: [DrawingRef(drawing.id.value)],
              content: ScriptedStory(StoryScript(cast: const [], scenes: [
                Scene(
                    id: 'one', timeline: const [SayStep(Narrator(), 'Once.')]),
              ])),
            ));
          }
        }
      });
      final routes = ItemRoutes();
      await h
          .pump(tester, size, const Text('home'), locale: locale, observers: [
        routes
      ], extra: [
        ...itemLinksOverrides(),
        ...madeTogetherOverrides(),
        itemRoutesProvider.overrideWithValue(routes),
      ]);
      final container = ProviderScope.containerOf(
          tester.element(saying('home')),
          listen: false);
      container
          .read(figuresFindProvider.notifier)
          .set(const ResourceQuery(text: 'the family\'s own search'));
      openMadeTogetherPage(tester.element(saying('home')),
          ResourceRef(ResourceKind.drawing, h.room.id.value));
      await h.settle(tester);

      bool there(String key) =>
          find.byKey(ValueKey(key), skipOffstage: false).evaluate().isNotEmpty;
      for (final (step, tab, mine, others) in [
        (
          'figures',
          FiguresTab,
          [
            for (final n in ['Mia', 'Tree', 'House'])
              'figure-${h.figures[n]!.id.value}'
          ],
          [
            for (final n in ['Sun', 'Ball']) 'figure-${h.figures[n]!.id.value}'
          ],
        ),
        (
          'stageSet',
          StageSetsTab,
          ['stageSet-room-1', 'stageSet-room-2'],
          ['stageSet-sheet-1', 'stageSet-sheet-2'],
        ),
        (
          'story',
          StoriesTab,
          ['story-room-1', 'story-room-2'],
          ['story-sheet-1', 'story-sheet-2'],
        ),
      ]) {
        final row = find.descendant(
            of: find.byKey(ValueKey('chainRow-$step')),
            matching: find.byKey(const ValueKey('stepRowOpen')));
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await h.settle(tester);
        expect(find.byType(tab), findsOneWidget, reason: step);
        final mark = ValueKey('filterMark-picture-${h.room.id.value}');
        expect(find.byKey(mark), findsOneWidget, reason: step);
        for (final key in mine) {
          final item = find.byKey(ValueKey(key));
          if (!there(key)) {
            await tester.scrollUntilVisible(item, 120,
                scrollable: find
                    .descendant(
                        of: find.byType(tab), matching: find.byType(Scrollable))
                    .last);
          }
          expect(there(key), isTrue, reason: key);
        }
        for (final key in others) {
          expect(there(key), isFalse, reason: key);
        }
        // Back: "Made together" again.
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await h.settle(tester);
        expect(find.byType(MadeTogetherScreen), findsOneWidget);
      }
      expect(
          container.read(figuresFindProvider).text, 'the family\'s own search');
      expect(container.read(storiesFindProvider).isNarrowing, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'from the filtered tab to a thing\'s page and its "Made together": the '
      'open page is returned to', (tester) async {
    await h.fill(tester);
    final routes = ItemRoutes();
    await h.pump(tester, const Size(1024, 1366), const Text('home'),
        locale: 'en',
        observers: [
          routes
        ],
        extra: [
          ...itemLinksOverrides(),
          ...madeTogetherOverrides(),
          itemRoutesProvider.overrideWithValue(routes),
        ]);
    final subject = ResourceRef(ResourceKind.drawing, h.room.id.value);
    openMadeTogetherPage(tester.element(saying('home')), subject);
    await h.settle(tester);
    openThingsOfPicture(tester.element(find.byType(MadeTogetherScreen)),
        ResourceKind.figure, h.room.id);
    await h.settle(tester);
    await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
    expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
    openMadeTogetherPage(
        tester.element(find.byKey(const ValueKey('figureSheet'))), subject);
    await h.settle(tester);
    expect(find.byType(FiguresTab), findsNothing);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await h.settle(tester);
    expect(saying('home'), findsOneWidget);
  });
}
