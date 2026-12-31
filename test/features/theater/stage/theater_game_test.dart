// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/figure_component.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/placeholder_sprite.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

/// Images from maps; unknown figures and drawings are missing (null). A figure is drawn as
/// [orientations] says (default: from the side, looking right).
class MapImages implements TheaterImages {
  MapImages(
      [this.figures = const {},
      this.drawings = const {},
      this.orientations = const {}]);

  final Map<FigureRef, Uint8List> figures;
  final Map<DrawingRef, Uint8List> drawings;
  final Map<FigureRef, SpriteOrientation> orientations;

  @override
  Future<FigureImage?> figure(FigureRef figure) async =>
      switch (figures[figure]) {
        final bytes? => FigureImage(bytes,
            orientation: orientations[figure] ?? SpriteOrientation.sideRight),
        null => null,
      };

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => drawings[drawing];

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

const fox = RoleId('fox');
const hedgehog = RoleId('hedgehog');

final cast = [
  const CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
  const CastMember(
      id: hedgehog, name: 'Hedgehog', figure: FigureRef('fig-hedgehog')),
];

TheaterGame newGame([TheaterImages? images]) =>
    TheaterGame(cast: cast, scenes: const [], images: images ?? MapImages());

/// Advances the game clock by [duration] in 60 fps frames, letting completions run between them.
Future<void> advance(TheaterGame game, Duration duration) async {
  var left = duration.inMicroseconds / Duration.microsecondsPerSecond;
  while (left > 1e-9) {
    final dt = math.min(1 / 60, left);
    game.update(dt);
    left -= dt;
    await Future<void>.delayed(Duration.zero);
  }
  await Future<void>.delayed(Duration.zero);
}

/// Tracks whether [future] has completed.
class Tracked {
  Tracked(Future<void> future) {
    future.then((_) => done = true);
  }

  var done = false;
}

Vector2 at(double x, double y) => StageGeometry.position(StagePoint(x, y));

/// Starts a scene with the fox standing at (0.5, 0.8), facing right.
Future<FigureComponent> foxOnStage(TheaterGame game,
    {Facing facing = Facing.right}) async {
  await game.beginScene(
    0,
    Scene(id: 's', transition: const Cut(), onStage: [
      Placement(role: fox, at: const StagePoint(0.5, 0.8), facing: facing),
    ]),
  );
  game.update(0);
  return game.figures[fox]!;
}

Future<Uint8List> pngBytes(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..color = const ui.Color(0xFF00AA00));
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('scenes', () {
    testWithGame<TheaterGame>(
        'beginScene places the scene roles and clears the previous ones',
        newGame, (game) async {
      await game.beginScene(
        0,
        Scene(id: 'a', transition: const Cut(), onStage: const [
          Placement(role: fox, at: StagePoint(0.25, 0.9)),
          Placement(
              role: hedgehog, at: StagePoint(0.75, 0.8), facing: Facing.left),
        ]),
      );
      game.update(0);
      expect(game.figures.keys, unorderedEquals([fox, hedgehog]));
      expect(game.figures[fox]!.position, closeToVector(at(0.25, 0.9)));
      expect(game.figures[fox]!.facing, Facing.right);
      expect(game.figures[hedgehog]!.facing, Facing.left);
      expect(game.figures[hedgehog]!.mirror, -1);

      final oldFox = game.figures[fox]!;
      await game.beginScene(
        1,
        Scene(id: 'b', transition: const Cut(), onStage: const [
          Placement(role: hedgehog, at: StagePoint(0.5, 0.8)),
        ]),
      );
      game.update(0);
      expect(game.figures.keys, [hedgehog]);
      expect(oldFox.isMounted, isFalse);
      expect(
          game.world.descendants().whereType<FigureComponent>(), hasLength(1));
    });

    testWithGame<TheaterGame>('a figure is 35 % of the stage height', newGame,
        (game) async {
      final figure = await foxOnStage(game);
      expect(figure.artSize.y, StageGeometry.height * 0.35);
      expect(figure.sizeFactor, 1);
    });

    testWithGame<TheaterGame>(
        'scroll completes after the travel duration', newGame, (game) async {
      final scroll = Tracked(game.scroll(Travel(
          tile: CanvasBackdrop(),
          screens: 1,
          duration: const Duration(seconds: 2))));
      await advance(game, const Duration(milliseconds: 1900));
      expect(scroll.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(scroll.done, isTrue);
    });
  });

  group('moves', () {
    testWithGame<TheaterGame>(
        'enter from the left starts outside the stage and ends at its point',
        newGame, (game) async {
      await game.beginScene(0, Scene(id: 's', transition: const Cut()));
      final enter = Tracked(game.animate(const EnterStep(
          fox, StagePoint(0.4, 0.85),
          from: StageDirection.left)));
      game.update(0);
      final figure = game.figures[fox]!;
      expect(figure.position.x + figure.currentWidth / 2, lessThan(0));
      expect(figure.facing, Facing.right);

      await advance(game, const Duration(milliseconds: 1400));
      expect(enter.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(enter.done, isTrue);
      expect(figure.position, closeToVector(at(0.4, 0.85)));
      expect(figure.lift, 0);
    });

    testWithGame<TheaterGame>(
        'enter from the right starts right of the stage', newGame,
        (game) async {
      await game.beginScene(0, Scene(id: 's', transition: const Cut()));
      game.animate(const EnterStep(fox, StagePoint(0.6, 0.85),
          from: StageDirection.right));
      game.update(0);
      final figure = game.figures[fox]!;
      expect(figure.position.x - figure.currentWidth / 2,
          greaterThan(StageGeometry.width));
      expect(figure.facing, Facing.left);
    });

    testWithGame<TheaterGame>('walking bobs the figure up and down', newGame,
        (game) async {
      final figure = await foxOnStage(game);
      game.animate(const MoveStep(fox, StagePoint(0.9, 0.8)));
      await advance(game, const Duration(milliseconds: 200));
      expect(figure.lift, greaterThan(0));
    });

    testWithGame<TheaterGame>('exit walks off and removes the figure', newGame,
        (game) async {
      final figure = await foxOnStage(game);
      final exit = Tracked(game.animate(const ExitStep(fox,
          toward: StageDirection.left, duration: Duration(seconds: 1))));
      await advance(game, const Duration(milliseconds: 900));
      expect(exit.done, isFalse);
      expect(figure.facing, Facing.left);
      await advance(game, const Duration(milliseconds: 150));
      expect(exit.done, isTrue);
      game.update(0);
      expect(game.figures, isEmpty);
      expect(figure.isMounted, isFalse);
    });

    testWithGame<TheaterGame>(
        'move ends at its point and faces the way', newGame, (game) async {
      final figure = await foxOnStage(game);
      final move = Tracked(game.animate(const MoveStep(
          fox, StagePoint(0.2, 0.7),
          duration: Duration(milliseconds: 800))));
      game.update(0);
      expect(figure.facing, Facing.left);
      await advance(game, const Duration(milliseconds: 700));
      expect(move.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(move.done, isTrue);
      expect(figure.position, closeToVector(at(0.2, 0.7)));
    });
  });

  group('gestures', () {
    testWithGame<TheaterGame>(
        'flip toggles the facing through mirror 0', newGame, (game) async {
      final figure = await foxOnStage(game);
      final flip = Tracked(game.animate(const FlipStep(fox)));
      await advance(game, const Duration(milliseconds: 150));
      expect(figure.mirror.abs(), lessThan(0.2));
      await advance(game, const Duration(milliseconds: 200));
      expect(flip.done, isTrue);
      expect(figure.facing, Facing.left);
      expect(figure.mirror, -1);

      final back = Tracked(game.animate(const FlipStep(fox)));
      await advance(game, const Duration(milliseconds: 350));
      expect(back.done, isTrue);
      expect(figure.facing, Facing.right);
      expect(figure.mirror, 1);
    });

    testWithGame<TheaterGame>('scale ends at factor × base and stays', newGame,
        (game) async {
      final figure = await foxOnStage(game);
      final scale = Tracked(game.animate(const ScaleStep(fox, 1.5)));
      await advance(game, const Duration(milliseconds: 400));
      expect(scale.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(scale.done, isTrue);
      expect(figure.sizeFactor, 1.5);
      expect(figure.scale.x, 1.5);
      await game.animate(
          const MoveStep(fox, StagePoint(0.3, 0.8), duration: Duration.zero));
      expect(figure.sizeFactor, 1.5);
    });

    testWithGame<TheaterGame>(
        'a size step past the limit stops at 0.10..1.00 of the stage height '
        '(plan figure-balancing)',
        newGame, (game) async {
      final figure = await foxOnStage(game);
      double share() =>
          figure.sizeFactor * StageGeometry.figureHeight / StageGeometry.height;
      await game.animate(const ScaleStep(fox, 3, duration: Duration.zero));
      expect(share(), closeTo(1.0, 1e-6));
      await game.animate(const ScaleStep(fox, 0.1, duration: Duration.zero));
      expect(share(), closeTo(0.10, 1e-6));
      await game.animate(const ScaleStep(fox, 2, duration: Duration.zero));
      expect(figure.sizeFactor, 2, reason: 'inside the limits as written');
    });

    testWithGame<TheaterGame>('spin turns and ends upright', newGame,
        (game) async {
      final figure = await foxOnStage(game);
      final spin = Tracked(game.animate(const SpinStep(fox, turns: 2)));
      await advance(game, const Duration(milliseconds: 300));
      expect(figure.turnAngle, isNot(0));
      await advance(game, const Duration(milliseconds: 600));
      expect(spin.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(spin.done, isTrue);
      expect(figure.turnAngle, 0);
    });

    testWithGame<TheaterGame>(
        'wiggle swings at most 8° and ends upright', newGame, (game) async {
      final figure = await foxOnStage(game);
      final wiggle = Tracked(game.animate(const WiggleStep(fox)));
      var largest = 0.0;
      for (var i = 0; i < 9; i++) {
        await advance(game, const Duration(milliseconds: 100));
        largest = math.max(largest, figure.turnAngle.abs());
      }
      expect(largest, greaterThan(0));
      expect(largest, lessThanOrEqualTo(8 * math.pi / 180 + 1e-9));
      expect(wiggle.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(wiggle.done, isTrue);
      expect(figure.turnAngle, 0);
    });

    testWithGame<TheaterGame>(
        'bounce jumps and lands on the foot line', newGame, (game) async {
      final figure = await foxOnStage(game);
      final bounce = Tracked(game.animate(
          const BounceStep(fox, times: 2, duration: Duration(seconds: 1))));
      await advance(game, const Duration(milliseconds: 250));
      expect(figure.lift, closeTo(StageGeometry.bounceHeight, 1));
      await advance(game, const Duration(milliseconds: 650));
      expect(bounce.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(bounce.done, isTrue);
      expect(figure.lift, 0);
      expect(figure.position, closeToVector(at(0.5, 0.8)));
    });
  });

  testWithGame<TheaterGame>(
      'a scaled figure still jumps 10 % of the stage height', newGame,
      (game) async {
    final figure = await foxOnStage(game);
    await game.animate(const ScaleStep(fox, 2, duration: Duration.zero));
    game.animate(
        const BounceStep(fox, times: 1, duration: Duration(seconds: 1)));
    await advance(game, const Duration(milliseconds: 500));
    expect(figure.lift, closeTo(StageGeometry.bounceHeight, 1));
  });

  group('clock', () {
    testWithGame<TheaterGame>('wait completes after its duration', newGame,
        (game) async {
      final wait = Tracked(game.wait(const Duration(milliseconds: 1200)));
      await advance(game, const Duration(milliseconds: 1100));
      expect(wait.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(wait.done, isTrue);
    });

    testWithGame<TheaterGame>(
        'a capped frame plays at most its cap (device tests: slow motion, not a jump)',
        newGame, (game) async {
      Future<void> frame(double seconds) async {
        game.update(seconds);
        await Future<void>.delayed(Duration.zero);
      }

      final start = game.played;
      game.maxFrameStep = 0.25;
      final wait = Tracked(game.wait(const Duration(milliseconds: 600)));
      var frames = 0;
      while (!wait.done && frames < 10) {
        await frame(3);
        frames++;
      }
      expect(game.played - start, closeTo(frames * 0.25, 1e-9));
      // 0.6 s at 0.25 a frame (one more while the wait joins the stage), not one 3 s frame.
      expect(frames, inInclusiveRange(3, 4));
      // Unset, a frame plays the time it took.
      game.maxFrameStep = null;
      final later = Tracked(game.wait(const Duration(seconds: 2)));
      await frame(3);
      await frame(3);
      expect(game.played - start, closeTo(frames * 0.25 + 6, 1e-9));
      expect(later.done, isTrue);
    });

    testWithGame<TheaterGame>(
        'nothing completes without the game clock', newGame, (game) async {
      final figure = await foxOnStage(game);
      final wait = Tracked(game.wait(const Duration(milliseconds: 10)));
      final move = Tracked(game.animate(const MoveStep(
          fox, StagePoint(0.6, 0.8),
          duration: Duration(milliseconds: 10))));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(wait.done, isFalse);
      expect(move.done, isFalse);
      expect(figure.position, closeToVector(at(0.5, 0.8)));
    });

    testWithGame<TheaterGame>(
        'a figure removed mid-motion ends its motion', newGame, (game) async {
      await foxOnStage(game);
      final move =
          Tracked(game.animate(const MoveStep(fox, StagePoint(0.9, 0.8))));
      await game.beginScene(1, Scene(id: 'next', transition: const Cut()));
      game.update(0);
      await Future<void>.delayed(Duration.zero);
      expect(move.done, isTrue);
    });
  });

  group('captions', () {
    testWithGame<TheaterGame>(
        'showCaption and clearCaption drive the overlay', newGame,
        (game) async {
      const line = Caption(speakerName: 'Fox', text: 'Hello!');
      game.showCaption(line);
      expect(game.caption.value, line);
      game.clearCaption();
      expect(game.caption.value, isNull);
    });
  });

  group('images', () {
    testWithGame<TheaterGame>('a missing image gives a placeholder', newGame,
        (game) async {
      final figure = await foxOnStage(game);
      final placeholder =
          figure.descendants().whereType<PlaceholderSprite>().single;
      expect(placeholder.label, 'Fox');
      expect(placeholder.figure, const FigureRef('fig-fox'));
      expect(figure.artSize.x,
          StageGeometry.figureHeight * placeholderAspectRatio);
    });

    testWithGame<TheaterGame>(
        'an image that does not decode gives a placeholder',
        () => newGame(MapImages({
              const FigureRef('fig-fox'): Uint8List.fromList([1, 2, 3])
            })), (game) async {
      final figure = await foxOnStage(game);
      expect(figure.descendants().whereType<PlaceholderSprite>(), hasLength(1));
    });

    test('a sprite image is drawn at base height with its aspect', () async {
      final bytes = await pngBytes(60, 120);
      final game = await initializeGame(
          () => newGame(MapImages({const FigureRef('fig-fox'): bytes})));
      final figure = await foxOnStage(game);
      expect(figure.descendants().whereType<SpriteComponent>(), hasLength(1));
      expect(figure.descendants().whereType<PlaceholderSprite>(), isEmpty);
      expect(figure.artSize.x, closeTo(StageGeometry.figureHeight / 2, 1e-9));
    });

    test('placeholder colors are stable per figure', () {
      expect(placeholderColor(const FigureRef('fig-fox')),
          placeholderColor(const FigureRef('fig-fox')));
      expect(placeholderColor(const FigureRef('fig-fox')),
          isNot(placeholderColor(const FigureRef('fig-hedgehog'))));
    });
  });
}
