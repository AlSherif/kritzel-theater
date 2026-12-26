// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/figure_component.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import '../stage/theater_game_test.dart'
    show MapImages, Tracked, advance, cast, fox, hedgehog, pngBytes;

const _tall = DrawingRef('tall');
const _wide = DrawingRef('wide');
const _stage = ui.Rect.fromLTWH(0, 0, 1600, 900);
final _woods = CanvasBackdrop(fill: const SolidFill(0xFF2E5E2E));

Scene _scene(String id,
        {Backdrop? backdrop,
        SceneTransition transition = const Cut(),
        List<Placement> onStage = const [],
        Travel? travel}) =>
    Scene(
      id: id,
      transition: transition,
      backdrop: backdrop,
      onStage: onStage,
      travel: travel,
      timeline: const [WaitStep(Duration(milliseconds: 100))],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Uint8List tallBytes, wideBytes;
  setUpAll(() async {
    tallBytes = await pngBytes(900, 1800);
    wideBytes = await pngBytes(3200, 900);
  });

  TheaterGame game([List<Scene> scenes = const []]) => TheaterGame(
        cast: cast,
        scenes: scenes,
        images: MapImages({}, {_tall: tallBytes, _wide: wideBytes}),
      );

  group('the mask', () {
    test('paints nothing without an opening or for one covering the stage', () {
      final mask = StageOpeningMask();
      expect(mask.masks, isFalse);
      mask.openings = const [_stage];
      expect(mask.masks, isFalse);
      mask.openings = const [ui.Rect.fromLTWH(-10, -10, 1700, 1000)];
      expect(mask.masks, isFalse);
    });

    test('paints beside a picture narrower than the stage', () {
      final mask = StageOpeningMask()
        ..openings = const [ui.Rect.fromLTWH(575, 0, 450, 900)];
      expect(mask.masks, isTrue);
    });

    test('an opening wholly beside the stage counts as none', () {
      // The views always fill the stage between them; one scrolled out has no say.
      final mask = StageOpeningMask()
        ..openings = const [ui.Rect.fromLTWH(1700, 0, 450, 900)];
      expect(mask.masks, isFalse);
    });

    test('overlapping openings are joined', () {
      final mask = StageOpeningMask()
        ..openings = const [
          ui.Rect.fromLTWH(400, 0, 600, 900),
          ui.Rect.fromLTWH(700, 0, 600, 900),
        ];
      expect(mask.masks, isTrue);
    });
  });

  group('where a role rests', () {
    const tall = (left: 575.0, top: 0.0, right: 1025.0, bottom: 900.0);
    const wide = (left: 0.0, top: 225.0, right: 1600.0, bottom: 675.0);
    // The margin: 4 % of the tall picture's width.
    const m = 0.04 * 450;

    test('a point beside a tall picture moves to its edge less the margin', () {
      final left = restInOpening(const StagePoint(0.1, 0.8), tall);
      expect(left.x * 1600, closeTo(575 + m, 1e-9));
      expect(left.y, 0.8);
      final right = restInOpening(const StagePoint(0.95, 0.7), tall);
      expect(right.x * 1600, closeTo(1025 - m, 1e-9));
    });

    test('a point inside, an off-stage point and the whole stage stay', () {
      const inside = StagePoint(0.5, 0.8);
      expect(identical(restInOpening(inside, tall), inside), isTrue);
      const offLeft = StagePoint(-0.2, 0.8);
      expect(restInOpening(offLeft, tall).x, -0.2);
      const offRight = StagePoint(1.3, 0.8);
      expect(restInOpening(offRight, tall).x, 1.3);
      for (final p in const [
        StagePoint(0, 0),
        StagePoint(0.01, 0.99),
        StagePoint(1, 1),
      ]) {
        expect(identical(restInOpening(p, wholeStage), p), isTrue);
      }
    });

    test('a wide picture keeps x and moves y into the picture', () {
      final low = restInOpening(const StagePoint(0.02, 0.95), wide);
      expect(low.x, 0.02, reason: 'the picture is as wide as the stage');
      expect(low.y * 900, closeTo(675, 1e-9));
      final high = restInOpening(const StagePoint(0.5, 0.1), wide);
      expect(high.y * 900, closeTo(225, 1e-9));
    });

    test('keeps the point\'s unknown keys', () {
      final extras = JsonExtras({'wobble': true});
      final moved = restInOpening(StagePoint(0.1, 0.8, extras: extras), tall);
      expect(identical(moved.extras, extras), isTrue);
    });
  });

  group('on the stage', () {
    Future<TheaterGame> showing(Backdrop backdrop) async {
      final scene = _scene('s', backdrop: backdrop);
      final stage = await initializeGame(() => game([scene]));
      await stage.beginScene(0, scene);
      stage.update(0);
      return stage;
    }

    test('a tall picture: the opening is the picture, black beside it',
        () async {
      final stage = await showing(const ImageBackdrop(_tall));
      expect(stage.openingMask.openings,
          const [ui.Rect.fromLTWH(575, 0, 450, 900)]);
      expect(stage.openingMask.masks, isTrue);
      expect(stage.openingMask.priority, greaterThan(100),
          reason: 'over the scene changes');
    });

    test('a wide picture: black above and below it', () async {
      final stage = await showing(const ImageBackdrop(_wide));
      expect(stage.openingMask.openings,
          const [ui.Rect.fromLTWH(0, 225, 1600, 450)]);
      expect(stage.openingMask.masks, isTrue);
    });

    test('a canvas backdrop opens the whole stage: nothing painted', () async {
      final stage = await showing(_woods);
      expect(stage.openingMask.openings, const [_stage]);
      expect(stage.openingMask.masks, isFalse);
    });

    testWithGame<TheaterGame>('a pan moves the opening with the picture', game,
        (stage) async {
      await stage.beginScene(
          0, _scene('a', backdrop: const ImageBackdrop(_tall)));
      stage.update(0);
      final pan = Tracked(stage.beginScene(
          1,
          _scene('b',
              backdrop: _woods,
              transition: const Pan(
                  toward: StageDirection.right,
                  duration: Duration(seconds: 2)))));
      await advance(stage, const Duration(seconds: 1));
      final [picture, canvas] = stage.openingMask.openings;
      expect(picture.left, closeTo(575 - 800, 1));
      expect(picture.width, closeTo(450, 0.01));
      expect(canvas.left, closeTo(800, 1));
      expect(canvas.width, closeTo(1600, 0.01));
      await advance(stage, const Duration(milliseconds: 1100));
      expect(pan.done, isTrue);
      stage.update(0);
      expect(stage.openingMask.openings, const [_stage]);
    });

    testWithGame<TheaterGame>(
        'after a travel the opening is the scene picture again', game,
        (stage) async {
      final scene = _scene('t',
          backdrop: const ImageBackdrop(_tall),
          travel: Travel(
              tile: _woods, screens: 1, duration: const Duration(seconds: 1)));
      await stage.beginScene(0, scene);
      stage.update(0);
      expect(stage.openingMask.openings, const [_stage],
          reason: 'the travel opens on its tile');
      final scroll = Tracked(stage.scroll(scene.travel!));
      await advance(stage, const Duration(milliseconds: 500));
      expect(stage.openingMask.openings, hasLength(2));
      expect(stage.openingMask.openings.last.left, closeTo(575 + 800, 1));
      await advance(stage, const Duration(milliseconds: 600));
      expect(scroll.done, isTrue);
      stage.update(0);
      expect(stage.openingMask.openings,
          const [ui.Rect.fromLTWH(575, 0, 450, 900)]);
    });

    // The margin: 4 % of the tall picture's width (450 units).
    const leftEdge = 575 + 0.04 * 450, rightEdge = 1025 - 0.04 * 450;

    testWithGame<TheaterGame>(
        'a role placed beside the picture stands at its edge', game,
        (stage) async {
      await stage.beginScene(
          0,
          _scene('a', backdrop: const ImageBackdrop(_tall), onStage: const [
            Placement(role: fox, at: StagePoint(0.1, 0.8)),
          ]));
      stage.update(0);
      expect(stage.figures[fox]!.position.x, closeTo(leftEdge, 1e-6));
      expect(stage.figures[fox]!.position.y, closeTo(0.8 * 900, 1e-6));
    });

    testWithGame<TheaterGame>(
        'in a travel the travellers rest in the tile\'s picture, the arrivals in '
        'the scene\'s (review)',
        game, (stage) async {
      final scene = _scene('t',
          backdrop: _woods,
          travel: Travel(
              tile: const ImageBackdrop(_tall),
              screens: 1,
              travellers: const [fox],
              duration: const Duration(seconds: 1)),
          onStage: const [
            Placement(role: fox, at: StagePoint(0.1, 0.8)),
            Placement(role: hedgehog, at: StagePoint(0.1, 0.8)),
          ]);
      await stage.beginScene(0, scene);
      stage.update(0);
      expect(stage.figures[fox]!.position.x, closeTo(leftEdge, 1e-6),
          reason: 'the traveller stands in the tall tile');
      final scroll = Tracked(stage.scroll(scene.travel!));
      await advance(stage, const Duration(milliseconds: 1100));
      expect(scroll.done, isTrue);
      expect(stage.figures[hedgehog]!.position.x, closeTo(160, 1e-6),
          reason:
              'the arrival rides in with the canvas, which opens the stage');
      // After the travel a move rests against the scene's own backdrop.
      final move = Tracked(stage.animate(const MoveStep(
          fox, StagePoint(0.05, 0.7),
          duration: Duration(milliseconds: 300))));
      await advance(stage, const Duration(milliseconds: 400));
      expect(move.done, isTrue);
      expect(stage.figures[fox]!.position.x, closeTo(80, 1e-6));
    });

    testWithGame<TheaterGame>(
        'without a picture the same role stands where the script says', game,
        (stage) async {
      await stage.beginScene(
          0,
          _scene('a', backdrop: _woods, onStage: const [
            Placement(role: fox, at: StagePoint(0.1, 0.8)),
          ]));
      stage.update(0);
      expect(stage.figures[fox]!.position.x, closeTo(160, 1e-6));
    });

    testWithGame<TheaterGame>(
        'an entrance and a move beside the picture end at its edge; an exit '
        'still leaves the stage',
        game, (stage) async {
      await stage.beginScene(
          0, _scene('a', backdrop: const ImageBackdrop(_tall)));
      stage.update(0);
      final enter = Tracked(stage.animate(const EnterStep(
          fox, StagePoint(0.9, 0.8),
          from: StageDirection.right, duration: Duration(milliseconds: 500))));
      await advance(stage, const Duration(milliseconds: 600));
      expect(enter.done, isTrue);
      expect(stage.figures[fox]!.position.x, closeTo(rightEdge, 1e-6));

      final move = Tracked(stage.animate(const MoveStep(
          fox, StagePoint(0.05, 0.7),
          duration: Duration(milliseconds: 500))));
      await advance(stage, const Duration(milliseconds: 600));
      expect(move.done, isTrue);
      expect(stage.figures[fox]!.position.x, closeTo(leftEdge, 1e-6));
      expect(stage.figures[fox]!.position.y, closeTo(0.7 * 900, 1e-6));

      final figure = stage.figures[fox]!;
      final exit = Tracked(stage.animate(const ExitStep(fox,
          toward: StageDirection.left, duration: Duration(milliseconds: 500))));
      await advance(stage, const Duration(milliseconds: 600));
      expect(exit.done, isTrue);
      expect(figure.position.x, lessThan(575 - figure.currentWidth / 2),
          reason: 'wholly behind the black frame beside the picture');
      expect(stage.figures, isEmpty);
    });

    testWithGame<TheaterGame>(
        'an entrance and a peek start just beyond the picture\'s edge, so a '
        'peek is seen',
        game, (stage) async {
      await stage.beginScene(
          0, _scene('a', backdrop: const ImageBackdrop(_tall)));
      stage.update(0);
      unawaited(stage.animate(const EnterStep(fox, StagePoint(0.5, 0.8),
          from: StageDirection.left, duration: Duration(milliseconds: 900))));
      final entering = stage.figures[fox]!;
      expect(entering.position.x,
          closeTo(575 - entering.currentWidth / 2 - 8, 1e-6),
          reason: 'hidden just left of the picture, not left of the stage');
      await advance(stage, const Duration(milliseconds: 1000));

      final peek = Tracked(stage.animate(const EnterStep(
          hedgehog, StagePoint(0.5, 0.8),
          from: StageDirection.right,
          duration: Duration(milliseconds: 900),
          peek: true)));
      stage.update(0);
      final peeking = stage
          .descendants()
          .whereType<FigureComponent>()
          .where((f) => !stage.figures.values.contains(f))
          .single;
      final outside = peeking.position.x;
      expect(outside, closeTo(1025 + peeking.currentWidth / 2 + 8, 1e-6));
      await advance(stage, const Duration(milliseconds: 300));
      expect(peeking.position.x - peeking.currentWidth / 2, lessThan(1025),
          reason: 'the peek reaches into the picture');
      await advance(stage, const Duration(milliseconds: 700));
      expect(peek.done, isTrue);
    });
  });
}
