// SPDX-License-Identifier: AGPL-3.0-or-later

// How the stage turns figures by the way they are drawn (ADR-0012).

import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/figure_component.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'theater_game_test.dart'
    show MapImages, Tracked, advance, cast, fox, hedgehog, pngBytes;

const foxFigure = FigureRef('fig-fox');
const hedgehogFigure = FigureRef('fig-hedgehog');
const rock = FigureRef('rock');
const boat = FigureRef('boat');

/// A game whose fox is drawn as [foxDrawn] and hedgehog as [hedgehogDrawn] (both with sprites),
/// plus two scenery sprites (a rock drawn looking left, a boat drawn from above pointing up).
Future<TheaterGame> orientedGame(
    {SpriteOrientation foxDrawn = SpriteOrientation.sideRight,
    SpriteOrientation hedgehogDrawn = SpriteOrientation.sideRight,
    List<Scene> scenes = const []}) async {
  final bytes = await pngBytes(60, 120);
  return initializeGame(() => TheaterGame(
        cast: cast,
        scenes: scenes,
        images: MapImages({
          foxFigure: bytes,
          hedgehogFigure: bytes,
          rock: bytes,
          boat: bytes,
        }, const {}, {
          foxFigure: foxDrawn,
          hedgehogFigure: hedgehogDrawn,
          rock: SpriteOrientation.sideLeft,
          boat: const SpriteOrientation(SpriteView.top, 90),
        }),
      ));
}

Future<FigureComponent> place(TheaterGame game, RoleId role,
    {Facing facing = Facing.right, double x = 0.5}) async {
  await game.beginScene(
      0,
      Scene(id: 's', transition: const Cut(), onStage: [
        Placement(role: role, at: StagePoint(x, 0.8), facing: facing),
      ]));
  game.update(0);
  return game.figures[role]!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'a side figure drawn looking left is mirrored to look right and walks '
      'the right way', () async {
    final game = await orientedGame(foxDrawn: SpriteOrientation.sideLeft);
    final figure = await place(game, fox);
    expect(figure.orientation, SpriteOrientation.sideLeft);
    expect(figure.mirror, -1);

    final right = Tracked(game.animate(const MoveStep(fox, StagePoint(0.8, 0.8),
        duration: Duration(milliseconds: 400))));
    game.update(0);
    expect((figure.facing, figure.mirror), (Facing.right, -1));
    await advance(game, const Duration(milliseconds: 450));
    expect(right.done, isTrue);

    game.animate(const MoveStep(fox, StagePoint(0.2, 0.8),
        duration: Duration(milliseconds: 400)));
    game.update(0);
    expect((figure.facing, figure.mirror), (Facing.left, 1));
    expect(figure.headingRotationDeg, 0);
  });

  test(
      'a top figure points along a diagonal move and keeps its heading '
      'through a wiggle and a spin', () async {
    final game = await orientedGame(
        foxDrawn: const SpriteOrientation(SpriteView.top, 90));
    final figure = await place(game, fox, x: 0.3);
    // Wanted right: the boat drawn pointing up turns to point right.
    expect(figure.headingRotationDeg, closeTo(-90, 1e-9));
    expect(figure.mirror, 1);

    // Up and to the right by the same stage distance: 45°.
    final start = figure.position.clone();
    final move = Tracked(game.animate(MoveStep(
        fox, StagePoint((start.x + 200) / 1600, (start.y - 200) / 900),
        duration: const Duration(seconds: 2))));
    game.update(0);
    await advance(game, const Duration(milliseconds: 100));
    // Mid-turn: between the old and the new heading, turning the shortest way.
    expect(figure.headingRotationDeg, inExclusiveRange(-90, -45));
    expect(figure.lift, 0); // no walk bob from above
    await advance(game, const Duration(milliseconds: 200));
    expect(figure.headingRotationDeg, closeTo(-45, 1e-6));
    var highest = 0.0;
    for (var i = 0; i < 10; i++) {
      await advance(game, const Duration(milliseconds: 100));
      highest = math.max(highest, figure.lift);
    }
    expect(highest, 0);
    await advance(game, const Duration(milliseconds: 800));
    expect(move.done, isTrue);
    expect(figure.headingRotationDeg, closeTo(-45, 1e-6));

    final wiggle = Tracked(game.animate(const WiggleStep(fox)));
    await advance(game, const Duration(milliseconds: 200));
    expect(figure.turnAngle, isNot(0));
    expect(figure.headingRotationDeg, closeTo(-45, 1e-6));
    await advance(game, const Duration(milliseconds: 900));
    expect(wiggle.done, isTrue);

    final spin = Tracked(game.animate(const SpinStep(fox)));
    await advance(game, const Duration(milliseconds: 1100));
    expect(spin.done, isTrue);
    expect(figure.turnAngle, 0);
    expect(figure.headingRotationDeg, closeTo(-45, 1e-6));

    // A flip mirrors the figure and keeps the heading layer.
    final flip = Tracked(game.animate(const FlipStep(fox)));
    await advance(game, const Duration(milliseconds: 400));
    expect(flip.done, isTrue);
    expect(figure.mirror, -1);
    expect(figure.headingRotationDeg, closeTo(-45, 1e-6));
  });

  test('a flipped top figure points along its next move and looks that way',
      () async {
    final game = await orientedGame(
        foxDrawn: const SpriteOrientation(SpriteView.top, 0));
    final figure = await place(game, fox, facing: Facing.left, x: 0.7);
    expect(figure.headingRotationDeg, closeTo(180, 1e-9));
    final flip = Tracked(game.animate(const FlipStep(fox)));
    await advance(game, const Duration(milliseconds: 400));
    expect(flip.done, isTrue);
    expect((figure.facing, figure.mirror), (Facing.right, -1));

    // Moving right: the mirror is dropped and the heading points right.
    final move = Tracked(game.animate(const MoveStep(fox, StagePoint(0.9, 0.8),
        duration: Duration(milliseconds: 400))));
    game.update(0);
    expect(figure.mirror, 1);
    await advance(game, const Duration(milliseconds: 450));
    expect(move.done, isTrue);
    expect(figure.headingRotationDeg, closeTo(0, 1e-6));
    expect(figure.facing, Facing.right);

    // Moving left: the look follows; a flip now starts from it.
    game.animate(const MoveStep(fox, StagePoint(0.2, 0.8),
        duration: Duration(milliseconds: 400)));
    await advance(game, const Duration(milliseconds: 450));
    expect(figure.facing, Facing.left);
    expect(figure.headingRotationDeg, closeTo(180, 1e-6));
  });

  test('a front figure never turns: not on entering, walking or a pan',
      () async {
    final game =
        await orientedGame(foxDrawn: const SpriteOrientation(SpriteView.front));
    await game.beginScene(0, Scene(id: 's', transition: const Cut()));
    final enter = Tracked(game.animate(const EnterStep(
        fox, StagePoint(0.5, 0.8),
        from: StageDirection.right, duration: Duration(milliseconds: 500))));
    game.update(0);
    final figure = game.figures[fox]!;
    expect((figure.facing, figure.mirror), (Facing.right, 1));
    await advance(game, const Duration(milliseconds: 550));
    expect(enter.done, isTrue);

    game.animate(const MoveStep(fox, StagePoint(0.1, 0.8),
        duration: Duration(milliseconds: 500)));
    await advance(game, const Duration(milliseconds: 200));
    expect((figure.facing, figure.mirror), (Facing.right, 1));
    expect(figure.headingRotationDeg, 0);
    // Front figures still bob.
    expect(figure.lift, greaterThan(0));
  });

  test('a pan carries a figure over with the display rule', () async {
    final game = await orientedGame(
        foxDrawn: SpriteOrientation.sideLeft,
        hedgehogDrawn: const SpriteOrientation(SpriteView.top, 0));
    await game.beginScene(
        0,
        Scene(id: 'a', transition: const Cut(), onStage: const [
          Placement(role: fox, at: StagePoint(0.3, 0.8), facing: Facing.left),
          Placement(role: hedgehog, at: StagePoint(0.7, 0.8)),
        ]));
    game.update(0);
    final foxFig = game.figures[fox]!;
    final hedgehogFig = game.figures[hedgehog]!;
    expect(foxFig.mirror, 1); // drawn left, wanted left: as drawn
    expect(hedgehogFig.headingRotationDeg, 0);

    game.beginScene(
        1,
        Scene(
            id: 'b',
            transition: const Pan(duration: Duration(seconds: 1)),
            onStage: const [
              Placement(role: fox, at: StagePoint(0.4, 0.8)),
              Placement(
                  role: hedgehog,
                  at: StagePoint(0.6, 0.8),
                  facing: Facing.left),
            ]));
    // Switched at the start.
    expect(foxFig.mirror, -1);
    expect(hedgehogFig.headingRotationDeg, closeTo(180, 1e-9));
    expect(hedgehogFig.mirror, 1);
  });

  test('backdrop items follow the display rule', () async {
    final game = await orientedGame();
    await game.beginScene(
        0,
        Scene(
            id: 's',
            transition: const Cut(),
            backdrop: CanvasBackdrop(items: const [
              BackdropItem(figure: rock, at: StagePoint(0.2, 0.8)),
              BackdropItem(
                  figure: boat, at: StagePoint(0.7, 0.9), facing: Facing.left),
              BackdropItem(
                  figure: FigureRef('missing'),
                  at: StagePoint(0.5, 0.9),
                  facing: Facing.left),
            ])));
    game.update(0);
    final [rockItem, boatItem, missing] = game.views.single.items;
    // Drawn looking left, wanted right: mirrored, standing on its foot point.
    expect(rockItem.scale.x, -1);
    expect(rockItem.anchor, Anchor.bottomCenter);
    // Drawn pointing up, wanted left: turned 90° counter-clockwise about its centre.
    expect(boatItem.scale.x, 1);
    expect(boatItem.angle, closeTo(-math.pi / 2, 1e-9));
    expect(boatItem.anchor, Anchor.center);
    expect(boatItem.position.y, closeTo(0.9 * 900 - boatItem.size.y / 2, 1e-9));
    // A placeholder looks right: mirrored for left.
    expect(missing.scale.x, -1);
  });

  test('the image port delivers the orientation once per figure', () async {
    final game = await orientedGame(
        hedgehogDrawn: const SpriteOrientation(SpriteView.none));
    final figure = await place(game, hedgehog, facing: Facing.left);
    expect(figure.orientation, const SpriteOrientation(SpriteView.none));
    expect(figure.mirror, -1);
    expect(figure.descendants().whereType<SpriteComponent>(), hasLength(1));
  });
}
