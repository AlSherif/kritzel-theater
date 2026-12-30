// SPDX-License-Identifier: AGPL-3.0-or-later

// Entrances of format v3 (ADR-0022, amendment v3): a role enters and exits up and down, and
// enters at its size.

import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'orientation_test.dart' show orientedGame;
import 'theater_fakes.dart';
import 'theater_game_test.dart'
    show MapImages, Tracked, advance, at, cast, fox, newGame, pngBytes;
import 'theater_screen_test.dart' show NoImages;

const _second = Duration(seconds: 1);

Future<void> _emptyScene(TheaterGame game) =>
    game.beginScene(0, Scene(id: 's', transition: const Cut()));

void main() {
  group('on the stage', () {
    testWithGame<TheaterGame>(
        'enter from above: starts above the top edge, comes straight down',
        newGame, (game) async {
      await _emptyScene(game);
      final enter = Tracked(game.animate(const EnterStep(
          fox, StagePoint(0.4, 0.85),
          from: StageDirection.up, duration: _second)));
      game.update(0);
      final figure = game.figures[fox]!;
      expect(figure.stageBounds.bottom, lessThanOrEqualTo(0));
      expect(figure.position.x, closeTo(at(0.4, 0.85).x, 1e-6));
      // A side view walking straight down doesn't turn: it keeps its drawn look.
      expect((figure.facing, figure.mirror), (Facing.right, 1));

      await advance(game, const Duration(milliseconds: 500));
      expect(figure.position.x, closeTo(at(0.4, 0.85).x, 1e-6));
      expect(figure.position.y, inExclusiveRange(0, at(0.4, 0.85).y));
      await advance(game, const Duration(milliseconds: 550));
      expect(enter.done, isTrue);
      expect(figure.position, closeToVector(at(0.4, 0.85)));
    });

    testWithGame<TheaterGame>(
        'enter from below starts below the bottom edge', newGame, (game) async {
      await _emptyScene(game);
      game.animate(const EnterStep(fox, StagePoint(0.6, 0.5),
          from: StageDirection.down, scale: 2));
      game.update(0);
      final figure = game.figures[fox]!;
      // Hidden at its own size: the doubled figure's top is below the edge too.
      expect(
          figure.stageBounds.top, greaterThanOrEqualTo(StageGeometry.height));
      expect(figure.position.x, closeTo(at(0.6, 0.5).x, 1e-6));
    });

    for (final (toward, hidden) in [
      (StageDirection.up, 'above the top edge'),
      (StageDirection.down, 'below the bottom edge'),
    ]) {
      testWithGame<TheaterGame>(
          'exit ${toward.name}: walks straight off $hidden and is removed',
          newGame, (game) async {
        await game.beginScene(
            0,
            Scene(id: 's', transition: const Cut(), onStage: const [
              Placement(role: fox, at: StagePoint(0.3, 0.8), scale: 0.5),
            ]));
        game.update(0);
        final figure = game.figures[fox]!;
        final exit = Tracked(
            game.animate(ExitStep(fox, toward: toward, duration: _second)));
        await advance(game, const Duration(milliseconds: 990));
        expect(exit.done, isFalse);
        expect(figure.position.x, closeTo(at(0.3, 0.8).x, 1e-6));
        final bounds = figure.stageBounds;
        if (toward == StageDirection.up) {
          expect(bounds.bottom, lessThan(40));
        } else {
          expect(bounds.top, greaterThan(StageGeometry.height - 40));
        }
        await advance(game, const Duration(milliseconds: 50));
        expect(exit.done, isTrue);
        game.update(0);
        expect(game.figures, isEmpty);
      });
    }

    testWithGame<TheaterGame>(
        'a role enters at its size, keeps it, and a scale step changes it',
        newGame, (game) async {
      await _emptyScene(game);
      final enter = Tracked(game.animate(const EnterStep(
          fox, StagePoint(0.5, 0.8),
          scale: 0.5, duration: _second)));
      game.update(0);
      final figure = game.figures[fox]!;
      expect(figure.sizeFactor, 0.5);
      // Fully hidden at its size: just beyond the left edge.
      expect(figure.position.x + figure.currentWidth / 2, lessThan(0));
      await advance(game, const Duration(milliseconds: 1050));
      expect(enter.done, isTrue);
      expect(figure.sizeFactor, 0.5);
      await game.animate(const ScaleStep(fox, 2, duration: Duration.zero));
      expect(figure.sizeFactor, 2);
    });

    test('a top view entering from below points up, then down as it leaves',
        () async {
      final game = await orientedGame(
          foxDrawn: const SpriteOrientation(SpriteView.top, 0));
      await _emptyScene(game);
      final enter = Tracked(game.animate(const EnterStep(
          fox, StagePoint(0.5, 0.5),
          from: StageDirection.down, duration: Duration(milliseconds: 500))));
      game.update(0);
      final figure = game.figures[fox]!;
      await advance(game, const Duration(milliseconds: 550));
      expect(enter.done, isTrue);
      expect(figure.headingRotationDeg, closeTo(90, 1e-6));
      final exit = Tracked(game.animate(const ExitStep(fox,
          toward: StageDirection.down, duration: Duration(milliseconds: 500))));
      await advance(game, const Duration(milliseconds: 300));
      expect(figure.headingRotationDeg, closeTo(-90, 1e-6));
      await advance(game, const Duration(milliseconds: 250));
      expect(exit.done, isTrue);
    });
  });

  group('a wide top view stays hidden while it turns upright', () {
    // A car drawn from above, heading right, twice as wide as tall: moving up or down it turns
    // 90°, so its width stands upright.
    Future<TheaterGame> carGame() async {
      final bytes = await pngBytes(120, 60);
      return initializeGame(() => TheaterGame(
            cast: cast,
            scenes: const [],
            images: MapImages({
              const FigureRef('fig-fox'): bytes
            }, const {}, {
              const FigureRef('fig-fox'):
                  const SpriteOrientation(SpriteView.top, 0),
            }),
          ));
    }

    test('it exits up fully above the top edge', () async {
      final game = await carGame();
      await game.beginScene(
          0,
          Scene(id: 's', transition: const Cut(), onStage: const [
            Placement(role: fox, at: StagePoint(0.5, 0.5)),
          ]));
      game.update(0);
      final figure = game.figures[fox]!;
      final exit = Tracked(game.animate(const ExitStep(fox,
          toward: StageDirection.up, duration: Duration(milliseconds: 500))));
      await advance(game, const Duration(milliseconds: 499));
      expect(exit.done, isFalse);
      expect(figure.headingRotationDeg, closeTo(90, 1e-6));
      expect(figure.stageBounds.bottom, lessThanOrEqualTo(1));
    });

    test('it enters from below fully below the bottom edge', () async {
      final game = await carGame();
      await _emptyScene(game);
      // A slow entrance: it hardly moves while it turns (the first 250 ms).
      game.animate(const EnterStep(fox, StagePoint(0.5, 0.5),
          from: StageDirection.down, duration: Duration(seconds: 10)));
      game.update(0);
      final figure = game.figures[fox]!;
      for (var i = 0; i < 6; i++) {
        expect(figure.stageBounds.top,
            greaterThanOrEqualTo(StageGeometry.height - 1));
        await advance(game, const Duration(milliseconds: 50));
      }
    });
  });

  group('in the theater', () {
    const target = StagePoint(0.5, 0.85);
    ValidScript show() {
      final script = StoryScript(
        cast: const [
          CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
        ],
        scenes: [
          Scene(
            id: 'sky',
            transition: const Cut(),
            timeline: const [
              WaitStep(Duration(milliseconds: 300)),
              EnterStep(fox, target,
                  from: StageDirection.up, scale: 0.5, duration: _second),
              WaitStep(Duration(milliseconds: 300)),
              ExitStep(fox, toward: StageDirection.down, duration: _second),
              WaitStep(Duration(milliseconds: 500)),
            ],
          ),
        ],
      );
      return switch (validateScript(script)) {
        ValidScript() && final valid => valid,
        InvalidScript(:final issues) => throw StateError('$issues'),
      };
    }

    setUp(() => SharedPreferences.setMockInitialValues({}));

    for (final MapEntry(key: name, value: size) in screens.entries) {
      testWidgets(
          'on a $name a role enters from above at half size and leaves '
          'downward', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform, (_) async => null);
        addTearDown(() => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null));
        await tester.pumpWidget(ProviderScope(
            overrides: stageSoundOverrides(),
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: TheaterScreen(
                script: show(),
                language: 'en-US',
                images: const NoImages(),
                voice: FakeVoice(CallLog()),
              ),
            )));
        await tester.pump();
        final game = tester
            .widgetList(find.byWidgetPredicate(
                (w) => w.runtimeType.toString().startsWith('GameWidget')))
            .map((w) => (w as dynamic).game)
            .single as TheaterGame;

        const frame = Duration(milliseconds: 16);
        var elapsed = Duration.zero;
        Future<void> step() async {
          await tester.pump(frame);
          elapsed += frame;
          if (elapsed > const Duration(seconds: 10)) fail('timed out');
        }

        while (game.figures[fox] == null) {
          await step();
        }
        final figure = game.figures[fox]!;
        final foot = StageGeometry.position(target);
        // It appears at the top edge, above its point, at half size.
        expect(figure.sizeFactor, 0.5);
        expect(figure.position.x, closeTo(foot.x, 1e-6));
        expect(figure.position.y, lessThan(foot.y * 0.25));
        while (figure.position.distanceTo(foot) > 1e-6) {
          await step();
        }
        expect(figure.sizeFactor, 0.5);
        // Then it walks down and out below the bottom edge.
        var lowest = figure.stageBounds.top;
        while (figure.isMounted) {
          lowest = figure.stageBounds.top;
          await step();
        }
        expect(lowest, greaterThan(StageGeometry.height * 0.9));
        expect(game.figures, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
