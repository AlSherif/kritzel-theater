// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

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
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show CastLightKind, StageDetail;
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/start_app.dart';

/// The moving sun of plan light-rig on a real device: a code-built two-scene story on the
/// sample pack's kitchen (installed from the app's assets, offline). The first scene is a
/// `morning` and plays `transition:day-to-night`: the key light travels through the times of
/// the day between, so the probe's key arc rises without going back from the morning's to
/// beyond 180°, a figure's cast shadow changes its side once (from the key's left to its
/// right) and the stage ends at the night's rig. The second scene is a night. The arcs and the
/// sides seen go into the job summary. It plays twice, at the pinned detail levels full and lean
/// (plan lit-figures-and-shadows): the probe reports the level and the child lit from the left
/// in the morning, unlit at night.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  testWidgets('a change of time moves the key along the arc; shadows follow',
      (tester) async {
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

    await tester.runAsync(() => runSampleInstall(container, memory: _Memory()));
    final kitchen = (await tester.runAsync(
        () => stories.story(const StoryId('sample-story-kitchen-en'))))!;
    final playable = (await tester.runAsync(() => container
        .read(playableStoriesProvider)
        .of(kitchen.withContent(ScriptedStory(
            _lightsShow((kitchen.content as ScriptedStory).script))))))!;
    final script = switch (validateScript(playable.script)) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };
    final images = StageTheaterImages(container.read(figureCatalogProvider),
        container.read(stageSetCatalogProvider),
        palettes: playable.palettes);

    Future<void> until(String what, bool Function() found,
        {Duration limit = const Duration(seconds: 90)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    /// Plays the show at the pinned detail [level] (plan lit-figures-and-shadows: full and
    /// lean, the level reported through the probe).
    Future<void> show(StageDetail level) async {
      TheaterProbe? probe;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // CI's emulators start with animations off, which the stage reads as reduced motion
          // (a plain cross-fade, no travelling key); this test is about the moving sun.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: child!,
          ),
          home: TheaterScreen(
              script: script,
              language: 'en-US',
              images: images,
              detail: level,
              onProbe: (p) => probe = p),
        ),
      ));
      await until('stage loaded', () => probe != null);
      final stage = probe!;
      final game = tester
          .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
          .game!;

      // The morning: its key low on the left, the child's shadow to the right.
      await until(
          'morning',
          () =>
              stage.sceneIndex == 0 &&
              stage.activity == StageActivity.idle &&
              (stage.rig.key.arc - 28).abs() < 0.5);
      report('${level.name}: morning: ${stage.rig.key}');
      // The level pinned, reported through the probe; the morning's key lights the child
      // from the left (its light map drawn except at minimal).
      expect(stage.detail, level);
      final lit = stage.figureLights[_child];
      report('${level.name}: the child\'s light $lit');
      expect(lit?.side, 'left');
      await until('the child\'s light map',
          () => stage.figureLights[_child]?.mapped ?? false,
          limit: const Duration(seconds: 10));

      // The change of time: sample the key's arc and the child's shadow every frame.
      final arcs = <double>[];
      final sides = <int>[];
      await until('night', () {
        final arc = stage.rig.key.arc;
        if (arcs.isEmpty || arc != arcs.last) arcs.add(arc);
        final shadow = [
          for (final s in game.shadows.shadows)
            if (s.role == _child && s.light?.kind == CastLightKind.key) s
        ].firstOrNull;
        final shear = shadow?.shadow.shear ?? 0;
        if (shear.abs() > 0.05) {
          final side = shear.sign.toInt();
          if (sides.isEmpty || sides.last != side) sides.add(side);
        }
        return stage.sceneIndex == 0 && arc >= 199.5;
      });
      report(
          '${level.name}: arcs (${arcs.length}): ${arcs.first.toStringAsFixed(1)} … '
          '${arcs.last.toStringAsFixed(1)}; shadow sides $sides');
      for (var i = 1; i < arcs.length; i++) {
        expect(arcs[i], greaterThanOrEqualTo(arcs[i - 1] - 1e-6),
            reason: 'the arc never goes back (${arcs[i - 1]} → ${arcs[i]})');
      }
      expect(arcs.first, lessThan(90));
      expect(arcs.last, greaterThan(180));
      expect(arcs.length, greaterThanOrEqualTo(5), reason: 'it travelled');
      expect(sides, [1, -1], reason: 'the shadow changes its side once');

      // The night's rig once the change has arrived: the same rig the second scene, a night,
      // starts with (both resolved by the theater from the definitions), no key above the
      // horizon. Colours within a step of rounding.
      bool near(int a, int b) => [16, 8, 0]
          .every((s) => (((a >> s) & 0xFF) - ((b >> s) & 0xFF)).abs() <= 2);
      // The key passed 199.5° in the travel's last moments; the scene waits nine seconds more.
      final settle = Stopwatch()..start();
      while (settle.elapsed < const Duration(milliseconds: 1500)) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(stage.sceneIndex, 0);
      final night = stage.rig;
      report('${level.name}: night: $night');
      expect(stage.figureLights, isEmpty, reason: 'no key at night');
      expect(night.key.shining, 0);
      expect(night.darkness, greaterThan(0.3));
      expect(stage.suns.length, lessThanOrEqualTo(1));

      await until('the second scene', () => stage.sceneIndex == 1);
      await tester.pump(const Duration(milliseconds: 500));
      final second = stage.rig;
      report('${level.name}: second scene: $second');
      expect(near(night.sky, second.sky), isTrue,
          reason: '${night.sky} / ${second.sky}');
      expect(near(night.ground, second.ground), isTrue,
          reason: '${night.ground} / ${second.ground}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
    }

    await show(StageDetail.full);
    await show(StageDetail.lean);
  });

  testWidgets(
      'pitch black: the figures glow, a drawn lamp lights its place, a torch '
      'lights its role and takes its glow (plan light-sources-and-shapes)',
      (tester) async {
    final script = switch (validateScript(_pitchBlackShow())) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
            script: script,
            language: 'en-US',
            images: const _LampImages(),
            audience: StoryAudience.adult,
            onProbe: (p) => probe = p),
      ),
    ));
    // CI's emulators draw the dark stage at a few frames a second: wait by time.
    Future<void> until(String what, bool Function() found,
        {Duration limit = const Duration(seconds: 90)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await until('stage loaded', () => probe != null);
    final stage = probe!;
    await until(
        'both figures glow',
        () =>
            stage.sceneIndex == 0 &&
            stage.activity == StageActivity.idle &&
            stage.contourGlows.length == 2);
    report('pitch black: ${stage.rig}; glows ${stage.contourGlows}; '
        'lights ${stage.practicals.names}');
    expect(stage.rig.ambientLuminance, lessThan(0.05));
    expect(
        stage.practicals.names.any((n) => n.startsWith('drawn:lamp')), isTrue);
    await until('the torch on the owl',
        () => stage.practicals.lit.any((l) => l.rx == 0.17));
    await until(
        'the owl\'s glow gone', () => !stage.contourGlows.containsKey(_owl),
        limit: const Duration(seconds: 10));
    report('torch: glows ${stage.contourGlows}');
    expect(stage.contourGlows[_fox], greaterThan(0));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });
}

const _fox = RoleId('fox');
const _owl = RoleId('owl');
const _room = DrawingRef('room');

/// A pitch black room with a drawn lamp on the left; the torch comes on the owl on the right.
StoryScript _pitchBlackShow() => StoryScript(
      cast: const [
        CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
        CastMember(id: _owl, name: 'Owl', figure: FigureRef('fig-owl')),
      ],
      scenes: [
        Scene(
          id: 'black',
          backdrop: const ImageBackdrop(_room),
          look: SceneLook(time: const LookId('pitchBlack')),
          onStage: const [
            Placement(role: _fox, at: StagePoint(0.45, 0.85)),
            Placement(role: _owl, at: StagePoint(0.8, 0.85)),
          ],
          timeline: [
            const WaitStep(Duration(seconds: 3)),
            StageEffectStep(const EffectId('light:torch'),
                target: _owl, settings: EffectSettings(const {})),
            const WaitStep(Duration(seconds: 8)),
          ],
        ),
      ],
    );

/// Images without bytes (placeholders) whose room has a lamp painted on the left.
class _LampImages implements TheaterImages {
  const _LampImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => [
        PlateLight(const SpriteBox(0.08, 0.45, 0.14, 0.58), LightWords('lamp')),
      ];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

const _child = RoleId('child');

/// Two scenes on [kitchen]'s cast and first stage: a morning that turns to night, then a night.
StoryScript _lightsShow(StoryScript kitchen) {
  final first = kitchen.scenes.first;
  Scene scene(String id, SceneLook look, List<TimelineStep> steps) => Scene(
        id: id,
        look: look,
        backdrop: first.backdrop,
        onStage: first.onStage,
        timeline: [...steps, const WaitStep(Duration(milliseconds: 800))],
      );
  return StoryScript(
    style: kitchen.style,
    cast: kitchen.cast,
    scenes: [
      scene('morning-to-night',
          SceneLook(time: const LookId('morning'), weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 2)),
        // Eight seconds: CI's software-rendered emulators draw the graded stage at a few
        // frames a second, and the key's travel should still be seen in several frames.
        const StageEffectStep(EffectId('transition:day-to-night'),
            duration: Duration(seconds: 8)),
        const WaitStep(Duration(seconds: 9)),
      ]),
      scene('night', SceneLook(time: LookIds.night, weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 1)),
      ]),
    ],
  );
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
    version = pack;
  }
}
