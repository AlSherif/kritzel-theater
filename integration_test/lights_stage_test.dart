// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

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
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show CastLightKind, StageDetail, bowOf;
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/stage_orientation.dart' show takeFreshScreenshot;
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
          .game!
        ..maxFrameStep = _frameCap;
      Future<void> untilPlayed(String what, bool Function() found,
              {double within = 30}) =>
          _untilPlayed(tester, game, what, found, within: within);

      // The morning: its key low on the left, the child's shadow to the right.
      await untilPlayed(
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
      await untilPlayed('the child\'s light map',
          () => stage.figureLights[_child]?.mapped ?? false,
          within: 10);

      // The change of time: sample the key's arc and the child's shadow every frame. A frame
      // plays at most [_frameCap] of the eight seconds' travel (a stalled emulator frame no
      // longer jumps from the shadow on the right to the night), so both sides are seen.
      final arcs = <double>[];
      final sides = <int>[];
      await untilPlayed('night', () {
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
      final settled = game.played + 1.5;
      await untilPlayed('the night settled', () => game.played >= settled);
      expect(stage.sceneIndex, 0);
      final night = stage.rig;
      report('${level.name}: night: $night');
      expect(stage.figureLights, isEmpty, reason: 'no key at night');
      expect(night.key.shining, 0);
      expect(night.darkness, greaterThan(0.3));
      expect(stage.suns.length, lessThanOrEqualTo(1));

      await untilPlayed('the second scene', () => stage.sceneIndex == 1);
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
      'weather as light: a storm\'s rain, forked bolt and sparks; a fainter bow '
      'by itself after rain; the glowing rainbow with its glints (plan '
      'weather-renderers)', (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final show =
        await _sampleShow(tester, 'sample-story-street-en', _weatherShow);
    TheaterProbe? probe;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: show.container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // CI's emulators start with animations off (reduced motion: no glints, no shimmer);
        // this test is about them.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        ),
        home: TheaterScreen(
            script: show.script,
            language: 'en-US',
            images: show.images,
            detail: StageDetail.full,
            audience: StoryAudience.adult,
            onProbe: (p) => probe = p),
      ),
    ));
    // CI's emulators draw the graded stage at a few frames a second and stall for seconds: a
    // frame plays at most [_frameCap] of the show, and the test waits by the show's time.
    final clock = Stopwatch()..start();
    while (probe == null) {
      if (clock.elapsed > const Duration(seconds: 90)) fail('no stage');
      await tester.pump(const Duration(milliseconds: 16));
    }
    final stage = probe!;
    final game = tester
        .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
        .game!
      ..maxFrameStep = _frameCap;
    Future<void> until(String what, bool Function() found) =>
        _untilPlayed(tester, game, what, found);

    /// Pauses the stage when [condition] holds, takes the screenshot [name] and resumes; [each]
    /// runs after every frame of the wait.
    Future<List<int>> shoot(String name, bool Function(TheaterProbe) condition,
        {void Function()? each}) async {
      var done = false;
      unawaited(stage.pauseWhen(condition).then((_) => done = true));
      await until(name, () {
        each?.call();
        return done;
      });
      final png = await takeFreshScreenshot(binding, tester, name);
      stage.resume();
      return png;
    }

    // 1. The storm: rain as light, the forked bolt lights the stage, sparks fly.
    // The flash fades in about a tenth of a second, which CI's slow frames (300–850 ms) step
    // over: the bolt reports the brightest flash its strokes gave, whatever the frames saw. The
    // sparks live half a second to 1.3 s, longer than a capped frame; the latch runs from the
    // storm's start (the rain's screenshot may come after them).
    var most = (
      rain: 0,
      flash: 0.0,
      struck: 0.0,
      forks: false,
      sparks: 0,
      particles: 0
    );
    void latchStorm() {
      if (stage.sceneIndex != 0) return;
      final w = stage.weather;
      most = (
        rain: math.max(most.rain, w.rain),
        flash: math.max(most.flash, w.flash),
        struck: math.max(most.struck, w.bolt?.struck ?? 0),
        forks: most.forks || (w.bolt?.forks ?? false),
        sparks: math.max(most.sparks, w.sparks),
        particles: math.max(most.particles, stage.lighting.particles),
      );
    }

    // The rain once it falls over the whole picture: most of what its fields keep alive at the
    // stage's detail level (a field keeps at most 85 % of its target as drops beside their
    // splashes), not a fixed count. A frame of 0.8 s lets most drops land at once and one of
    // several seconds empties the sky; a capped frame keeps the rain as a steady stream draws it.
    await shoot(
        'weather-storm-rain',
        (p) =>
            p.sceneIndex == 0 &&
            p.activity == StageActivity.idle &&
            p.weather.rainTarget > 0 &&
            p.weather.rain >= 0.6 * p.weather.rainTarget,
        each: latchStorm);
    await until('the storm\'s bolt and the sparks', () {
      latchStorm();
      return stage.sceneIndex != 0 ||
          (most.struck > 0.2 && most.forks && most.sparks > 0);
    });
    report('weather: storm $most');
    expect(most.rain, inInclusiveRange(1, 150));
    expect(most.struck, greaterThan(0.2), reason: 'the bolt\'s flash');
    expect(most.forks, isTrue, reason: 'the forked bolt');
    expect(most.sparks, greaterThan(0));
    expect(most.particles, lessThanOrEqualTo(300));

    // 2. Rain ends into a clear morning: the bow by itself, fainter, one bow.
    await shoot(
        'weather-bow-after-rain',
        (p) =>
            p.sceneIndex == 1 &&
            p.look.rainbow &&
            p.look.rainbowStrength > 0.55);
    report('weather: bow by itself ${stage.look}');
    // 0.6, with the bloom (up to 1.5 times) and the shimmer while it appears.
    expect(stage.look.rainbowStrength, inInclusiveRange(0.55, 0.95));
    expect(stage.look.rainbowBows, 1);

    // 3. The glowing rainbow: before and after, its glints while it appears.
    final before = await shoot('weather-before-glowing-bow',
        (p) => p.sceneIndex == 2 && p.activity == StageActivity.idle);
    var glints = 0;
    await until('the glowing bow appears', () {
      glints = math.max(glints, stage.look.rainbowGlints);
      // The glints come and go over its first two seconds, longer than a capped frame.
      return stage.look.rainbow &&
          stage.look.rainbowStrength > 1.2 &&
          glints > 0;
    });
    final after = await shoot('weather-glowing-bow',
        (p) => p.look.rainbow && p.look.rainbowStrength > 1.25);
    report('weather: glowing bow ${stage.look}; glints seen $glints');
    expect(stage.look.rainbowBows, 2);
    expect(glints, greaterThan(0));
    report('weather: '
        '${await _expectBowOnScreen(before, after, tester, game)}');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });

  // A cloud cut out and placed back as a fixed figure is a layer: it drifts. The boats sample's
  // cloud is a cut-out its chosen plate kept painted: it darkens in place.
  for (final (origin, storyId, build, own) in [
    (
      'layer',
      'sample-story-street-en',
      (StoryScript s) =>
          _cloudShow(s, ScreenBackdrop(screenRefOf(_cloudSetId, _cloudScreen))),
      true
    ),
    (
      'plate',
      'sample-story-boats-en',
      (StoryScript s) => _cloudShow(s, s.scenes.first.backdrop),
      false
    ),
  ]) {
    testWidgets(
        'a drawn cloud ($origin) is as drawn in fair weather and darker in a '
        'storm; a layer drifts, a plate cloud stays (plan drawn-clouds)',
        (tester) async {
      await binding.convertFlutterSurfaceToImage();
      final show = await _sampleShow(tester, storyId, build,
          before: own ? (stageSets) => stageSets.save(_cloudSet()) : null);
      TheaterProbe? probe;
      await tester.pumpWidget(UncontrolledProviderScope(
        container: show.container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // CI's emulators start with animations off (reduced motion keeps the clouds still);
          // this test is about their drift.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: child!,
          ),
          home: TheaterScreen(
              script: show.script,
              language: 'en-US',
              images: show.images,
              audience: StoryAudience.adult,
              onProbe: (p) => probe = p),
        ),
      ));
      // CI's emulators draw the graded stage at a few frames a second: wait by time and read
      // latched values (the darkest the cloud was, how far it moved).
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
      Future<void> shoot(String name, bool Function(TheaterProbe) condition,
          {Duration limit = const Duration(seconds: 60)}) async {
        final paused = stage.pauseWhen(condition);
        final clock = Stopwatch()..start();
        var done = false;
        unawaited(paused.then((_) => done = true));
        while (!done) {
          if (clock.elapsed > limit) fail('$name: not within $limit');
          await tester.pump(const Duration(milliseconds: 16));
        }
        await takeFreshScreenshot(binding, tester, name);
        stage.resume();
      }

      ({String origin, Rect box, double dark, double maxDark, double moved})?
          layer() => stage.clouds.where((c) => c.origin == origin).firstOrNull;

      // 1. Fair weather: the cloud layer at its place, as drawn.
      await shoot(
          'drawn-cloud-$origin-fair',
          (p) =>
              p.sceneIndex == 0 &&
              p.activity == StageActivity.idle &&
              p.clouds.any((c) => c.origin == origin));
      final fair = layer()!;
      report('drawn cloud ($origin): fair $fair');
      expect((fair.maxDark, fair.moved), (0.0, 0.0));
      // 2. The storm: darker and moving (latched over the slow frames).
      await until('the storm darkens and moves the cloud', () {
        final l = layer();
        return stage.sceneIndex == 1 &&
            l != null &&
            l.maxDark > 0.5 &&
            (origin == 'plate' || l.moved > 40);
      });
      await shoot(
          'drawn-cloud-$origin-storm',
          (p) =>
              p.sceneIndex == 1 &&
              (origin == 'plate'
                  ? (layer()?.dark ?? 0) > 0.6
                  : (layer()?.moved ?? 0) > 60));
      final storm = layer()!;
      report('drawn cloud ($origin): storm $storm');
      expect(storm.maxDark, greaterThan(0.5));
      if (origin == 'plate') {
        expect(storm.moved, 0);
        expect(storm.box, fair.box, reason: 'a plate cloud stays');
      } else {
        expect(storm.moved, greaterThan(40));
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
    });
  }

  // The sample pack's new light (plan writer-lights, Decision 7): the stories as shipped.
  for (final (storyId, name, what, moment) in [
    (
      'sample-story-boats-en',
      'sample-boats-rainbow',
      'the morning shower ends with a rainbow',
      (TheaterProbe p) =>
          p.sceneIndex == 0 &&
          p.transitionCovered < 0.05 &&
          p.look.rainbow &&
          p.look.rainbowStrength > 0.9 &&
          p.weather.rain < 5,
    ),
    (
      'sample-story-knights-en',
      'sample-knights-golden-hour',
      'the first scene plays at the golden hour',
      (TheaterProbe p) =>
          p.sceneIndex == 0 &&
          p.transitionCovered < 0.05 &&
          p.speakerCue != null,
    ),
  ]) {
    testWidgets('the sample stories\' new light: $what (plan writer-lights)',
        (tester) async {
      await binding.convertFlutterSurfaceToImage();
      final show = await _sampleShow(tester, storyId, (s) => s);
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
      // CI's emulators draw the graded stage at a few frames a second: wait by time; the
      // pause is armed before the show reaches the moment.
      final clock = Stopwatch()..start();
      while (probe == null) {
        if (clock.elapsed > const Duration(seconds: 90)) fail('no stage');
        await tester.pump(const Duration(milliseconds: 16));
      }
      final stage = probe!;
      var done = false;
      unawaited(stage.pauseWhen(moment).then((_) => done = true));
      // The rain the shower opens with (latched over the slow frames).
      var rained = 0;
      clock.reset();
      while (!done) {
        if (clock.elapsed > const Duration(seconds: 120)) {
          fail('$name: not within 2 min (${stage.look}, ${stage.weather})');
        }
        rained = math.max(rained, stage.weather.rain);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await takeFreshScreenshot(binding, tester, name);
      final first = show.script.script.scenes.first.look;
      report('$name: ${first.weather.id} ${first.time.id}, key arc '
          '${stage.rig.key.arc.toStringAsFixed(0)}, rained $rained, ${stage.look}');
      if (storyId.contains('boats')) {
        expect((first.weather.id, first.time.id), ('rainy', 'morning'));
        expect(rained, greaterThan(0), reason: 'the scene opens in the rain');
        // The morning's key from the sun drawn at the top right, which the stage set's chosen
        // plate keeps painted (review "Lights & stage" H4; before: the time's own place on the
        // left, an arc under 60).
        expect(stage.rig.key.arc, greaterThan(90));
        expect([for (final sun in stage.suns) sun.origin], ['plate']);
      } else {
        expect(first.time.id, 'goldenHour');
        // The golden hour's strong key from the right (the drawn sun gives its place on the
        // arc, plan light-sources-and-shapes; without one it stands at 168).
        expect(stage.rig.key.arc, greaterThan(90));
        expect(stage.rig.key.strength, greaterThan(0.4));
      }
      stage.resume();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
    });
  }

  // The sample pack's street on its stage set: the chosen plate `sample-street-plate-7-8-9-10`
  // painted out only the cars and the two children, so the cut-out sun and street lamp are
  // still painted on it and play as plate lights (review "Lights & stage" H4).
  testWidgets('a light a chosen plate kept painted is lit (review H4)',
      (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final show =
        await _sampleShow(tester, 'sample-story-street-en', _keptLightsShow);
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
            audience: StoryAudience.adult,
            onProbe: (p) => probe = p),
      ),
    ));
    // CI's emulators draw the graded stage at a few frames a second: wait by time, and arm
    // each pause before the show reaches its moment.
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
    Future<void> shoot(String name, bool Function(TheaterProbe) condition,
        {Duration limit = const Duration(seconds: 90)}) async {
      var done = false;
      unawaited(stage.pauseWhen(condition).then((_) => done = true));
      final clock = Stopwatch()..start();
      while (!done) {
        if (clock.elapsed > limit) {
          fail('$name: not within $limit (suns ${stage.suns}, lights '
              '${stage.practicals.names})');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      await takeFreshScreenshot(binding, tester, name);
      stage.resume();
    }

    // 1. Noon: the drawn sun on the plate is the one sun, and the key.
    await shoot(
        'kept-light-street-noon',
        (p) =>
            p.sceneIndex == 0 &&
            p.activity == StageActivity.idle &&
            p.transitionCovered < 0.05 &&
            p.suns.isNotEmpty);
    final suns = stage.suns;
    report('kept lights: noon suns $suns, key ${stage.rig.key}');
    expect(suns, hasLength(1));
    expect(suns.single.origin, 'plate');
    expect(suns.single.repeated, isFalse);

    // 2. Night, the lamp asked to glow: the drawn street lamp lights its place, and the drawn
    // sun no longer glows (its glow fades out over 1.2 s of stage time: wait for it).
    bool lampLit(TheaterProbe p) =>
        p.sceneIndex == 1 &&
        p.transitionCovered < 0.05 &&
        p.practicals.names.any((n) => n.startsWith('drawn:lamp'));
    await until('the night with its lamp', () => lampLit(stage));
    final settle = Stopwatch()..start();
    while (settle.elapsed < const Duration(seconds: 3)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await shoot('kept-light-street-night', lampLit);
    report('kept lights: night lights ${stage.practicals.names}, sources '
        '${stage.lighting.sources}');
    expect(
        stage.practicals.names.any((n) => n.startsWith('drawn:lamp')), isTrue);
    expect([
      for (final s in stage.lighting.sources)
        if (s.word == 'sun') s.glows
    ], [
      false
    ], reason: 'a drawn sun glows by day only');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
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

/// The most stage time one frame plays in the tests that read moments as they pass (seconds;
/// `StageClock.maxFrameStep`). CI's software-rendered emulators stall for 0.3 to 13 s a frame,
/// which stepped over the sparks (alive 0.5 to 1.3 s), the shadow's far side during the change
/// of time and the rain still in the air; capped, a slow emulator plays those tests in slow
/// motion and every such moment falls in several frames (fix lights-stage-device-tests).
const _frameCap = 0.25;

/// Pumps frames until [found] holds. Fails once [game] has played [within] seconds of its show
/// without it (`StageClock.played`, the show's own time: a slow-motion stage is not late), or
/// after [wall] on the clock (a stage that stands still).
Future<void> _untilPlayed(
    WidgetTester tester, TheaterGame game, String what, bool Function() found,
    {double within = 30, Duration wall = const Duration(minutes: 5)}) async {
  final start = game.played;
  final clock = Stopwatch()..start();
  while (!found()) {
    final played = game.played - start;
    if (played > within || clock.elapsed > wall) {
      fail('$what: not within ${within}s of the show (played '
          '${played.toStringAsFixed(1)}s in ${clock.elapsed})');
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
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
    _sampleShow(WidgetTester tester, String storyId,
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
  await tester.runAsync(() => runSampleInstall(container, memory: _Memory()));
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

/// Three scenes on [sample]'s cast and first stage (outdoors: a room has no sun to make a bow):
/// a storm with the forked lightning and a spark burst at the child; a rainy morning that clears
/// (the bow by itself); a clear morning that asks for the glowing rainbow.
StoryScript _weatherShow(StoryScript sample) {
  final first = sample.scenes.first;
  Scene scene(String id, SceneLook look, List<TimelineStep> steps) => Scene(
        id: id,
        look: look,
        backdrop: first.backdrop,
        onStage: first.onStage,
        timeline: steps,
      );
  return StoryScript(
    style: sample.style,
    cast: sample.cast,
    scenes: [
      scene(
          'storm',
          SceneLook(
              time: const LookId('afternoon'),
              weather: const LookId('stormy'),
              variants: const {'lightning': LookId('lightning.forked')}),
          [
            const WaitStep(Duration(seconds: 4)),
            const ParticlesStep(ParticlesKind.impact, from: RoleTarget(_child)),
            const WaitStep(Duration(seconds: 6)),
            const WaitStep(Duration(seconds: 6)),
          ]),
      scene(
          'after-rain',
          SceneLook(
              time: const LookId('morning'), weather: const LookId('rainy')),
          [
            const WaitStep(Duration(seconds: 2)),
            LookStep(weather: LookIds.clear),
            const WaitStep(Duration(seconds: 7)),
          ]),
      scene('glowing',
          SceneLook(time: const LookId('morning'), weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 2)),
        StageEffectStep(EffectIds.weatherRainbow,
            variant: const LookId('rainbow.glowing')),
        const WaitStep(Duration(seconds: 8)),
      ]),
    ],
  );
}

/// Two scenes on [sample]'s cast and first stage (the street's stage set): a clear noon, then a
/// night that asks the drawn street lamp to glow (its glow word is `optional`).
StoryScript _keptLightsShow(StoryScript sample) {
  final first = sample.scenes.first;
  Scene scene(String id, SceneLook look, List<TimelineStep> steps) => Scene(
        id: id,
        look: look,
        backdrop: first.backdrop,
        onStage: first.onStage,
        timeline: steps,
      );
  return StoryScript(
    style: sample.style,
    cast: sample.cast,
    scenes: [
      scene('noon',
          SceneLook(time: const LookId('noon'), weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 6)),
      ]),
      scene('night', SceneLook(time: LookIds.night, weather: LookIds.clear), [
        GlowStep(const LightSourceTarget(LookId('lamp'))),
        const WaitStep(Duration(seconds: 8)),
        const WaitStep(Duration(seconds: 8)),
      ]),
    ],
  );
}

/// A made-up stage set on the sample pack's street (plan drawn-clouds): its automatic plate
/// (every cut-out painted out, the drawn cloud too) with the cloud placed back as a fixed
/// figure, so the flat image leaves it out and the stage plays it as a layer.
StageSet _cloudSet() {
  final now = DateTime.utc(2026, 12, 28);
  return StageSet(
    id: _cloudSetId,
    title: 'Cloud street',
    screens: [
      StageScreen(
        id: _cloudScreen,
        base: const PlateScreenBase(FigureRef('sample-street-plate')),
        figures: [
          PlacedFigure(
            figure: const FigureRef('sample-street-1'),
            x: 0.3,
            y: 0.32,
            scale: 0.5,
            role: StageRole.fixed,
            makesSounds: false,
          ),
        ],
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );
}

const _cloudSetId = StageSetId('test-set-cloud');
const _cloudScreen = ScreenId('cloud-screen');

/// Two scenes on [sample]'s cast and [backdrop]: a fair afternoon and a storm.
StoryScript _cloudShow(StoryScript sample, Backdrop backdrop) {
  final first = sample.scenes.first;
  Scene scene(String id, SceneLook look, List<TimelineStep> steps) => Scene(
        id: id,
        look: look,
        backdrop: backdrop,
        onStage: first.onStage,
        timeline: steps,
      );
  return StoryScript(
    style: sample.style,
    cast: sample.cast,
    scenes: [
      scene('fair',
          SceneLook(time: const LookId('afternoon'), weather: LookIds.clear), [
        const WaitStep(Duration(seconds: 4)),
      ]),
      scene(
          'storm',
          SceneLook(
              time: const LookId('afternoon'), weather: const LookId('stormy')),
          [
            const WaitStep(Duration(seconds: 8)),
            const WaitStep(Duration(seconds: 8)),
          ]),
    ],
  );
}

/// Checks on two device screenshots that the GPU draws the glowing bow (plan
/// weather-renderers): the colour at the main bow's top and on its legs changes between [before]
/// and [after] (the bow multiplies and screens the picture inside the grade's layer).
Future<String> _expectBowOnScreen(List<int> before, List<int> after,
    WidgetTester tester, TheaterGame game) async {
  final origin = tester.getTopLeft(find.byType(GameWidget<TheaterGame>));
  final ratio = tester.view.devicePixelRatio;
  ui.Offset screen(double x, double y) {
    final p = game.camera.localToGlobal(Vector2(x, y));
    return (origin + ui.Offset(p.x, p.y)) * ratio;
  }

  Future<ByteData> decode(List<int> png) async {
    final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
    final image = (await codec.getNextFrame()).image;
    final data = (await image.toByteData())!;
    image.dispose();
    return data;
  }

  final codec = await ui.instantiateImageCodec(Uint8List.fromList(after));
  final frame = (await codec.getNextFrame()).image;
  final width = frame.width, height = frame.height;
  frame.dispose();
  final a = await decode(before), b = await decode(after);
  final picture = game.grade.picture;
  final bow = bowOf(game.grade.shownRig.key.arc, (
    left: picture.left,
    top: picture.top,
    width: picture.width,
    height: picture.height
  ));
  // The mean change of the colour channels in a patch around (x, y) (stage units).
  double change(double x, double y) {
    final p = screen(x - 14, y - 6), q = screen(x + 14, y + 6);
    var sum = 0.0;
    var n = 0;
    for (var py = math.max(0, p.dy.round());
        py <= math.min(height - 1, q.dy.round());
        py++) {
      for (var px = math.max(0, p.dx.round());
          px <= math.min(width - 1, q.dx.round());
          px++) {
        final o = (py * width + px) * 4;
        for (var c = 0; c < 3; c++) {
          sum += (a.getUint8(o + c) - b.getUint8(o + c)).abs();
        }
        n++;
      }
    }
    expect(n, greaterThan(0), reason: 'the bow\'s patch is off the screenshot');
    return sum / n;
  }

  final r = bow.radius * 0.95;
  final top = change(bow.cx, bow.cy - r);
  final leg = math.max(change(bow.cx - r * 0.7071, bow.cy - r * 0.7071),
      change(bow.cx + r * 0.7071, bow.cy - r * 0.7071));
  final numbers = 'the bow on screen: colour change at its top '
      '${top.toStringAsFixed(1)}, on a leg ${leg.toStringAsFixed(1)}';
  expect(math.max(top, leg), greaterThan(6),
      reason: '$numbers: the GPU drew no bow');
  return numbers;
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
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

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
