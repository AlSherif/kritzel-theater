// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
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
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'quiet_hints.dart';
import 'stage_clock.dart';
import 'stage_orientation.dart' show takeFreshScreenshot;
import 'start_app.dart';

/// The shared set-up of the lights device tests (`lights_*_test.dart`, split from one file so
/// each stays well under the runner's per-file attempt limit on a slow emulator): the binding,
/// fully live (the stage animates by itself), quiet hints, and [report], which adds a line to
/// the job summary.
({IntegrationTestWidgetsFlutterBinding binding, void Function(String) report})
    lightsTestSetUp() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final summary = <String>[];
  return (
    binding: binding,
    report: (line) {
      summary.add(line);
      binding.reportData = {...?binding.reportData, 'summary': summary};
    },
  );
}

/// The sample pack's story [storyId] (installed from the app's assets, offline) with [build]'s
/// show on its cast and stage, made playable as the app plays a story; [before] runs on the
/// stage set library once the pack is installed (a test's own stage set).
Future<
        ({
          ProviderContainer container,
          ValidScript script,
          TheaterImages images
        })>
    sampleShow(WidgetTester tester, String storyId,
        StoryScript Function(StoryScript sample) build,
        {Future<void> Function(DriftStageSetLibrary stageSets)? before}) async {
  final root = await Directory.systemTemp.createTemp('lights_stage');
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
  await tester
      .runAsync(() => runSampleInstall(container, memory: PackMemory()));
  if (before != null) await tester.runAsync(() => before(stageSets));
  final sample =
      (await tester.runAsync(() => stories.story(StoryId(storyId))))!;
  final playable = (await tester.runAsync(() => container
      .read(playableStoriesProvider)
      .of(sample.withContent(
          ScriptedStory(build((sample.content as ScriptedStory).script))))))!;
  final script = switch (validateScript(playable.script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError([
        for (final i in issues)
          '${i.kind} scene ${i.scene} ${i.part} ${i.index}'
      ].join('; ')),
  };
  return (
    container: container,
    script: script,
    images: StageTheaterImages(container.read(figureCatalogProvider),
        container.read(stageSetCatalogProvider),
        palettes: playable.palettes),
  );
}

/// Waits for the stage's probe ([probe] reads what `onProbe` gave) and caps the stage time a
/// frame plays at [stageFrameCap]: CI's emulators draw the graded stage at a few frames a
/// second and stall for seconds, and the tests that read moments as they pass wait by the
/// show's time.
Future<({TheaterProbe stage, TheaterGame game})> cappedStage(
    WidgetTester tester, TheaterProbe? Function() probe) async {
  final clock = Stopwatch()..start();
  while (probe() == null) {
    if (clock.elapsed > const Duration(seconds: 90)) fail('no stage');
    await tester.pump(const Duration(milliseconds: 16));
  }
  final game = tester
      .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
      .game!
    ..maxFrameStep = stageFrameCap;
  return (stage: probe()!, game: game);
}

/// Pauses [stage] when [condition] holds (waiting by [game]'s show time; [each] runs after
/// every frame of the wait), takes the screenshot [name] and resumes.
Future<List<int>> shootPlayed(
    IntegrationTestWidgetsFlutterBinding binding,
    WidgetTester tester,
    TheaterGame game,
    TheaterProbe stage,
    String name,
    bool Function(TheaterProbe) condition,
    {void Function()? each}) async {
  var done = false;
  unawaited(stage.pauseWhen(condition).then((_) => done = true));
  await untilPlayed(tester, game, name, () {
    each?.call();
    return done;
  });
  final png = await takeFreshScreenshot(binding, tester, name);
  stage.resume();
  return png;
}

/// The sample pack's story [storyId] as shipped (plan writer-lights, Decision 7), played until
/// [moment]: the stage pauses there and the screenshot [name] is taken. Returns the paused
/// stage (the caller reads it, then resumes), the script and the most rain seen on the way.
/// CI's emulators draw the graded stage at a few frames a second and stall for seconds: a frame
/// plays at most [stageFrameCap] of the show (a stalled frame let the boats' short shower fall
/// and land unseen), and the wait goes by the show's time; the pause is armed before the show
/// reaches the moment.
Future<({TheaterProbe stage, ValidScript script, int rained})> sampleLightAt(
    IntegrationTestWidgetsFlutterBinding binding,
    WidgetTester tester,
    String storyId,
    String name,
    bool Function(TheaterProbe) moment) async {
  await binding.convertFlutterSurfaceToImage();
  final show = await sampleShow(tester, storyId, (s) => s);
  TheaterProbe? probe;
  await tester.pumpWidget(UncontrolledProviderScope(
    container: show.container,
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: TheaterScreen(
          script: show.script,
          language: 'en-US',
          images: show.images,
          audience: StoryAudience.child,
          onProbe: (p) => probe = p),
    ),
  ));
  final (:stage, :game) = await cappedStage(tester, () => probe);
  var done = false;
  unawaited(stage.pauseWhen(moment).then((_) => done = true));
  // The rain the shower opens with (latched over the frames).
  var rained = 0;
  final start = game.played;
  final clock = Stopwatch()..start();
  while (!done) {
    if (game.played - start > 60 ||
        clock.elapsed > const Duration(seconds: 150)) {
      fail(
          '$name: not within 60 s of the show (${stage.look}, ${stage.weather})');
    }
    rained = math.max(rained, stage.weather.rain);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await takeFreshScreenshot(binding, tester, name);
  return (stage: stage, script: show.script, rained: rained);
}

/// The sample pack's install memory, empty at the start: every test installs the pack afresh.
final class PackMemory implements SampleMemory {
  final ids = <String>{};
  int? version;

  @override
  Future<Set<String>> installed() async => {...ids};

  @override
  Future<int?> pack() async => version;

  @override
  Future<void> remember(int pack, Set<String> ids) async {
    this.ids.addAll(ids);
    version = pack;
  }
}
