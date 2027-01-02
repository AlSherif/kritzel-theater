// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flame/components.dart' show PositionComponent;
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show BoltShape, NightStrength, WeatherLook, rigOf;
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/stage_readouts.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import 'theater_game_test.dart' show MapImages, Tracked, advance, cast;
import 'package:kritzel_theater/features/theater/weather/weather.dart'
    show LightBow;
import 'package:kritzel_theater/features/theater/particles/particles.dart'
    show LitParticles;

/// The scene looks on the stage (plan scene-looks, T2; plan light-rig): each scene's look sets
/// the grade and its light rig, the weather streams and the storm; a look step crossfades;
/// thunder and the rainbow play their variants; the night and day steps change the time of day.

final catalog = lookCatalogOf({
  for (final f in lookFileNames) f: File('$lookAssetDir/$f').readAsStringSync(),
});

/// The darkness of [time]'s rig under a clear sky (no mood's extra darkness).
double rigDarkness(String time,
        [NightStrength strength = NightStrength.normal]) =>
    rigOf(catalog.time(time).look, WeatherLook.clear, strength: strength)
        .darkness;

Scene lookScene(String id, SceneLook look,
        {SceneTransition transition = const Cut()}) =>
    Scene(
      id: id,
      transition: transition,
      look: look,
      timeline: const [WaitStep(Duration(milliseconds: 100))],
    );

TheaterGame lookGame(
        {StoryLook look = StoryLook.plain,
        bool weatherLooks = true,
        bool useLooks = true}) =>
    TheaterGame(cast: cast, scenes: const [], images: MapImages(), look: look)
      ..onLoaded(useLooks, weatherLooks);

extension on TheaterGame {
  void onLoaded(bool use, bool weatherLooks) {
    if (use) {
      useLooks(catalog,
          weatherLooks: weatherLooks, limits: AudienceLimits.asWritten);
    }
  }
}

void main() {
  testWithGame<TheaterGame>(
      'a stage whose looks were never set up holds the young children\'s '
      'limits (review G1)',
      () => lookGame(useLooks: false), (game) async {
    expect(game.looks.limits, same(AudienceLimits.youngChildren));
  });

  testWithGame<TheaterGame>(
      'without definitions the empty catalog plays the neutral looks',
      () => lookGame(useLooks: false), (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: const LookId('stormy'))));
    game.update(0.1);
    // One stage mode (review F6): an unknown weather plays the neutral one.
    expect(game.looks.defined, isFalse);
    expect(game.lookState.defined, isFalse);
    expect(game.grade.active, isFalse);
    expect(game.effects.playing, isEmpty);
    expect(game.stageLook.thunder, isFalse);
    // Thunder and the rainbow still draw, with their default variants.
    final thunder =
        Tracked(game.effect(StageEffectStep(EffectIds.weatherThunder)));
    // The flash draws its bolt while it loads.
    await advance(game, const Duration(milliseconds: 100));
    expect(game.looks.flashes, hasLength(1));
    await advance(game, const Duration(seconds: 2));
    expect(thunder.done, isTrue);
  });

  testWithGame<TheaterGame>(
      'without definitions a night step darkens with its own light',
      () => lookGame(useLooks: false), (game) async {
    await game.beginScene(0, lookScene('a', SceneLook()));
    game.update(0.1);
    final night = Tracked(game.effect(StageEffectStep(EffectIds.dayToNight)));
    game.update(0.1);
    // The empty catalog has no night for the grade: the effect lights the stage itself.
    expect(game.stageLook.night, isFalse);
    expect(game.effects.playing, contains(EffectKind.night));
    expect(game.effects.front.children, hasLength(1));
    game.effect(const StageEffectEnd(effect: EffectIds.dayToNight));
    expect(game.effects.playing, isNot(contains(EffectKind.night)));
    await advance(game, const Duration(seconds: 3));
    expect(night.done, isTrue);
  });

  testWithGame<TheaterGame>(
      'a sunny summer day: warmer, more colourful, the key\'s warm glow, no night',
      () => lookGame(look: const StoryLook(season: LookId('summer'))),
      (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: const LookId('sunny'))));
    game.update(0.1);
    expect(game.grade.darkness, 0);
    expect(game.grade.air.saturation, greaterThan(1.25));
    expect(game.grade.looks.warm, greaterThan(1.25));
    // The weather's warm light is the rig's edge glow now, no shimmer overlay (plan light-rig).
    expect(game.grade.shownRig.glow, 0xFFFFEFD0);
    expect(game.looks.parts, isEmpty);
    expect(game.effects.playing, isEmpty);
  });

  testWithGame<TheaterGame>(
      'a stormy autumn scene: storm clouds, a downpour and the diagonal lightning now and then',
      () => lookGame(look: const StoryLook(season: LookId('autumn'))),
      (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: const LookId('stormy'))));
    game.update(0.1);
    expect(game.effects.playing, {EffectKind.clouds, EffectKind.rain});
    expect(game.grade.darkness, greaterThan(0.3));
    expect(game.stageLook.thunder, isTrue);
    expect(game.looks.flashes, isEmpty);
    await advance(game, const Duration(milliseconds: 2100));
    final flash = game.looks.flashes.single;
    expect(flash.lightning.shape, BoltShape.diagonal);
  });

  testWithGame<TheaterGame>(
      'a sunset\'s key stands low at the right; a moonlit night and a strong night darken distinctly',
      lookGame, (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(time: const LookId('sunset'))));
    game.update(0.1);
    expect(game.grade.shownRig.key.arc, 175);
    final sunset = game.grade.darkness;
    expect(sunset, inExclusiveRange(0.1, 0.6));
    await game.beginScene(
        1, lookScene('b', SceneLook(time: const LookId('moonlitNight'))));
    game.update(0.1);
    final moonlit = game.grade.darkness;
    expect(game.grade.shownRig.key.moon, isTrue);
    await game.beginScene(
        2,
        lookScene(
            'c',
            SceneLook(
                time: LookIds.night, nightStrength: TimeStrength.strong)));
    game.update(0.1);
    final strong = game.grade.darkness;
    expect(moonlit, closeTo(rigDarkness('moonlitNight'), 1e-6));
    expect(strong, closeTo(rigDarkness('night', NightStrength.strong), 1e-6));
    expect(sunset < moonlit && moonlit < strong, isTrue);
  });

  testWithGame<TheaterGame>(
      '"unbearably boring": less colour, the lame lightning, slow grey clouds',
      () => lookGame(look: const StoryLook(mood: LookId('boring'))),
      (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: const LookId('stormy'))));
    game.update(0.1);
    expect(game.stageLook.variants['lightning'], 'lightning.lame');
    expect(game.stageLook.variants['clouds'], 'clouds.plainGrey');
    expect(game.grade.air.saturation, lessThan(0.8));
    await advance(game, const Duration(milliseconds: 2100));
    expect(game.looks.flashes.single.lightning.shape, BoltShape.zigzag);
  });

  testWithGame<TheaterGame>(
      '"Weather looks: off" removes the tints and keeps the rain and the night',
      () => lookGame(
          look: const StoryLook(mood: LookIds.spooky, season: LookId('autumn')),
          weatherLooks: false), (game) async {
    await game.beginScene(0,
        lookScene('a', SceneLook(weather: LookIds.rainy, time: LookIds.night)));
    game.update(0.1);
    expect(game.effects.playing, contains(EffectKind.rain));
    expect(game.grade.darkness, closeTo(rigDarkness('night'), 1e-6));
    expect(game.grade.air.tint, 0);
    expect(game.grade.looks.vignette, 0);
    expect(game.stageLook.graded, isFalse);
  });

  testWithGame<TheaterGame>(
      'a look step crossfades over its pace; a scene change cuts to its look',
      lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    expect(game.grade.darkness, 0);
    final step = Tracked(game.effect(const LookStep(
        time: LookIds.night,
        nightStrength: TimeStrength.strong,
        pace: ChangePace.slow)));
    await advance(game, const Duration(milliseconds: 900));
    final half = game.grade.darkness;
    expect(half, greaterThan(0.2));
    expect(half, lessThan(0.7));
    expect(step.done, isFalse);
    await advance(game, const Duration(milliseconds: 1000));
    expect(step.done, isTrue);
    expect(game.grade.darkness,
        closeTo(rigDarkness('night', NightStrength.strong), 1e-6));
    expect(game.looks.sceneLook.time, LookIds.night);
    await game.beginScene(1, lookScene('b', SceneLook.plain));
    game.update(0.05);
    expect(game.grade.darkness, 0);
  });

  testWithGame<TheaterGame>(
      'under reduced motion a look step switches at once and still waits its pace',
      lookGame, (game) async {
    game.reduceMotion = true;
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    final step = Tracked(game.effect(const LookStep(weather: LookIds.rainy)));
    game.update(0.016);
    expect(game.effects.playing, contains(EffectKind.rain));
    expect(game.grade.shownRig.skyBand, greaterThan(0));
    await advance(game, const Duration(milliseconds: 500));
    expect(step.done, isFalse);
    await advance(game, const Duration(milliseconds: 700));
    expect(step.done, isTrue);
  });

  testWithGame<TheaterGame>(
      'the thunder and rainbow steps play their variant, else the scene\'s pick',
      () => lookGame(look: const StoryLook(mood: LookIds.spooky)),
      (game) async {
    await game.beginScene(0, lookScene('a', SceneLook(weather: LookIds.clear)));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.weatherThunder));
    await advance(game, const Duration(milliseconds: 100));
    expect(game.looks.flashes.single.lightning.shape, BoltShape.forked);
    // Bolts keep 2.5 s apart (plan weather-renderers).
    await advance(game, const Duration(milliseconds: 2500));
    game.effect(StageEffectStep(EffectIds.weatherThunder,
        variant: LookId('lightning.sheet')));
    await advance(game, const Duration(milliseconds: 100));
    expect(game.looks.flashes.last.lightning.shape, BoltShape.none);
    game.effect(StageEffectStep(EffectIds.weatherRainbow,
        variant: LookId('rainbow.glowing')));
    game.update(0.016);
    expect(game.looks.rainbowShown, isTrue);
    final glowing =
        catalog.rainbowOf(catalog.variant('rainbow', 'rainbow.glowing'));
    expect(glowing.secondaryLean, isTrue);
    expect(game.looks.shownRainbow!.look.secondaryLean, isTrue);
    await game.effect(const StageEffectEnd(effect: EffectIds.weatherRainbow));
    expect(game.looks.rainbowShown, isFalse);
  });

  testWithGame<TheaterGame>(
      'a clouds step draws nothing and darkens the sky\'s top by its variant '
      '(plan weather-renderers)',
      lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    expect(game.grade.cloudBand, 0);
    game.effect(StageEffectStep(EffectIds.weatherClouds,
        variant: LookId('clouds.storm')));
    await advance(game, const Duration(seconds: 2));
    expect(game.effects.playing, {EffectKind.clouds});
    expect(game.effects.back.children.whereType<PositionComponent>(), isEmpty);
    // The storm clouds' band at the step's (default, 0.6) strength.
    final storm = catalog.cloudsOf(catalog.variant('clouds', 'clouds.storm'));
    expect(storm.skyBand, closeTo(0.49, 0.001));
    expect(game.grade.cloudBand, closeTo(storm.skyBand * 0.6, 0.01));
    expect(game.grade.active, isTrue);
    await game.effect(const StageEffectEnd(effect: EffectIds.weatherClouds));
    await advance(game, const Duration(seconds: 2));
    expect(game.grade.cloudBand, 0);
  });

  testWithGame<TheaterGame>(
      'the weather\'s clouds darken the sky\'s top; its rain falls as light',
      lookGame, (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: const LookId('rainy'))));
    await advance(game, const Duration(seconds: 2));
    expect(game.grade.cloudBand, greaterThan(0.2));
    expect(game.weatherState.rain, greaterThan(50));
    // The rain's fields' own target: never under what is alive, and most of it is reached.
    final target = game.weatherState.rainTarget;
    expect(game.weatherState.rain, inInclusiveRange(0.6 * target, target));
    expect(game.effects.back.children.whereType<LitParticles>(), isNotEmpty,
        reason: 'the far rain falls behind the figures');
    expect(game.effects.front.children.whereType<LitParticles>(), isNotEmpty);
  });

  testWithGame<TheaterGame>(
      'a fog step veils the picture and drifts in front; its end lifts it',
      lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    game.effect(StageEffectStep(EffectId('weather:fog')));
    await advance(game, const Duration(seconds: 3));
    expect(game.looks.fogShown, isTrue);
    expect(game.grade.effectFog, greaterThan(0.2));
    expect(game.grade.fogVeil.top, greaterThan(0.05));
    expect(game.effects.front.children.whereType<LitParticles>(), isNotEmpty);
    await game.effect(StageEffectEnd(effect: EffectId('weather:fog')));
    await advance(game, const Duration(seconds: 3));
    expect(game.looks.fogShown, isFalse);
    expect(game.grade.effectFog, closeTo(0, 1e-6));
  });

  testWithGame<TheaterGame>(
      'a bolt lights the stage through the grade\'s flash, then lets go',
      lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook(weather: LookIds.clear)));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.weatherThunder,
        variant: LookId('lightning.forked')));
    var most = 0.0;
    var forks = false;
    for (var i = 0; i < 10; i++) {
      await advance(game, const Duration(milliseconds: 30));
      most = math.max(most, game.grade.boltFlash);
      forks = forks || (game.weatherState.bolt?.forks ?? false);
    }
    expect(most, greaterThan(0.3));
    expect(forks, isTrue);
    await advance(game, const Duration(seconds: 2));
    expect(game.grade.boltFlash, 0);
    expect(game.looks.flashes, isEmpty);
  });

  testWithGame<TheaterGame>(
      'a bolt held back by the gap does not strike in the next scene (code '
      'review)',
      lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook(weather: LookIds.clear)));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.weatherThunder));
    await advance(game, const Duration(milliseconds: 500));
    // Too soon: it waits for the gap.
    game.effect(StageEffectStep(EffectIds.weatherThunder));
    await game.beginScene(1, lookScene('b', SceneLook(weather: LookIds.clear)));
    final before = game.looks.flashes.toSet();
    final struck = <Object>{};
    for (var i = 0; i < 40; i++) {
      await advance(game, const Duration(milliseconds: 100));
      struck.addAll(game.looks.flashes.where((f) => !before.contains(f)));
    }
    expect(struck, isEmpty, reason: 'no bolt in the calm scene');
    expect(game.grade.boltFlash, 0);
  });

  testWithGame<TheaterGame>(
      'a clouds part with a length lets the sky go after it (code review)',
      lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    game.looks.playStream(
        EffectKind.clouds,
        LookId('clouds.storm'),
        EffectLook(
            kind: EffectKind.clouds,
            intensity: 1,
            duration: Duration(seconds: 2)));
    await advance(game, const Duration(milliseconds: 1500));
    expect(game.grade.cloudBand, greaterThan(0.3));
    await advance(game, const Duration(seconds: 3));
    expect(game.grade.cloudBand, 0);
  });

  testWithGame<TheaterGame>(
      'under reduced motion a bolt is one soft flash without forks', lookGame,
      (game) async {
    game.reduceMotion = true;
    await game.beginScene(0, lookScene('a', SceneLook(weather: LookIds.clear)));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.weatherThunder,
        variant: LookId('lightning.forked')));
    await advance(game, const Duration(milliseconds: 100));
    final flash = game.looks.flashes.single;
    expect(flash.strokes, hasLength(1));
    expect(flash.bolt!.forks, isEmpty);
    expect(game.grade.boltFlash, lessThanOrEqualTo(0.5));
  });

  testWithGame<TheaterGame>(
      'a young children\'s storm plays sheet lightning',
      () => TheaterGame(cast: cast, scenes: const [], images: MapImages())
        ..useLooks(catalog, limits: AudienceLimits.youngChildren),
      (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: const LookId('stormy'))));
    await advance(game, const Duration(milliseconds: 2200));
    final flash = game.looks.flashes.single;
    expect(flash.lightning.shape, BoltShape.none);
    expect(flash.bolt, isNull);
  });

  testWithGame<TheaterGame>(
      'a rainbow step mounts one bow of light behind the figures (plan '
      'weather-renderers)',
      lookGame, (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(time: LookId('morning'))));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.weatherRainbow,
        variant: LookId('rainbow.glowing')));
    await advance(game, const Duration(milliseconds: 500));
    final bows = game.looks.back.children.whereType<LightBow>();
    expect(bows, hasLength(1));
    expect(game.lookState.bow.bows, 2);
    expect(game.lookState.bow.drawn, isFalse);
    await advance(game, const Duration(seconds: 3));
    expect(game.lookState.bow.strength, closeTo(1.3, 0.01));
    await game.effect(const StageEffectEnd(effect: EffectIds.weatherRainbow));
    expect(game.lookState.rainbow, isFalse);
    await advance(game, const Duration(seconds: 3));
    expect(game.looks.back.children.whereType<LightBow>(), isEmpty);
  });

  testWithGame<TheaterGame>(
      'rain ending into a clear morning brings a fainter bow by itself, once',
      lookGame, (game) async {
    await game.beginScene(
        0,
        lookScene(
            'a', SceneLook(time: LookId('morning'), weather: LookId('rainy'))));
    await advance(game, const Duration(milliseconds: 200));
    expect(game.lookState.rainbow, isFalse);
    game.looks.change(LookStep(weather: LookIds.clear), seconds: 0.5);
    await advance(game, const Duration(seconds: 3));
    expect(game.lookState.rainbow, isTrue);
    expect(game.lookState.bow.strength, closeTo(0.6, 0.01));
    expect(game.lookState.bow.bows, 1);
    await advance(game, const Duration(seconds: 8));
    expect(game.lookState.rainbow, isFalse, reason: 'it stands 8 s');
    // Once per scene.
    game.looks.change(LookStep(weather: LookId('rainy')), seconds: 0);
    await advance(game, const Duration(milliseconds: 200));
    game.looks.change(LookStep(weather: LookIds.clear), seconds: 0);
    await advance(game, const Duration(milliseconds: 200));
    expect(game.lookState.rainbow, isFalse);
  });

  testWithGame<TheaterGame>('at noon rain ending brings no bow', lookGame,
      (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: LookId('rainy'))));
    await advance(game, const Duration(milliseconds: 200));
    game.looks.change(LookStep(weather: LookIds.clear), seconds: 0);
    await advance(game, const Duration(seconds: 1));
    expect(game.lookState.rainbow, isFalse);
  });

  testWithGame<TheaterGame>(
      'a drawn rainbow glows brighter instead of a bow of light', lookGame,
      (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(time: LookId('morning'))));
    game.update(0.1);
    final boosts = <double>[];
    game.looks
      ..drawnRainbow = (() => const Rect.fromLTWH(200, 100, 600, 300))
      ..setRainbowBoost = boosts.add;
    game.effect(StageEffectStep(EffectIds.weatherRainbow));
    await advance(game, const Duration(seconds: 3));
    expect(game.looks.back.children.whereType<LightBow>(), isEmpty);
    expect(game.lookState.rainbow, isTrue);
    expect(game.lookState.bow.drawn, isTrue);
    expect(boosts.reduce(math.max), greaterThan(1.6));
    expect(boosts.last, inInclusiveRange(1.2, 1.7));
    await game.effect(const StageEffectEnd(effect: EffectIds.weatherRainbow));
    await advance(game, const Duration(seconds: 3));
    expect(boosts.last, 1);
  });

  testWithGame<TheaterGame>(
      'the night and day steps change the time of day; their end brings it back',
      lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.dayToNight));
    // The change of light takes its definition's 2 s (plan effects-round-2).
    await advance(game, const Duration(milliseconds: 2200));
    expect(game.effects.playing, {EffectKind.night});
    expect(game.looks.sceneLook.time, LookIds.night);
    expect(game.grade.darkness, closeTo(rigDarkness('night'), 1e-6));
    await game.effect(const StageEffectEnd(effect: EffectIds.dayToNight));
    await advance(game, const Duration(milliseconds: 1200));
    expect(game.effects.playing, isEmpty);
    expect(game.looks.sceneLook.time, LookIds.day);
    expect(game.grade.darkness, 0);
  });

  testWithGame<TheaterGame>('a rain step plays the variant it names', lookGame,
      (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.weatherRain,
        variant: LookId('rain.drizzle')));
    game.update(0.016);
    expect(game.effects.playing, {EffectKind.rain});
  });

  testWithGame<TheaterGame>(
      'a step\'s rain gives way to the weather\'s again at its end; ending everything brings the weather back',
      lookGame, (game) async {
    await game.beginScene(
        0, lookScene('a', SceneLook(weather: const LookId('stormy'))));
    game.update(0.1);
    expect(game.effects.playing, {EffectKind.clouds, EffectKind.rain});
    game.effect(StageEffectStep(EffectIds.weatherRain,
        variant: LookId('rain.drizzle')));
    game.update(0.016);
    await game.effect(const StageEffectEnd(effect: EffectIds.weatherRain));
    expect(game.effects.playing, {EffectKind.clouds, EffectKind.rain});
    await game.effect(const StageEffectEnd());
    expect(game.effects.playing, {EffectKind.clouds, EffectKind.rain});
    // Ending a stream only the weather plays stops it.
    await game.effect(const StageEffectEnd(effect: EffectIds.weatherRain));
    expect(game.effects.playing, {EffectKind.clouds});
  });

  testWithGame<TheaterGame>(
      'a mood change keeps a step\'s rain playing', lookGame, (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.weatherRain,
        variant: LookId('rain.drizzle')));
    game.update(0.016);
    game.effect(const LookStep(mood: LookIds.spooky));
    await advance(game, const Duration(milliseconds: 100));
    expect(game.effects.playing, {EffectKind.rain});
  });

  testWithGame<TheaterGame>(
      'a time a look step set stays past the night effect\'s end', lookGame,
      (game) async {
    await game.beginScene(0, lookScene('a', SceneLook.plain));
    game.update(0.1);
    game.effect(StageEffectStep(EffectIds.dayToNight));
    await advance(game, const Duration(milliseconds: 1200));
    game.effect(const LookStep(time: LookId('sunrise')));
    await advance(game, const Duration(milliseconds: 1200));
    await game.effect(const StageEffectEnd(effect: EffectIds.dayToNight));
    expect(game.looks.sceneLook.time, const LookId('sunrise'));
  });
}
