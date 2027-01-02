// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/components.dart' show Component;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    hide WashBlend, WashRegion;
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:kritzel_theater/features/theater/weather/weather.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lights_shows.dart';
import 'support/stage_clock.dart';

/// The effect materials in their forms on a real device (plan effect-forms, T6): a code-built
/// show on the sample pack's street (installed from the app's assets, offline) plays every
/// material at least once and every form with several, by their two words, to its end. Which
/// cells played goes into the job summary, four screenshots into the artifacts.
void main() {
  final (:binding, :report) = lightsTestSetUp();

  testWidgets(
      'every material plays, in every form several, and the show ends clean',
      (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final show = await sampleShow(tester, 'sample-story-street-en', _formsShow);
    TheaterProbe? probe;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: show.container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // CI's emulators start with animations off (reduced motion); this test is about the
        // moving versions.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        ),
        home: TheaterScreen(
            script: show.script,
            language: 'en-US',
            images: show.images,
            detail: StageDetail.full,
            audience: StoryAudience.child,
            onProbe: (p) => probe = p),
      ),
    ));
    final (:stage, :game) = await cappedStage(tester, () => probe);

    // The cells that had pieces on the stage, and the most particles at once.
    final played = <String>{};
    var most = 0;
    void latch() {
      for (final Component c in game.descendants()) {
        switch (c) {
          case MaterialField(:final form, :final material, alive: > 0):
            played.add('${form.name}:${material.name}');
          case Trail(:final material, alive: > 0):
            played.add('trail:${material.name}');
        }
      }
      if (game.effects.budget.used > most) most = game.effects.budget.used;
    }

    for (final (i, (name, cells)) in _scenes.indexed) {
      await shootPlayed(
          binding,
          tester,
          game,
          stage,
          'effect-forms-$name',
          (p) =>
              (p.sceneIndex ?? 0) > i ||
              p.sceneIndex == i && played.containsAll(cells),
          each: latch);
      report('effect forms: $name ${played.toList()}');
      expect(played, containsAll(cells), reason: name);
    }
    expect(most, lessThanOrEqualTo(300));
    expect({for (final cell in played) cell.split(':').last},
        containsAll(EffectMaterial.values.map((m) => m.name)));
    expect(game.effectPlayer.unknownMaterials, isEmpty);

    // To the end: nothing plays on.
    await untilPlayed(tester, game, 'the end', () {
      latch();
      return find.byKey(const ValueKey('replay')).evaluate().isNotEmpty;
    });
    expect(game.effectPlayer.playing, isEmpty);
    report('effect forms: at most $most particles');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });
}

const _child = RoleId('child');

/// Each scene's name and the cells it plays.
const _scenes = [
  (
    'staying',
    [
      'lasting:hearts',
      'lasting:bubbles',
      'lasting:water',
      'lasting:snow',
      'lasting:dust',
    ]
  ),
  (
    'bursts',
    [
      'burst:leaves',
      'burst:sparkles',
      'burst:water',
      'once:paper',
      'once:smoke',
      'once:bubbles',
    ]
  ),
  ('impacts', ['impact:fire', 'impact:snow', 'impact:stars', 'impact:dust']),
  ('trails', ['trail:stars', 'trail:sparks', 'trail:bubbles']),
];

/// The show on [sample]'s cast and first stage: what stays (then ended by its form), bursts and
/// what comes once, impacts on the child, and three trails behind it by night.
StoryScript _formsShow(StoryScript sample) {
  final first = sample.scenes.first;
  Scene scene(int i, List<TimelineStep> steps, {LookId time = LookIds.day}) =>
      Scene(
        id: _scenes[i].$1,
        look: SceneLook(time: time, weather: LookIds.clear),
        backdrop: first.backdrop,
        onStage: first.onStage,
        timeline: steps,
      );
  // The first on the child, the others side by side.
  List<TimelineStep> cells(int i) => [
        for (final (n, cell) in _scenes[i].$2.indexed)
          n == 0
              ? StageEffectStep(EffectId(cell), target: _child)
              : StageEffectStep(EffectId(cell),
                  at: StagePoint(0.1 + 0.16 * n, 0.65)),
      ];
  return StoryScript(
    style: sample.style,
    cast: sample.cast,
    scenes: [
      scene(0, [
        ...cells(0),
        const WaitStep(Duration(seconds: 4)),
        const StageEffectEnd(category: 'lasting'),
        const WaitStep(Duration(seconds: 2)),
      ]),
      for (final i in [1, 2])
        scene(i, [...cells(i), const WaitStep(Duration(seconds: 4))]),
      scene(
          3,
          [
            for (final (n, cell) in _scenes[3].$2.indexed) ...[
              FigureEffectStep(_child, EffectId(cell),
                  duration: const Duration(milliseconds: 50)),
              MoveStep(_child, StagePoint(n.isEven ? 0.8 : 0.2, 0.85),
                  duration: const Duration(milliseconds: 1500)),
            ],
            // A trail stays with who leaves it until it is ended or the next scene begins.
            const StageEffectEnd(category: 'trail'),
            const WaitStep(Duration(seconds: 1)),
          ],
          time: LookIds.night),
    ],
  );
}
