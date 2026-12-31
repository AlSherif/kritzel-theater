// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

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
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show CastLightKind, StageDetail, StageGeometry;
import 'package:kritzel_theater/features/theater/lighting/presentation/stage_shadows.dart'
    show FigureShadow;
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/stage_clock.dart';
import 'support/stage_orientation.dart';
import 'support/start_app.dart';

/// The cast shadows of plan shadows on a real device: a code-built format v6 story on the
/// sample pack's kitchen (installed from the app's assets, offline) plays to its end, once in the
/// theater's landscape and once turned upright (portrait, the stage letterboxed), on a phone and
/// a tablet. Four scenes: a clear day (the noon key's short shadow under every figure: plan
/// light-rig); the kitchen as an unlit room (`darkRoom`) with a lamp's light from a
/// point (real shadows away from it), then `shadow:none` on the cake; a sunset walk (long shadows away from the low sun) while
/// a bird's shadow passes; a moonlit night where the cat's shadow looms before it comes in. The
/// stage's shadows (`TheaterGame.shadows`) are checked at moments frozen with
/// `TheaterProbe.pauseWhen`. Screenshots `shadows-clear-day`, `shadows-dark-room` and
/// `shadows-moonlit` (through a fresh image view) and `shadows-sunset`, in landscape; the
/// shadows found go into the job summary. The clear day's screenshot is measured too
/// ([_expectLitOnScreen]): the GPU must draw the lit child in its colours and its shadow
/// darker than the floor (fix lit-figure-blends).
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
      'mild, real, looming and passing shadows play to the end, '
      'in landscape and portrait', (tester) async {
    await binding.convertFlutterSurfaceToImage();
    addTearDown(() => SystemChrome.setPreferredOrientations(const []));
    final root = await Directory.systemTemp.createTemp('shadows');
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
    // validated.
    final playable = (await tester.runAsync(() => container
        .read(playableStoriesProvider)
        .of(kitchen.withContent(ScriptedStory(
            _shadowsShow((kitchen.content as ScriptedStory).script))))))!;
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
      // Plan lit-figures-and-shadows: the landscape leg plays at full detail, the portrait leg
      // at a pinned lean (half-size bakes, ovals beyond four figures).
      final level = upright ? StageDetail.lean : StageDetail.full;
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
              detail: level,
              onProbe: (p) => probe = p),
        ),
      ));
      await until('stage loaded', () => probe != null);
      final stage = probe!;
      // A frame plays at most [stageFrameCap] of the show: CI's emulators stall for seconds now
      // and then, longer than some moments checked here (`shadow:none` on the cake shows for
      // under two seconds), and a slow frame plays in slow motion instead of stepping over one;
      // the moments are awaited by the show's time (fix lights-stage-device-tests).
      final game = tester
          .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
          .game!
        ..maxFrameStep = stageFrameCap;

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
        await untilPlayed(tester, game, name, () => paused,
            pump: const Duration(milliseconds: 50));
        await check();
        stage.resume();
        report('$leg: $name checked (scene ${stage.sceneIndex})');
      }

      String cast() => [
            for (final s in game.shadows.shadows)
              '${s.role.value}:${s.shadow.mild ? 'mild' : 'real'}'
                  '${s.light == null ? '' : '/${s.light!.kind.name}'}'
          ].join(', ');
      FigureShadow? shadowOf(RoleId role) => [
            for (final s in game.shadows.shadows)
              if (s.role == role) s
          ].firstOrNull;

      // 1. A clear day: the noon key's short shadow straight under every figure on stage (no
      // sun drawn, none added: plan lights-quick-wins; the key overhead: plan light-rig).
      await at(
          'clear day',
          () =>
              stage.sceneIndex == 0 &&
              stage.activity == StageActivity.idle &&
              game.figures.isNotEmpty &&
              game.shadows.shadows.length >= game.figures.length, () async {
        report('$leg: ${cast()}');
        expect(stage.detail, level);
        report('$leg: detail ${stage.detail.name}, shadows ${stage.shadows}, '
            'lights ${stage.figureLights}');
        final ovals = stage.shadows.values.where((s) => s.oval).length;
        expect(
            ovals,
            level == StageDetail.lean
                ? math.max(0, stage.shadows.length - 4)
                : 0,
            reason: 'ovals beyond four figures at lean');
        if (!upright) {
          final png =
              await takeFreshScreenshot(binding, tester, 'shadows-clear-day');
          report(
              '$leg: ${await _expectLitOnScreen(png, tester, game, _child, shadowOf(_child)!)}');
        }
        for (final role in game.figures.keys) {
          final shadow = shadowOf(role);
          expect(shadow?.light?.kind, CastLightKind.key, reason: '$role');
          expect(shadow!.shadow.shear.abs(), lessThan(0.01),
              reason: '$role: straight under the feet');
        }
        // The stage opening (plan lights-quick-wins): every figure's foot inside it. The
        // kitchen's stage set screen reaches the theater as a 16:9 flat with its tall plate on
        // paper; the opening is the plate (plan lighting-part), narrower than the stage.
        final opening = game.openingMask.openings.single;
        report('$leg: opening $opening');
        expect(opening.width, lessThan(StageGeometry.width - 1),
            reason: 'the opening is the kitchen\'s tall plate');
        expect(game.openingMask.masks, isTrue);
        for (final MapEntry(key: role, value: figure) in game.figures.entries) {
          expect(
              figure.position.x, inInclusiveRange(opening.left, opening.right),
              reason: '$role stands in the picture');
        }
      });

      // 2. The unlit kitchen: the lamp's light from a point casts real shadows away from it.
      await at(
          'dark room',
          () =>
              stage.sceneIndex == 1 &&
              game.effectPlayer.playing.contains('light') &&
              shadowOf(_child) != null &&
              shadowOf(_cake) != null &&
              (game.grade.darkness - game.grade.darknessTarget).abs() < 0.02,
          () async {
        expect(game.looks.sceneLook.time, const LookId('darkRoom'));
        report('$leg: ${cast()}');
        for (final role in [_child, _cake]) {
          final shadow = shadowOf(role)!;
          expect(shadow.shadow.mild, isFalse, reason: '$role: a real shadow');
          expect(shadow.light?.kind, CastLightKind.point, reason: '$role');
        }
        if (!upright) {
          await takeFreshScreenshot(binding, tester, 'shadows-dark-room');
        }
      });

      // ... then shadow:none on the cake: its shadow goes, the child's stays.
      await at(
          'shadow none',
          () =>
              stage.sceneIndex == 1 &&
              game.effectPlayer.playing.any((k) => k.endsWith('@role:cake')) &&
              shadowOf(_cake) == null, () async {
        expect(shadowOf(_child), isNotNull);
      });

      // 3. The sunset walk: long shadows away from the low sun, a bird's shadow passing.
      await at(
          'sunset',
          () =>
              stage.sceneIndex == 2 &&
              game.shadows.passing.isNotEmpty &&
              shadowOf(_child)?.light?.kind == CastLightKind.key, () async {
        report('$leg: ${cast()}');
        // The low sun lights the child; from the right once the rig's ease from the dark room
        // has carried the key past 120°.
        final lit = stage.figureLights[_child];
        report('$leg: the child\'s light $lit, key ${stage.rig.key}');
        expect(lit, isNotNull);
        if (stage.rig.key.arc > 120) expect(lit!.side, 'right');
        final shadow = shadowOf(_child)!;
        final child = game.figures[_child]!;
        // The shadow leans away from the sun: to the left when the key stands right (its arc
        // past overhead, plan light-rig) or a drawn sun right of the child.
        final light = shadow.light!;
        final sunRight = light.x.isNaN
            ? light.arc > 90
            : light.x > child.stageBounds.center.dx;
        expect(shadow.shadow.shear < 0, sunRight, reason: 'away from the sun');
        expect(game.shadows.passing.single.flap, isTrue, reason: 'a bird');
        if (!upright) {
          await takeStageScreenshot(binding, tester, 'shadows-sunset');
        }
      });

      // 4. The moonlit night: the cat's shadow looms before the cat comes in ...
      await at(
          'looming',
          () =>
              stage.sceneIndex == 3 &&
              game.shadows.looming.isNotEmpty &&
              game.shadows.looming.single.level > 0.9, () async {
        expect(game.figures[_cat], isNull, reason: 'the cat is not in yet');
        report("$leg: the cat's shadow looms off stage");
      });

      // ... and the cat comes in.
      await at(
          'cat in', () => stage.sceneIndex == 3 && game.figures[_cat] != null,
          () async {
        report('$leg: ${cast()}; looming ${game.shadows.looming.length}');
        if (!upright) {
          await takeFreshScreenshot(binding, tester, 'shadows-moonlit');
        }
      });

      await untilPlayed(tester, game, 'the end',
          () => shows(find.byKey(const ValueKey('replay'))),
          pump: const Duration(milliseconds: 50));
      expect(game.shadows.looming, isEmpty);
      expect(game.shadows.passing, isEmpty);
      report('$leg: played to the end');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
      await SystemChrome.setPreferredOrientations(const []);
    }

    await play(upright: false);
    await play(upright: true);
  });
}

/// Measures the screenshot [png] of a lit stage (fix lit-figure-blends): [role]'s middle must
/// show its drawn colours, not a black silhouette, and its key [shadow] must be darker than the
/// floor beside it, not a light rectangle. On the GPU (Impeller) an image drawn through a colour
/// matrix ignored the paint's blend mode, which drew the lit figure black and the tinted shadow
/// white; software rendering (`flutter test`) blends as asked, so only a device screenshot shows
/// it. Brightness is the mean luma (0..255) of a patch; returns the numbers for the summary.
Future<String> _expectLitOnScreen(List<int> png, WidgetTester tester,
    TheaterGame game, RoleId role, FigureShadow shadow) async {
  final figure = game.figures[role]!;
  final origin = tester.getTopLeft(find.byType(GameWidget<TheaterGame>));
  final ratio = tester.view.devicePixelRatio;
  // Stage units → device pixels on the screenshot.
  ui.Offset screen(double x, double y) {
    final p = game.camera.localToGlobal(Vector2(x, y));
    return (origin + ui.Offset(p.x, p.y)) * ratio;
  }

  final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  final width = image.width, height = image.height;
  image.dispose();
  // The mean luma of the stage rectangle [box] (stage units) on the screenshot.
  double luma(ui.Rect box) {
    final a = screen(box.left, box.top), b = screen(box.right, box.bottom);
    var sum = 0.0;
    var n = 0;
    for (var y = math.max(0, a.dy.round());
        y <= math.min(height - 1, b.dy.round());
        y++) {
      for (var x = math.max(0, a.dx.round());
          x <= math.min(width - 1, b.dx.round());
          x++) {
        final o = (y * width + x) * 4;
        sum += 0.2126 * data.getUint8(o) +
            0.7152 * data.getUint8(o + 1) +
            0.0722 * data.getUint8(o + 2);
        n++;
      }
    }
    expect(n, greaterThan(0),
        reason: 'could not measure: $box is off the screenshot');
    return sum / n;
  }

  // The figure's middle: its shirt, drawn on light paper.
  final bounds = figure.stageBounds;
  final middle = luma(ui.Rect.fromCenter(
      center: bounds.center,
      width: bounds.width * 0.2,
      height: bounds.height * 0.08));
  // The shadow on the floor: the silhouette lies mirrored below the foot line, squashed to
  // `squash × height`; halfway down it lies the shirt's mirror image. Beside it: the same
  // height, in a gap between the figure and the picture's edge.
  final cast = shadow.shadow;
  final drop = cast.squash * figure.currentHeight;
  final foot = figure.absolutePosition;
  final y = foot.y + drop * 0.5 + cast.dy;
  // Sheared away from the light: halfway down it lies shear × drop / 2 to the side.
  final x = foot.x + cast.shear * drop * 0.5 + cast.dx;
  final patch = ui.Size(figure.currentWidth * 0.2, math.max(2.0, drop * 0.2));
  final under = luma(ui.Rect.fromCenter(
      center: ui.Offset(x, y), width: patch.width, height: patch.height));
  final opening = game.openingMask.openings.single;
  // The floor beside it: the wider gap, unless the shadow leans into it (then the other).
  final left = bounds.left - opening.left, right = opening.right - bounds.right;
  final leansLeft = cast.shear < -0.01, leansRight = cast.shear > 0.01;
  final besideX = (left > right && !leansLeft) || leansRight
      ? opening.left + left / 2
      : bounds.right + right / 2;
  final beside = luma(ui.Rect.fromCenter(
      center: ui.Offset(besideX, y),
      width: patch.width / 2,
      height: patch.height));
  final numbers = 'lit $role on screen: middle ${middle.round()}, '
      'shadow ${under.round()} vs floor beside ${beside.round()}';
  expect(middle, greaterThan(70),
      reason: '$numbers: the lit figure is drawn as a dark silhouette');
  expect(under, lessThan(beside - 4),
      reason: '$numbers: the shadow is not darker than the floor beside it');
  return numbers;
}

const _child = RoleId('child');
const _cat = RoleId('cat');
const _cake = RoleId('cake');

/// The shadows show on [kitchen]'s cast and first stage: four scenes of format v6 steps.
StoryScript _shadowsShow(StoryScript kitchen) {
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
      scene('clear-day', SceneLook(weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 2)),
      ]),
      scene('dark-kitchen', SceneLook(time: const LookId('darkRoom')), [
        const StageEffectStep(EffectId('light:lamp'),
            source: PointTarget(StagePoint(0.5, 0.45)), strength: 0.9),
        const WaitStep(Duration(seconds: 2)),
        const StageEffectStep(EffectId('shadow:none'), target: _cake),
        const WaitStep(Duration(seconds: 1)),
      ]),
      scene('sunset-walk',
          SceneLook(time: const LookId('sunset'), weather: LookIds.clear), [
        const StageEffectStep(EffectId('shadow:passing:bird'),
            duration: Duration(seconds: 4)),
        const MoveStep(_child, StagePoint(0.6, 0.85),
            duration: Duration(seconds: 4)),
        const WaitStep(Duration(seconds: 1)),
      ]),
      scene('moonlit-cat', SceneLook(time: const LookId('moonlitNight')), [
        const StageEffectStep(EffectId('shadow:looming'), target: _cat),
        const WaitStep(Duration(seconds: 3)),
        const EnterStep(_cat, StagePoint(0.8, 0.89),
            from: StageDirection.right,
            scale: 0.17,
            duration: Duration(milliseconds: 1500)),
        const WaitStep(Duration(seconds: 2)),
        const StageEffectEnd(effect: EffectId('shadow:looming')),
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
