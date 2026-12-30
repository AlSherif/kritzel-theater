// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show CastLightKind, StageGeometry;
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'scene_looks_test.dart' show catalog;
import 'theater_fakes.dart';

/// The cast shadows on the theater screen at phone and tablet sizes (plan shadows, T8): a sunset
/// scene with three figures shows one long shadow per figure, from the low sun, and the stage
/// with them stays inside its 16:9 box.

const _fox = RoleId('fox');
const _owl = RoleId('owl');
const _hedgehog = RoleId('hedgehog');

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

ValidScript _sunset() {
  final script = StoryScript(
    cast: const [
      CastMember(id: _fox, name: 'Fox', figure: FigureRef('fig-fox')),
      CastMember(id: _owl, name: 'Owl', figure: FigureRef('fig-owl')),
      CastMember(
          id: _hedgehog, name: 'Hedgehog', figure: FigureRef('fig-hedgehog')),
    ],
    scenes: [
      Scene(
        id: 'sunset',
        look: SceneLook(time: const LookId('sunset'), weather: LookIds.clear),
        onStage: const [
          Placement(role: _fox, at: StagePoint(0.2, 0.85)),
          Placement(role: _owl, at: StagePoint(0.5, 0.82)),
          Placement(role: _hedgehog, at: StagePoint(0.8, 0.88)),
        ],
        timeline: const [WaitStep(Duration(seconds: 2))],
      ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$issues'),
  };
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('on a $name a sunset gives every figure one cast shadow',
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
            script: _sunset(),
            language: 'en-US',
            images: const _NoImages(),
            voice: FakeVoice(CallLog()),
            looks: catalog,
            onProbe: (p) => probe = p,
          ),
        ),
      ));
      TheaterGame? game;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        game ??= tester
            .widgetList<GameWidget<TheaterGame>>(
                find.byType(GameWidget<TheaterGame>))
            .firstOrNull
            ?.game;
        if (probe?.activity == StageActivity.idle &&
            (game?.shadows.shadows.length ?? 0) == 3) {
          break;
        }
      }
      expect(tester.takeException(), isNull);
      final shadows = game!.shadows.shadows;
      expect({for (final s in shadows) s.role}, {_fox, _owl, _hedgehog});
      for (final s in shadows) {
        expect(s.shadow.mild, isFalse, reason: '${s.role}: a real shadow');
        expect(s.light?.kind, CastLightKind.key, reason: '${s.role}');
        final foot = game.figures[s.role]!.stageBounds.bottomCenter;
        expect(foot.dx, inInclusiveRange(0, game.size.x), reason: '${s.role}');
        expect(foot.dy, inInclusiveRange(0, game.size.y), reason: '${s.role}');
      }
      // The stage, its shadows with it, keeps to its 16:9 box on the screen.
      final stage = tester.getRect(find.byType(GameWidget<TheaterGame>));
      final box = StageGeometry.stageBox(size);
      expect(stage.width / stage.height, closeTo(16 / 9, 0.02));
      expect(stage.left, greaterThanOrEqualTo(box.left - 1));
      expect(stage.right, lessThanOrEqualTo(box.right + 1));
      // Let the show end so no timer outlives the test.
      for (var i = 0;
          i < 200 && probe?.activity != StageActivity.closing;
          i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
  }
}
