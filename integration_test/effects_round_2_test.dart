// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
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
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show EffectKind, LightGlow, LightSourceKind;
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/stage_orientation.dart';
import 'support/start_app.dart';

/// The effects of plan effects-round-2 on a real device: a code-built format v6 story on the
/// sample pack's kitchen (installed from the app's assets, offline) plays to its end, once in the
/// theater's landscape and once turned upright (portrait, the stage letterboxed), on a phone and
/// a tablet. Three scenes: the kitchen as an unlit room (`darkRoom`) where the cat peeks in, a
/// red stuttering lamp lights a pool and a shadow area lies around the child; a candle light on
/// the cake while the child floats and the sun sets (`transition:sunset`); a thunderstorm and its
/// end by its category. The stage's lighting and effects state is checked at four moments, each
/// frozen with `TheaterProbe.pauseWhen` (the stage clock stops, so does the timeline's wait).
/// Screenshots `effects2-dark-room` (through a fresh image view, the grade is dark) and
/// `effects2-storm`, in landscape. The orientation and the light sources go into the job summary.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // The Flame stage animates continuously: show every frame.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  testWidgets(
      'lights, darkness, a change of light, a storm, a shadow area, a float '
      'and a peek play to the end, in landscape and portrait', (tester) async {
    await binding.convertFlutterSurfaceToImage();
    addTearDown(() => SystemChrome.setPreferredOrientations(const []));
    final root = await Directory.systemTemp.createTemp('effects_round_2');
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

    // The sample pack, from the app's assets; the kitchen story gives the cast and the stage.
    await tester.runAsync(() => runSampleInstall(container, memory: _Memory()));
    final kitchen = (await tester.runAsync(
        () => stories.story(const StoryId('sample-story-kitchen-en'))))!;
    // Played as the app plays a story: its screen made playable (the kitchen's plate), then
    // validated. The pack's plate keeps no light findings of its painted lamp (its scan predates
    // them), so the red lamp's pool lies where a light without its source does: low in the
    // middle; the candle's source is the cake, a cast figure with the light word candle.
    final playable = (await tester.runAsync(() => container
        .read(playableStoriesProvider)
        .of(kitchen.withContent(ScriptedStory(
            _effectsShow((kitchen.content as ScriptedStory).script))))))!;
    final script = _valid(playable.script);
    final images = StageTheaterImages(container.read(figureCatalogProvider),
        container.read(stageSetCatalogProvider),
        palettes: playable.palettes);

    Future<void> until(String what, bool Function() found,
        {Duration limit = const Duration(seconds: 90)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    bool shows(Finder finder) => finder.evaluate().isNotEmpty;
    final view = tester.view;
    bool landscape() => view.physicalSize.width > view.physicalSize.height;

    Future<void> play({required bool upright}) async {
      final leg = upright ? 'portrait' : 'landscape';
      TheaterProbe? probe;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // CI's emulators start with animations off, which the stage reads as reduced motion
          // (no flicker, the change of light at once); this test is about the moving versions.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: child!,
          ),
          home: TheaterScreen(
              script: script,
              language: 'en-US',
              images: images,
              onProbe: (p) => probe = p),
        ),
      ));
      await until('stage loaded', () => probe != null);
      final stage = probe!;
      final game = tester
          .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
          .game!;

      // The show waits while the device turns: an iPad may keep its orientation, and the ten
      // seconds the leg waits for it would otherwise let the first scene play past unchecked
      // (nightly issue #68: the first check then timed out on the iPad simulator).
      var frozen = false;
      stage.pauseWhen((_) => true).then((_) => frozen = true);
      await until('stage frozen', () => frozen);

      // The theater asks for landscape; the portrait leg turns the device upright over it.
      if (upright) {
        await SystemChrome.setPreferredOrientations(
            const [DeviceOrientation.portraitUp]);
      }
      final turned = await Future(() async {
        try {
          await until('$leg view', () => landscape() != upright,
              limit: const Duration(seconds: 10));
          return true;
        } on TestFailure {
          return false;
        }
      });
      report('$leg leg: the view is '
          '${landscape() ? 'landscape' : 'portrait'}'
          '${turned ? '' : ' (the device kept it)'}');
      // Android turns on request; an iPad may keep its orientation (multitasking).
      if (Platform.isAndroid) expect(turned, isTrue, reason: '$leg view');
      stage.resume();

      /// Freezes the stage once [moment] holds, runs [check] and lets the show go on.
      Future<void> at(String name, bool Function() moment,
          Future<void> Function() check) async {
        var paused = false;
        stage.pauseWhen((_) => moment()).then((_) => paused = true);
        await until(name, () => paused);
        await check();
        stage.resume();
        report('$leg: $name checked (scene ${stage.sceneIndex})');
      }

      // 1. The unlit kitchen: the cat peeked in and went again, the red lamp's light lights the
      // dark, the shadow area lies around the child.
      await at(
          'dark room',
          () =>
              stage.sceneIndex == 0 &&
              game.effectPlayer.playing.contains('light') &&
              game.effectPlayer.playing.any((k) => k.endsWith('@role:child')) &&
              (game.grade.darkness - game.grade.darknessTarget).abs() < 0.02,
          () async {
        expect(game.looks.sceneLook.time, const LookId('darkRoom'));
        expect(game.grade.darkness, greaterThan(0.3));
        // The red lamp's light is a practical of the rig (plan light-sources-and-shapes).
        final lamp = game.lightingSteps.effectPracticals;
        expect(lamp, isNotEmpty, reason: 'the lamp lights the dark');
        expect(game.lights.litNames, contains(lamp.first.name),
            reason: 'the lamp\'s light is drawn: ${game.lights.litNames}');
        expect(
            game.lights.descendants().whereType<LightGlow>().where((g) {
              final kind = g.look.kind;
              return kind == LightSourceKind.sun ||
                  kind == LightSourceKind.moon ||
                  kind == LightSourceKind.star;
            }),
            isEmpty,
            reason: 'a room has no sky');
        expect(game.figures[_cat], isNull, reason: 'the cat only peeked in');
        report('$leg: light sources '
            '${[for (final s in stage.lighting.sources) s.word]}');
        if (!upright) {
          await takeFreshScreenshot(binding, tester, 'effects2-dark-room');
        }
      });

      // 2. The candle-lit kitchen while the sun sets: the candle's light and the change of light
      // play together; the child floated before.
      await at(
          'sunset',
          () =>
              stage.sceneIndex == 1 &&
              game.effectPlayer.playing.contains('transition') &&
              // On its way from the sunset to the night (plan light-rig: the change travels
              // through the times between, and a slow frame may pass the sunset's own leg).
              const {'sunset', 'blueHour', 'dusk', 'night'}
                  .contains(game.looks.sceneLook.time.id), () async {
        expect(game.effectPlayer.playing, contains('light'));
        expect(game.figures[_child], isNotNull,
            reason: 'a float keeps the child on stage');
      });

      // 3. The thunderstorm: wind, dark clouds, a downpour and lightning.
      await at(
          'storm',
          () =>
              stage.sceneIndex == 2 &&
              game.effects.playing.contains(EffectKind.rain), () async {
        expect(game.effectPlayer.playing,
            containsAll(['wind', 'clouds', 'rain', 'thunder']));
        expect(game.effects.playing,
            containsAll([EffectKind.wind, EffectKind.clouds, EffectKind.rain]));
        if (!upright) {
          await takeStageScreenshot(binding, tester, 'effects2-storm');
        }
      });

      // 4. The storm ended by its category: nothing of the weather plays on.
      await at(
          'storm ended',
          () =>
              stage.sceneIndex == 2 &&
              game.effectPlayer.playing.isEmpty &&
              game.effects.playing.isEmpty, () async {
        expect(game.looks.sceneLook.time, LookIds.day);
      });

      await until('the end', () => shows(find.byKey(const ValueKey('replay'))));
      expect(game.effectPlayer.playing, isEmpty);
      report('$leg: played to the end');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
      await SystemChrome.setPreferredOrientations(const []);
    }

    await play(upright: false);
    await play(upright: true);
  });
}

const _child = RoleId('child');
const _cat = RoleId('cat');
const _cake = RoleId('cake');

/// The effects show on [kitchen]'s cast and first stage: three scenes of format v6 steps.
StoryScript _effectsShow(StoryScript kitchen) {
  final first = kitchen.scenes.first;
  Scene scene(String id, SceneLook look, List<TimelineStep> steps) => Scene(
        id: id,
        look: look,
        backdrop: first.backdrop,
        onStage: first.onStage,
        timeline: [
          ...steps,
          const WaitStep(Duration(milliseconds: 800)),
        ],
      );
  return StoryScript(
    style: kitchen.style,
    cast: kitchen.cast,
    scenes: [
      scene('dark-kitchen', SceneLook(time: const LookId('darkRoom')), [
        const EnterStep(_cat, StagePoint(0.8, 0.89),
            from: StageDirection.right,
            scale: 0.17,
            duration: Duration(milliseconds: 1500),
            peek: true),
        StageEffectStep(const EffectId('light:lamp'),
            source: const LightSourceTarget(LookId('lamp')),
            strength: 0.9,
            settings: EffectSettings(
                const {'tint': 'red', 'flicker': 'stutter', 'shape': 'pool'})),
        const StageEffectStep(EffectId('shadow:area'), target: _child),
        const WaitStep(Duration(seconds: 2)),
      ]),
      scene('candle-sunset', SceneLook(), [
        const StageEffectStep(EffectId('light:candle'),
            source: RoleTarget(_cake)),
        const FigureEffectStep(_child, EffectIds.figureFloat,
            duration: Duration(milliseconds: 1500)),
        const StageEffectStep(EffectId('transition:sunset')),
        const WaitStep(Duration(seconds: 7)),
      ]),
      scene('storm', SceneLook(), [
        const StageEffectStep(EffectId('weather:storm:thunder')),
        const WaitStep(Duration(seconds: 3)),
        const StageEffectEnd(category: 'weather'),
        const WaitStep(Duration(seconds: 1)),
      ]),
    ],
  );
}

/// [script], validated as the theater plays it.
ValidScript _valid(StoryScript script) {
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError([
        for (final i in issues)
          '${i.kind.name} scene ${i.scene} index ${i.index}'
      ].join(', ')),
  };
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
