// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'scene_looks_test.dart' show catalog;
import 'theater_fakes.dart';

/// Lit figures and the shadows' fallbacks on the theater screen at phone and tablet sizes
/// (plan lit-figures-and-shadows, T2 and T3): a morning (the key from the left) with five
/// figures, then the same morning cloudy, played at a pinned detail level; the probe reports
/// each figure's light, its light map, the shadows and the level.

const _roles = [
  RoleId('fox'),
  RoleId('owl'),
  RoleId('hedgehog'),
  RoleId('frog'),
  RoleId('hare'),
];

/// Images without bytes: placeholder figures on paper.
class _NoImages implements TheaterImages {
  const _NoImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

ValidScript _mornings() {
  Scene scene(String id, LookId weather) => Scene(
        id: id,
        look: SceneLook(time: const LookId('morning'), weather: weather),
        onStage: [
          for (final (i, role) in _roles.indexed)
            Placement(role: role, at: StagePoint(0.12 + 0.19 * i, 0.86)),
        ],
        timeline: const [WaitStep(Duration(milliseconds: 1500))],
      );
  final script = StoryScript(
    cast: [
      for (final role in _roles)
        CastMember(id: role, name: role.value, figure: FigureRef(role.value)),
    ],
    scenes: [
      scene('morning', LookIds.clear),
      scene('cloudy', const LookId('cloudy')),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$issues'),
  };
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final level in StageDetail.values) {
    for (final MapEntry(key: name, value: size) in screens.entries) {
      testWidgets('on a $name at ${level.name}: lit figures and their shadows',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        TheaterProbe? probe;
        await tester.pumpWidget(ProviderScope(
          overrides: stageSoundOverrides(),
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TheaterScreen(
              script: _mornings(),
              language: 'en-US',
              images: const _NoImages(),
              voice: FakeVoice(CallLog()),
              looks: catalog,
              detail: level,
              onProbe: (p) => probe = p,
            ),
          ),
        ));
        Future<void> pumpUntil(bool Function(TheaterProbe p) done) async {
          for (var i = 0; i < 80; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            if (probe case final p? when done(p)) return;
          }
        }

        // The morning: the key from the left lights every figure.
        await pumpUntil((p) =>
            p.sceneIndex == 0 &&
            p.activity == StageActivity.idle &&
            p.figureLights.length == _roles.length &&
            p.shadows.length == _roles.length);
        expect(tester.takeException(), isNull);
        final stage = probe!;
        expect(stage.detail, level);
        final lights = stage.figureLights;
        expect(lights.keys.toSet(), _roles.toSet());
        for (final MapEntry(key: role, value: light) in lights.entries) {
          expect(light.side, 'left', reason: '$role');
          expect(light.strength, greaterThan(0.5), reason: '$role');
          expect(light.mapped, level != StageDetail.minimal,
              reason: '$role: a light map except at minimal');
        }
        final shadows = stage.shadows;
        expect(shadows.keys.toSet(), _roles.toSet());
        final ovals = {
          for (final MapEntry(key: role, value: s) in shadows.entries)
            if (s.oval) role,
        };
        switch (level) {
          case StageDetail.full:
            expect(ovals, isEmpty);
          case StageDetail.lean:
            // Four silhouettes; the figure furthest from the key on the left an oval.
            expect(ovals, {_roles.last});
          case StageDetail.minimal:
            expect(ovals, _roles.toSet());
        }

        // Cloudy: no figure is lit.
        await pumpUntil((p) =>
            p.sceneIndex == 1 &&
            p.activity == StageActivity.idle &&
            p.figureLights.isEmpty);
        expect(stage.sceneIndex, 1);
        expect(stage.figureLights, isEmpty);
        expect(stage.detail, level, reason: 'no timings in tests');
        // Let the show end so no timer outlives the test.
        for (var i = 0;
            i < 200 && probe?.activity != StageActivity.closing;
            i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      });
    }
  }
}
