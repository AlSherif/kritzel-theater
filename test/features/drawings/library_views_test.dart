// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/domain/saved_backdrop.dart';
import 'package:kritzel_theater/features/drawings/presentation/drawings_providers.dart';
import 'package:material_ui/material_ui.dart';

/// A 1×1 transparent PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0x7A, 0x5E, 0xAB, 0x3F, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

final _jpeg =
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(16, 0)]);

class _FakeRenderer implements BackdropRenderer {
  @override
  Future<Uint8List> render(FlatBase base, List<FlatItem> items) async => _jpeg;
}

class _FakeRemover implements ActorRemover {
  @override
  Future<Uint8List> removeActors(
          Uint8List drawingJpeg, List<ActorCutout> actors) async =>
      drawingJpeg;
}

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DriftDrawingLibrary library;
  late Drawing room, sheet;
  late Map<String, Figure> figures;
  var tick = 0;

  setUp(() {
    root = Directory.systemTemp.createTempSync('library_views_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async => (width: 300, height: 200, thumbnailPng: _png),
      clock: () => DateTime.utc(2026, 12, 10).add(Duration(minutes: tick++)),
    );
  });

  tearDown(() async {
    await library.close();
    root.deleteSync(recursive: true);
  });

  FigureDraft draft(SuggestedRole role, String name, {int x = 10}) =>
      FigureDraft(
        spritePng: _png,
        maskPng: _png,
        box: PixelBox(x: x, y: 10, width: 40, height: 100),
        role: role,
        name: name,
      );

  Future<void> fill(WidgetTester tester) async {
    await tester.runAsync(() async {
      room = await library.addDrawing(_jpeg);
      sheet = await library.addDrawing(_jpeg);
      final saved = [
        ...await library.saveFigures(room.id, [
          draft(SuggestedRole.actor, 'Mia'),
          draft(SuggestedRole.scenery, 'Tree', x: 80),
        ]),
        ...await library.saveFigures(sheet.id, [
          draft(SuggestedRole.actor, 'Fox'),
          draft(SuggestedRole.prop, 'Ball', x: 80),
        ]),
      ];
      figures = {for (final f in saved) f.name!: f};
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, Size size, {String? locale}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        backdropRendererProvider.overrideWithValue(_FakeRenderer()),
        actorRemoverProvider.overrideWithValue(_FakeRemover()),
      ],
      child: MaterialApp(
        locale: locale == null ? null : Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LibraryScreen(),
      ),
    ));
    await settle(tester);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Closes the open bottom sheet (on a low screen it covers the barrier).
  Future<void> closeSheet(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await settle(tester);
  }

  Finder scrollableOf(String tab) => find
      .descendant(
          of: find.byKey(ValueKey(tab)), matching: find.byType(Scrollable))
      .first;

  /// Scrolls [tab] until [itemKey] shows inside [section]'s grid; fails if it never does.
  Future<void> expectIn(
      WidgetTester tester, String tab, String section, String itemKey) async {
    final finder = find.descendant(
        of: find.byKey(ValueKey('$section-items')),
        matching: find.byKey(ValueKey(itemKey)));
    await tester.scrollUntilVisible(finder, 150,
        scrollable: scrollableOf(tab), maxScrolls: 100);
    expect(finder, findsOneWidget, reason: '$itemKey in $section');
  }

  Future<void> scrollToTop(WidgetTester tester, String tab) async {
    final position = tester.state<ScrollableState>(scrollableOf(tab)).position;
    position.jumpTo(0);
    await tester.pumpAndSettle();
  }

  Future<List<String>> tagsOf(WidgetTester tester, String name) async =>
      (await tester.runAsync(() => library.figure(figures[name]!.id)))!.tags;

  for (final (size, label) in _sizes) {
    testWidgets(
        'figures get tags in their sheet and group by drawing and by '
        'tag ($label, English)', (tester) async {
      await fill(tester);
      await pump(tester, size, locale: 'en');
      await tapKey(tester, 'libraryTab-figures');
      expect(find.text('All'), findsOneWidget);

      // Mia's sheet: rename, add two tags (field, button), remove one.
      await tapKey(tester, 'figure-${figures['Mia']!.id.value}');
      expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
      expect(find.byKey(const ValueKey('figureSheetRole')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('figureName')), 'Mia Maus');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      await tester.enterText(
          find.byKey(const ValueKey('tagAddField')), '  Knights ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      await tester.enterText(
          find.byKey(const ValueKey('tagAddField')), 'castle');
      await tapKey(tester, 'tagAddButton');
      expect(await tagsOf(tester, 'Mia'), ['castle', 'Knights']);
      expect(find.byKey(const ValueKey('tagChip-Knights')), findsOneWidget);
      expect(
          tester.getSize(find.byKey(const ValueKey('tagChip-Knights'))).height,
          greaterThanOrEqualTo(48));
      await tapKey(tester, 'tagRemove-castle');
      expect(await tagsOf(tester, 'Mia'), ['Knights']);
      expect(find.byKey(const ValueKey('tagChip-castle')), findsNothing);
      await closeSheet(tester);
      expect(
          (await tester.runAsync(() => library.figure(figures['Mia']!.id)))!
              .name,
          'Mia Maus');

      // The tree's sheet suggests Mia's tag; a tap adds it. A name typed and left is kept.
      await tapKey(tester, 'figure-${figures['Tree']!.id.value}');
      await tester.enterText(find.byKey(const ValueKey('tagAddField')), 'kni');
      await tester.pump();
      await tapKey(tester, 'tagSuggestion-Knights');
      expect(await tagsOf(tester, 'Tree'), ['Knights']);
      expect(find.byKey(const ValueKey('tagSuggestion-Knights')), findsNothing,
          reason: 'not suggested once it is on the figure');
      await tester.enterText(find.byKey(const ValueKey('figureName')), 'Oak');
      await closeSheet(tester);
      await settle(tester);
      expect(
          (await tester.runAsync(() => library.figure(figures['Tree']!.id)))!
              .name,
          'Oak');

      // By tag: Mia and the tree under "Knights", the others under "No tag".
      await scrollToTop(tester, 'libraryFigures');
      await tapKey(tester, 'libraryView-figures-tag');
      await expectIn(tester, 'libraryFigures', 'figureSection-tag-Knights',
          'figure-${figures['Mia']!.id.value}');
      await expectIn(tester, 'libraryFigures', 'figureSection-tag-Knights',
          'figure-${figures['Tree']!.id.value}');
      await expectIn(tester, 'libraryFigures', 'figureSection-noTag',
          'figure-${figures['Fox']!.id.value}');
      await expectIn(tester, 'libraryFigures', 'figureSection-noTag',
          'figure-${figures['Ball']!.id.value}');
      expect(find.text('No tag'), findsOneWidget);

      // By drawing: newest drawing first, each figure under its drawing.
      await scrollToTop(tester, 'libraryFigures');
      await tapKey(tester, 'libraryView-figures-drawing');
      await expectIn(
          tester,
          'libraryFigures',
          'figureSection-${sheet.id.value}',
          'figure-${figures['Fox']!.id.value}');
      await expectIn(tester, 'libraryFigures', 'figureSection-${room.id.value}',
          'figure-${figures['Tree']!.id.value}');
      await scrollToTop(tester, 'libraryFigures');
      expect(find.textContaining('Drawing from'), findsWidgets);
      // The view is kept when the tab changes.
      await tapKey(tester, 'libraryTab-drawings');
      await tapKey(tester, 'libraryTab-figures');
      expect(find.byKey(ValueKey('figureSection-${sheet.id.value}')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'backdrops get tags in their action sheet and group by drawing '
        'and by tag ($label, German)', (tester) async {
      await fill(tester);
      final (garden, roomBackdrop) = (await tester.runAsync(() async => (
            await library.saveBackdrop(
                name: 'Garten',
                base: const PaperBase(SolidLayoutFill(0xFFFFFFFF)),
                items: [
                  LayoutItem(figure: figures['Tree']!.id, x: 0.5, y: 0.8)
                ]),
            await library.saveBackdrop(
                name: 'Zimmer', base: DrawingBase(room.id), items: const []),
          )))!;
      await pump(tester, size, locale: 'de');
      await tapKey(tester, 'libraryTab-backdrops');
      expect(find.text('Nach Tag'), findsOneWidget);

      // Tags in the action sheet; no parent gate.
      await tapKey(tester, 'backdrop-${garden.id.value}');
      expect(find.byKey(const ValueKey('backdropTags')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('tagAddField')), 'Sommer');
      await tapKey(tester, 'tagAddButton');
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(find.text('Schon benutzt'), findsNothing);
      await closeSheet(tester);
      final stored =
          (await tester.runAsync(() => library.backdrop(garden.id)))!;
      expect(stored.tags, ['Sommer']);
      expect(stored.updatedAt, garden.updatedAt, reason: 'not the recipe');

      // By drawing: a drawing's whole-drawing tile and the backdrops on it; paper last.
      await scrollToTop(tester, 'libraryBackdrops');
      await tapKey(tester, 'libraryView-backdrops-drawing');
      await expectIn(
          tester,
          'libraryBackdrops',
          'backdropSection-${sheet.id.value}',
          'wholeDrawing-${sheet.id.value}');
      await expectIn(tester, 'libraryBackdrops',
          'backdropSection-${room.id.value}', 'wholeDrawing-${room.id.value}');
      await expectIn(
          tester,
          'libraryBackdrops',
          'backdropSection-${room.id.value}',
          'backdrop-${roomBackdrop.id.value}');
      await expectIn(tester, 'libraryBackdrops', 'backdropSection-paper',
          'backdrop-${garden.id.value}');
      expect(find.text('Leeres Papier'), findsOneWidget);

      // By tag: saved backdrops only.
      await scrollToTop(tester, 'libraryBackdrops');
      await tapKey(tester, 'libraryView-backdrops-tag');
      await expectIn(tester, 'libraryBackdrops', 'backdropSection-tag-Sommer',
          'backdrop-${garden.id.value}');
      await expectIn(tester, 'libraryBackdrops', 'backdropSection-noTag',
          'backdrop-${roomBackdrop.id.value}');
      expect(find.text('Ohne Tag'), findsOneWidget);
      expect(
          find.byKey(ValueKey('wholeDrawing-${room.id.value}')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('empty states: no figures, no saved backdrop to group by tag',
      (tester) async {
    await tester.runAsync(() async => room = await library.addDrawing(_jpeg));
    await pump(tester, const Size(390, 844), locale: 'en');
    await tapKey(tester, 'libraryTab-figures');
    expect(find.byKey(const ValueKey('libraryNoFigures')), findsOneWidget);
    await tapKey(tester, 'libraryTab-backdrops');
    await tapKey(tester, 'libraryView-backdrops-tag');
    expect(
        find.byKey(const ValueKey('libraryNoSavedBackdrops')), findsOneWidget);
    await tapKey(tester, 'libraryView-backdrops-drawing');
    expect(find.byKey(ValueKey('backdropSection-${room.id.value}')),
        findsOneWidget);
  });

  testWidgets('an item with 20 tags takes no more', (tester) async {
    await fill(tester);
    await tester.runAsync(() => library.setFigureTags(
        figures['Fox']!.id, [for (var i = 0; i < 20; i++) 'tag $i']));
    await pump(tester, const Size(1024, 1366), locale: 'en');
    await tapKey(tester, 'libraryTab-figures');
    await tapKey(tester, 'figure-${figures['Fox']!.id.value}');
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('tagAddField')))
            .enabled,
        isFalse);
    expect(find.text('At most 20 tags'), findsOneWidget);
    await tapKey(tester, 'tagRemove-tag 0');
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('tagAddField')))
            .enabled,
        isTrue);
  });

  for (final (size, label) in _sizes) {
    for (final (locale, orange, brown) in [
      ('en', 'Orange', 'Brown'),
      ('de', 'Orange', 'Braun'),
    ]) {
      testWidgets(
          'the figure sheet shows the measured colours ($label, $locale)',
          (tester) async {
        await fill(tester);
        await tester
            .runAsync(() => library.storeMeasurements(room.id, figures: {
                  figures['Mia']!.id: (
                    box: figures['Mia']!.box,
                    look: MeasuredLook(
                      colours: [
                        ColourShare(
                            argb: 0xFFF08C1E,
                            share: 0.6,
                            word: ColourWord.orange),
                        ColourShare(
                            argb: 0xFF825028,
                            share: 0.3,
                            word: ColourWord.brown),
                      ],
                      brightness: 60,
                      areaShare: 0.1,
                      heightShare: 0.5,
                    ),
                  ),
                }));
        await pump(tester, size, locale: locale);
        await tapKey(tester, 'libraryTab-figures');

        await tapKey(tester, 'figure-${figures['Mia']!.id.value}');
        await settle(tester);
        expect(find.byKey(const ValueKey('figureColours')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColour-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColour-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColour-2')), findsNothing);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('figureColour-0')),
                matching: find.text(orange)),
            findsOneWidget);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('figureColour-1')),
                matching: find.text(brown)),
            findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeSheet(tester);

        // Not measured yet: no swatches.
        await tapKey(tester, 'figure-${figures['Fox']!.id.value}');
        await settle(tester);
        expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColours')), findsNothing);
        await closeSheet(tester);
      });
    }
  }
}
