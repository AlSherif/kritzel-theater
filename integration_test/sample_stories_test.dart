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
import 'package:kritzel_theater/features/theater/stage/presentation/stage_readouts.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/stage_orientation.dart';
import 'support/start_app.dart';
import 'support/parent_gate.dart';
import 'support/item_pages.dart';
import 'support/look_finders.dart';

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
    final play = find.byKey(const ValueKey('playSampleShow'));
    await bringIntoReach(tester, play);
    expect(play.hitTestable(), findsOneWidget,
        reason: 'the tap must reach "Play the sample show"');
    await tester.tap(play);
    await tester.pump();
  }

  Future<void> holdGate(WidgetTester tester) async {
    await passParentGate(tester);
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
    // One sun at each scene's start (plan light-rig, Decision 12): the first two scenes on the
    // device (every scene of both packs is checked from their data in one_sun_test.dart).
    TheaterProbe? probe;
    final checked = <int>{};
    final sunClock = Stopwatch()..start();
    while (
        checked.length < 2 && sunClock.elapsed < const Duration(seconds: 90)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
      probe ??=
          TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen)));
      final scene = probe?.sceneIndex;
      if (probe == null ||
          scene == null ||
          checked.contains(scene) ||
          probe.transitionCovered > 0) {
        continue;
      }
      final suns = probe.suns;
      expect(suns.length, lessThanOrEqualTo(1), reason: 'scene $scene: $suns');
      if (scene == 0) {
        // The pack is balanced (plan figure-balancing, pack 3): every actor of the first scene
        // stands between 0.14 and 0.46 of the stage height.
        final heights = probe.figureHeights;
        expect(heights, isNotEmpty, reason: 'scene 0 has actors on stage');
        for (final MapEntry(key: role, value: height) in heights.entries) {
          expect(height, inInclusiveRange(0.14, 0.46),
              reason: 'scene 0: ${role.value}');
        }
      }
      expect(suns.where((s) => s.repeated), isEmpty,
          reason: 'scene $scene: a sun drawn twice');
      checked.add(scene);
    }
    expect(checked, isNotEmpty, reason: 'the story never started a scene');
    await closeShow(tester);

    // The Stories tab lists the samples under the filter "Samples".
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stories');
    await tapKey(tester, 'filterBarFilter');
    await tapKey(tester, 'filter-state-sample');
    await tapKey(tester, 'filterSheetDone');
    expect(
        find.byKey(const ValueKey('filterMark-state-sample')), findsOneWidget);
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
        '$glowing glowing, opening ${editor().openingMask.openings}');
    // The kitchen's stage set screen is a tall plate on a 16:9 flat image: the editor's stage
    // opens only the plate (plan lighting-part). The orientation check's rings below (around
    // x 560, ± 83) lie inside it (the plate spans about x 458 to 1141).
    final editorOpening = editor().openingMask.openings.single;
    expect(editorOpening.width, lessThan(1599),
        reason: 'the opening is the kitchen\'s tall plate: $editorOpening');
    expect(editorOpening.left, lessThan(560 - 83),
        reason: 'the rings lie inside the opening: $editorOpening');
    // Up or down is told from two shots of the same still frame that differ only in one grade
    // pool the test places, high up and at its mirror image (`expectGradeUprightBetween`): the
    // stage adds no corner moon any more (plan lights-quick-wins), whose pool the single-shot
    // check measured, and this screen's only light, the moonlit night's spot on the child, lies in
    // the middle. The engine is held still and stepped a frame for each pool; the screenshot
    // waits for that frame to be on screen (it showed the frame before otherwise).
    const highPool = (at: Offset(560, 220), radius: 150.0, strength: 0.9);
    const lowPool = (at: Offset(560, 680), radius: 150.0, strength: 0.9);
    Future<(List<int>, List<int>)> twoShots(
        TheaterGame game, String name) async {
      final wasPaused = game.paused;
      game.pauseEngine();
      final fixture = GradePoolsFixture(game.grade);
      game.world.add(fixture);
      game.stepEngine();
      final shots = <List<int>>[];
      for (final (pool, suffix) in [(highPool, ''), (lowPool, '-mirror')]) {
        fixture.pools = [pool];
        for (var i = 0; i < 3; i++) {
          game.stepEngine();
          await tester.pump();
        }
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
        shots.add(await takeFreshScreenshot(binding, tester, '$name$suffix'));
      }
      fixture.removeFromParent();
      game.stepEngine();
      // The editor's still stage holds its engine itself; a running one never settles.
      if (!wasPaused) game.resumeEngine();
      return (shots[0], shots[1]);
    }

    // The still stage's night has reached its darkness and its light: the time's spot on the
    // child, a practical of the rig since plan light-sources-and-shapes (no grade pool).
    final graded = Stopwatch()..start();
    while ((editor().grade.darkness - editor().grade.darknessTarget).abs() >
            0.02 ||
        editor().grade.lights.isEmpty) {
      expect(graded.elapsed, lessThan(const Duration(seconds: 10)),
          reason: 'the editor stage never reached its night');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
    final filters = 'filter flip: ${await measureFilterFlip()}, grade by '
        'shader: ${editor().grade.usesShader}';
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

    final (editorHigh, editorLow) =
        await twoShots(editor(), 'editor-stage-night');
    await guard(
        'editor stage',
        () => expectGradeUprightBetween(
            editorHigh,
            editorLow,
            tester.getRect(find.descendant(
                of: editorStage,
                matching: find.byType(GameWidget<TheaterGame>))),
            tester.view.devicePixelRatio,
            highPool,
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
          grade.lights.isNotEmpty;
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
    final (showHigh, showLow) = await twoShots(show, 'show-stage-night');
    await guard(
        'show stage',
        () => expectGradeUprightBetween(
            showHigh,
            showLow,
            tester.getRect(find.byKey(const ValueKey('stage'))),
            tester.view.devicePixelRatio,
            highPool,
            about: 'grade by shader: ${show.grade.usesShader}'));
    expect(unmeasured, isEmpty);
    show.resumeEngine();
    await closeShow(tester);
    await goBack(tester);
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
