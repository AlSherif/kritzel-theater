// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import '../stage/scene_looks_test.dart' show catalog;
import '../stage/theater_game_test.dart' show advance, pngBytes;
import 'stage_lights_test.dart' show LightImages;

/// The rig's light on the figures (plan lit-figures-and-shadows, T3): the key's side and
/// strength on each figure, none for a sky body, none at night, the lift from blue hour on on
/// the art's paint, and the light map baked once per level and released with the figure.

const fox = RoleId('fox');
const sun = RoleId('sun');

final _cast = [
  const CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
  const CastMember(id: sun, name: 'Sun', figure: FigureRef('fig-sun')),
];

// The drawn sun is the key's place (plan light-sources-and-shapes): where it stands decides
// the side the figures are lit from.
Scene _scene(String time,
        {LookId? weather, StagePoint sunAt = const StagePoint(0.8, 0.3)}) =>
    Scene(
      id: time,
      transition: const Cut(),
      look: SceneLook(time: LookId(time), weather: weather ?? LookIds.clear),
      onStage: [
        const Placement(role: fox, at: StagePoint(0.4, 0.85)),
        Placement(role: sun, at: sunAt),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async => png = await pngBytes(60, 120));

  Future<TheaterGame> play(Scene scene) async {
    final game = await initializeGame(() => TheaterGame(
          cast: _cast,
          scenes: [scene],
          images: LightImages(png, words: {'fig-sun': LightWords('sun')}),
        )..useLooks(catalog, limits: AudienceLimits.asWritten));
    await game.beginScene(0, scene);
    await advance(game, const Duration(milliseconds: 1500));
    return game;
  }

  void render(TheaterGame game) {
    final recorder = ui.PictureRecorder();
    game.render(ui.Canvas(recorder));
    recorder.endRecording().dispose();
  }

  test('a sunset lights the figure from the right; the sun itself is unlit',
      () async {
    final game =
        await play(_scene('sunset', sunAt: const StagePoint(0.9, 0.6)));
    final figure = game.figures[fox]!;
    expect(figure.light.key?.side, 'right');
    expect(figure.light.key!.strength, closeTo(1, 1e-9));
    expect(game.figures[sun]!.light.key, isNull, reason: 'a sky body');
    expect(figure.light.nightLift, 1, reason: 'not dark enough yet');
  });

  test('cloudy weather and a night without a moon light no figure', () async {
    final cloudy =
        await play(_scene('morning', weather: const LookId('cloudy')));
    expect(cloudy.figures[fox]!.light.key, isNull);
    final night = await play(_scene('night'));
    expect(night.figures[fox]!.light.key, isNull);
  });

  test('from blue hour on the figure is drawn 8 % brighter (its art paint)',
      () async {
    final game = await play(_scene('night'));
    final figure = game.figures[fox]!;
    expect(figure.light.nightLift, closeTo(1.08, 1e-6));
    final art = figure.art.component as SpriteComponent;
    expect(art.paint.colorFilter, isNotNull);
    expect(game.figures[sun]!.light.nightLift, 1, reason: 'a sky body');
    final day = await play(_scene('noon'));
    final lit = day.figures[fox]!;
    expect(lit.light.nightLift, 1);
    expect((lit.art.component as SpriteComponent).paint.colorFilter, isNull);
    // Easing back by steps smaller than the skip still ends without a filter.
    figure.light
      ..nightLift = 1.0008
      ..nightLift = 1;
    expect(figure.light.nightLift, 1);
    expect(art.paint.colorFilter, isNull);
  });

  test('the light map is baked once per level and released with the figure',
      () async {
    final game =
        await play(_scene('morning', sunAt: const StagePoint(0.1, 0.6)));
    final figure = game.figures[fox]!;
    expect(figure.light.key?.side, 'left');
    expect(figure.light.mapped, isFalse, reason: 'baked at the first draw');
    final before = SpriteLightMap.baked;
    render(game);
    render(game);
    expect(figure.light.mapped, isTrue);
    expect(SpriteLightMap.baked, before + 1, reason: 'not per frame');
    game.detail = StageDetail.lean;
    await advance(game, const Duration(milliseconds: 50));
    expect(figure.light.mapped, isFalse, reason: 'a new level releases it');
    render(game);
    expect(SpriteLightMap.baked, before + 2);
    game.detail = StageDetail.minimal;
    await advance(game, const Duration(milliseconds: 50));
    render(game);
    expect(figure.light.mapped, isFalse, reason: 'no map at minimal');
    expect(figure.light.key, isNotNull, reason: 'the light is still reported');
  });
}
