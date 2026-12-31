// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/typing.dart';
import 'support/look_finders.dart';

/// Finding things in the library on a real device (plan library-filter-sort): four figures
/// from two pictures are in the library. On Figures a word narrows the list, the search
/// targets narrow what is read, a filter is set in the sheet and removed by its mark, the
/// list is sorted by name; the library is closed and opened again and still shows the tab,
/// the filter and the order; then two figures are picked and tagged at once. Screenshots
/// `library-find-word`, `library-find-sheet`, `library-find-kept`, `library-find-pick`.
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
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  testWidgets(
      'search, search targets, a filter, sorting, all kept over closing the '
      'library, and tags for two picked figures', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final root = await Directory.systemTemp.createTemp('library_find');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final db = StoriesDatabase(NativeDatabase.memory());
    final stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    final stories = DriftStoryLibrary(db, closeDatabase: false);

    // Two pictures (synthetic sheets) with demo figures as sprites (dart:ui work, so in
    // runAsync). The fox carries the tag "Owl friends": the word "owl" is in the owl's name
    // and in the fox's tag.
    final (fox, tree, owl, hedgehog) = (await tester.runAsync(() async {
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
      final [owl, hedgehog] = await library.saveFigures(second.id, [
        await draft(paintOwl, DefaultRole.actor, 'Owl', 50),
        await draft(paintHedgehog, DefaultRole.movable, 'Hedgehog', 400),
      ]);
      await library.setFigureTags(fox.id, ['Owl friends']);
      return (fox, tree, owl, hedgehog);
    }))!;
    final all = [fox, tree, owl, hedgehog];
    Finder tile(Figure f) => find.byKey(ValueKey('figure-${f.id.value}'));

    /// The names of the figures listed, in reading order.
    List<String> listed(WidgetTester tester) {
      final at = {
        for (final f in all)
          if (shows(tile(f))) f.name!: tester.getTopLeft(tile(f)),
      };
      return at.keys.toList()
        ..sort((a, b) {
          final (p, q) = (at[a]!, at[b]!);
          return p.dy != q.dy ? p.dy.compareTo(q.dy) : p.dx.compareTo(q.dx);
        });
    }

    Future<void> search(WidgetTester tester, String text) async {
      await typeInto(
          tester, find.byKey(const ValueKey('filterBarSearch')), text);
      await settle(tester);
    }

    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
    ]);
    await tester.pumpAndSettle();
    await tapKey(tester, 'library');
    // The library opens on Stories.
    expect(find.byType(StoriesTab), findsOneWidget);
    await tapKey(tester, 'libraryTab-figures');
    expect(listed(tester), hasLength(4));

    // A word: in the owl's name and in the fox's tag.
    await search(tester, 'owl');
    expect(listed(tester).toSet(), {'Fox', 'Owl'});
    await binding.takeScreenshot('library-find-word');
    // Without the tags as a search target only the owl is left; the button says so.
    await tapKey(tester, 'filterBarTargets');
    await tapKey(tester, 'filterBarTarget-tags');
    expect(listed(tester), ['Owl']);
    expect(find.byKey(const ValueKey('filterBarTargetsMark')), findsOneWidget);
    // A word nobody has: the tab says so and offers the way back.
    await search(tester, 'giraffe');
    expect(find.byKey(const ValueKey('nothingFound')), findsOneWidget);
    await tapKey(tester, 'nothingFoundClear');
    expect(listed(tester), hasLength(4));

    // A filter from the sheet, removed again by its mark.
    await tapKey(tester, 'filterBarFilter');
    await binding.takeScreenshot('library-find-sheet');
    await tapKey(tester, 'filter-role-actor');
    await tapKey(tester, 'filterSheetDone');
    expect(listed(tester).toSet(), {'Fox', 'Owl'});
    await tapKey(tester, 'filterMark-role-actor');
    expect(listed(tester), hasLength(4));

    // Sorted by name, with the filter "movable or fixed" set through the sheet.
    await tapKey(tester, 'filterBarSort');
    await tapKey(tester, 'sort-name');
    await tapKey(tester, 'sortDone');
    expect(listed(tester), ['Fox', 'Hedgehog', 'Owl', 'Tree']);
    await tapKey(tester, 'filterBarFilter');
    await tapKey(tester, 'filter-role-movable');
    await tapKey(tester, 'filter-role-fixed');
    await tapKey(tester, 'filterSheetDone');
    expect(listed(tester), ['Hedgehog', 'Tree']);

    // Closed and opened again: the tab, the filter and the order are as they were left.
    await goBack(tester);
    await settle(tester);
    expect(find.byType(FiguresTab), findsNothing);
    await tapKey(tester, 'library');
    expect(find.byType(FiguresTab), findsOneWidget);
    expect(listed(tester), ['Hedgehog', 'Tree']);
    expect(
        find.byKey(const ValueKey('filterMark-role-movable')), findsOneWidget);
    await binding.takeScreenshot('library-find-kept');
    await tapKey(tester, 'filterMarksClear');
    expect(listed(tester), ['Fox', 'Hedgehog', 'Owl', 'Tree']);

    // Two picked, tagged at once.
    await tapKey(tester, 'figuresPick');
    expect(find.byKey(const ValueKey('figuresPickBar')), findsOneWidget);
    await tapKey(tester, 'figure-${hedgehog.id.value}');
    await tapKey(tester, 'figure-${tree.id.value}');
    await binding.takeScreenshot('library-find-pick');
    await tapKey(tester, 'figuresPickTag');
    await typeInto(
        tester, find.byKey(const ValueKey('tagsToAddField')), 'Forest');
    await tapKey(tester, 'tagsToAddOk');
    expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing);
    expect((await library.figure(hedgehog.id))!.tags, ['Forest']);
    expect((await library.figure(tree.id))!.tags, ['Forest']);
    expect((await library.figure(fox.id))!.tags, ['Owl friends']);
    expect((await library.figure(owl.id))!.tags, isEmpty);
  });
}
