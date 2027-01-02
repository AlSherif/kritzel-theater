// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_particles.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'scenery_test.dart'
    show dusk, left, night, owl, sceneWith, single, woods;
import 'theater_game_test.dart'
    show MapImages, Tracked, advance, at, cast, fox, hedgehog, pngBytes;

const height = StageGeometry.height;
const frog = FigureRef('fig-frog');
const meadow = DrawingRef('meadow');

/// [MapImages] with drawing colours; counts the palette lookups.
class PaletteImages extends MapImages {
  PaletteImages(super.figures, this.palettes);

  final Map<DrawingRef, List<int>> palettes;
  final List<DrawingRef> asked = [];

  @override
  Future<List<int>?> palette(DrawingRef drawing) async {
    asked.add(drawing);
    return palettes[drawing];
  }
}

TheaterGame _game(
        {TheaterImages? images,
        List<Scene> scenes = const [],
        StoryMood mood = StoryMood.cheerful}) =>
    TheaterGame(
      cast: [
        ...cast,
        const CastMember(id: owl, name: 'Owl', figure: FigureRef('fig-owl')),
      ],
      scenes: scenes,
      images: images ?? MapImages(),
      mood: mood,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List green;

  setUpAll(() async => green = await pngBytes(100, 200));

  group('placement scale', () {
    testWithGame<TheaterGame>(
        'a placed figure starts at its scale; once it exits it enters again '
        'at its entering scale (format v3)',
        _game, (game) async {
      await game.beginScene(
          0,
          sceneWith('a', onStage: const [
            Placement(role: fox, at: StagePoint(0.3, 0.8), scale: 2.5),
            Placement(role: hedgehog, at: StagePoint(0.6, 0.8), scale: 0.3),
          ]));
      game.update(0);
      // Sizes inside the stage's limits (0.10..1.00 of its height, plan figure-balancing;
      // past them in theater_game_test.dart).
      expect(game.figures[fox]!.sizeFactor, 2.5);
      expect(game.figures[hedgehog]!.sizeFactor, closeTo(0.3, 1e-6));
      await game.animate(const ScaleStep(fox, 2.8, duration: Duration.zero));
      await game.animate(const ExitStep(fox, duration: Duration.zero));
      await game.animate(const EnterStep(fox, StagePoint(0.5, 0.8),
          scale: 2.8, duration: Duration.zero));
      expect(game.figures[fox]!.sizeFactor, closeTo(2.8, 1e-6));
      await game.animate(const ExitStep(fox, duration: Duration.zero));
      await game.animate(
          const EnterStep(fox, StagePoint(0.5, 0.8), duration: Duration.zero));
      expect(game.figures[fox]!.sizeFactor, 1);
    });

    testWithGame<TheaterGame>(
        'a pan glides a carried role to its new placement scale', _game,
        (game) async {
      await game.beginScene(
          0,
          sceneWith('a',
              onStage: const [Placement(role: fox, at: StagePoint(0.3, 0.8))]));
      final done = Tracked(game.beginScene(
          1,
          sceneWith('b',
              transition: const Pan(duration: Duration(seconds: 1)),
              onStage: const [
                Placement(role: fox, at: StagePoint(0.6, 0.8), scale: 2),
                Placement(role: owl, at: StagePoint(0.8, 0.8), scale: 0.5),
              ])));
      await advance(game, const Duration(milliseconds: 500));
      expect(game.figures[fox]!.sizeFactor, closeTo(1.5, 0.01));
      expect(game.figures[owl]!.sizeFactor, 0.5);
      await advance(game, const Duration(milliseconds: 550));
      expect(done.done, isTrue);
      expect(game.figures[fox]!.sizeFactor, 2);
    });
  });

  group('ways up and down', () {
    testWithGame<TheaterGame>(
        'a pan down slides the new view up from below', _game, (game) async {
      await game.beginScene(
          0,
          sceneWith('a', backdrop: night, onStage: const [
            Placement(role: hedgehog, at: StagePoint(0.7, 0.8)),
          ]));
      game.update(0);
      final hedgehogFigure = game.figures[hedgehog]!;
      final pan = Tracked(game.beginScene(
          1,
          sceneWith('b',
              transition: const Pan(
                  toward: StageDirection.down, duration: Duration(seconds: 2)),
              backdrop: woods,
              onStage: const [
                Placement(role: owl, at: StagePoint(0.5, 0.5))
              ])));
      await advance(game, const Duration(seconds: 1));
      final [oldView, newView] = game.views;
      expect(oldView.absolutePosition.y, closeTo(-height / 2, 1));
      expect(newView.absolutePosition.y, closeTo(height / 2, 1));
      expect(left(newView), 0);
      expect(hedgehogFigure.position.y, closeTo(0.8 * height - height / 2, 1));
      expect(
          game.figures[owl]!.position.y, closeTo(0.5 * height + height / 2, 1));
      await advance(game, const Duration(milliseconds: 1050));
      expect(pan.done, isTrue);
      game.update(0);
      expect(single(game).absolutePosition.y, 0);
      expect(game.figures[owl]!.position, closeToVector(at(0.5, 0.5)));
    });

    testWithGame<TheaterGame>(
        'a pan up slides the new view down from above', _game, (game) async {
      await game.beginScene(0, sceneWith('a', backdrop: night));
      game.beginScene(
          1,
          sceneWith('b',
              transition: const Pan(
                  toward: StageDirection.up, duration: Duration(seconds: 2)),
              backdrop: woods));
      await advance(game, const Duration(seconds: 1));
      final [oldView, newView] = game.views;
      expect(oldView.absolutePosition.y, closeTo(height / 2, 1));
      expect(newView.absolutePosition.y, closeTo(-height / 2, 1));
    });
  });

  group('journeys', () {
    final journey = sceneWith('j',
        backdrop: woods,
        onStage: const [
          Placement(role: fox, at: StagePoint(0.5, 0.8), facing: Facing.left),
          Placement(role: owl, at: StagePoint(0.8, 0.6)),
        ],
        travel: Travel(
          tile: dusk,
          screens: 2,
          toward: StageDirection.up,
          travellers: const [fox],
          duration: const Duration(seconds: 2),
        ));

    testWithGame<TheaterGame>(
        'the travellers stay and walk in place; the others arrive with the '
        'backdrop',
        _game, (game) async {
      await game.beginScene(0, journey);
      game.update(0);
      expect(game.figures.keys, [fox]);
      final foxFigure = game.figures[fox]!;
      final scroll = Tracked(game.scroll(journey.travel!));
      game.update(0);
      // The strip goes up: the next tile waits above the stage.
      expect([for (final v in game.views) v.absolutePosition.y], [0, -height]);
      await advance(game, const Duration(milliseconds: 500));
      expect(foxFigure.position, closeToVector(at(0.5, 0.8)));
      expect(foxFigure.lift, greaterThan(0));
      expect(game.figures.keys, [fox]);
      expect(game.views.first.absolutePosition.y, closeTo(height / 2, 1));

      await advance(game, const Duration(milliseconds: 1550));
      expect(scroll.done, isTrue);
      game.update(0);
      expect(single(game).backdrop, woods);
      expect(single(game).absolutePosition.y, 0);
      expect(game.figures.keys, unorderedEquals([fox, owl]));
      expect(game.figures[owl]!.position, closeToVector(at(0.8, 0.6)));
      expect(foxFigure.position, closeToVector(at(0.5, 0.8)));
      expect(foxFigure.lift, 0);
    });

    testWithGame<TheaterGame>(
        'a sideways traveller looks where the travel goes', _game,
        (game) async {
      final scene = sceneWith('j',
          onStage: const [
            Placement(role: fox, at: StagePoint(0.5, 0.8), facing: Facing.left)
          ],
          travel: Travel(tile: dusk, screens: 1, travellers: const [fox]));
      await game.beginScene(0, scene);
      game.scroll(scene.travel!);
      expect(game.figures[fox]!.facing, Facing.right);
    });
  });

  group('look as drawn', () {
    testWithGame<TheaterGame>(
        'a figure as drawn is not turned until it walks',
        () => _game(
                images: MapImages({
              const FigureRef('fig-fox'): Uint8List(0)
            }, const {}, const {
              FigureRef('fig-fox'): SpriteOrientation.sideLeft
            })), (game) async {
      await game.beginScene(
          0,
          sceneWith('a', onStage: const [
            Placement(
                role: fox, at: StagePoint(0.5, 0.8), facing: Facing.asDrawn),
          ]));
      game.update(0);
      final figure = game.figures[fox]!;
      expect(figure.facing, Facing.asDrawn);
      expect(figure.mirror, 1);
      expect(figure.look, Facing.right); // a placeholder looks right
      await game.animate(
          const MoveStep(fox, StagePoint(0.2, 0.8), duration: Duration.zero));
      expect(figure.facing, Facing.left);
    });
  });

  group('transformations', () {
    for (final look in TransformLook.values) {
      final scene = Scene(id: 'a', transition: const Cut(), onStage: const [
        Placement(role: fox, at: StagePoint(0.5, 0.8))
      ], timeline: [
        TransformStep(fox, frog,
            look: look, duration: const Duration(seconds: 1)),
      ]);
      testWithGame<TheaterGame>(
          'the role changes its figure (${look.name}) and keeps it in the '
          'scene',
          () => _game(images: MapImages({frog: green}), scenes: [scene]),
          (game) async {
        await game.beginScene(0, scene);
        game.update(0);
        final before = game.figures[fox]!;
        final done = Tracked(game.animate(scene.timeline.single));
        await advance(game, const Duration(milliseconds: 1050));
        expect(done.done, isTrue);
        final after = game.figures[fox]!;
        expect(identical(before, after), isFalse);
        expect(before.isMounted, isFalse);
        expect(after.position, closeToVector(at(0.5, 0.8)));
        expect(after.artSize.x, closeTo(StageGeometry.figureHeight / 2, 1));
        await game.animate(const ExitStep(fox, duration: Duration.zero));
        await game.animate(const EnterStep(fox, StagePoint(0.3, 0.8),
            duration: Duration.zero));
        expect(game.figures[fox]!.artSize.x,
            closeTo(StageGeometry.figureHeight / 2, 1));
      });
    }

    final scene = sceneWith('a', onStage: const [
      Placement(role: fox, at: StagePoint(0.5, 0.8), figure: frog),
    ]);
    testWithGame<TheaterGame>(
        'a placement may give a role another figure for its scene',
        () => _game(images: MapImages({frog: green}), scenes: [scene]),
        (game) async {
      await game.beginScene(0, scene);
      game.update(0);
      expect(game.figures[fox]!.artSize.x,
          closeTo(StageGeometry.figureHeight / 2, 1));
    });
  });

  group('figures carried on', () {
    final first = Scene(id: 'a', transition: const Cut(), onStage: const [
      Placement(role: fox, at: StagePoint(0.5, 0.8))
    ], timeline: const [
      FigureEffectStep(fox, EffectIds.figureFallOver,
          duration: Duration(milliseconds: 900)),
      TransformStep(fox, frog,
          look: TransformLook.none, duration: Duration(milliseconds: 100)),
    ]);
    final second = Scene(
        id: 'b',
        transition: const Pan(duration: Duration(seconds: 1)),
        onStage: const [Placement(role: fox, at: StagePoint(0.3, 0.8))],
        timeline: const [WaitStep(Duration(seconds: 1))]);

    testWithGame<TheaterGame>(
        'a transformed figure keeps the kept pose; a pan brings back the '
        'cast figure and ends the pose',
        () => _game(images: MapImages({frog: green}), scenes: [first, second]),
        (game) async {
      await game.beginScene(0, first);
      game.update(0);
      final fall = Tracked(game.animate(first.timeline[0]));
      await advance(game, const Duration(milliseconds: 950));
      expect(fall.done, isTrue);
      final change = Tracked(game.animate(first.timeline[1]));
      await advance(game, const Duration(milliseconds: 150));
      expect(change.done, isTrue);
      final frogFigure = game.figures[fox]!;
      expect(frogFigure.artSize.x, closeTo(StageGeometry.figureHeight / 2, 1));
      expect(frogFigure.keptEffect?.kind, EffectKind.fallOver);
      expect(frogFigure.effectAtRest, isFalse);

      final pan = Tracked(game.beginScene(1, second));
      await advance(game, const Duration(milliseconds: 1050));
      expect(pan.done, isTrue);
      final carried = game.figures[fox]!;
      // The cast figure (a placeholder here) glided across instead of the frog, at rest.
      expect(identical(carried, frogFigure), isFalse);
      expect(frogFigure.isMounted, isFalse);
      expect(
          carried.artSize.x, isNot(closeTo(StageGeometry.figureHeight / 2, 1)));
      expect(carried.position, closeToVector(at(0.3, 0.8)));
      expect(carried.effectAtRest, isTrue);
    });
  });

  group('a pan ends a kept pose', () {
    final first = Scene(id: 'a', transition: const Cut(), onStage: const [
      Placement(role: fox, at: StagePoint(0.5, 0.8))
    ], timeline: const [
      FigureEffectStep(fox, EffectIds.figureTilt,
          duration: Duration(milliseconds: 600)),
    ]);
    final second = Scene(
        id: 'b',
        transition: const Pan(duration: Duration(seconds: 1)),
        onStage: const [Placement(role: fox, at: StagePoint(0.3, 0.8))],
        timeline: const [WaitStep(Duration(seconds: 1))]);
    testWithGame<TheaterGame>('the same figure glides on and stands up',
        () => _game(scenes: [first, second]), (game) async {
      await game.beginScene(0, first);
      game.update(0);
      final figure = game.figures[fox]!;
      final tilt = Tracked(game.animate(first.timeline.single));
      await advance(game, const Duration(milliseconds: 650));
      expect(tilt.done, isTrue);
      expect(figure.effectAtRest, isFalse);
      final pan = Tracked(game.beginScene(1, second));
      await advance(game, const Duration(milliseconds: 1050));
      expect(pan.done, isTrue);
      expect(identical(game.figures[fox], figure), isTrue);
      expect(figure.effectAtRest, isTrue);
    });
  });

  group('figure effects', () {
    testWithGame<TheaterGame>(
        'a bow returns to rest; a fall keeps its pose until rest', _game,
        (game) async {
      await game.beginScene(
          0,
          sceneWith('a',
              onStage: const [Placement(role: fox, at: StagePoint(0.5, 0.8))]));
      game.update(0);
      final figure = game.figures[fox]!;
      final bow = Tracked(game.animate(FigureEffectStep(
          fox, EffectIds.figureBow,
          duration: Duration(seconds: 1))));
      await advance(game, const Duration(milliseconds: 500));
      expect(figure.effectAtRest, isFalse);
      await advance(game, const Duration(milliseconds: 550));
      expect(bow.done, isTrue);
      expect(figure.effectAtRest, isTrue);

      final fall = Tracked(game.animate(FigureEffectStep(
          fox, EffectIds.figureFallOver,
          direction: StageSide.left, duration: Duration(milliseconds: 900))));
      await advance(game, const Duration(milliseconds: 950));
      expect(fall.done, isTrue);
      expect(figure.effectAtRest, isFalse);
      final rest = Tracked(game.animate(FigureEffectStep(
          fox, EffectIds.figureRest,
          duration: Duration(milliseconds: 400))));
      await advance(game, const Duration(milliseconds: 450));
      expect(rest.done, isTrue);
      expect(figure.effectAtRest, isTrue);
    });
  });

  group('stage effects', () {
    final meadowScene = sceneWith('m', backdrop: const ImageBackdrop(meadow));
    late PaletteImages images;
    setUp(() => images = PaletteImages(const {}, {
          meadow: [0xFF1E3A8A, 0xFFFFD23F]
        }));

    testWithGame<TheaterGame>(
        'a lasting effect plays until its end; a scene change ends it',
        () => _game(images: images, scenes: [meadowScene]), (game) async {
      // The scene drawings' colours are fetched once, on load.
      expect(images.asked, [meadow]);
      await game.beginScene(0, meadowScene);
      final night = Tracked(game.effect(StageEffectStep(EffectIds.dayToNight)));
      await advance(game, const Duration(milliseconds: 1050));
      expect(night.done, isTrue);
      expect(game.effects.playing, {EffectKind.night});
      final rain = Tracked(
          game.effect(StageEffectStep(EffectIds.weatherRain, strength: 1)));
      await advance(game, const Duration(milliseconds: 1050));
      expect(rain.done, isTrue);
      expect(game.effects.playing, {EffectKind.night, EffectKind.rain});
      expect(game.effects.particles, greaterThan(0));
      await game.effect(const StageEffectEnd(effect: EffectIds.weatherRain));
      expect(game.effects.playing, {EffectKind.night});
      await game.beginScene(1, sceneWith('next'));
      expect(game.effects.playing, isEmpty);
    });

    testWithGame<TheaterGame>(
        'a sparkle bursts around its figure and ends by itself', _game,
        (game) async {
      await game.beginScene(
          0,
          sceneWith('a',
              onStage: const [Placement(role: fox, at: StagePoint(0.2, 0.8))]));
      game.update(0);
      final sparkle = Tracked(game.effect(StageEffectStep(
          EffectIds.magicSparkle,
          target: fox,
          duration: Duration(milliseconds: 1500))));
      await advance(game, const Duration(milliseconds: 100));
      final burst =
          game.effects.front.children.whereType<LitParticles>().single;
      expect(burst.area.center.dx, closeTo(0.2 * StageGeometry.width, 2));
      await advance(game, const Duration(milliseconds: 1450));
      expect(sparkle.done, isTrue);
      expect(game.effects.playing, isEmpty);
    });
  });
}
