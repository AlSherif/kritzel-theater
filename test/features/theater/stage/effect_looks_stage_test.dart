// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    hide WashBlend, WashRegion;
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/effect_plays.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/magic_stream.dart';
import 'package:kritzel_theater/features/theater/weather/weather.dart';
import 'package:kritzel_theater/features/theater/particles/particles.dart';

import 'scene_looks_test.dart' show catalog, lookGame;
import 'theater_game_test.dart' show Tracked, advance, fox;

/// Plan effect-looks on the stage: the new effects play from their ids (T3), light the stage,
/// end by id, category and with their role; the older ids and steps play the new looks (T5).

Scene _scene(String id, {LookId time = LookIds.day}) => Scene(
      id: id,
      transition: const Cut(),
      look: SceneLook(time: time, weather: LookIds.clear),
      onStage: const [Placement(role: fox, at: StagePoint(0.4, 0.8))],
      timeline: const [WaitStep(Duration(milliseconds: 100))],
    );

StageEffectStep _effect(String id,
        {RoleId? target, StagePoint? at, Map<String, Object>? settings}) =>
    StageEffectStep(EffectId(id),
        target: target,
        at: at,
        settings: settings == null ? null : EffectSettings(settings));

Iterable<T> _all<T extends Component>(TheaterGame game) =>
    game.descendants().whereType<T>();

String _idOf(String written) =>
    planStageEffect(StageEffectStep(EffectId(written)), catalog)!.id.id;

void main() {
  test(
      'the ids of the new effects play themselves; an unknown deeper one its '
      'parent', () {
    for (final id in [
      'fire',
      'fire:flames',
      'fire:breath',
      'fire:burst',
      'dust',
      'smoke',
      'sparks',
      'impact',
      'impact:paper',
      'impact:dust',
      'impact:smoke',
      'impact:sparks',
      'trail',
      'trail:dust',
      'trail:sparks',
      'trail:smoke',
      'trail:fire',
    ]) {
      expect(_idOf(id), id);
      final parent = id.split(':').first;
      expect(_idOf('$id:zzz'), anyOf(id, parent), reason: '$id:zzz');
    }
    expect(_idOf('fire:purple'), 'fire');
    expect(_idOf('trail:slime'), 'trail');
    // The lights keep their words.
    expect(_idOf('light:fire'), 'light:fire');
    expect(_idOf('light:campfire'), 'light:fire');
  });

  test('two roles burn, smoke and trail under their own keys', () {
    String keyOf(String id, RoleId role) =>
        planStageEffect(_effect(id, target: role), catalog)!.parts.single.key;
    for (final id in ['fire', 'smoke', 'trail:dust']) {
      expect(keyOf(id, fox), isNot(keyOf(id, const RoleId('owl'))));
    }
  });

  group('on the stage', () {
    testWithGame<TheaterGame>(
        'flames burn on their figure, light the stage and end by category',
        lookGame, (game) async {
      await game.beginScene(0, _scene('a', time: LookIds.night));
      game.update(0.1);
      game.effect(_effect('fire', target: fox, settings: {'smoke': 'on'}));
      await advance(game, const Duration(seconds: 1));
      final fire = _all<Fire>(game).single;
      expect(fire.alive, greaterThan(0));
      expect(game.effectPlayer.playing, {'fire@role:fox'});
      final light = game.lightingSteps.effectPracticals.single.practical;
      expect(light.colour, catalog.lightSource('fire').colour);
      expect(light.strength, inInclusiveRange(0.3, 1));
      final x = light.x;
      game.figures[fox]!.position.x += 300;
      await advance(game, const Duration(milliseconds: 50));
      expect(game.lightingSteps.effectPracticals.single.practical.x,
          greaterThan(x + 0.1));
      // The same step again replaces it.
      game.effect(_effect('fire', target: fox));
      await advance(game, const Duration(milliseconds: 100));
      expect(_all<Fire>(game).where((f) => !f.stopping), hasLength(1));
      await game.effect(const StageEffectEnd(category: 'fire'));
      expect(game.effectPlayer.playing, isEmpty);
      expect(game.lightingSteps.effectPracticals, isEmpty);
      await advance(game, const Duration(seconds: 4));
      expect(_all<Fire>(game), isEmpty);
    });

    testWithGame<TheaterGame>(
        'the bursts flash within the audience\'s limit and leave nothing',
        lookGame, (game) async {
      game.useLooks(catalog, limits: AudienceLimits.youngChildren);
      await game.beginScene(0, _scene('a', time: LookIds.night));
      game.update(0.1);
      for (final (step, lights) in [
        (_effect('fire:breath', target: fox, settings: {'to': 'up'}), true),
        (_effect('fire:burst', at: const StagePoint(0.6, 0.5)), true),
        (_effect('sparks', target: fox), true),
        (_effect('impact:sparks', target: fox), true),
        (_effect('impact', target: fox), false),
        (_effect('impact:dust', target: fox), false),
        (_effect('impact:smoke', target: fox), false),
        (_effect('dust', target: fox), false),
      ]) {
        final id = step.effect.id;
        final done = Tracked(game.effect(step));
        var strongest = 0.0, fields = 0;
        var left = step.stepDuration.inMilliseconds / 1000 + 0.1;
        while (left > 0) {
          await advance(game, const Duration(milliseconds: 50));
          left -= 0.05;
          for (final p in game.lightingSteps.effectPracticals) {
            if (p.practical.strength > strongest) {
              strongest = p.practical.strength;
            }
          }
          for (final f in _all<Component>(game).whereType<LitField>()) {
            if (f.alive > fields) fields = f.alive;
          }
        }
        expect(done.done, isTrue, reason: id);
        expect(fields, greaterThan(0), reason: id);
        expect(strongest, lessThanOrEqualTo(0.6), reason: id);
        expect(strongest > 0, lights, reason: id);
        expect(game.effectPlayer.playing, isEmpty, reason: id);
        await advance(game, const Duration(seconds: 4));
        expect(_all<Component>(game).whereType<LitField>(), isEmpty,
            reason: id);
        expect(game.lightingSteps.effectPracticals, isEmpty, reason: id);
        expect(game.effects.budget.used, 0, reason: id);
      }
    });

    testWithGame<TheaterGame>(
        'a trail follows its figure\'s move and ends when the role leaves',
        lookGame, (game) async {
      await game.beginScene(0, _scene('a'));
      game.update(0.1);
      game.animate(const FigureEffectStep(fox, EffectId('trail:fire'),
          duration: Duration(milliseconds: 50)));
      await advance(game, const Duration(milliseconds: 300));
      final trail = _all<Trail>(game).single;
      expect(trail.alive, 0);
      expect(game.lightingSteps.effectPracticals, isEmpty);
      expect(game.effectPlayer.playing, {'trail@role:fox'});
      game.animate(const MoveStep(fox, StagePoint(0.8, 0.8),
          duration: Duration(milliseconds: 800)));
      await advance(game, const Duration(milliseconds: 400));
      expect(trail.alive, greaterThan(0));
      expect(game.lightingSteps.effectPracticals, hasLength(1));
      // A held stage holds it.
      final held = trail.alive;
      game.pauseEngine();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(trail.alive, held);
      game.resumeEngine();
      await advance(game, const Duration(milliseconds: 600));
      game.animate(const ExitStep(fox, toward: StageDirection.right));
      await advance(game, const Duration(seconds: 2));
      expect(game.figures[fox], isNull);
      expect(game.effectPlayer.playing, isEmpty);
      // What it left on the ground burns out, with its light.
      expect(trail.alive, greaterThan(0));
      expect(game.lightingSteps.effectPracticals, hasLength(1));
      await advance(game, const Duration(seconds: 3));
      expect(game.lightingSteps.effectPracticals, isEmpty);
      expect(_all<Trail>(game), isEmpty);
      expect(game.effects.budget.used, 0);
    });

    testWithGame<TheaterGame>(
        'fire, a trail, rain and confetti together stay within the stage\'s '
        'cap at every level',
        lookGame, (game) async {
      for (final level in StageDetail.values) {
        game.detail = level;
        await game.beginScene(0, _scene('s${level.name}'));
        game.update(0.1);
        game
          ..effect(_effect('fire', at: const StagePoint(0.7, 0.8), settings: {
            'size': 'big',
            'sparks': 'on',
            'smoke': 'on',
          }))
          ..effect(_effect('trail:sparks', target: fox))
          ..effect(_effect('weather:rain'))
          ..effect(_effect('magic:confetti', target: fox));
        game.animate(const MoveStep(fox, StagePoint(0.8, 0.8),
            duration: Duration(milliseconds: 900)));
        for (var i = 0; i < 20; i++) {
          await advance(game, const Duration(milliseconds: 60));
          expect(game.effects.budget.used,
              lessThanOrEqualTo(ParticleBudget.defaultTotal));
        }
        await game.effect(const StageEffectEnd());
        await advance(game, const Duration(seconds: 4));
        expect(game.effects.budget.used, 0, reason: level.name);
      }
    });

    testWithGame<TheaterGame>(
        'flames and smoke leave the stage with their role and come back with it',
        lookGame, (game) async {
      await game.beginScene(0, _scene('a'));
      game.update(0.1);
      // On a role that isn't there no effect plays (the stage's rule for every effect).
      game.effect(_effect('fire', target: const RoleId('nobody')));
      expect(game.effectPlayer.playing, isEmpty);
      game
        ..effect(_effect('fire', target: fox))
        ..effect(_effect('smoke', target: fox));
      await advance(game, const Duration(seconds: 1));
      int alive() => _all<Component>(game)
          .whereType<LitField>()
          .fold(0, (a, f) => a + f.alive);
      expect(alive(), greaterThan(20));
      game.animate(const ExitStep(fox, toward: StageDirection.right));
      await advance(game, const Duration(seconds: 6));
      expect(game.figures[fox], isNull);
      expect(alive(), 0);
      expect(game.lightingSteps.effectPracticals, isEmpty);
      game.animate(const EnterStep(fox, StagePoint(0.4, 0.8)));
      await advance(game, const Duration(seconds: 3));
      expect(alive(), greaterThan(20));
      expect(game.lightingSteps.effectPracticals, hasLength(1));
    });

    testWithGame<TheaterGame>('a scene\'s end takes them along', lookGame,
        (game) async {
      await game.beginScene(0, _scene('a'));
      game.update(0.1);
      game
        ..effect(_effect('fire', target: fox))
        ..effect(_effect('smoke', at: const StagePoint(0.7, 0.8)));
      await advance(game, const Duration(milliseconds: 300));
      expect(game.effectPlayer.playing, hasLength(2));
      await game.beginScene(1, _scene('b'));
      await advance(game, const Duration(milliseconds: 200));
      expect(game.effectPlayer.playing, isEmpty);
      expect(game.lightingSteps.effectPracticals, isEmpty);
    });
  });

  group('the older kinds', () {
    testWithGame<TheaterGame>(
        'the old ids and steps play the new looks', lookGame, (game) async {
      await game.beginScene(0, _scene('a'));
      game.update(0.1);
      for (final (step, type) in <(TimelineStep, bool Function(Component))>[
        (_effect('magic:hearts', target: fox), (c) => c is LitPaper),
        (_effect('magic:fireflies', target: fox), (c) => c is LitParticles),
        (
          const ParticlesStep(ParticlesKind.magic,
              from: RoleTarget(fox), to: PointTarget(StagePoint(0.8, 0.5))),
          (c) => c is MagicStream
        ),
        (
          const ParticlesStep(ParticlesKind.impact, from: RoleTarget(fox)),
          (c) => c is LitPaper
        ),
        (
          const ParticlesStep(ParticlesKind.smoke, from: RoleTarget(fox)),
          (c) => c is LitParticles && c.recipe.kind == LitKind.smoke
        ),
      ]) {
        game.effect(step);
        await advance(game, const Duration(milliseconds: 120));
        expect(_all<Component>(game).where(type), isNotEmpty, reason: '$step');
        await game.effect(const StageEffectEnd());
        await game.beginScene(0, _scene('next'));
        await advance(game, const Duration(milliseconds: 100));
      }
    });
  });
}
