// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/app/usage_wiring.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show SoundsTab;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceQuery;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show DrawnTabs;
import 'package:material_ui/material_ui.dart';

import '../features/drawings/library_tabs/library_tab_harness.dart';
import '../support/finding.dart';
import '../support/look_app.dart';

const _order = ['stories', 'images', 'figures', 'stageSets', 'sounds'];

void main() {
  final h = LibraryTabHarness.install();

  /// Pumps the library screen at [size] in [container] (a fresh one if null).
  Future<ProviderContainer> pump(WidgetTester tester, Size size,
      {String locale = 'en',
      ProviderContainer? container,
      double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // "Where is this used" wired as in the app: the things' pages read it.
    final scope = container ??
        ProviderContainer(overrides: [...usageOverrides(), ...h.overrides]);
    if (container == null) addTearDown(scope.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: withLook(MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!),
        home: LibraryHomeScreen(
            onTryOnStage: (_, __) {}, onTryStageSet: (_, __) {}),
      )),
    ));
    await h.settle(tester);
    return scope;
  }

  DrawnTabs tabBar(WidgetTester tester) =>
      tester.widget<DrawnTabs>(find.byKey(const ValueKey('libraryTabs')));

  for (final (size, label) in librarySizes) {
    testWidgets(
        'five tabs in order, opening on Stories; each tab shows its body '
        '($label)', (tester) async {
      await h.fill(tester);
      await pump(tester, size);
      expect(find.bySemanticsLabel('Library'), findsOneWidget);
      // A row on top; on a phone held sideways a rail at the side (usability U13).
      final rail = libraryTabsAtSide(size);
      expect(tabBar(tester).axis, rail ? Axis.vertical : Axis.horizontal);
      final xs = [
        for (final tab in _order)
          if (rail)
            tester.getCenter(find.byKey(ValueKey('libraryTab-$tab'))).dy
          else
            tester.getCenter(find.byKey(ValueKey('libraryTab-$tab'))).dx
      ];
      expect([...xs]..sort(), xs, reason: 'in this order');
      for (final tab in _order) {
        final target = tester.getSize(find.byKey(ValueKey('libraryTab-$tab')));
        expect(target.width, greaterThanOrEqualTo(48), reason: tab);
        expect(target.height, greaterThanOrEqualTo(48), reason: tab);
      }
      for (final text in ['Stories', 'Figures', 'Stage sets', 'Pictures']) {
        expect(saying(text), findsOneWidget);
      }
      expect(tabBar(tester).index, 0);
      expect(find.byType(StoriesTab), findsOneWidget);
      await h.tapKey(tester, 'libraryTab-figures');
      expect(tabBar(tester).index, 2);
      expect(find.byType(FiguresTab), findsOneWidget);
      expect(saying('Mia'), findsOneWidget);
      // The shown tab's spoken hint (plan screen-hints).
      expect(
          find.byKey(const ValueKey('hint-library.figures')), findsOneWidget);
      // No label is cut off
      for (final tab in _order) {
        final labelText = find.descendant(
            of: find.byKey(ValueKey('libraryTab-$tab')),
            matching: find.byType(Text));
        final text = tester.renderObject<RenderParagraph>(
            find.descendant(of: labelText, matching: find.byType(RichText)));
        // (a label may take two lines; it is never cut)
        expect(text.didExceedMaxLines, isFalse, reason: tab);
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
      expect(find.bySemanticsLabel('Bibliothek'), findsOneWidget);
      expect(find.byTooltip('Hinweis noch mal hören'), findsOneWidget);
      for (final text in ['Geschichten', 'Figuren', 'Kulissen', 'Bilder']) {
        expect(saying(text), findsOneWidget);
      }
      await h.tapKey(tester, 'libraryTab-sounds');
      expect(saying('Geräusche'), findsOneWidget);
      expect(
          saying('Noch keine Töne. Öffne eine Geschichte zum Bearbeiten '
              'und nimm einen Satz auf!'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'the last tab and what each tab was set to are kept while the app runs',
      (tester) async {
    await h.fillForViews(tester);
    final container = await pump(tester, const Size(390, 844));
    await h.tapKey(tester, 'libraryTab-figures');
    await groupBy(tester, 'picture', settle: h.settle);
    expect(find.byKey(ValueKey('figureSection-${h.sheet.id.value}')),
        findsOneWidget);
    // Another tab and back: still by drawing.
    await h.tapKey(tester, 'libraryTab-images');
    await h.tapKey(tester, 'libraryTab-figures');
    expect(find.byKey(ValueKey('figureSection-${h.sheet.id.value}')),
        findsOneWidget);
    await h.tapKey(tester, 'libraryTab-images');
    expect(container.read(libraryTabProvider), LibraryTab.images);

    // Closed and opened again: on Pictures, and Figures still by picture.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, const Size(390, 844), container: container);
    expect(tabBar(tester).index, 1);
    expect(find.byType(ImagesTab), findsOneWidget);
    await h.tapKey(tester, 'libraryTab-figures');
    expect(find.byKey(ValueKey('figureSection-${h.sheet.id.value}')),
        findsOneWidget);
  });

  testWidgets(
      'back leaves the pick mode of the tab on screen, and a pick mode left '
      'open on another tab does not hold it (code review)', (tester) async {
    await h.fillForViews(tester);
    await pump(tester, const Size(390, 844));
    await h.tapKey(tester, 'libraryTab-figures');
    await h.tapKey(tester, 'figuresPick');
    expect(find.byKey(const ValueKey('figuresPickBar')), findsOneWidget);
    bool holdsBack() =>
        ModalRoute.of(tester.element(find.byType(LibraryHomeScreen)))!
            .popDisposition ==
        RoutePopDisposition.doNotPop;
    expect(holdsBack(), isTrue);
    // On another tab the library can be left; the picking waits on its tab.
    await h.tapKey(tester, 'libraryTab-sounds');
    expect(holdsBack(), isFalse);
    await h.tapKey(tester, 'libraryTab-figures');
    expect(find.byKey(const ValueKey('figuresPickBar')), findsOneWidget);
    expect(holdsBack(), isTrue);
    // Back ends the picking.
    await tester.binding.handlePopRoute();
    await h.settle(tester);
    expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing);
    expect(holdsBack(), isFalse);
  });

  testWidgets(
      'figures picked in the library stay its own: a tab opened above it with '
      'one picture\'s figures starts without them (code review)',
      (tester) async {
    await h.fillForViews(tester);
    await pump(tester, const Size(390, 844));
    await h.tapKey(tester, 'libraryTab-figures');
    await h.tapKey(tester, 'figuresPick');
    await h.tapKey(tester, 'figure-${h.figures['Fox']!.id.value}');
    openThingsOfPicture(tester.element(find.byType(LibraryHomeScreen)),
        ResourceKind.figure, h.room.id);
    await h.settle(tester);
    expect(find.byKey(ValueKey('filterMark-picture-${h.room.id.value}')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await h.settle(tester);
    expect(find.byKey(const ValueKey('figuresPickBar')), findsOneWidget);
    expect(actionEnabled(tester, 'figuresPickDelete'), isTrue,
        reason: 'the fox is still picked');
  });

  testWidgets(
      'a tab keeps its scroll position and needs no new load when '
      'the user comes back', (tester) async {
    await h.fill(tester);
    await pump(tester, const Size(844, 390));
    await h.tapKey(tester, 'libraryTab-figures');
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
        'a picture\'s page shows what was made of it, with the library\'s '
        'doors ($label)', (tester) async {
      await h.fill(tester);
      // A stage set on the sheet (its Sun), one on the room, one on paper.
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
      await h.tapKey(tester, 'libraryTab-images');
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      // The page took the place of the tab switches "Existing figures" and "Existing stage
      // sets" (plan item-pages-and-links): the sheet's figures and its stage set, linked.
      expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
      expect(
          find.byKey(ValueKey('pictureFigure-${h.figures['Sun']!.id.value}'),
              skipOffstage: false),
          findsOneWidget);
      expect(
          find.byKey(ValueKey('pictureFigure-${h.figures['Tree']!.id.value}'),
              skipOffstage: false),
          findsNothing);
      expect(
          find.byKey(const ValueKey('pictureUse-stageSet-onSheet'),
              skipOffstage: false),
          findsOneWidget);
      expect(
          find.byKey(const ValueKey('pictureUse-stageSet-onRoom'),
              skipOffstage: false),
          findsNothing);
      // The library's doors: a stage set first, a show and a story under "more".
      expect(find.byKey(const ValueKey('drawingMakeStageSet')), findsOneWidget);
      await h.openMore(tester);
      expect(find.byKey(const ValueKey('drawingTryOnStage')), findsOneWidget);
      expect(find.byKey(const ValueKey('drawingMakeStory')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('side insets leave the tabs less room: every tab is still there',
      (tester) async {
    tester.view.padding = const FakeViewPadding(left: 300, right: 300);
    addTearDown(tester.view.resetPadding);
    await pump(tester, const Size(1366, 1024));
    for (final tab in _order) {
      expect(find.byKey(ValueKey('libraryTab-$tab')).hitTestable(),
          findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  /// The size a tab's label is written at.
  double labelSize(WidgetTester tester, String tab) => tester
      .widget<Text>(find.descendant(
          of: find.byKey(ValueKey('libraryTab-$tab')),
          matching: find.byType(Text)))
      .style!
      .fontSize!;

  testWidgets(
      'a narrow phone in German at text scale 2.0: the tabs scroll, their '
      'labels keep their size, and the chosen tab comes into view',
      (tester) async {
    await pump(tester, const Size(320, 640), locale: 'de', textScale: 2);
    expect(find.byKey(const ValueKey('drawnTabsScroll')), findsOneWidget);
    for (final tab in _order) {
      expect(labelSize(tester, tab), greaterThanOrEqualTo(14 * 0.97),
          reason: tab);
    }
    expect(find.byKey(const ValueKey('libraryTab-sounds')).hitTestable(),
        findsNothing);
    tester.widget<TabBarView>(find.byType(TabBarView)).controller!.index =
        _order.length - 1;
    await h.settle(tester);
    expect(find.byKey(const ValueKey('libraryTab-sounds')).hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('turning the phone keeps a tab\'s state (its picks, its place)',
      (tester) async {
    await h.fill(tester);
    final container = await pump(tester, const Size(390, 844));
    await h.tapKey(tester, 'libraryTab-figures');
    final before = tester.state(find.byType(FiguresTab));
    await pump(tester, const Size(844, 390), container: container);
    expect(tabBar(tester).axis, Axis.vertical);
    expect(tester.state(find.byType(FiguresTab)), same(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a phone held sideways: the tabs are a rail at the side, the tab\'s body '
      'keeps at least 60 % of the height, and a sheet is a side panel (U13)',
      (tester) async {
    await h.fill(tester);
    const size = Size(844, 390);
    await pump(tester, size);
    expect(tabBar(tester).axis, Axis.vertical);
    final rail = tester.getRect(find.byKey(const ValueKey('libraryTabs')));
    await h.tapKey(tester, 'libraryTab-figures');
    final body = tester.getRect(find.byType(FiguresTab));
    expect(rail.right, lessThanOrEqualTo(body.left));
    // what is left under the tab's find bar: the grid
    final bar = tester.getRect(find.byKey(const ValueKey('filterBarSearch')));
    expect(size.height - bar.bottom, greaterThanOrEqualTo(size.height * 0.6));
    await h.tapKey(tester, 'filterBarFilter');
    final panel = tester.getRect(find.byKey(const ValueKey('paperSidePanel')));
    expect(panel.height, size.height);
    expect(panel.right, size.width);
    expect(find.byKey(const ValueKey('paperBottomSheet')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('swiping changes the tab and is remembered', (tester) async {
    final container = await pump(tester, const Size(1366, 1024));
    await tester.fling(find.byType(TabBarView), const Offset(-600, 0), 1000);
    await h.settle(tester);
    expect(container.read(libraryTabProvider), LibraryTab.images);
    expect(find.byType(ImagesTab), findsOneWidget);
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
        child: withLook(MaterialApp(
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
        )),
      ));
      await h.tapKey(tester, 'visit');
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(find.byKey(const ValueKey('tripBar')), findsOneWidget);
      expect(actionSaying(l10n.tripBack), findsOneWidget);

      // Figures: "Add to my story" picks; the bar adds them and the library stays open.
      expect(actionLabel(tester, 'figuresPickForStory'), l10n.tripAddToStory);
      await h.tapKey(tester, 'figuresPickForStory');
      final mia = h.figures['Mia']!.id;
      final tile = find.byKey(ValueKey('figure-${mia.value}'));
      await tester.scrollUntilVisible(tile, 100,
          scrollable: h.scrollableOf('libraryFigures'));
      await tester.ensureVisible(tile);
      await tester.pump();
      await tester.tapAt(tester.getTopLeft(tile) + const Offset(24, 24));
      await h.settle(tester);
      expect(actionLabel(tester, 'figuresMakeStory'), l10n.tripAddFigures(1));
      await h.tapKey(tester, 'figuresMakeStory');
      expect(find.byKey(const ValueKey('tripAdded')), findsOneWidget);
      expect(find.byKey(const ValueKey('tripBar')), findsOneWidget);

      // Stage sets: the page's "Add to my story", which leads back to the library.
      await h.tapKey(tester, 'libraryTab-stageSets');
      await h.tapKey(tester, 'stageSet-garden');
      expect(actionLabel(tester, 'stageSetMakeStory'), l10n.tripAddToStory);
      await h.tapKey(tester, 'stageSetMakeStory');
      expect(find.byKey(const ValueKey('stageSetPage')), findsNothing);
      expect(find.byKey(const ValueKey('tripBar')), findsOneWidget);

      // No door that would start a second story.
      await h.tapKey(tester, 'libraryTab-stories');
      expect(find.byKey(const ValueKey('storiesMakeStory')), findsNothing);
      final stories = tester.widget<StoriesTab>(find.byType(StoriesTab));
      expect((stories.onOpenDraft, stories.onMakeNewFrom), (null, null));

      // The trip has its own tab and search: the library's own are as they were.
      expect(scope.read(libraryTabProvider), LibraryTab.stories);
      expect(scope.read(figuresFindProvider), const ResourceQuery());

      await h.tapKey(tester, 'tripBack');
      expect(find.byType(LibraryHomeScreen), findsNothing);
      expect(back!.figures, [mia]);
      expect(back!.stageSets, const [StageSetId('garden')]);
      expect(tester.takeException(), isNull);
    });
  }
}
