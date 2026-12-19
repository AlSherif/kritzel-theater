// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/presentation/effects/effect_look.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

import '../../tool/story_player/bundle.dart';
import '../../tool/story_player/story_overlay.dart';

/// The developer player's story overlay (tool/story_player): what it plays over the stage.

/// A probe that only tells the scene the show is in.
// ignore: invalid_use_of_visible_for_testing_member
class _SceneProbe implements TheaterProbe {
  @override
  int? sceneIndex;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A storm as the bundle holds it since format v2: no steps (the stage plays them), the wishes
/// with their keyword kinds ("der Regen ist vorbei" names rain).
final _storm = [
  SceneEffects(0, null, 1, const [], const [
    (text: 'Dunkle Wolken, es regnet.', kinds: ['rain', 'clouds']),
  ]),
  SceneEffects(1, null, 1, const [], const [
    (
      text: 'Die Sonne scheint wieder, der Regen ist vorbei.',
      kinds: ['day', 'rain']
    ),
  ]),
];

StoryOverlayGame _overlay({required bool playEffects}) =>
    StoryOverlayGame(_storm, (_) => const [], const OverlayOptions(),
        playEffects: playEffects)
      ..probe = _SceneProbe();

void _enter(StoryOverlayGame game, int scene) {
  (game.probe! as _SceneProbe).sceneIndex = scene;
  game.update(0);
  // Past the transition: the scene's wishes are due.
  game.update(1.5);
}

void main() {
  test('the cues: the wishes once the transition is done, then the steps', () {
    final scene = SceneEffects(0, null, 2, const [
      (
        atSeconds: 3,
        who: 'stage',
        target: 'stage',
        text: 'rain stops',
        kinds: ['rain']
      ),
    ], const [
      (text: 'Es regnet.', kinds: ['rain', 'rainbow']),
    ]);
    final cues = overlayCues(scene, const OverlayOptions());
    expect(cues.map((c) => (c.at, c.stops)), [(2.0, false), (5.0, true)]);
    expect(cues.map((c) => c.kinds), [
      [EffectKind.rain],
      [EffectKind.rain]
    ]);
    expect(
        overlayCues(scene, const OverlayOptions(wishes: false)), hasLength(1));
  });

  testWithGame<StoryOverlayGame>(
      'over a story whose stage plays its effects (format v2) the overlay only labels',
      () => _overlay(playEffects: false), (game) async {
    _enter(game, 0);
    expect(game.label.value, 'wish: Dunkle Wolken, es regnet.');
    expect(game.effects.playing, isEmpty);
    _enter(game, 1);
    // No rain over the stage's sunshine.
    expect(game.label.value,
        'wish: Die Sonne scheint wieder, der Regen ist vorbei.');
    expect(game.effects.playing, isEmpty);
  });

  testWithGame<StoryOverlayGame>(
      'over an older story the overlay plays the effects and ends them at a scene change',
      () => _overlay(playEffects: true), (game) async {
    _enter(game, 0);
    expect(game.effects.playing, {EffectKind.rain, EffectKind.clouds});
    (game.probe! as _SceneProbe).sceneIndex = 1;
    game.update(0);
    expect(game.effects.playing, isEmpty);
  });
}
