// SPDX-License-Identifier: AGPL-3.0-or-later

// Home's "Carry on" (plan made-together, T3) at phone and tablet sizes, portrait and
// landscape, in English and German, at text scale 1.0 and 2.0: shown for the newest draft
// (it opens the draft's review), else for a picture with an open step (it opens its "Made
// together" page), not shown otherwise; it comes and goes with the library and never moves
// the main actions. The app as its entry points wire it, on in-memory libraries with made-up
// items.

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/app/store_build.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/drawings/library_tabs/library_tab_harness.dart'
    show libraryTestJpeg, libraryTestPng, librarySizes;
import '../support/finding.dart';
import '../support/real_io.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DriftDrawingLibrary library;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late DriftStoryLibrary stories;
  var tick = 0;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tick = 0;
    root = Directory.systemTemp.createTempSync('carry_on_test');
    DateTime clock() =>
        DateTime.utc(2026, 12, 10).add(Duration(minutes: tick++));
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async =>
          (width: 300, height: 200, thumbnail: libraryTestPng),
      clock: clock,
    );
    db = StoriesDatabase(NativeDatabase.memory());
    stageSets = DriftStageSetLibrary(
        db, () async => Directory('${root.path}/stories'),
        clock: clock);
    stories = DriftStoryLibrary(db, closeDatabase: false, clock: clock);
  });

  tearDown(() async {
    await stories.close();
    await stageSets.close();
    await library.close();
    root.deleteSync(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester, Size size,
      {String locale = 'en', double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [Locale(locale)];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(overrides: [
      ...appOverrides(storeBuild: StoreBuild.fdroid),
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
    ], child: const KritzelTheaterApp()));
    await settleRealIo(tester, quietRounds: 10);
  }

  Future<Drawing> picture(WidgetTester tester) async =>
      (await tester.runAsync(() => library.addDrawing(libraryTestJpeg)))!;

  Future<Story> story(WidgetTester tester, String id,
          {bool draft = false}) async =>
      (await tester.runAsync(() => stories.save(Story(
            id: StoryId(id),
            title: 'Mimi in the garden',
            language: 'en',
            createdAt: DateTime.utc(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 1),
            marks: [if (draft) SystemMark.draft],
            content: ScriptedStory(StoryScript(cast: const [], scenes: [
              Scene(
                  id: 'one',
                  timeline: const [SayStep(Narrator(), 'Once upon a time.')]),
            ])),
          ))))!;

  final carryOn = find.byKey(const ValueKey('homeCarryOn'));

  /// Where the three main actions and the scan sit.
  List<Rect> mainActions(WidgetTester tester) => [
        for (final key in const [
          'homePlayStory',
          'homeCreateStory',
          'scanDrawing',
          'library',
        ])
          tester.getRect(find.byKey(ValueKey(key), skipOffstage: false)),
      ];

  for (final (i, (size, label)) in librarySizes.indexed) {
    for (final textScale in const [1.0, 2.0]) {
      final locale = (i.isEven) == (textScale == 1.0) ? 'en' : 'de';
      final text = locale == 'en' ? 'Carry on' : 'Weitermachen';

      testWidgets(
          'with neither a draft nor an open picture it isn\'t shown; with an '
          'open picture it is, and nothing else moves '
          '($label, $locale, text scale $textScale)', (tester) async {
        // A finished story alone is nothing to carry on with.
        await story(tester, 's-kept');
        await pumpApp(tester, size, locale: locale, textScale: textScale);
        expect(carryOn, findsNothing);
        final before = mainActions(tester);

        // A new picture (nothing cut yet): it shows, where the small actions are.
        final drawing = await picture(tester);
        await settleRealIo(tester, quietRounds: 10);
        expect(carryOn, findsOneWidget);
        expect(actionSaying(text), findsOneWidget);
        expect(mainActions(tester), before);
        final button = tester.getRect(carryOn);
        expect(button.height, greaterThanOrEqualTo(48));
        expect(button.left, greaterThanOrEqualTo(0));
        // Beside the hint and the settings, never under them.
        expect(
            button.right,
            lessThanOrEqualTo(
                tester.getRect(find.byKey(const ValueKey('settings'))).left));
        expect(tester.takeException(), isNull);

        await tester.tap(carryOn);
        await settleRealIo(tester, quietRounds: 10);
        final page =
            tester.widget<MadeTogetherScreen>(find.byType(MadeTogetherScreen));
        expect(
            page.subject, ResourceRef(ResourceKind.drawing, drawing.id.value));
        expect(tester.takeException(), isNull);
      });
    }

    final locale = i.isEven ? 'de' : 'en';
    testWidgets(
        'with a draft it opens the draft\'s review, also beside an open '
        'picture ($label, $locale)', (tester) async {
      await picture(tester);
      await story(tester, 's-draft', draft: true);
      await pumpApp(tester, size, locale: locale);
      expect(carryOn, findsOneWidget);
      await tester.tap(carryOn);
      await settleRealIo(tester, quietRounds: 10);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(find.byType(MadeTogetherScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'on a narrow phone in German at text scale 2.0 it keeps a finger\'s '
      'height and its place', (tester) async {
    await picture(tester);
    const size = Size(320, 640);
    await pumpApp(tester, size, locale: 'de', textScale: 2);
    final button = tester.getRect(carryOn);
    expect(button.height, greaterThanOrEqualTo(48));
    expect(button.left, greaterThanOrEqualTo(0));
    expect(
        button.right,
        lessThanOrEqualTo(
            tester.getRect(find.byKey(const ValueKey('settings'))).left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('it goes when the work is done or deleted', (tester) async {
    final draft = await story(tester, 's-draft', draft: true);
    await pumpApp(tester, const Size(390, 844));
    expect(carryOn, findsOneWidget);
    await tester.runAsync(() => stories.delete(draft.id));
    await settleRealIo(tester, quietRounds: 10);
    expect(carryOn, findsNothing);
    final drawing = await picture(tester);
    await settleRealIo(tester, quietRounds: 10);
    expect(carryOn, findsOneWidget);
    await tester.runAsync(() => library.deleteDrawing(drawing.id));
    await settleRealIo(tester, quietRounds: 10);
    expect(carryOn, findsNothing);
  });
}
