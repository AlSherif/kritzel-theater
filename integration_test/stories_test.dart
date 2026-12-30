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
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import 'support/item_pages.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/parent_gate.dart';
import 'support/typing.dart';

/// The story store on a real device (plan story-store): two stories (German and English) are
/// seeded through the store, with the fox of a drawing and a stage set's screen. The app runs in
/// English. The Stories tab lists both; the German story plays with German voices; the English
/// one is deleted behind the parent gate. The fox's sheet says where it is used, and deleting
/// it names the story and the stage set. Editing the stage set's used screen asks "Overwrite"
/// or "Save as a new copy"; the copy gets a new name and the original stays. Screenshots
/// `stories-tab`, `stories-figure-used-in`, `stories-stage-set-used`.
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

  Future<void> holdGate(WidgetTester tester) async {
    await passParentGate(tester);
    await settle(tester);
  }

  /// Waits (bounded by real time) until [finder] shows, pumping frames (the theater never
  /// settles).
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final clock = Stopwatch()..start();
    while (!shows(finder)) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
          reason: '$finder');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  testWidgets(
      'stories are listed, played in their own language and deleted; used '
      'figures and stage sets name their stories', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final root = await Directory.systemTemp.createTemp('stories_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final db = StoriesDatabase(NativeDatabase.memory());
    final stories = DriftStoryLibrary(db, closeDatabase: false);
    final stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(() async {
      await stories.close();
      await stageSets.close();
    });

    // A drawing with the fox (demo art as its sprite), a stage set with the fox on its screen,
    // and two stories seeded through the store.
    final (drawing, fox, meadow) = (await tester.runAsync(() async {
      final sheets = await separateSheets(width: 1000, height: 714);
      final png = await renderPng(paintFox, const ui.Size(200, 200));
      final drawing = await library.addDrawing(sheets[0].jpeg);
      final [fox] = await library.saveFigures(drawing.id, [
        FigureDraft(
          spritePng: png,
          maskPng: png,
          box: PixelBox(x: 50, y: 100, width: 200, height: 200),
          defaultRole: DefaultRole.actor,
          name: 'Fox',
        ),
      ]);
      final meadow = await stageSets.save(StageSet(
        id: const StageSetId('meadow'),
        title: 'Meadow',
        screens: [
          StageScreen(
              id: const ScreenId('sc1'),
              base: const PaperScreenBase(SolidFill(0xFFB5E3A1)),
              figures: [
                PlacedFigure(
                    figure: FigureRef(fox.id.value),
                    x: 0.3,
                    y: 0.9,
                    role: StageRole.fixed,
                    makesSounds: false),
              ]),
        ],
        createdAt: DateTime.utc(2026, 12, 11),
        updatedAt: DateTime.utc(2026, 12, 11),
      ));
      Story story(String id, String title, String language, String line,
              Backdrop backdrop, DateTime created) =>
          Story(
            id: StoryId(id),
            title: title,
            language: language,
            createdAt: created,
            updatedAt: created,
            sources: [DrawingRef(drawing.id.value)],
            content: ScriptedStory(StoryScript(
              cast: [
                CastMember(
                    id: const RoleId('fox'),
                    name: 'Fox',
                    figure: FigureRef(fox.id.value)),
              ],
              scenes: [
                Scene(
                  id: 'one',
                  backdrop: backdrop,
                  onStage: const [
                    Placement(role: RoleId('fox'), at: StagePoint(0.6, 0.9)),
                  ],
                  timeline: [SayStep(const RoleSpeaker(RoleId('fox')), line)],
                ),
              ],
            )),
          );
      await stories.save(story(
          'dragon',
          'Drachenreise',
          'de',
          'Hallo, ich bin der Fuchs.',
          const ScreenBackdrop(ScreenRef('meadow/sc1')),
          DateTime.utc(2026, 12, 19, 10)));
      await stories.save(story('bedtime', 'Bedtime', 'en', 'Good night.',
          Backdrop.paper, DateTime.utc(2026, 12, 19, 9)));
      return (drawing, fox, meadow);
    }))!;
    expect(drawing, isNotNull);

    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
    ]);
    await tester.pumpAndSettle();
    await tapKey(tester, 'library');

    // The Stories tab lists both, the newest first.
    await tapKey(tester, 'libraryTab-stories');
    expect(find.byKey(const ValueKey('story-dragon')), findsOneWidget);
    expect(find.byKey(const ValueKey('story-bedtime')), findsOneWidget);
    expect(find.text('Drachenreise'), findsOneWidget);
    await binding.takeScreenshot('stories-tab');

    // The German story plays with German voices in the English app.
    // The round button plays; the card opens the story's page.
    await tester.tap(find.byKey(const ValueKey('playStoryButton-dragon')));
    await waitFor(tester, find.byType(TheaterScreen));
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).language,
        'de-DE');
    await waitFor(tester, find.byKey(const ValueKey('close')));
    await tester.tap(find.byKey(const ValueKey('close')));
    await settle(tester);
    expect(find.byType(TheaterScreen), findsNothing);

    // The English story is deleted behind the parent gate.
    await tapKey(tester, 'deleteStory-bedtime');
    expect(find.text('Delete this story?'), findsOneWidget);
    await holdGate(tester);
    expect(find.byKey(const ValueKey('story-bedtime')), findsNothing);
    expect([for (final s in await stories.stories()) s.id.value], ['dragon']);

    // The fox's sheet: used in the stage set and the story; deleting it names both.
    await tapKey(tester, 'libraryTab-figures');
    await tapKey(tester, 'figure-${fox.id.value}');
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('figureUsedIn')), 100,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('figureSheet')),
                matching: find.byType(Scrollable))
            .first);
    expect(
        find.byKey(const ValueKey('figureUse-story-dragon')), findsOneWidget);
    expect(find.byKey(const ValueKey('figureUse-stageSet-meadow')),
        findsOneWidget);
    await binding.takeScreenshot('stories-figure-used-in');
    await leavePage(tester);
    await settle(tester);
    // By story: the fox under the story.
    await tapKey(tester, 'filterBarFilter');
    await tapKey(tester, 'group-story');
    await tapKey(tester, 'filterSheetDone');
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('figureSection-story-dragon-items')),
            matching: find.byKey(ValueKey('figure-${fox.id.value}'))),
        findsOneWidget);
    await tapKey(tester, 'deleteFigure-${fox.id.value}');
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
            .data,
        'Used in “Meadow” and “Drachenreise”.');
    await tapKey(tester, 'parentGateCancel');
    expect(await library.figure(fox.id), isNotNull);

    // The stage set's used screen changes: "Save as a new copy" with a new name.
    await tapKey(tester, 'libraryTab-stageSets');
    await tapKey(tester, 'stageSet-${meadow.id.value}');
    await tapKey(tester, 'stageSetEdit');
    await tester.tap(find.byKey(const ValueKey('stageSetFigure-0')));
    await settle(tester);
    await tapKey(tester, 'stageSetRemove');
    await tapKey(tester, 'stageSetSave');
    expect(find.byKey(const ValueKey('stageSetUsedDialog')), findsOneWidget);
    expect(find.text('Overwrite (1 story plays the change)'), findsOneWidget);
    await binding.takeScreenshot('stories-stage-set-used');
    await tapKey(tester, 'stageSetSaveAsCopy');
    // The field opens focused with the old name in it: typed the way that outlasts the
    // platform keyboard's late sync, which puts the old name back (the copy was then saved as
    // a second "Meadow").
    await typeInto(tester, find.byKey(const ValueKey('layoutNameField')),
        'Meadow at night');
    await tapKey(tester, 'layoutNameOk');
    final sets = await stageSets.stageSets();
    // As a list: a copy that kept the old name shows as a second "Meadow".
    expect(
        [for (final s in sets) s.title]..sort(), ['Meadow', 'Meadow at night']);
    expect((await stageSets.stageSet(meadow.id))!.screens.single.figures,
        hasLength(1),
        reason: 'the story keeps the original');
    expect(tester.takeException(), isNull);
  });
}
