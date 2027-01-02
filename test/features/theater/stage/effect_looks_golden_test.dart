// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show AudienceLimits, StageDetail;
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import '../../../support/golden.dart';
import 'scene_looks_test.dart' show catalog;
import 'theater_game_test.dart' show MapImages;

// The effect looks as golden frames (plan effect-looks, T2 and T3): the materials as light and
// lit paper, fire with a trail, and the bursts, by day and at night at each detail level. The
// figures are the stage's
// placeholders (no drawing). Plan effect-forms adds the materials' forms: what stays, trails and
// comes once, what bursts and hits, and water, snow, bubbles and dust beside smoke.
//
// Write them on Linux (the workflow `goldens.yml`, artifact `stage-goldens`); look at them
// anywhere with `KRITZEL_GOLDEN_PREVIEW=build/golden-preview/looks flutter test <this file>`.

const _dir = 'test/features/theater/goldens/';
const _width = 800, _height = 450;
const _fox = RoleId('fox'), _owl = RoleId('owl');

StageEffectStep _effect(String id,
        {RoleId? target,
        StagePoint? at,
        Map<String, Object> settings = const {}}) =>
    StageEffectStep(EffectId(id),
        target: target, at: at, settings: EffectSettings(settings));

/// What each board plays, and how long until its frame (seconds).
final _boards = <String, (List<TimelineStep>, double)>{
  // Lit paper and the kinds that became light (T2). Hearts and fireflies share the stage's one
  // particle stream, so the paper here is falling leaves.
  'looks': (
    [
      _effect('weather:leaves'),
      _effect('magic:fireflies', target: _owl),
      const ParticlesStep(ParticlesKind.magic,
          from: RoleTarget(_fox), to: RoleTarget(_owl)),
    ],
    0.8
  ),
  // What burns, smokes and trails on (T3); the fox walks.
  'fire': (
    [
      _effect('fire', target: _owl, settings: const {'smoke': 'on'}),
      const FigureEffectStep(_fox, EffectId('trail:fire'),
          duration: Duration(milliseconds: 10)),
      const MoveStep(_fox, StagePoint(0.45, 0.85),
          duration: Duration(milliseconds: 1500)),
    ],
    1.1
  ),
  // The bursts (T3).
  'bursts': (
    [
      _effect('fire:breath', target: _fox, settings: const {'to': 'owl'}),
      _effect('fire:burst', at: const StagePoint(0.5, 0.3)),
      _effect('dust', target: _fox),
      _effect('impact', target: _owl),
    ],
    0.5
  ),
  // Paper and light that stay, trail and come once (plan effect-forms, T6).
  'forms-soft': (
    [
      _effect('lasting:hearts', target: _owl),
      _effect('lasting:leaves', at: const StagePoint(0.5, 0.5)),
      _effect('once:paper', at: const StagePoint(0.9, 0.55)),
      _effect('once:stars', at: const StagePoint(0.12, 0.45)),
      const FigureEffectStep(_fox, EffectId('trail:stars'),
          duration: Duration(milliseconds: 10)),
      const MoveStep(_fox, StagePoint(0.45, 0.85),
          duration: Duration(milliseconds: 1500)),
    ],
    1.1
  ),
  // Paper and light that burst and hit.
  'forms-hits': (
    [
      _effect('burst:hearts', at: const StagePoint(0.5, 0.35)),
      _effect('burst:sparkles', at: const StagePoint(0.15, 0.3)),
      _effect('burst:stars', at: const StagePoint(0.85, 0.3)),
      _effect('impact:leaves', target: _fox),
      _effect('impact:fire', target: _owl),
    ],
    0.35
  ),
  // Water, snow and bubbles, and dust beside smoke.
  'forms-pieces': (
    [
      _effect('lasting:water', target: _owl),
      _effect('burst:snow', at: const StagePoint(0.9, 0.3)),
      _effect('burst:water', at: const StagePoint(0.12, 0.35)),
      _effect('lasting:bubbles', target: _fox),
      _effect('lasting:dust', at: const StagePoint(0.42, 0.9)),
      _effect('lasting:smoke', at: const StagePoint(0.57, 0.9)),
    ],
    0.7
  ),
};

Future<void> _advance(TheaterGame game, double seconds) async {
  for (var i = 0; i < (seconds * 60).round(); i++) {
    game.update(1 / 60);
    await Future<void>.delayed(Duration.zero);
  }
}

Future<Uint8List> _frame(TheaterGame game) async {
  final recorder = ui.PictureRecorder();
  game.render(ui.Canvas(recorder));
  final image = await recorder.endRecording().toImage(_width, _height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: board, value: (steps, seconds)) in _boards.entries) {
    for (final (time, name) in [
      (LookIds.day, 'day'),
      (LookIds.night, 'night')
    ]) {
      for (final detail in StageDetail.values) {
        final file = 'effect-$board-$name-${detail.name}';
        test(file, () async {
          final scene = Scene(
            id: file,
            transition: const Cut(),
            look: SceneLook(time: time, weather: LookIds.clear),
            onStage: const [
              Placement(role: _fox, at: StagePoint(0.25, 0.85)),
              Placement(role: _owl, at: StagePoint(0.72, 0.85)),
            ],
          );
          final game = await initializeGame(() => TheaterGame(
                cast: const [
                  CastMember(id: _fox, name: 'Fox', figure: FigureRef('fox')),
                  CastMember(id: _owl, name: 'Owl', figure: FigureRef('owl')),
                ],
                scenes: [scene],
                images: MapImages(),
              )..useLooks(catalog, limits: AudienceLimits.asWritten));
          game
            ..onGameResize(Vector2(_width.toDouble(), _height.toDouble()))
            ..detail = detail;
          await game.beginScene(0, scene);
          await _advance(game, 1);
          for (final step in steps) {
            (step is MoveStep || step is FigureEffectStep
                    ? game.animate(step)
                    : game.effect(step))
                .ignore();
          }
          await _advance(game, seconds);
          await expectImageGolden(await _frame(game), file, dir: _dir);
        });
      }
    }
  }
}
