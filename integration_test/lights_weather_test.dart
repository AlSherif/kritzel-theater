// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lights_shows.dart';
import 'support/stage_clock.dart';

/// Weather as light on a real device (plan weather-renderers; split from
/// `lights_stage_test.dart` with `lights_rainbow_test.dart`, so each file stays well under the
/// runner's per-file attempt limit on a slow emulator): a code-built show on the sample pack's
/// street (installed from the app's assets, offline). A storm's rain falls as light, its forked
/// bolt lights the stage and sparks fly at the child; a rainy morning clears into a fainter bow
/// by itself. The storm's latched numbers and the bow's look go into the job summary, the
/// screenshots into the artifacts.
void main() {
  final (:binding, :report) = lightsTestSetUp();

  testWidgets(
      'weather as light: a storm\'s rain, forked bolt and sparks; a fainter bow '
      'by itself after rain (plan weather-renderers)', (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final show = await sampleShow(tester, 'sample-story-street-en', _stormShow);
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
    // frame plays at most [stageFrameCap] of the show, and the test waits by the show's time.
    final (:stage, :game) = await cappedStage(tester, () => probe);
    Future<void> until(String what, bool Function() found) =>
        untilPlayed(tester, game, what, found);
    Future<List<int>> shoot(String name, bool Function(TheaterProbe) condition,
            {void Function()? each}) =>
        shootPlayed(binding, tester, game, stage, name, condition, each: each);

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

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });
}

/// Two scenes on [sample]'s cast and first stage (outdoors: a room has no sun to make a bow): a
/// storm with the forked lightning and a spark burst at the child; a rainy morning that clears
/// (the bow by itself).
StoryScript _stormShow(StoryScript sample) {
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
    ],
  );
}

const _child = RoleId('child');
