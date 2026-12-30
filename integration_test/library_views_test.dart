// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show SoundsTab;
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import 'support/item_pages.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';

/// The library's tabs, tags and views on a real device, in English and German: two drawings
/// with figures (crayon demo art) are in the library; "Library" on the home opens it on
/// Figures, and each of the five tabs is visited once. The fox gets a tag in its sheet, the
/// owl the same tag from the suggestions and a new default role (movable, making sounds) in its
/// sheet, a stage set a tag in its action sheet. The Figures
/// tab switches to "by drawing" and "by tag", the Stage sets tab to "by tag". Screenshots `library-tabs-<locale>`, `library-tab-<tab>-<locale>`,
/// `figure-sheet-<locale>`, `library-by-drawing-<locale>`, `library-by-tag-<locale>`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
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
    // A page's rarer actions are under "more"; a tile of the library is below the pages.
    await reach(tester, key);
    final finder = find.byKey(ValueKey(key)).first;
    await bringIntoReach(tester, finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Groups the open tab in its filter sheet.
  Future<void> groupBy(WidgetTester tester, String id) async {
    await tapKey(tester, 'filterBarFilter');
    await tapKey(tester, 'group-$id');
    await binding.takeScreenshot(
        'library-filter-sheet-$id-${Localizations.localeOf(tester.element(find.byKey(const ValueKey('filterSheetDone')))).languageCode}');
    await tapKey(tester, 'filterSheetDone');
  }

  /// Leaves a thing's page (a figure's, a stage set's).
  Future<void> closeSheet(WidgetTester tester) async {
    await leavePage(tester);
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
    testWidgets('tag figures and a stage set, group the library ($locale)',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [Locale(locale)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final root = await Directory.systemTemp.createTemp('library_views');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);
      final stageSets = DriftStageSetLibrary(
          StoriesDatabase(NativeDatabase.memory()),
          () async => Directory('${root.path}/stories'));
      addTearDown(stageSets.close);
      // The Stories tab is visited: an empty story store of its own.
      final stories =
          DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
      addTearDown(stories.close);

      // Two drawings (synthetic sheets) with demo figures as sprites (dart:ui work, so in
      // runAsync).
      final (_, second, fox, owl, meadow) = (await tester.runAsync(() async {
        final sheets = await separateSheets(width: 1000, height: 714);
        Future<FigureDraft> draft(
            DemoPainter paint, DefaultRole role, String name, int x) async {
          final png = await renderPng(paint, const ui.Size(200, 200));
          return FigureDraft(
            spritePng: png,
            maskPng: png,
            box: PixelBox(x: x, y: 100, width: 200, height: 200),
            defaultRole: role,
            name: name,
          );
        }

        final first = await library.addDrawing(sheets[0].jpeg);
        final second = await library.addDrawing(sheets[1].jpeg);
        final [fox, tree] = await library.saveFigures(first.id, [
          await draft(paintFox, DefaultRole.actor, 'Fox', 50),
          await draft(paintTree, DefaultRole.fixed, 'Tree', 400),
        ]);
        final [owl, _] = await library.saveFigures(second.id, [
          await draft(paintOwl, DefaultRole.actor, 'Owl', 50),
          await draft(paintHedgehog, DefaultRole.movable, 'Hedgehog', 400),
        ]);
        final meadow = await stageSets.save(StageSet(
          id: const StageSetId('meadow'),
          title: 'Meadow',
          screens: [
            StageScreen(
                base: const PaperScreenBase(SolidFill(0xFFB5E3A1)),
                figures: [
                  PlacedFigure(
                      figure: FigureRef(tree.id.value),
                      x: 0.5,
                      y: 0.9,
                      role: StageRole.fixed,
                      makesSounds: false),
                ]),
          ],
          createdAt: DateTime.utc(2026, 12, 11),
          updatedAt: DateTime.utc(2026, 12, 11),
        ));
        return (first, second, fox, owl, meadow);
      }))!;

      await binding.convertFlutterSurfaceToImage();
      await pumpKritzelApp(tester, overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        stageSetLibraryProvider.overrideWithValue(stageSets),
        storyLibraryProvider.overrideWithValue(stories),
      ]);
      await tester.pumpAndSettle();
      await tapKey(tester, 'library');
      // The library opens on Stories (plan library-filter-sort); each tab once (screenshots
      // `library-tabs-<locale>` on Figures and `library-tab-<tab>-<locale>`).
      expect(find.byType(StoriesTab), findsOneWidget);
      for (final tab in ['stories', 'images', 'stageSets', 'sounds']) {
        await tapKey(tester, 'libraryTab-$tab');
        await binding.takeScreenshot('library-tab-$tab-$locale');
      }
      expect(find.byType(SoundsTab), findsOneWidget);
      await tapKey(tester, 'libraryTab-figures');
      expect(find.byType(FiguresTab), findsOneWidget);
      await binding.takeScreenshot('library-tabs-$locale');

      // The fox gets a tag in its sheet, the owl the same tag from the suggestions.
      await tapKey(tester, 'figure-${fox.id.value}');
      await tester.enterText(find.byKey(const ValueKey('tagAddField')), tag);
      await tapKey(tester, 'tagAddButton');
      await closeSheet(tester);
      await tapKey(tester, 'figure-${owl.id.value}');
      await tapKey(tester, 'tagSuggestion-$tag');
      // The owl's default role (what it starts with in a stage set): an actor that makes
      // sounds; made movable it falls silent, and the family switches its sounds back on.
      await binding.takeScreenshot('figure-sheet-$locale');
      await tapKey(tester, 'defaultRole-movable');
      expect(
          tester
              .widget<SwitchListTile>(
                  find.byKey(const ValueKey('figureMakesSounds')))
              .value,
          isFalse);
      await tapKey(tester, 'figureMakesSounds');
      await closeSheet(tester);
      expect((await library.figure(fox.id))!.tags, [tag]);
      final storedOwl = (await library.figure(owl.id))!;
      expect(storedOwl.tags, [tag]);
      expect((storedOwl.defaultRole, storedOwl.makesSounds),
          (DefaultRole.movable, true));

      // By drawing.
      await scrollToTop(tester, 'libraryFigures');
      await groupBy(tester, 'picture');
      expect(find.byKey(ValueKey('figureSection-${second.id.value}')),
          findsOneWidget);
      await binding.takeScreenshot('library-by-drawing-$locale');

      // By tag: the fox and the owl under the tag.
      await groupBy(tester, 'tag');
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

      // A stage set gets a tag on its page and shows under it.
      await tapKey(tester, 'libraryTab-stageSets');
      await tapKey(tester, 'stageSet-${meadow.id.value}');
      await tester.enterText(find.byKey(const ValueKey('tagAddField')), summer);
      await tapKey(tester, 'tagAddButton');
      await closeSheet(tester);
      expect((await stageSets.stageSet(meadow.id))!.tags, [summer]);
      await scrollToTop(tester, 'libraryStageSets');
      await groupBy(tester, 'tag');
      expect(
          find.descendant(
              of: find.byKey(ValueKey('stageSetSection-tag-$summer-items')),
              matching: find.byKey(ValueKey('stageSet-${meadow.id.value}'))),
          findsOneWidget);
    });
  }
}
