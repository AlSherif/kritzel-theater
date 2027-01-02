// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    hide WashBlend, WashRegion;
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/effect_plays.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/figure_component.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'scene_looks_test.dart' show catalog, lookGame, lookScene;
import 'theater_game_test.dart' show Tracked, advance, fox;
import 'package:kritzel_theater/features/theater/weather/weather.dart'
    show LitRecipes;
import 'package:kritzel_theater/features/theater/particles/particles.dart'
    show LitKind, LitParticles;

/// The stage plays resolved effects with their parameters (plan effects-round-2, T8): each
/// step's id resolves over the shipped definitions, its parts play with the step's strength,
/// place, side and length; strength picks variants; an end by category ends every part; a light
/// without a tint takes it from the tint rules; a steady state plays as its look.

EffectPlan plan(String id,
        {double strength = ScriptLimits.defaultEffectStrength,
        Map<String, Object> settings = const {}}) =>
    planStageEffect(
        StageEffectStep(EffectId(id),
            strength: strength, settings: EffectSettings(settings)),
        catalog)!;

List<String> renderers(EffectPlan p) => [for (final x in p.parts) x.renderer];

Scene withFox(String id) => Scene(
      id: id,
      transition: const Cut(),
      onStage: const [Placement(role: fox, at: StagePoint(0.4, 0.8))],
      timeline: const [WaitStep(Duration(milliseconds: 100))],
    );

void main() {
  group('the plan of a step', () {
    test('soft and strong rain differ in variant and count', () {
      final soft = plan('weather:rain', strength: 0.3).parts.single;
      final strong = plan('weather:rain', strength: 0.9).parts.single;
      expect(soft.variant, const LookId('rain.drizzle'));
      expect(strong.variant, const LookId('rain.downpour'));
      expect(
          catalog.streamOf(catalog.variant('rain', soft.variant!.id)).count,
          lessThan(catalog
              .streamOf(catalog.variant('rain', strong.variant!.id))
              .count));
      // Normal strength plays the scene's or the renderer's default.
      expect(plan('weather:rain').parts.single.variant, isNull);
      // A named variant wins over the strength.
      expect(plan('weather:rain:drizzle', strength: 0.9).parts.single.variant,
          const LookId('rain.drizzle'));
    });

    test('a detail\'s strength is the step\'s strength (owner, 2026-12-31)',
        () {
      double strengthOf(String id, {double? strength}) =>
          plan(id, strength: strength ?? ScriptLimits.defaultEffectStrength)
              .parts
              .single
              .strength;
      LookId? variantOf(String id) => plan(id).parts.single.variant;
      for (final (words, strength, variant) in [
        ('weather:rain drizzle', 0.3, 'rain.drizzle'),
        ('weather:rain downpour', 0.9, 'rain.downpour'),
        ('weather:rain niesel', 0.3, 'rain.drizzle'),
        ('weather:rain nieselregen', 0.3, 'rain.drizzle'),
        ('weather:rain platzregen', 0.9, 'rain.downpour'),
        ('weather:snow light', 0.3, 'snow.light'),
        ('weather:snow heavy', 0.9, 'snow.heavy'),
        ('weather:snow:light', 0.3, 'snow.light'),
      ]) {
        expect(strengthOf(words), strength, reason: words);
        expect(variantOf(words), LookId(variant), reason: words);
      }
      // A strength the step names itself wins: a strength word, wherever it stands …
      expect(strengthOf('weather:rain drizzle strong'), 0.9);
      expect(strengthOf('weather:rain soft downpour'), 0.3);
      expect(variantOf('weather:rain soft downpour'),
          const LookId('rain.downpour'));
      // … or the step's own strength.
      expect(strengthOf('weather:rain drizzle', strength: 0.9), 0.9);
      expect(strengthOf('weather:snow heavy', strength: 0.3), 0.3);
      // A detail without a strength keeps the default.
      expect(strengthOf('weather:snow flurry'),
          ScriptLimits.defaultEffectStrength);
      expect(variantOf('weather:snow flurry'), const LookId('snow.flurry'));
      expect(strengthOf('weather:snow'), ScriptLimits.defaultEffectStrength);
    });

    test('a sandstorm plays as a storm: strong wind and dark clouds', () {
      final p = plan('weather:sandstorm');
      expect(p.id, const EffectId('weather:storm'));
      expect(renderers(p), ['wind', 'clouds']);
      expect(p.parts.first.strength, 0.9);
      expect(p.parts.last.variant, const LookId('clouds.storm'));
    });

    test(
        'a rainstorm with lightning plays rain, wind, dark clouds and lightning',
        () {
      final p = plan('weather:storm:rain:lightning');
      expect(p.id, const EffectId('weather:storm:rain'));
      expect(renderers(p), ['wind', 'clouds', 'rain', 'thunder']);
      expect(p.parts[1].variant, const LookId('clouds.storm'));
      expect(p.parts[2].variant, const LookId('rain.downpour'));
      expect(p.parts[3].variant, const LookId('lightning.diagonal'));
      expect(p.lasting, isTrue);
    });

    test('a steady state plays as its time; a change of light has its path',
        () {
      expect(plan('dark:room').state, const LookId('darkRoom'));
      expect(plan('time:evening').state, const LookId('sunset'));
      final sunset = plan('transition:sunset');
      expect(sunset.parts.single.params, {'via': 'sunset', 'to': 'night'});
      expect(sunset.length, const Duration(seconds: 6));
      expect(sunset.parts.single.key, 'transition');
    });

    test('a shadow area keys by where it lies', () {
      final ground = plan('shadow:area').parts.single;
      expect(ground.renderer, 'wash');
      expect(ground.params['blend'], 'shade');
      final role = planStageEffect(
              const StageEffectStep(EffectId('shadow:area'), target: fox),
              catalog)!
          .parts
          .single;
      expect(role.key, isNot(ground.key));
      expect(plan('shadow:wobbly').id, const EffectId('shadow:area'));
    });

    test('shadow:cast and shadow:none share their key per role (plan shadows)',
        () {
      final none = planStageEffect(
              const StageEffectStep(EffectId('shadow:none'), target: fox),
              catalog)!
          .parts
          .single;
      final cast = planStageEffect(
              const StageEffectStep(EffectId('shadow:cast'), target: fox),
              catalog)!
          .parts
          .single;
      expect(none.key, cast.key);
      expect(none.key, 'shadow:cast@role:fox');
      expect(none.params['off'], isTrue);
      expect(plan('shadow:cast').parts.single.key, 'shadow:cast@all');
      final passing = plan('shadow:passing:bird');
      expect(passing.lasting, isFalse);
      expect(passing.length, const Duration(milliseconds: 2500));
      expect(passing.settings.word('shape'), 'bird');
    });

    test(
        'the stored settings win over the words; unread words may name one later',
        () {
      expect(plan('light:lamp:cold').settings.word('tint'), 'cold');
      expect(
          plan('light:lamp:cold', settings: {'tint': 'red'})
              .settings
              .word('tint'),
          'red');
      // `more` keeps what the writer's words had nothing for; this definition reads "flickering".
      expect(
          plan('light:candle', settings: {'more': 'flickering'})
              .settings
              .word('flicker'),
          'normal');
      expect(plan('light:warm').settings.word('tint'), 'warm');
      expect(plan('light:candle').preset, 'light:candle');
      expect(plan('light').preset, isNull);
    });

    test('an unknown category plays nothing', () {
      expect(
          planStageEffect(
              const StageEffectStep(EffectId('sound:bell')), catalog),
          isNull);
    });

    test('without definitions the ids of format v5 play their renderers', () {
      final empty = LookCatalog.empty();
      expect(
          planStageEffect(const StageEffectStep(EffectIds.weatherRain), empty)!
              .parts
              .single
              .renderer,
          'rain');
      expect(
          planStageEffect(const StageEffectStep(EffectIds.dayToNight), empty)!
              .parts
              .single
              .params,
          {'to': 'night'});
      expect(
          planFigureEffect(
                  const FigureEffectStep(fox, EffectIds.figureFallOver), empty)!
              .parts
              .single
              .renderer,
          'fallOver');
      expect(
          planStageEffect(
              const StageEffectStep(EffectId('shadow:area')), empty),
          isNull);
    });
  });

  group('the tint rules', () {
    final rules = catalog.tintRules;
    String? tint(
            {String? glow,
            String? preset,
            String? mood,
            String? weather,
            String? time,
            String source = 'lamp'}) =>
        tintOf(rules, (
          glow: glow,
          preset: preset,
          mood: mood,
          weather: weather,
          time: time,
          source: source
        ));

    test('moon cold, candle warm, a lamp by its context, no warm default', () {
      expect(tint(preset: 'light:moon'), 'cold');
      expect(tint(preset: 'light:candle', mood: 'spooky'), 'warm');
      expect(tint(preset: 'light:lamp', mood: 'spooky'), 'cold');
      // Plan light-sources-and-shapes: no warm default (a lamp plays its 2800 K then).
      expect(tint(preset: 'light:lamp'), isNull);
      expect(tint(preset: 'light:sun', time: 'sunset'), 'orange');
      expect(tint(glow: 'red', preset: 'light:lamp'), 'red');
      expect(tint(source: 'scene', time: 'night'), 'cold');
      expect(tint(source: 'lamp', time: 'night'), isNull);
      expect(tint(source: 'scene', time: 'darkRoom'), 'neutral');
    });

    test('a rule with a condition this version does not know never matches',
        () {
      expect(
          tintOf([
            {
              'when': {'planet': 'mars'},
              'tint': 'red'
            }
          ], (
            glow: null,
            preset: null,
            mood: null,
            weather: null,
            time: null,
            source: 'scene'
          )),
          isNull);
    });
  });

  group('on the stage', () {
    testWithGame<TheaterGame>('a sparkle around a role plays at it', lookGame,
        (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      final box = game.figures[fox]!.stageBounds;
      game.effect(const StageEffectStep(EffectIds.magicSparkle, target: fox));
      await advance(game, const Duration(milliseconds: 100));
      final sparkle =
          game.effects.front.children.whereType<LitParticles>().single;
      expect(sparkle.area, box.inflate(40));
    });

    testWithGame<TheaterGame>(
        'a figure effect\'s side and length reach the figure', lookGame,
        (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      final fall = Tracked(game.animate(const FigureEffectStep(
          fox, EffectIds.figureFallOver,
          direction: StageSide.left, duration: Duration(milliseconds: 700))));
      await advance(game, const Duration(milliseconds: 750));
      expect(fall.done, isTrue);
      final kept = game.figures[fox]!.keptEffect!;
      expect(kept.kind, EffectKind.fallOver);
      expect(kept.directionDeg, 180);
      expect(kept.duration, const Duration(milliseconds: 700));
    });

    testWithGame<TheaterGame>(
        'a thunderstorm plays its parts, flashes now and then and ends by its category',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('weather:storm:thunder')));
      await advance(game, const Duration(milliseconds: 500));
      expect(game.effects.playing,
          {EffectKind.wind, EffectKind.clouds, EffectKind.rain});
      expect(game.looks.flashes, isNotEmpty);
      expect(game.effectPlayer.playing,
          containsAll(['wind', 'clouds', 'rain', 'thunder']));
      await game.effect(const StageEffectEnd(category: 'weather'));
      expect(game.effects.playing, isEmpty);
      expect(game.effectPlayer.playing, isEmpty);
    });

    testWithGame<TheaterGame>('"the rain stops" ends a storm\'s rain', lookGame,
        (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('weather:storm:rain')));
      game.update(0.016);
      await game.effect(const StageEffectEnd(effect: EffectIds.weatherRain));
      expect(game.effects.playing, {EffectKind.wind, EffectKind.clouds});
    });

    testWithGame<TheaterGame>(
        'dark:room as an effect plays the darkRoom look', lookGame,
        (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      final dark =
          Tracked(game.effect(const StageEffectStep(EffectId('dark:room'))));
      await advance(game, const Duration(seconds: 3));
      expect(dark.done, isTrue);
      expect(game.looks.sceneLook.time, const LookId('darkRoom'));
      expect(game.grade.darkness, greaterThan(0.5));
    });

    testWithGame<TheaterGame>(
        'the lights go out to the dark room and come back on', lookGame,
        (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('transition:lights-out')));
      await advance(game, const Duration(milliseconds: 1100));
      expect(game.looks.sceneLook.time, const LookId('darkRoom'));
      expect(game.grade.darkness, greaterThan(0.5));
      game.effect(const StageEffectStep(EffectId('transition:lights-on')));
      await advance(game, const Duration(milliseconds: 1100));
      expect(game.looks.sceneLook.time, LookIds.day);
      expect(game.grade.darkness, 0);
      expect(game.effectPlayer.playing, isEmpty);
    });

    testWithGame<TheaterGame>(
        'a look step\'s time wins over a change of light still on its way',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('transition:sunset')));
      await advance(game, const Duration(seconds: 1));
      game.looks.change(const LookStep(time: LookIds.day));
      await advance(game, const Duration(seconds: 6));
      expect(game.looks.sceneLook.time, LookIds.day);
    });

    testWithGame<TheaterGame>(
        'a sunset passes the sunset colours on the way to the night', lookGame,
        (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('transition:sunset')));
      // The key travels through the times between (plan light-rig): the scene's time follows.
      final times = <String>[];
      var arc = 0.0;
      for (var i = 0; i < 28; i++) {
        await advance(game, const Duration(milliseconds: 250));
        final id = game.looks.sceneLook.time.id;
        if (times.isEmpty || times.last != id) times.add(id);
        arc = math.max(arc, game.grade.shownRig.key.arc);
      }
      expect(times, containsAllInOrder(['goldenHour', 'sunset', 'night']));
      expect(arc, greaterThan(180), reason: 'the sun went down on the right');
      expect(game.looks.sceneLook.time, LookIds.night);
      await game.effect(const StageEffectEnd(category: 'transition'));
      await advance(game, const Duration(seconds: 2));
      expect(game.looks.sceneLook.time, LookIds.day);
    });

    testWithGame<TheaterGame>(
        'a sunrise in a day scene fades through the sunrise, never round the '
        'night (code review of plan light-rig)',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('transition:sunrise')));
      final times = <String>{};
      for (var i = 0; i < 28; i++) {
        await advance(game, const Duration(milliseconds: 250));
        times.add(game.looks.sceneLook.time.id);
      }
      expect(times, isNot(contains('night')));
      expect(times, isNot(contains('dusk')));
      expect(times, contains('sunrise'));
    });

    testWithGame<TheaterGame>(
        'slow frames pass several times at once and still end at the night, the '
        'key never going back (CI\'s slow emulators, plan light-rig)',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('transition:sunset')));
      final arcs = <double>[];
      final times = <String>[];
      // Frames of about a second each, as a software-rendered emulator draws a graded stage.
      for (var i = 0; i < 8; i++) {
        game.update(0.9);
        arcs.add(game.grade.shownRig.key.arc);
        times.add(game.looks.sceneLook.time.id);
      }
      expect(game.looks.sceneLook.time, LookIds.night);
      for (var i = 1; i < arcs.length; i++) {
        expect(arcs[i], greaterThanOrEqualTo(arcs[i - 1]), reason: '$arcs');
      }
      // The scene's time is on the sunset's half of the way at some frame (what the device
      // test waits for), even when no frame lands on the sunset itself.
      expect(times.any(const {'sunset', 'blueHour', 'dusk'}.contains), isTrue,
          reason: '$times');
    });

    testWithGame<TheaterGame>(
        'new look settings on the way keep the change of time going to its '
        'end (code review of plan light-rig)',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('transition:sunset')));
      await advance(game, const Duration(seconds: 2));
      game.useLooks(catalog,
          weatherLooks: false, limits: AudienceLimits.asWritten);
      await advance(game, const Duration(seconds: 6));
      expect(game.looks.sceneLook.time, LookIds.night);
    });

    testWithGame<TheaterGame>(
        'the sun comes back from the night forward, rising on the left (code '
        'review of plan light-rig)',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('transition:sunset')));
      await advance(game, const Duration(seconds: 7));
      expect(game.looks.sceneLook.time, LookIds.night);
      await game.effect(const StageEffectEnd(category: 'transition'));
      // While the key shines on the way back to the day, it stands on the left (rising).
      for (var i = 0; i < 20; i++) {
        await advance(game, const Duration(milliseconds: 100));
        final key = game.grade.shownRig.key;
        if (key.shining > 0.01 && key.arc < 89) {
          expect(key.arc, lessThan(90), reason: 'rising on the left');
        } else if (key.shining > 0.01) {
          expect(key.arc, closeTo(90, 1), reason: 'never up on the right');
        }
      }
    });

    testWithGame<TheaterGame>(
        'light:moon is the key in its colour; a red tint wins; no body or glow is mounted '
        '(plan light-sources-and-shapes, One sun)',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(StageEffectStep(const EffectId('light:moon'),
          settings: EffectSettings(const {})));
      await advance(game, const Duration(milliseconds: 50));
      expect(game.lightingSteps.effectKeys['light']!.colour, 0xFFC9D9FF);
      expect(game.grade.shownRig.key.colour, 0xFFC9D9FF);
      expect(game.lightingSteps.effectWashes, isEmpty);
      expect(game.lightingSteps.effectHalos, isEmpty);
      expect(game.descendants().whereType<LightGlow>(), isEmpty);
      expect(game.descendants().whereType<DirectedLight>(), isEmpty);
      expect(game.descendants().whereType<ColourWash>(), isEmpty);
      game.effect(StageEffectStep(const EffectId('light:moon'),
          settings: EffectSettings(const {'tint': 'red'})));
      await advance(game, const Duration(milliseconds: 50));
      final red = catalog.glowOf(catalog.variant('glow', 'glow.red')).colours;
      expect(game.lightingSteps.effectKeys['light']!.colour, red.first);
      await game.effect(const StageEffectEnd(category: 'light'));
      expect(game.lightingSteps.effectKeys, isEmpty);
      game.update(0.016);
      expect(game.grade.keyEffect, isNull);
    });

    testWithGame<TheaterGame>(
        'a light over the scene lifts the ambient (a wash); a bare light is neutral',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectIds.light));
      await advance(game, const Duration(milliseconds: 50));
      final lift = game.lightingSteps.effectLifts['light']!;
      expect(lift.colour, 0xFFFFF1E4);
      expect(lift.region, WashRegion.stage);
      expect(game.grade.skyLift, isNot(StageGrade.noLift));
      expect(game.grade.groundLift, isNot(StageGrade.noLift));
      await game.effect(const StageEffectEnd(category: 'light'));
      game.update(0.016);
      expect(game.grade.skyLift, StageGrade.noLift);
    });

    testWithGame<TheaterGame>(
        'a glow from a role keeps its halo on the role as it walks', lookGame,
        (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      game.effect(StageEffectStep(const EffectId('light:lamp'),
          source: const RoleTarget(fox),
          settings: EffectSettings(const {'shape': 'glow'})));
      game.update(0.016);
      final halo = game.lightingSteps.effectHalos.values.single;
      game.figures[fox]!.position.x += 300;
      game.update(0.016);
      expect(halo.box.center.dx,
          closeTo(game.figures[fox]!.stageBounds.center.dx, 1));
    });

    testWithGame<TheaterGame>(
        'a light at a point glows there in its colour and ends after its length',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      // A v5 light, migrated: no source, a point, a colour, a length.
      game.effect(const StageEffectStep(EffectIds.light,
          at: StagePoint(0.2, 0.6),
          colour: 0xFF66AAFF,
          duration: Duration(seconds: 3)));
      await advance(game, const Duration(milliseconds: 50));
      final light = game.lightingSteps.effectPracticals.single.practical;
      expect(light.x, closeTo(0.2, 0.01));
      expect(light.y, closeTo(0.6, 0.01));
      expect(light.colour, 0xFF66AAFF);
      expect(light.rx, 0.5);
      expect(game.effectPlayer.playing, contains('light'));
      await advance(game, const Duration(seconds: 3));
      expect(game.effectPlayer.playing, isNot(contains('light')));
      expect(game.lightingSteps.effectPracticals, isEmpty);
    });

    testWithGame<TheaterGame>(
        'lightning flashes the whole stage twice; side replaces the key from its side',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook(time: LookIds.night)));
      game.update(0.1);
      game.effect(StageEffectStep(const EffectId('light:lightning'),
          settings: EffectSettings(const {})));
      final seen = <double>[];
      for (var i = 0; i < 60; i++) {
        game.update(1 / 60);
        seen.add(game.grade.flash);
      }
      expect(seen.reduce(math.max), greaterThan(0.6));
      var flashes = 0;
      for (var i = 0; i < seen.length; i++) {
        if (seen[i] > 0.05 && (i == 0 || seen[i - 1] <= 0.05)) flashes++;
      }
      expect(flashes, 2);
      await game.effect(const StageEffectEnd(category: 'light'));
      game.effect(StageEffectStep(EffectIds.light,
          settings: EffectSettings(const {'shape': 'side', 'from': 'right'})));
      game.update(0.016);
      expect(game.grade.shownRig.key.arc, 155);
      expect(game.grade.shownRig.key.strength, greaterThan(0.3));
      // The sun at night is the sun, not the moon.
      await game.effect(const StageEffectEnd(category: 'light'));
      game.effect(StageEffectStep(const EffectId('light:sun'),
          settings: EffectSettings(const {})));
      game.update(0.016);
      expect(game.lightingSteps.effectKeys.values.single.moon, isFalse);
    });

    testWithGame<TheaterGame>(
        'a lightning light flashes within a young children\'s limit', lookGame,
        (game) async {
      game.useLooks(catalog, limits: AudienceLimits.youngChildren);
      await game.beginScene(0, lookScene('a', SceneLook(time: LookIds.night)));
      game.update(0.1);
      game.effect(StageEffectStep(const EffectId('light:lightning'),
          strength: 1, settings: EffectSettings(const {})));
      var brightest = 0.0;
      for (var i = 0; i < 60; i++) {
        game.update(1 / 60);
        brightest = math.max(brightest, game.grade.flash);
      }
      expect(brightest, greaterThan(0.3));
      expect(brightest,
          lessThanOrEqualTo(AudienceLimits.youngChildren.maxFlash + 1e-9));
    });

    testWithGame<TheaterGame>('up to three shadow areas lie at once', lookGame,
        (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      for (final x in [0.2, 0.4, 0.6, 0.8]) {
        game.effect(StageEffectStep(const EffectId('shadow:area'),
            at: StagePoint(x, 0.8)));
        game.update(0.016);
      }
      final shades = game.lightingSteps.effectWashes.values.toList();
      expect(shades, hasLength(3));
      expect(shades.every((w) => w.spec.blend == WashBlend.shade), isTrue);
    });

    testWithGame<TheaterGame>(
        'shadow areas end only shadow areas, not a shadow:none or a looming',
        lookGame, (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('shadow:none'), target: fox));
      game.effect(const StageEffectStep(EffectId('shadow:looming')));
      game.update(0.016);
      for (final x in [0.2, 0.4, 0.6]) {
        game.effect(StageEffectStep(const EffectId('shadow:area'),
            at: StagePoint(x, 0.8)));
        game.update(0.016);
      }
      expect(game.effectPlayer.playing,
          containsAll(['shadow:cast@role:fox', 'shadow:looming@all']));
      expect(
          game.effectPlayer.playing.where((k) => k.startsWith('shadow:area@')),
          hasLength(3));
    });

    testWithGame<TheaterGame>(
        'an end of shadow:none leaves a shadow:cast on every figure', lookGame,
        (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      game.effect(const StageEffectStep(EffectId('shadow:cast')));
      game.effect(const StageEffectStep(EffectId('shadow:none'), target: fox));
      game.update(0.016);
      await game.effect(const StageEffectEnd(effect: EffectId('shadow:none')));
      game.update(0.016);
      expect(game.effectPlayer.playing, contains('shadow:cast@all'));
      expect(
          game.effectPlayer.playing, isNot(contains('shadow:cast@role:fox')));
    });
  });

  group('the new renderers (T9)', () {
    testWithGame<TheaterGame>(
        'a float lifts and settles; float:away drifts the role off stage',
        lookGame, (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      final figure = game.figures[fox]!;
      final float = Tracked(game.animate(const FigureEffectStep(
          fox, EffectIds.figureFloat,
          duration: Duration(seconds: 2))));
      await advance(game, const Duration(milliseconds: 700));
      expect(figure.effectPlaying, EffectKind.float);
      expect(figure.effectAtRest, isFalse);
      await advance(game, const Duration(milliseconds: 1400));
      expect(float.done, isTrue);
      expect(figure.effectAtRest, isTrue);
      final away = Tracked(game.animate(const FigureEffectStep(
          fox, EffectId('figure:float:away'),
          duration: Duration(seconds: 1))));
      await advance(game, const Duration(milliseconds: 1100));
      expect(away.done, isTrue);
      expect(game.figures, isNot(contains(fox)));
      expect(figure.position.y, lessThan(0));
    });

    testWithGame<TheaterGame>(
        'grow and shrink keep a figure within 0.10..1.00 of the stage height '
        '(plan figure-balancing)',
        lookGame, (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      final figure = game.figures[fox]!;
      double share() =>
          figure.sizeFactor *
          figure.effectScale *
          StageGeometry.figureHeight /
          StageGeometry.height;
      Future<double> tallest(EffectId effect, {bool lowest = false}) async {
        final play = Tracked(game.animate(FigureEffectStep(fox, effect,
            strength: 1, duration: const Duration(seconds: 1))));
        var most = share();
        for (var i = 0; i < 60 && !play.done; i++) {
          await advance(game, const Duration(milliseconds: 20));
          final now = share();
          most = lowest ? math.min(most, now) : math.max(most, now);
        }
        expect(play.done, isTrue);
        return most;
      }

      // A tall figure (0.84 of the stage) grows only up to the whole height.
      await game.animate(const ScaleStep(fox, 2.4, duration: Duration.zero));
      expect(await tallest(EffectIds.figureGrow), closeTo(1.0, 1e-6));
      // A small one (0.105) shrinks only down to 0.10.
      await game.animate(const ScaleStep(fox, 0.3, duration: Duration.zero));
      expect(await tallest(EffectIds.figureShrink, lowest: true),
          closeTo(0.10, 1e-6));
      // In the middle it plays as it always did (1.5 × at full intensity).
      await game.animate(const ScaleStep(fox, 1, duration: Duration.zero));
      expect(await tallest(EffectIds.figureGrow), greaterThan(0.35 * 1.45));
    });

    testWithGame<TheaterGame>(
        'a peek comes partly in and goes back; the role stays off stage',
        lookGame, (game) async {
      await game.beginScene(0, lookScene('a', SceneLook.plain));
      game.update(0.1);
      final peek = Tracked(game.animate(const EnterStep(
          fox, StagePoint(0.5, 0.8),
          from: StageDirection.left,
          peek: true,
          duration: Duration(milliseconds: 1500))));
      await advance(game, const Duration(milliseconds: 600));
      expect(game.figures, isNot(contains(fox)));
      // Partly in at the left edge.
      final peeking =
          game.world.descendants().whereType<FigureComponent>().single;
      expect(peeking.position.x, greaterThan(0));
      expect(peeking.position.x, lessThan(StageGeometry.width * 0.25));
      await advance(game, const Duration(milliseconds: 1000));
      expect(peek.done, isTrue);
      expect(game.figures, isNot(contains(fox)));
      expect(game.world.descendants().whereType<FigureComponent>(), isEmpty);
    });

    testWithGame<TheaterGame>(
        'a move along an arc lifts the figure on its way', lookGame,
        (game) async {
      await game.beginScene(0, withFox('a'));
      game.update(0.1);
      final figure = game.figures[fox]!;
      final move = Tracked(game.animate(const MoveStep(
          fox, StagePoint(0.8, 0.8),
          duration: Duration(seconds: 1), arc: 0.3, roll: true)));
      await advance(game, const Duration(milliseconds: 500));
      expect(figure.lift, greaterThan(StageGeometry.height * 0.2));
      expect(figure.turnAngle, isNot(0));
      await advance(game, const Duration(milliseconds: 600));
      expect(move.done, isTrue);
      expect(figure.lift, 0);
    });

    test('hail falls as round pellets that bounce once', () {
      final hail = LitRecipes.hail(
          catalog.streamOf(catalog.variant('rain', 'rain.hail')));
      expect(hail.kind, LitKind.hail);
      expect(hail.bounce, greaterThan(0));
      expect(hail.gravity, greaterThan(0));
      expect(plan('weather:storm:hail').parts.last.renderer, 'hail');
    });

    test('a stuttering light drops out now and then; a steady one never', () {
      final samples = [for (var i = 0; i < 400; i++) i * 0.025];
      expect(samples.map(LightFlicker.none.at).toSet(), {1.0});
      final stutter = samples.map(LightFlicker.stutter.at).toList();
      expect(stutter.where((v) => v < 0.5), isNotEmpty);
      expect(stutter.where((v) => v == 1).length, greaterThan(300));
      final soft = samples.map(LightFlicker.soft.at);
      expect(soft.every((v) => v > 0.85 && v <= 1), isTrue);
      expect(LightFlicker.of('failing'), LightFlicker.none);
      expect(LightFlicker.of('stutter'), LightFlicker.stutter);
    });

    test('colourful shows every colour at once; changing cycles', () {
      final colourful =
          catalog.glowOf(catalog.variant('glow', 'glow.colourful'));
      final changing = catalog.glowOf(catalog.variant('glow', 'glow.changing'));
      expect(colourful.colours, hasLength(5));
      expect(colourful.cycleHz, 0);
      expect(changing.cycleHz, greaterThan(0));
    });
  });
}
