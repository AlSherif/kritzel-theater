// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show SoundsTab;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../features/drawings/library_tabs/library_tab_harness.dart';

const _order = ['stories', 'figures', 'stageSets', 'images', 'sounds'];

void main() {
  final h = LibraryTabHarness.install();

  /// Pumps the library screen at [size] in [container] (a fresh one if null).
  Future<ProviderContainer> pump(WidgetTester tester, Size size,
      {String locale = 'en', ProviderContainer? container}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = container ?? ProviderContainer(overrides: h.overrides);
    if (container == null) addTearDown(scope.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LibraryHomeScreen(
            onTryOnStage: (_, __) {}, onTryStageSet: (_, __) {}),
      ),
    ));
    await h.settle(tester);
    return scope;
  }

  TabBar tabBar(WidgetTester tester) =>
      tester.widget<TabBar>(find.byKey(const ValueKey('libraryTabs')));

  for (final (size, label) in librarySizes) {
    testWidgets(
        'five tabs in order, opening on Figures; each tab shows its body '
        '($label)', (tester) async {
      await h.fill(tester);
      await pump(tester, size);
      expect(find.text('Library'), findsOneWidget);
      final xs = [
        for (final tab in _order)
          tester.getCenter(find.byKey(ValueKey('libraryTab-$tab'))).dx
      ];
      expect([...xs]..sort(), xs, reason: 'left to right in this order');
      for (final text in ['Stories', 'Figures', 'Stage sets', 'Pictures']) {
        expect(find.text(text), findsOneWidget);
      }
      expect(tabBar(tester).controller!.index, 1);
      expect(find.byType(FiguresTab), findsOneWidget);
      expect(find.text('Mia'), findsOneWidget);
      // The shown tab's spoken hint (plan screen-hints).
      expect(
          find.byKey(const ValueKey('hint-library.figures')), findsOneWidget);
      // The bar scrolls where the labels don't fit (a phone in portrait), not on a tablet.
      if (size.width < 600) expect(tabBar(tester).isScrollable, isTrue);
      if (size.width >= 1024) expect(tabBar(tester).isScrollable, isFalse);
      // No label is cut off.
      for (final tab in _order) {
        final labelText = find.descendant(
            of: find.byKey(ValueKey('libraryTab-$tab')),
            matching: find.byType(Text));
        final text = tester.renderObject<RenderParagraph>(
            find.descendant(of: labelText, matching: find.byType(RichText)));
        expect(text.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(text.size.width + 0.5),
            reason: tab);
      }

      await h.tapKey(tester, 'libraryTab-stageSets');
      expect(find.byType(StageSetsTab), findsOneWidget);
      expect(find.byKey(const ValueKey('newStageSet')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('hint-library.stageSets')), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-library.figures')), findsNothing);
      await h.tapKey(tester, 'libraryTab-images');
      expect(find.byType(ImagesTab), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-library.images')), findsOneWidget);
      expect(find.byKey(const ValueKey('imagesScan')), findsOneWidget);
      await h.tapKey(tester, 'libraryTab-sounds');
      expect(find.byType(SoundsTab), findsOneWidget);
      expect(find.byKey(const ValueKey('soundsEmpty')), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-library.sounds')), findsOneWidget);
      await h.tapKey(tester, 'libraryTab-stories');
      expect(find.byType(StoriesTab), findsOneWidget);
      expect(
          find.byKey(const ValueKey('hint-library.stories')), findsOneWidget);
      expect(find.byKey(const ValueKey('storiesEmpty')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tabs and placeholders are German ($label)',
        (tester) async {
      await pump(tester, size, locale: 'de');
      expect(find.text('Bibliothek'), findsOneWidget);
      expect(find.byTooltip('Hinweis noch mal hören'), findsOneWidget);
      for (final text in ['Geschichten', 'Figuren', 'Kulissen', 'Bilder']) {
        expect(find.text(text), findsOneWidget);
      }
      await h.tapKey(tester, 'libraryTab-sounds');
      expect(find.text('Geräusche'), findsOneWidget);
      expect(
          find.text('Noch keine Töne. Öffne eine Geschichte zum Bearbeiten '
              'und nimm einen Satz auf!'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the last tab and each tab\'s view are kept while the app runs',
      (tester) async {
    await h.fillForViews(tester);
    final container = await pump(tester, const Size(390, 844));
    await h.tapKey(tester, 'libraryView-figures-drawing');
    expect(find.byKey(ValueKey('figureSection-${h.sheet.id.value}')),
        findsOneWidget);
    // Another tab and back: still by drawing.
    await h.tapKey(tester, 'libraryTab-images');
    await h.tapKey(tester, 'libraryTab-figures');
    expect(find.byKey(ValueKey('figureSection-${h.sheet.id.value}')),
        findsOneWidget);
    await h.tapKey(tester, 'libraryTab-images');
    expect(container.read(libraryTabProvider), LibraryTab.images);

    // Closed and opened again: on Images.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, const Size(390, 844), container: container);
    expect(tabBar(tester).controller!.index, 3);
    expect(find.byType(ImagesTab), findsOneWidget);
  });

  testWidgets(
      'a tab keeps its scroll position and needs no new load when '
      'the user comes back', (tester) async {
    await h.fill(tester);
    await pump(tester, const Size(844, 390));
    final list = h.scrollableOf('libraryFigures');
    await tester.drag(list, const Offset(0, -120));
    await tester.pumpAndSettle();
    final offset = tester.state<ScrollableState>(list).position.pixels;
    expect(offset, greaterThan(0));
    await h.tapKey(tester, 'libraryTab-stageSets');
    await tester.tap(find.byKey(const ValueKey('libraryTab-figures')));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
        tester
            .state<ScrollableState>(h.scrollableOf('libraryFigures'))
            .position
            .pixels,
        offset);
  });

  for (final (size, label) in librarySizes) {
    testWidgets(
        '"Existing figures" and "Existing stage sets" open that tab by image, '
        'at the image ($label)', (tester) async {
      await h.fill(tester);
      // Stage sets on the room (its Tree), on the sheet (its Sun) and on paper.
      await tester.runAsync(() async {
        for (final (id, base) in [
          ('onRoom', PlateScreenBase(FigureRef(h.figures['Tree']!.id.value))),
          ('onSheet', PlateScreenBase(FigureRef(h.figures['Sun']!.id.value))),
          ('onPaper', const PaperScreenBase()),
        ]) {
          await h.stageSets.save(StageSet(
            id: StageSetId(id),
            screens: [StageScreen(base: base, figures: const [])],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ));
        }
      });
      await pump(tester, size);
      final sheet = h.sheet.id.value, room = h.room.id.value;

      Future<void> imageAction(String action) async {
        await h.tapKey(tester, 'libraryTab-images');
        await h.tapKey(tester, 'openDrawing-$sheet');
        await h.tapKey(tester, action);
      }

      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;

      await imageAction('drawingShowFigures');
      expect(tabBar(tester).controller!.index, 1);
      expect(
          tester
              .widget<SegmentedButton<LibraryView>>(
                  find.byKey(const ValueKey('libraryView-figures')))
              .selected,
          {LibraryView.byDrawing});
      // The sheet's section comes first, though the room was scanned first.
      expect(top('figureSection-$sheet'), lessThan(size.height));
      if (find.byKey(ValueKey('figureSection-$room')).evaluate().isNotEmpty) {
        expect(
            top('figureSection-$sheet'), lessThan(top('figureSection-$room')));
      }

      await imageAction('drawingShowStageSets');
      expect(tabBar(tester).controller!.index, 2);
      expect(find.byKey(ValueKey('stageSetSection-$sheet')), findsOneWidget);
      expect(top('stageSetSection-$sheet'), lessThan(size.height));
      // The room's section follows it (built only if it fits on screen).
      if (find.byKey(ValueKey('stageSetSection-$room')).evaluate().isNotEmpty) {
        expect(top('stageSetSection-$sheet'),
            lessThan(top('stageSetSection-$room')));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an image nothing was made from says so at the top',
      (tester) async {
    await h.fill(tester);
    await pump(tester, const Size(1024, 1366));
    await h.tapKey(tester, 'libraryTab-images');
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'drawingShowStageSets');
    expect(find.text('Nothing made from this picture yet.'), findsOneWidget);
    // The room has figures: no note there.
    await h.tapKey(tester, 'libraryTab-images');
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'drawingShowFigures');
    expect(find.byKey(const ValueKey('libraryFocusNothing')), findsNothing);
  });

  testWidgets('the tab bar scrolls when side insets leave too little room',
      (tester) async {
    tester.view.padding = const FakeViewPadding(left: 300, right: 300);
    addTearDown(tester.view.resetPadding);
    await pump(tester, const Size(1366, 1024));
    expect(tabBar(tester).isScrollable, isTrue);
  });

  testWidgets('swiping changes the tab and is remembered', (tester) async {
    final container = await pump(tester, const Size(1366, 1024));
    await tester.fling(find.byType(TabBarView), const Offset(-600, 0), 1000);
    await h.settle(tester);
    expect(container.read(libraryTabProvider), LibraryTab.stageSets);
    expect(find.byType(StageSetsTab), findsOneWidget);
  });

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'the trip form: back to my story, "Add to my story" collects and '
        'stays; no second story ($label, $locale)', (tester) async {
      await h.fill(tester);
      await tester.runAsync(() => h.stageSets.save(StageSet(
            id: const StageSetId('garden'),
            title: 'Garden',
            screens: [StageScreen(base: const PaperScreenBase())],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          )));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final scope = ProviderContainer(overrides: h.overrides);
      addTearDown(scope.dispose);
      LibraryTrip? back;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    key: const ValueKey('visit'),
                    onPressed: () async => back = await visitLibrary(context),
                    child: const Text('visit'))),
          ),
        ),
      ));
      await h.tapKey(tester, 'visit');
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(find.byKey(const ValueKey('tripBar')), findsOneWidget);
      expect(find.text(l10n.tripBack), findsOneWidget);

      // Figures: "Add to my story" picks; the bar adds them and the library stays open.
      expect(find.text(l10n.tripAddToStory), findsOneWidget);
      await h.tapKey(tester, 'figuresPickForStory');
      final mia = h.figures['Mia']!.id;
      final tile = find.byKey(ValueKey('figure-${mia.value}'));
      await tester.scrollUntilVisible(tile, 100,
          scrollable: h.scrollableOf('libraryFigures'));
      await tester.tapAt(tester.getTopLeft(tile) + const Offset(24, 24));
      await h.settle(tester);
      expect(find.text(l10n.tripAddFigures(1)), findsOneWidget);
      await h.tapKey(tester, 'figuresMakeStory');
      expect(find.byKey(const ValueKey('tripAdded')), findsOneWidget);
      expect(find.byKey(const ValueKey('tripBar')), findsOneWidget);

      // Stage sets: the sheet's "Add to my story".
      await h.tapKey(tester, 'libraryTab-stageSets');
      await h.tapKey(tester, 'stageSet-garden');
      expect(find.text(l10n.tripAddToStory), findsOneWidget);
      await h.tapKey(tester, 'stageSetMakeStory');

      // No door that would start a second story.
      await h.tapKey(tester, 'libraryTab-stories');
      expect(find.byKey(const ValueKey('storiesMakeStory')), findsNothing);
      final stories = tester.widget<StoriesTab>(find.byType(StoriesTab));
      expect((stories.onOpenDraft, stories.onMakeNewFrom), (null, null));

      await h.tapKey(tester, 'tripBack');
      expect(find.byType(LibraryHomeScreen), findsNothing);
      expect(back!.figures, [mia]);
      expect(back!.stageSets, const [StageSetId('garden')]);
      expect(tester.takeException(), isNull);
    });
  }
}
