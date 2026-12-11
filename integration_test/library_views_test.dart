// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';

/// The library's tabs, tags and views on a real device, in English and German: two drawings
/// with figures (crayon demo art) are in the library; "Library" on the home opens it on
/// Figures, and each of the five tabs is visited once. The fox gets a tag in its sheet, the
/// owl the same tag from the suggestions, a saved backdrop a tag in its action sheet. The
/// Figures tab switches to "by drawing" and "by tag", the Stage sets tab (saved backdrops for
/// now) to "by tag". Screenshots `library-tabs-<locale>`, `library-tab-<tab>-<locale>`,
/// `library-by-drawing-<locale>`, `library-by-tag-<locale>`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Waits (bounded by real time) for database and file work to finish.
  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(find.byType(CircularProgressIndicator, skipOffstage: false))
          ? 0
          : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> closeSheet(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await settle(tester);
  }

  Future<void> scrollToTop(WidgetTester tester, String tab) async {
    tester
        .state<ScrollableState>(find
            .descendant(
                of: find.byKey(ValueKey(tab)),
                matching: find.byType(Scrollable))
            .first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
  }

  for (final (locale, tag, summer) in [
    ('en', 'Forest friends', 'Summer'),
    ('de', 'Waldfreunde', 'Sommer'),
  ]) {
    testWidgets('tag figures and a backdrop, group the library ($locale)',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [Locale(locale)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final root = await Directory.systemTemp.createTemp('library_views');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);

      // Two drawings (synthetic sheets) with demo figures as sprites (dart:ui work, so in
      // runAsync).
      final (_, second, fox, owl, meadow) = (await tester.runAsync(() async {
        final sheets = await separateSheets(width: 1000, height: 714);
        Future<FigureDraft> draft(
            DemoPainter paint, SuggestedRole role, String name, int x) async {
          final png = await renderPng(paint, const ui.Size(200, 200));
          return FigureDraft(
            spritePng: png,
            maskPng: png,
            box: PixelBox(x: x, y: 100, width: 200, height: 200),
            role: role,
            name: name,
          );
        }

        final first = await library.addDrawing(sheets[0].jpeg);
        final second = await library.addDrawing(sheets[1].jpeg);
        final [fox, tree] = await library.saveFigures(first.id, [
          await draft(paintFox, SuggestedRole.actor, 'Fox', 50),
          await draft(paintTree, SuggestedRole.scenery, 'Tree', 400),
        ]);
        final [owl, _] = await library.saveFigures(second.id, [
          await draft(paintOwl, SuggestedRole.actor, 'Owl', 50),
          await draft(paintHedgehog, SuggestedRole.prop, 'Hedgehog', 400),
        ]);
        final meadow = await library.saveBackdrop(
            name: 'Meadow',
            base: const PaperBase(SolidLayoutFill(0xFFB5E3A1)),
            items: [LayoutItem(figure: tree.id, x: 0.5, y: 0.9)]);
        return (first, second, fox, owl, meadow);
      }))!;

      await binding.convertFlutterSurfaceToImage();
      await tester.pumpWidget(ProviderScope(
        overrides: [drawingLibraryProvider.overrideWithValue(library)],
        child: const KritzelTheaterApp(),
      ));
      await tester.pumpAndSettle();
      await tapKey(tester, 'library');
      // The library opens on Figures; each tab once (screenshots `library-tabs-<locale>` on
      // Figures and `library-tab-<tab>-<locale>`).
      expect(find.byType(FiguresTab), findsOneWidget);
      await binding.takeScreenshot('library-tabs-$locale');
      for (final tab in ['stories', 'stageSets', 'images', 'sounds']) {
        await tapKey(tester, 'libraryTab-$tab');
        await binding.takeScreenshot('library-tab-$tab-$locale');
      }
      expect(find.byKey(const ValueKey('soundsPlaceholder')), findsOneWidget);
      await tapKey(tester, 'libraryTab-figures');

      // The fox gets a tag in its sheet, the owl the same tag from the suggestions.
      await tapKey(tester, 'figure-${fox.id.value}');
      await tester.enterText(find.byKey(const ValueKey('tagAddField')), tag);
      await tapKey(tester, 'tagAddButton');
      await closeSheet(tester);
      await tapKey(tester, 'figure-${owl.id.value}');
      await tapKey(tester, 'tagSuggestion-$tag');
      await closeSheet(tester);
      expect((await library.figure(fox.id))!.tags, [tag]);
      expect((await library.figure(owl.id))!.tags, [tag]);

      // By drawing.
      await scrollToTop(tester, 'libraryFigures');
      await tapKey(tester, 'libraryView-figures-drawing');
      expect(find.byKey(ValueKey('figureSection-${second.id.value}')),
          findsOneWidget);
      await binding.takeScreenshot('library-by-drawing-$locale');

      // By tag: the fox and the owl under the tag.
      await tapKey(tester, 'libraryView-figures-tag');
      expect(find.byKey(ValueKey('figureSection-tag-$tag')), findsOneWidget);
      final tagged = find.byKey(ValueKey('figureSection-tag-$tag-items'));
      expect(
          find.descendant(
              of: tagged,
              matching: find.byKey(ValueKey('figure-${fox.id.value}'))),
          findsOneWidget);
      expect(
          find.descendant(
              of: tagged,
              matching: find.byKey(ValueKey('figure-${owl.id.value}'))),
          findsOneWidget);
      await binding.takeScreenshot('library-by-tag-$locale');

      // A saved backdrop gets a tag in its action sheet and shows under it.
      await tapKey(tester, 'libraryTab-stageSets');
      await tapKey(tester, 'backdrop-${meadow.id.value}');
      await tester.enterText(find.byKey(const ValueKey('tagAddField')), summer);
      await tapKey(tester, 'tagAddButton');
      await closeSheet(tester);
      expect((await library.backdrop(meadow.id))!.tags, [summer]);
      await scrollToTop(tester, 'libraryBackdrops');
      await tapKey(tester, 'libraryView-backdrops-tag');
      expect(
          find.descendant(
              of: find.byKey(ValueKey('backdropSection-tag-$summer-items')),
              matching: find.byKey(ValueKey('backdrop-${meadow.id.value}'))),
          findsOneWidget);
    });
  }
}
