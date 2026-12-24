// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/app/sample_install.dart';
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
import 'package:kritzel_theater/features/theater/effects/presentation/filter_orientation.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/filter_diagnostics.dart';
import 'support/quiet_hints.dart';
import 'support/stage_orientation.dart';
import 'support/start_app.dart';

/// The sample stories on a real device (plan sample-stories): a fresh install (empty
/// libraries) installs the app's sample pack from its assets, offline. The Stories tab lists
/// the samples under "Samples"; one plays; the home's "Play the sample show" plays the English
/// sample story; deleting it behind the parent gate keeps it deleted when the install runs
/// again (the next start), and the home then plays the built-in show. The story editor's stage
/// shows a moonlit sample scene with its look, and "Play from this scene" plays it; both
/// screenshots show the night grade the right way up (plan editor-scene-looks). Screenshots
/// `sample-stories`, `editor-stage-night` and `show-stage-night`.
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

  /// Waits (bounded by real time) until [finder] shows, pumping frames (the theater never
  /// settles).
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final clock = Stopwatch()..start();
    while (!shows(finder)) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 60)),
          reason: '$finder');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await waitFor(tester, find.byKey(ValueKey(key)));
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Taps the home's "Play the sample show" (the theater never settles: no settle after it).
  Future<void> tapPlay(WidgetTester tester) async {
    await waitFor(tester, find.byKey(const ValueKey('playSampleShow')));
    // At the bottom of the home (plan one-tap-story): scrolled to on a phone in landscape.
    await tester.ensureVisible(find.byKey(const ValueKey('playSampleShow')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('playSampleShow')));
    await tester.pump();
  }

  Future<void> holdGate(WidgetTester tester) async {
    final hold = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('parentGateHold'))));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await settle(tester);
  }

  Future<void> closeShow(WidgetTester tester) async {
    await waitFor(tester, find.byKey(const ValueKey('close')));
    await tester.tap(find.byKey(const ValueKey('close')));
    await settle(tester);
    expect(find.byType(TheaterScreen), findsNothing);
  }

  testWidgets(
      'a fresh install brings the samples; one plays, a deleted one stays '
      'deleted', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final root = await Directory.systemTemp.createTemp('sample_stories_test');
    addTearDown(() => root.delete(recursive: true));
    final drawings = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${root.path}/drawings')));
    addTearDown(drawings.close);
    final db = StoriesDatabase(NativeDatabase.memory());
    final stories = DriftStoryLibrary(db, closeDatabase: false);
    final stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(() async {
      await stories.close();
      await stageSets.close();
    });
    final container = kritzelAppContainer(overrides: [
      drawingLibraryProvider.overrideWithValue(drawings),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
    ]);
    addTearDown(container.dispose);
    final memory = _Memory();

    // The first start: the app's own pack, from its assets (no network).
    final manifest = (await loadSampleManifest(rootBundle))!;
    await tester.runAsync(() => runSampleInstall(container, memory: memory));
    expect(memory.ids, manifest.ids);
    final english = manifest.homeStory('en')!;
    expect(await tester.runAsync(() => stories.story(english)), isNotNull);

    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelAppIn(tester, container);
    await tester.pumpAndSettle();

    // The home plays the English sample story.
    await tapPlay(tester);
    await waitFor(tester, find.byType(TheaterScreen));
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).language,
        'en-US');
    await closeShow(tester);

    // The Stories tab lists the samples under "Samples".
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stories');
    await tapKey(tester, 'storiesFilter-samples');
    // The tab's own vertical list (on a phone the last scrollable is a row of chips).
    final list = find
        .descendant(
            of: find.byKey(const ValueKey('libraryStories')),
            matching: find.byType(Scrollable))
        .first;
    for (final id in [english.value]) {
      await tester.scrollUntilVisible(find.byKey(ValueKey('story-$id')), 200,
          scrollable: list);
      await settle(tester);
    }
    expect(find.byKey(ValueKey('story-${english.value}')), findsOneWidget);
    await binding.takeScreenshot('sample-stories');

    // The story editor's stage shows a scene's start with its look (plan editor-scene-looks):
    // the kitchen story's third scene is a moonlit night.
    const kitchen = 'sample-story-kitchen-en';
    // Back to the top of the list first (the kitchen story may sit above the English one).
    await tester.fling(list, const Offset(0, 4000), 4000);
    await settle(tester);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('story-$kitchen')), 200,
        scrollable: list);
    await settle(tester);
    await tapKey(tester, 'editStory-$kitchen');
    await tapKey(tester, 'editorScene-2');
    await tapKey(tester, 'editorShowStage');
    final editorStage = find.byKey(const ValueKey('editorStage'));
    TheaterGame editor() => tester
        .widget<GameWidget<TheaterGame>>(find.descendant(
            of: editorStage, matching: find.byType(GameWidget<TheaterGame>)))
        .game!;
    await waitFor(
        tester,
        find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('sceneStartRole-')));
    expect(editor().lookState.defined, isTrue);
    expect(editor().stageLook.night, isTrue);
    expect(editor().grade.darknessTarget, greaterThan(0.3));
    final glowing = editor().lights.sources.where((s) => s.glows).length;
    debugPrint('editor stage: ${editor().lights.sources.length} drawn lights, '
        '$glowing glowing, corner ${editor().lights.corner != null}');
    // The still stage's night has reached its darkness and its pools.
    final graded = Stopwatch()..start();
    while ((editor().grade.darkness - editor().grade.darknessTarget).abs() >
            0.02 ||
        editor().grade.pools.isEmpty) {
      expect(graded.elapsed, lessThan(const Duration(seconds: 10)),
          reason: 'the editor stage never reached its night');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
    final filters = 'filter flip: ${await measureFilterFlip()}, grade filter '
        'works: $gradeFilterWorks, transition filter works: '
        '$transitionFilterWorks, grade by shader: ${editor().grade.usesShader}';
    debugPrint('editor stage: $filters');
    // Both stages are measured before either failure stops the test.
    final unmeasured = <String>[];
    Future<void> guard(String stage, Future<Object> Function() check) async {
      try {
        debugPrint('$stage upright: ${await check()}');
      } on TestFailure catch (failure) {
        debugPrint('$stage: $failure');
        unmeasured.add('$stage: $failure');
      }
    }

    await captureRealScreen(tester, 'editor-stage-night');
    final editorShot = await binding.takeScreenshot('editor-stage-night');
    await guard(
        'editor stage',
        () => expectGradeUpright(
            editorShot,
            tester.getRect(find.descendant(
                of: editorStage,
                matching: find.byType(GameWidget<TheaterGame>))),
            tester.view.devicePixelRatio,
            editor().grade.pools,
            about: filters));

    // The show from this scene: the same night, graded the right way up.
    // The theater never settles: a plain tap.
    await tester
        .ensureVisible(find.byKey(const ValueKey('editorPlayFromScene')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('editorPlayFromScene')));
    await tester.pump();
    await waitFor(tester, find.byType(TheaterScreen));
    final showGame = find.descendant(
        of: find.byType(TheaterScreen),
        matching: find.byType(GameWidget<TheaterGame>));
    await waitFor(tester, showGame);
    final show = tester.widget<GameWidget<TheaterGame>>(showGame).game!;
    // Frozen once the night has held for 3 s (the scene's transition is over).
    final held = Stopwatch();
    var paused = false;
    show.pauseWhen(() {
      final grade = show.grade;
      final night = grade.darknessTarget > 0.3 &&
          (grade.darkness - grade.darknessTarget).abs() < 0.02 &&
          grade.pools.isNotEmpty;
      if (!night) {
        held
          ..stop()
          ..reset();
        return false;
      }
      held.start();
      return held.elapsed > const Duration(seconds: 3);
    }).then((_) => paused = true);
    final clock = Stopwatch()..start();
    while (!paused) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 60)),
          reason: 'the show never held its night');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
    await tester.pump();
    await captureRealScreen(tester, 'show-stage-night');
    final showShot = await binding.takeScreenshot('show-stage-night');
    await guard(
        'show stage',
        () => expectGradeUpright(
            showShot,
            tester.getRect(find.byKey(const ValueKey('stage'))),
            tester.view.devicePixelRatio,
            show.grade.pools,
            about: 'grade by shader: ${show.grade.usesShader}'));
    expect(unmeasured, isEmpty);
    show.resumeEngine();
    await closeShow(tester);
    await tester.pageBack();
    await settle(tester);
    await waitFor(tester, find.byKey(const ValueKey('libraryStories')));
    await tester.fling(list, const Offset(0, 4000), 4000);
    await settle(tester);
    await tester.scrollUntilVisible(
        find.byKey(ValueKey('story-${english.value}')), 200,
        scrollable: list);
    await settle(tester);

    // The English sample is deleted behind the parent gate.
    await tapKey(tester, 'deleteStory-${english.value}');
    await holdGate(tester);
    expect(find.byKey(ValueKey('story-${english.value}')), findsNothing);
    expect(await tester.runAsync(() => stories.story(english)), isNull);

    // The next start's install leaves it deleted; the home plays the built-in show.
    await tester.runAsync(() => runSampleInstall(container, memory: memory));
    expect(await tester.runAsync(() => stories.story(english)), isNull);
    Navigator.of(tester.element(find.byType(LibraryHomeScreen))).pop();
    await settle(tester);
    await tapPlay(tester);
    await waitFor(tester, find.byType(TheaterScreen));
    await closeShow(tester);
    expect(tester.takeException(), isNull);
  });

  // Temporary (plan editor-scene-looks): each filter variant on screen, in the screenshot and in the real
  // screen's capture, against the same drawn offscreen.
  testWidgets('filter diagnostics', (tester) async {
    final variants = (await tester.runAsync(FilterVariants.load))!;
    const cell = Size(150, 90);
    final ratio = tester.view.devicePixelRatio;
    for (final name in FilterVariants.names) {
      final small = await tester.runAsync(() => variants.offscreen(
          name, (cell.width * ratio).round(), (cell.height * ratio).round()));
      final large =
          await tester.runAsync(() => variants.offscreen(name, 2752, 1548));
      debugPrint('filter diag offscreen $name: $small; large $large');
    }
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpWidget(variants.grid(cell));
    await tester.pump(const Duration(milliseconds: 500));
    await captureRealScreen(tester, 'filter-diag');
    final shot = await binding.takeScreenshot('filter-diag');
    for (final name in FilterVariants.names) {
      final rect = tester.getRect(find.byKey(ValueKey('filterDiag-$name')));
      debugPrint('filter diag screen $name at $rect: '
          '${await onScreen(shot, rect, ratio)}');
    }
  });
}

final class _Memory implements SampleMemory {
  final ids = <String>{};
  int? version;

  @override
  Future<Set<String>> installed() async => {...ids};

  @override
  Future<int?> pack() async => version;

  @override
  Future<void> remember(int pack, Set<String> ids) async {
    this.ids.addAll(ids);
    if (version == null || version! < pack) version = pack;
  }
}
