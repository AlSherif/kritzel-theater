// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'scene_looks_test.dart' show catalog;
import 'theater_fakes.dart';
import 'theater_screen_test.dart' show NoImages;

/// The weather renderers on the theater screen (plan weather-renderers, T2): a rainy, a snowy
/// and a stormy scene at phone and tablet sizes, at the full and the lean detail level; each
/// falls as light (rain, snow), darkens the sky's top and, for the storm, strikes.

ValidScript _show() {
  final script = StoryScript(
    cast: const [
      CastMember(id: RoleId('fox'), name: 'Fox', figure: FigureRef('fig-fox')),
    ],
    scenes: [
      for (final (id, weather) in const [
        ('rainy', LookId('rainy')),
        ('snowy', LookId('snowy')),
        ('stormy', LookId('stormy')),
      ])
        Scene(
          id: id,
          look: SceneLook(weather: weather),
          onStage: const [
            Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.85))
          ],
          timeline: const [WaitStep(Duration(milliseconds: 3200))],
        ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$issues'),
  };
}

/// A rainbow a story asks for (the glowing one) and the one that comes by itself when rain
/// ends into a clear morning.
ValidScript _bowShow() {
  final script = StoryScript(
    cast: const [
      CastMember(id: RoleId('fox'), name: 'Fox', figure: FigureRef('fig-fox')),
    ],
    scenes: [
      Scene(
        id: 'asked',
        look: SceneLook(time: const LookId('morning')),
        onStage: const [
          Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.85))
        ],
        timeline: [
          StageEffectStep(EffectIds.weatherRainbow,
              variant: const LookId('rainbow.glowing')),
          const WaitStep(Duration(milliseconds: 3600)),
        ],
      ),
      Scene(
        id: 'byItself',
        look: SceneLook(
            time: const LookId('morning'), weather: const LookId('rainy')),
        onStage: const [
          Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.85))
        ],
        timeline: [
          const WaitStep(Duration(milliseconds: 300)),
          LookStep(weather: LookIds.clear),
          const WaitStep(Duration(milliseconds: 3600)),
        ],
      ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$issues'),
  };
}

typedef _Weather = ({
  int rain,
  int snow,
  double cloudBand,
  double flash,
  bool bolt,
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Map<int, _Weather>> play(
      WidgetTester tester, Size size, StageDetail detail) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      overrides: stageSoundOverrides(),
      key: UniqueKey(),
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
          script: _show(),
          language: 'en-US',
          images: const NoImages(),
          voice: FakeVoice(CallLog()),
          looks: catalog,
          audience: StoryAudience.adult,
          detail: detail,
          onProbe: (p) => probe = p,
        ),
      ),
    ));
    // The most each scene showed (by scene index).
    final seen = <int, _Weather>{};
    for (var i = 0; i < 600 && probe?.activity != StageActivity.closing; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final p = probe;
      final index = p?.sceneIndex;
      if (p == null || index == null) continue;
      final w = p.weather;
      final was = seen[index];
      seen[index] = (
        rain: w.rain > (was?.rain ?? 0) ? w.rain : was?.rain ?? 0,
        snow: w.snow > (was?.snow ?? 0) ? w.snow : was?.snow ?? 0,
        cloudBand: w.cloudBand > (was?.cloudBand ?? 0)
            ? w.cloudBand
            : was?.cloudBand ?? 0,
        flash: w.flash > (was?.flash ?? 0) ? w.flash : was?.flash ?? 0,
        bolt: (was?.bolt ?? false) || w.bolt != null,
      );
    }
    expect(seen.keys, containsAll([0, 1, 2]));
    expect(tester.takeException(), isNull);
    return seen;
  }

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets(
        'on a $name a story\'s rainbow is a bow of light with glints; the one '
        'after rain is fainter', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      TheaterProbe? probe;
      await tester.pumpWidget(ProviderScope(
        overrides: stageSoundOverrides(),
        key: UniqueKey(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: _bowShow(),
            language: 'en-US',
            images: const NoImages(),
            voice: FakeVoice(CallLog()),
            looks: catalog,
            audience: StoryAudience.adult,
            detail: StageDetail.full,
            onProbe: (p) => probe = p,
          ),
        ),
      ));
      // Per scene: the most glints while it appeared, the glints and the bow late in it.
      final glints = <int, int>{},
          strength = <int, double>{},
          bows = <int, int>{};
      final lateGlints = <int, int>{};
      final since = <int, int>{};
      for (var i = 0;
          i < 600 && probe?.activity != StageActivity.closing;
          i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final p = probe;
        final index = p?.sceneIndex;
        if (p == null || index == null) continue;
        since[index] = (since[index] ?? 0) + 1;
        final look = p.look;
        glints[index] = math.max(glints[index] ?? 0, look.rainbowGlints);
        if (look.rainbow) {
          strength[index] = look.rainbowStrength;
          bows[index] = look.rainbowBows;
        }
        if ((since[index] ?? 0) * 50 >= 3200 && look.rainbow) {
          lateGlints[index] = look.rainbowGlints;
        }
      }
      expect(tester.takeException(), isNull);
      expect(glints[0], greaterThan(0));
      expect(lateGlints[0], 0, reason: 'none after 3 s');
      expect(strength[0], closeTo(1.3, 0.02), reason: 'rainbow.glowing');
      expect(bows[0], 2);
      expect(strength[1], closeTo(0.6, 0.02), reason: 'by itself: 0.6');
      expect(bows[1], 1);
    });

    for (final detail in [StageDetail.full, StageDetail.lean]) {
      testWidgets(
          'on a $name at ${detail.name} rain and snow fall as light, the sky '
          'darkens and the storm strikes', (tester) async {
        final w = await play(tester, size, detail);
        final rainy = w[0]!, snowy = w[1]!, stormy = w[2]!;
        // Counts by the level: rain 150 at full, 90 lean (plan weather-renderers, T2).
        final most = detail == StageDetail.full ? 150 : 90;
        expect(rainy.rain, inInclusiveRange(most ~/ 2, most));
        expect(rainy.snow, 0);
        // (The scene index moves on before the cut: the next scene's record still sees the
        // last scene's weather fading out, so only the first scene is checked for absence.)
        expect(snowy.snow, greaterThan(20));
        for (final scene in [rainy, snowy, stormy]) {
          expect(scene.cloudBand, greaterThan(0.1));
        }
        expect(stormy.rain, greaterThan(0));
        expect(stormy.flash, greaterThan(0.2));
        expect(stormy.bolt, isTrue);
      });
    }
  }
}
