// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lights_shows.dart';
import 'support/stage_orientation.dart' show takeFreshScreenshot;

/// The sample pack's stages in the light on a real device (split from `lights_stage_test.dart`
/// with `lights_weather_test.dart` and `lights_rainbow_test.dart`, so each file stays well
/// under the runner's per-file attempt limit on a slow emulator): a drawn cloud, placed back as
/// a layer or kept painted on a chosen plate, in fair weather and in a storm (plan
/// drawn-clouds), and the knights' golden hour as shipped (plan writer-lights). The numbers go
/// into the job summary, the screenshots into the artifacts.
void main() {
  final (:binding, :report) = lightsTestSetUp();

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
      final show = await sampleShow(tester, storyId, build,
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

  // The sample pack's new light (plan writer-lights, Decision 7): the knights as shipped (the
  // boats' rainbow is in `lights_rainbow_test.dart`).
  testWidgets(
      'the sample stories\' new light: the first scene plays at the golden '
      'hour (plan writer-lights)', (tester) async {
    const name = 'sample-knights-golden-hour';
    final (:stage, :script, :rained) = await sampleLightAt(
        binding,
        tester,
        'sample-story-knights-en',
        name,
        (p) =>
            p.sceneIndex == 0 &&
            p.transitionCovered < 0.05 &&
            p.speakerCue != null);
    final first = script.script.scenes.first.look;
    report('$name: ${first.weather.id} ${first.time.id}, key arc '
        '${stage.rig.key.arc.toStringAsFixed(0)}, rained $rained, ${stage.look}');
    expect(first.time.id, 'goldenHour');
    // The golden hour's strong key from the right (the drawn sun gives its place on the arc,
    // plan light-sources-and-shapes; without one it stands at 168).
    expect(stage.rig.key.arc, greaterThan(90));
    expect(stage.rig.key.strength, greaterThan(0.4));
    stage.resume();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });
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
