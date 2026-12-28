// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/backdrop_component.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/scene_drawings.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'scenery_test.dart'
    show dusk, left, sceneWith, sceneryGame, single, woods;
import 'theater_game_test.dart' show Tracked, advance, cast, pngBytes;

/// Images that count every request; known refs give a small PNG, `slow` never completes.
class CountingImages implements TheaterImages {
  CountingImages(this.png);

  final Uint8List png;
  final Map<String, int> requests = {};

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    final bytes = await _get('figure:${figure.id}');
    return bytes == null ? null : FigureImage(bytes);
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) =>
      _get('drawing:${drawing.id}');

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

  Future<Uint8List?> _get(String key) {
    requests[key] = (requests[key] ?? 0) + 1;
    if (key.endsWith(':slow')) return Completer<Uint8List?>().future;
    // Cast sprites stay placeholders.
    if (key.startsWith('figure:fig-')) return Future.value();
    return Future.value(png);
  }
}

const width = StageGeometry.width;

Scene drawingScene(String id) =>
    sceneWith(id, backdrop: ImageBackdrop(DrawingRef(id)));

/// A scene on a canvas with the item figure [figure] (not a cast figure).
Scene itemScene(String id, String figure) => sceneWith(id,
    backdrop: CanvasBackdrop(items: [
      BackdropItem(figure: FigureRef(figure), at: const StagePoint(0.5, 0.9)),
    ]));

/// Gives the engine real time to finish pending decodes.
Future<void> decodes() =>
    Future<void>.delayed(const Duration(milliseconds: 100));

/// The image drawn by the single view of an image backdrop.
ui.Image drawnImage(TheaterGame game) =>
    single(game).children.whereType<SpriteComponent>().single.sprite!.image;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;

  setUpAll(() async => png = await pngBytes(40, 20));

  Future<(TheaterGame, CountingImages)> show(List<Scene> scenes) async {
    final images = CountingImages(png);
    final game = await initializeGame(() => sceneryGame(images, scenes));
    return (game, images);
  }

  test('holds at most two scenes of drawings and disposes released ones',
      () async {
    final scenes = [
      drawingScene('d0'),
      itemScene('i1', 'tree'),
      drawingScene('d2'),
    ];
    final (game, images) = await show(scenes);
    final d0 = drawingImage(const DrawingRef('d0'));
    final tree = figureImage(const FigureRef('tree'));
    final d2 = drawingImage(const DrawingRef('d2'));
    // Before the show: scene 1 decoded, scene 2 decoding.
    expect(game.heldSceneryImages, {d0, tree});
    expect(images.requests.keys, isNot(contains('drawing:d2')));

    await game.beginScene(0, scenes[0]);
    game.update(0);
    final first = drawnImage(game);
    await decodes();

    await game.beginScene(1, scenes[1]);
    game.update(0);
    expect(game.heldSceneryImages, {tree, d2});
    expect(first.debugDisposed, isTrue);
    await decodes();

    await game.beginScene(2, scenes[2]);
    game.update(0);
    // After the last scene the first is decoded again, for a replay.
    expect(game.heldSceneryImages, {d2, d0});
    expect(images.requests['figure:tree'], 1);
    expect(images.requests['drawing:d2'], 1);
  });

  test('the next scene is decoded while the current one plays', () async {
    final scenes = [drawingScene('d0'), drawingScene('d1')];
    final (game, images) = await show(scenes);
    await game.beginScene(0, scenes[0]);
    await decodes();
    expect(images.requests['drawing:d1'], 1);

    final begin = Tracked(game.beginScene(1, scenes[1]));
    await Future<void>.delayed(Duration.zero);
    // A cut into a prefetched scene doesn't wait.
    expect(begin.done, isTrue);
    game.update(0);
    expect(single(game).drawingRect, isNotNull);
    expect(images.requests['drawing:d1'], 1);
  });

  test('a drawing that never arrives gives paper after 1.5 s; the show goes on',
      () async {
    final scenes = [sceneWith('a', backdrop: woods), drawingScene('slow')];
    final (game, _) = await show(scenes);
    await game.beginScene(0, scenes[0]);

    final begin = Tracked(game.beginScene(1, scenes[1]));
    await advance(game, const Duration(milliseconds: 1400));
    expect(begin.done, isFalse);
    expect(game.sceneIndex, 0);
    await advance(game, const Duration(milliseconds: 150));
    expect(begin.done, isTrue);
    game.update(0);
    expect(game.sceneIndex, 1);
    expect(single(game).drawingRect, isNull);
    final wait = Tracked(game.wait(const Duration(milliseconds: 100)));
    await advance(game, const Duration(milliseconds: 150));
    expect(wait.done, isTrue);
  });

  test('a replay decodes the first scene again', () async {
    final scenes = [drawingScene('d0'), drawingScene('d1'), drawingScene('d2')];
    final (game, images) = await show(scenes);
    for (final (index, scene) in scenes.indexed) {
      await game.beginScene(index, scene);
      await decodes();
    }
    expect(images.requests['drawing:d0'], 2);

    final replay = Tracked(game.beginScene(0, scenes[0]));
    await Future<void>.delayed(Duration.zero);
    expect(replay.done, isTrue);
    game.update(0);
    expect(single(game).drawingRect, isNotNull);
    expect(game.heldSceneryImages, {
      drawingImage(const DrawingRef('d0')),
      drawingImage(const DrawingRef('d1')),
    });
  });

  test('cast sprites are not scenery images', () async {
    final scenes = [itemScene('a', 'fig-fox')];
    final (game, _) = await show(scenes);
    expect(cast.first.figure, const FigureRef('fig-fox'));
    expect(game.heldSceneryImages, isEmpty);
  });

  testWithGame<TheaterGame>(
      'a travel mounts only the views in sight plus the next', sceneryGame,
      (game) async {
    final scene = sceneWith('t',
        backdrop: woods,
        travel: Travel(
            tile: dusk, screens: 4, duration: const Duration(seconds: 4)));
    await game.beginScene(0, scene);
    final scroll = Tracked(game.scroll(scene.travel!));
    game.update(0);
    expect([for (final v in game.views) left(v)], [0, width]);

    await advance(game, const Duration(milliseconds: 1500));
    game.update(0);
    expect([
      for (final v in game.views) left(v)
    ], [
      for (final x in [-width / 2, width / 2, 1.5 * width]) closeTo(x, 1)
    ]);
    expect([for (final v in game.views) v.backdrop], [dusk, dusk, dusk]);
    expect(
        game.world.descendants().whereType<BackdropComponent>(), hasLength(3));

    await advance(game, const Duration(milliseconds: 2000));
    game.update(0);
    expect([for (final v in game.views) v.backdrop], [dusk, woods]);
    expect(
        game.world.descendants().whereType<BackdropComponent>(), hasLength(2));

    await advance(game, const Duration(milliseconds: 600));
    expect(scroll.done, isTrue);
    game.update(0);
    expect(single(game).backdrop, woods);
    expect(left(single(game)), 0);
  });
}
