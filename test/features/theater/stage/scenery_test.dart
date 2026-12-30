// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/backdrop_component.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/placeholder_sprite.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/stage_image_loading.dart'
    show fittedSize;
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'theater_game_test.dart'
    show MapImages, Tracked, advance, at, cast, fox, hedgehog, pngBytes;

const owl = RoleId('owl');
const meadow = DrawingRef('meadow');
const tree = FigureRef('tree');
const width = StageGeometry.width;

final paper = Color(Fill.paper.argb);

final night = CanvasBackdrop(fill: const SolidFill(0xFF102030));
final dusk = CanvasBackdrop(
    fill: const GradientFill(topArgb: 0xFF111111, bottomArgb: 0xFF999999));
final woods = CanvasBackdrop(fill: const SolidFill(0xFF2E5E2E));

TheaterGame sceneryGame(
        [TheaterImages? images, List<Scene> scenes = const []]) =>
    TheaterGame(
      cast: [
        ...cast,
        const CastMember(id: owl, name: 'Owl', figure: FigureRef('fig-owl')),
      ],
      scenes: scenes,
      images: images ?? MapImages(),
    );

/// The only backdrop view (no pan or travel in progress).
BackdropComponent single(TheaterGame game) => game.views.single;

/// A view's left edge on the stage (stage units).
double left(BackdropComponent view) => view.absolutePosition.x;

Scene sceneWith(String id,
        {SceneTransition transition = const Cut(),
        Backdrop? backdrop,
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

  group('image backdrop', () {
    Future<TheaterGame> showDrawing(int w, int h) async {
      final scene = sceneWith('m', backdrop: const ImageBackdrop(meadow));
      final game = await initializeGame(
          () => sceneryGame(MapImages({}, {meadow: _bytes[(w, h)]!}), [scene]));
      await game.beginScene(0, scene);
      game.update(0);
      return game;
    }

    setUpAll(() async {
      for (final size in const [(3200, 900), (900, 1800), (3000, 1000)]) {
        _bytes[size] = await pngBytes(size.$1, size.$2);
      }
    });

    test('a wide drawing fills the width, centered vertically', () async {
      final view = single(await showDrawing(3200, 900));
      expect(view.drawingRect, const Rect.fromLTWH(0, 225, 1600, 450));
      expect(view.children.whereType<SpriteComponent>(), hasLength(1));
      expect(view.topColor, paper);
    });

    test('a tall drawing fills the height, centered horizontally', () async {
      final view = single(await showDrawing(900, 1800));
      expect(view.drawingRect, const Rect.fromLTWH(575, 0, 450, 900));
    });

    test('a large drawing is decoded at most 2048 pixels wide', () async {
      final view = single(await showDrawing(3000, 1000));
      final sprite = view.children.whereType<SpriteComponent>().single.sprite!;
      expect(sprite.srcSize.x, TheaterGame.maxDrawingSide);
      expect(view.drawingRect!.width, 1600);
      expect(view.drawingRect!.height, closeTo(1600 / 3, 1));
    });

    test('a drawing is decoded at its longer side\'s limit, never enlarged',
        () {
      // The size comes from `instantiateImageCodecWithSize`, which the web engine answers too.
      (int?, int?) sized(int w, int h) {
        final size = fittedSize(w, h, 2048);
        return (size.width, size.height);
      }

      expect(sized(3000, 1000), (2048, 683));
      expect(sized(1000, 4096), (500, 2048));
      expect(sized(2048, 1152), (2048, 1152));
      expect(sized(640, 360), (640, 360));
      expect(sized(1, 9000), (1, 2048));
    });

    testWithGame<TheaterGame>(
        'a missing drawing shows plain paper', sceneryGame, (game) async {
      await game.beginScene(
          0, sceneWith('m', backdrop: const ImageBackdrop(meadow)));
      game.update(0);
      final view = single(game);
      expect(view.drawingRect, isNull);
      expect(view.children, isEmpty);
      expect((view.topColor, view.bottomColor), (paper, paper));
    });
  });

  group('canvas backdrop', () {
    testWithGame<TheaterGame>('a solid fill and a gradient fill', sceneryGame,
        (game) async {
      await game.beginScene(0, sceneWith('a', backdrop: night));
      game.update(0);
      expect((single(game).topColor, single(game).bottomColor),
          (const Color(0xFF102030), const Color(0xFF102030)));

      await game.beginScene(1, sceneWith('b', backdrop: dusk));
      game.update(0);
      expect((single(game).topColor, single(game).bottomColor),
          (const Color(0xFF111111), const Color(0xFF999999)));
    });

    testWithGame<TheaterGame>('no backdrop is empty paper', sceneryGame,
        (game) async {
      await game.beginScene(0, sceneWith('a'));
      game.update(0);
      expect((single(game).topColor, single(game).bottomColor), (paper, paper));
      expect(single(game).items, isEmpty);
    });

    testWithGame<TheaterGame>(
        'items stand on their point at scale × base height, facing, in list order',
        sceneryGame, (game) async {
      await game.beginScene(
        0,
        sceneWith('a',
            backdrop: CanvasBackdrop(items: const [
              BackdropItem(figure: tree, at: StagePoint(0.2, 0.8), scale: 2),
              BackdropItem(
                  figure: FigureRef('rock'),
                  at: StagePoint(0.7, 0.9),
                  scale: 0.5,
                  facing: Facing.left),
            ])),
      );
      game.update(0);
      final view = single(game);
      final [back, front] = view.items;
      expect(back.position, closeToVector(at(0.2, 0.8)));
      expect(back.anchor, Anchor.bottomCenter);
      expect(back.size.y, StageGeometry.figureHeight * 2);
      expect(back.scale.x, 1);
      expect(front.position, closeToVector(at(0.7, 0.9)));
      expect(front.size.y, StageGeometry.figureHeight * 0.5);
      expect(front.scale.x, -1);
      // Painted back to front: the later item has the higher priority.
      expect(front.priority, greaterThan(back.priority));
      expect(view.children.toList(), [back, front]);
      // Without images, items are unlabelled placeholders.
      expect((back as PlaceholderSprite).figure, tree);
      expect(back.label, isNull);
    });

    test('an item with an image is drawn as its sprite with its aspect',
        () async {
      final scene = sceneWith('a',
          backdrop: CanvasBackdrop(items: const [
            BackdropItem(figure: tree, at: StagePoint(0.5, 0.9)),
          ]));
      final bytes = await pngBytes(50, 100);
      final game = await initializeGame(
          () => sceneryGame(MapImages({tree: bytes}), [scene]));
      await game.beginScene(0, scene);
      game.update(0);
      final item = single(game).items.single;
      expect(item, isA<SpriteComponent>());
      expect(item.size.x, closeTo(StageGeometry.figureHeight / 2, 1e-9));
    });
  });

  group('transitions', () {
    testWithGame<TheaterGame>('a cut shows the new scene at once', sceneryGame,
        (game) async {
      await game.beginScene(0, sceneWith('a', backdrop: night));
      final cut = Tracked(game.beginScene(
          1,
          sceneWith('b', backdrop: woods, onStage: const [
            Placement(role: fox, at: StagePoint(0.5, 0.8))
          ])));
      await Future<void>.delayed(Duration.zero);
      expect(cut.done, isTrue);
      game.update(0);
      expect(single(game).backdrop, woods);
      expect(game.figures.keys, [fox]);
      expect(game.activity, StageActivity.idle);
    });

    testWithGame<TheaterGame>(
        'a night fade between scenes covers at d/2 and opens at d', sceneryGame,
        (game) async {
      await game.beginScene(0, sceneWith('a', backdrop: night));
      expect(game.transitionCovered, 0, reason: 'no opening was asked for');
      final fade = Tracked(game.beginScene(
          1, sceneWith('b', transition: Change.between, backdrop: woods)));
      // 1.1 s: covering until 0.55 s, eased.
      await advance(game, const Duration(milliseconds: 275));
      expect(game.transitionCovered, closeTo(0.5, 0.06));
      expect(single(game).backdrop, night);
      expect(game.activity, StageActivity.change);

      await advance(game, const Duration(milliseconds: 280));
      expect(game.transitionCovered, closeTo(1, 0.02));
      // The scene switches behind the cover.
      await advance(game, const Duration(milliseconds: 20));
      expect(single(game).backdrop, woods);

      await advance(game, const Duration(milliseconds: 500));
      expect(fade.done, isFalse);
      await advance(game, const Duration(milliseconds: 60));
      expect(fade.done, isTrue);
      expect(game.transitionCovered, 0);
      expect(game.activity, StageActivity.idle);
    });

    testWithGame<TheaterGame>(
        'a cross-fade shows the next scene at once and covers nothing',
        sceneryGame, (game) async {
      await game.beginScene(0, sceneWith('a', backdrop: night));
      final cross = Tracked(game.beginScene(
          1,
          sceneWith('b',
              transition: const Change(
                  kind: ChangeKind.crossFade, pace: ChangePace.quick),
              backdrop: woods)));
      await advance(game, const Duration(milliseconds: 100));
      expect(single(game).backdrop, woods);
      expect(game.transitionCovered, 0);
      expect(game.activity, StageActivity.change);
      await advance(game, const Duration(milliseconds: 520));
      expect(cross.done, isTrue);
      expect(game.activity, StageActivity.idle);
    });

    testWithGame<TheaterGame>(
        'the first scene is shown at once: the opening covers its transition',
        sceneryGame, (game) async {
      final first = Tracked(game.beginScene(
          0, sceneWith('a', transition: Change.between, backdrop: night)));
      await advance(game, const Duration(milliseconds: 20));
      expect(first.done, isTrue);
      expect(single(game).backdrop, night);
    });

    testWithGame<TheaterGame>(
        'reduced motion plays every change as a quick fade', sceneryGame,
        (game) async {
      game.reduceMotion = true;
      await game.beginScene(0, sceneWith('a', backdrop: night));
      final slow = Tracked(game.beginScene(
          1,
          sceneWith('b',
              transition:
                  const Change(kind: ChangeKind.iris, pace: ChangePace.slow),
              backdrop: woods)));
      await advance(game, const Duration(milliseconds: 300));
      expect(game.transitionCovered, closeTo(1, 0.02));
      await advance(game, const Duration(milliseconds: 320));
      expect(slow.done, isTrue);
      expect(single(game).backdrop, woods);
    });

    testWithGame<TheaterGame>(
        'a pan slides the views and glides the shared role', sceneryGame,
        (game) async {
      await game.beginScene(
        0,
        sceneWith('a', backdrop: night, onStage: const [
          Placement(role: fox, at: StagePoint(0.3, 0.8)),
          Placement(role: hedgehog, at: StagePoint(0.7, 0.8)),
        ]),
      );
      game.update(0);
      final oldFox = game.figures[fox]!;
      final oldHedgehog = game.figures[hedgehog]!;
      final pan = Tracked(game.beginScene(
        1,
        sceneWith('b',
            transition: const Pan(
                toward: StageDirection.right, duration: Duration(seconds: 2)),
            backdrop: woods,
            onStage: const [
              Placement(
                  role: fox, at: StagePoint(0.6, 0.7), facing: Facing.left),
              Placement(role: owl, at: StagePoint(0.8, 0.5)),
            ]),
      ));
      // The facing switches at the start.
      expect(oldFox.facing, Facing.left);

      await advance(game, const Duration(seconds: 1));
      expect(game.activity, StageActivity.pan);
      final [oldView, newView] = game.views;
      expect(left(oldView), closeTo(-width / 2, 1));
      expect(left(newView), closeTo(width / 2, 1));
      expect(
          oldFox.position, closeToVector((at(0.3, 0.8) + at(0.6, 0.7)) / 2, 1));
      expect(oldHedgehog.position.x, closeTo(0.7 * width - width / 2, 1));
      expect(
          game.figures[owl]!.position.x, closeTo(0.8 * width + width / 2, 1));

      await advance(game, const Duration(milliseconds: 900));
      expect(pan.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(pan.done, isTrue);
      game.update(0);
      expect(single(game).backdrop, woods);
      expect(left(single(game)), 0);
      expect(identical(game.figures[fox], oldFox), isTrue);
      expect(oldFox.position, closeToVector(at(0.6, 0.7)));
      expect(oldHedgehog.isMounted, isFalse);
      expect(game.figures.keys, unorderedEquals([fox, owl]));
      expect(game.figures[owl]!.position, closeToVector(at(0.8, 0.5)));
    });

    testWithGame<TheaterGame>(
        'a pan toward the left moves the other way', sceneryGame, (game) async {
      await game.beginScene(0, sceneWith('a', backdrop: night));
      game.beginScene(
          1,
          sceneWith('b',
              transition: const Pan(
                  toward: StageDirection.left, duration: Duration(seconds: 2)),
              backdrop: woods));
      await advance(game, const Duration(seconds: 1));
      final [oldView, newView] = game.views;
      expect(left(oldView), closeTo(width / 2, 1));
      expect(left(newView), closeTo(-width / 2, 1));
    });

    testWithGame<TheaterGame>(
        'a carried role returns to its base size', sceneryGame, (game) async {
      await game.beginScene(
          0,
          sceneWith('a',
              onStage: const [Placement(role: fox, at: StagePoint(0.3, 0.8))]));
      await game.animate(const ScaleStep(fox, 2, duration: Duration.zero));
      final done = Tracked(game.beginScene(
          1,
          sceneWith('b',
              transition: const Pan(duration: Duration(seconds: 1)),
              onStage: const [
                Placement(role: fox, at: StagePoint(0.6, 0.8))
              ])));
      await advance(game, const Duration(milliseconds: 1050));
      expect(done.done, isTrue);
      expect(game.figures[fox]!.sizeFactor, 1);
    });

    testWithGame<TheaterGame>(
        'a pan into a travel scene shows the tile', sceneryGame, (game) async {
      await game.beginScene(0, sceneWith('a', backdrop: night));
      final pan = Tracked(game.beginScene(
          1,
          sceneWith('b',
              transition: const Pan(duration: Duration(seconds: 1)),
              backdrop: woods,
              travel: Travel(tile: dusk, screens: 2))));
      await advance(game, const Duration(milliseconds: 500));
      expect(game.views.last.backdrop, dusk);
      await advance(game, const Duration(milliseconds: 550));
      expect(pan.done, isTrue);
      game.update(0);
      expect(single(game).backdrop, dusk);
    });
  });

  group('travel', () {
    Future<Scene> travelScene(TheaterGame game, StageDirection toward) async {
      final scene = sceneWith('t',
          backdrop: woods,
          onStage: const [Placement(role: fox, at: StagePoint(0.4, 0.8))],
          travel: Travel(
              tile: dusk,
              screens: 2,
              toward: toward,
              travellers: const [fox],
              duration: const Duration(seconds: 2)));
      await game.beginScene(0, scene);
      game.update(0);
      return scene;
    }

    testWithGame<TheaterGame>(
        'scrolls n tiles and stops with the backdrop exactly in view',
        sceneryGame, (game) async {
      final scene = await travelScene(game, StageDirection.right);
      expect(single(game).backdrop, dusk);
      final scroll = Tracked(game.scroll(scene.travel!));
      game.update(0);
      // The views in sight plus the next one.
      expect([for (final v in game.views) v.backdrop], [dusk, dusk]);
      expect([for (final v in game.views) left(v)], [0, width]);

      // Constant speed; the scenery moves left so the roles appear to move right.
      await advance(game, const Duration(milliseconds: 750));
      expect(game.activity, StageActivity.travel);
      expect([for (final v in game.views) v.backdrop], [dusk, dusk, woods]);
      expect([
        for (final v in game.views) left(v)
      ], [
        for (final x in [-0.75 * width, 0.25 * width, 1.25 * width])
          closeTo(x, 1)
      ]);
      expect(game.figures[fox]!.position, closeToVector(at(0.4, 0.8)));

      await advance(game, const Duration(milliseconds: 1150));
      expect(scroll.done, isFalse);
      await advance(game, const Duration(milliseconds: 150));
      expect(scroll.done, isTrue);
      game.update(0);
      expect(single(game).backdrop, woods);
      expect(left(single(game)), 0);
      expect(game.figures[fox]!.position, closeToVector(at(0.4, 0.8)));
      expect(game.activity, StageActivity.idle);
    });

    testWithGame<TheaterGame>(
        'toward the left the scenery moves right', sceneryGame, (game) async {
      final scene = await travelScene(game, StageDirection.left);
      game.scroll(scene.travel!);
      game.update(0);
      expect([for (final v in game.views) left(v)], [0, -width]);
      await advance(game, const Duration(milliseconds: 750));
      expect(left(game.views.last), closeTo(-1.25 * width, 1));
    });
  });

  testWithGame<TheaterGame>(
      'pauseWhen pauses the engine at the moment', sceneryGame, (game) async {
    await game.beginScene(0, sceneWith('a'));
    final paused = Tracked(game.pauseWhen(() =>
        game.activity == StageActivity.change && game.activityProgress >= 0.5));
    game.beginScene(1, sceneWith('b', transition: Change.between));
    await advance(game, const Duration(milliseconds: 450));
    expect(paused.done, isFalse);
    await advance(game, const Duration(milliseconds: 150));
    expect(paused.done, isTrue);
    expect(game.paused, isTrue);
    game.resumeEngine();
  });

  for (final step in [0.5, 3.0]) {
    testWithGame<TheaterGame>(
        'pauseWhen on a progress can\'t be stepped over: frames $step s apart '
        '(CI\'s emulators) still pause inside the opening',
        sceneryGame, (game) async {
      await game.beginScene(0, sceneWith('a'));
      final paused = Tracked(game.pauseWhen(() =>
          game.activity == StageActivity.opening &&
          game.activityProgress >= 0.35));
      var done = false;
      unawaited(game
          .open(const Change(kind: ChangeKind.fade, pace: ChangePace.normal))
          .then((_) => done = true));
      for (var i = 0; i < 20 && !paused.done; i++) {
        game.update(step);
        await Future<void>.delayed(Duration.zero);
      }
      expect(paused.done, isTrue);
      expect(game.paused, isTrue);
      if (step < 1) {
        expect(game.activity, StageActivity.opening);
        expect(game.activityProgress, greaterThanOrEqualTo(0.35));
      }
      // (A frame longer than the whole opening pauses on its last frame: the stage shows the
      // opening's end, and the activity is idle again.)
      game.resumeEngine();
      for (var i = 0; i < 20 && !done; i++) {
        game.update(step);
        await Future<void>.delayed(Duration.zero);
      }
      expect(done, isTrue);
      expect(game.activity, StageActivity.idle);
    });
  }

  testWithGame<TheaterGame>(
      'a replaced pauseWhen fails, the new one pauses', sceneryGame,
      (game) async {
    Object? error;
    game.pauseWhen(() => false).catchError((Object e) => error = e);
    final paused = Tracked(game.pauseWhen(() => true));
    await Future<void>.delayed(Duration.zero);
    expect(error, isA<StateError>());
    await game.beginScene(0, sceneWith('a'));
    await Future<void>.delayed(Duration.zero);
    expect(paused.done, isTrue);
    game.resumeEngine();
  });

  test('images decoded after the stage was removed are released', () async {
    final scene = sceneWith('m', backdrop: const ImageBackdrop(meadow));
    final bytes = await pngBytes(40, 20);
    final game = sceneryGame(MapImages({}, {meadow: bytes}), [scene]);
    // Not loaded: removing it marks it removed before the decode would finish.
    game.onRemove();
    await game.onLoad();
    await game.beginScene(0, scene);
    game.update(0);
    expect(game.views.single.drawingRect, isNull);
  });
}

final Map<(int, int), Uint8List> _bytes = {};
