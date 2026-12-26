// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

/// How a scene's look resolves (plan scene-looks, T2, Decision 5): every axis from the bundled
/// definitions, the fallbacks, the strengths, the variants' order, the boring look, and the
/// family's "Weather looks: off".

final _catalog = lookCatalogOf({
  for (final f in lookFileNames) f: File('$lookAssetDir/$f').readAsStringSync(),
});

StageLook _resolve(SceneLook look,
        {StoryLook story = StoryLook.plain,
        StoryMood mood = StoryMood.cheerful,
        bool weatherLooks = true}) =>
    resolveSceneLook(look,
        story: story,
        storyMood: mood,
        catalog: _catalog,
        weatherLooks: weatherLooks,
        limits: AudienceLimits.asWritten);

void main() {
  test('a plain scene plays exactly as drawn', () {
    final look = _resolve(SceneLook.plain);
    expect(look.graded, isFalse);
    expect(look.darkness, 0);
    expect(look.grade.grades, isFalse);
    expect(look.sky.grades, isFalse);
    expect(look.clouds, isNull);
    expect(look.rain, isNull);
    expect(look.thunder, isFalse);
    expect(look.fog, 0);
  });

  test('a sunny summer day: brighter, warmer, a golden shimmer', () {
    final look = _resolve(SceneLook(weather: const LookId('sunny')),
        story:
            const StoryLook(mood: LookIds.cheerful, season: LookId('summer')));
    expect(look.graded, isTrue);
    expect(look.grade.saturation, greaterThan(1.3));
    expect(look.grade.warm, greaterThan(1.3));
    expect(look.shimmer, greaterThan(0.8));
    expect(look.variants['sun'], 'sun.bright');
    expect(look.darkness, 0);
  });

  test(
      'a stormy autumn scene: dark, storm clouds, a downpour and the diagonal lightning',
      () {
    final look = _resolve(SceneLook(weather: const LookId('stormy')),
        story: const StoryLook(season: LookId('autumn')));
    expect(look.thunder, isTrue);
    expect(look.lightning.shape, BoltShape.diagonal);
    expect(look.lightning.darkSky, greaterThan(0.3));
    // Autumn picks its rain clouds before the weather's storm clouds (the spike's order).
    expect(look.variants['clouds'], 'clouds.rain');
    final storm = _resolve(SceneLook(weather: const LookId('stormy')));
    expect(storm.variants['clouds'], 'clouds.storm');
    expect(storm.clouds!.speed, 95);
    expect(look.rain!.count, 150);
    expect(look.rain!.slantDeg, 18);
    expect(look.snow, isNull);
    expect(look.grade.level, lessThan(0.8));
    expect(look.grade.warm, greaterThan(1.3)); // autumn's yellows and reds
  });

  test('a sunset: a warm sky region and a low sun on the right', () {
    final look = _resolve(SceneLook(time: const LookId('sunset')));
    expect(look.time, SceneTime.sunset);
    expect(look.night, isFalse);
    expect(look.sky.amount, 0.5);
    expect(look.lowSun!.x, greaterThan(0.9));
    expect(look.darkness, closeTo(0.78 * 0.24, 1e-9));
    expect(look.grade.tintAmount, greaterThan(0.1));
  });

  test('nights: the strength sets the darkness; the moonlit night is cool blue',
      () {
    double dark(TimeStrength s) =>
        _resolve(SceneLook(time: LookIds.night, nightStrength: s)).darkness;
    expect(dark(TimeStrength.soft), closeTo(0.66, 1e-9));
    expect(dark(TimeStrength.normal), closeTo(0.78, 1e-9));
    expect(dark(TimeStrength.strong), closeTo(0.88, 1e-9));
    final moonlit = _resolve(SceneLook(time: const LookId('moonlitNight')));
    expect(moonlit.night, isTrue);
    expect(moonlit.nightColour, 0xFF22335F);
    expect(moonlit.darkness, closeTo(0.78 * 0.9, 1e-9));
    expect(moonlit.bodies.moonFull, isTrue);
    // A spooky night is a little darker, held under the cap.
    final spooky = _resolve(
        SceneLook(
            weather: LookIds.clear,
            time: LookIds.night,
            nightStrength: TimeStrength.strong),
        story: const StoryLook(mood: LookIds.spooky));
    expect(spooky.darkness, greaterThan(0.88));
    expect(spooky.darkness, lessThanOrEqualTo(maxNightDarkness));
  });

  test(
      '"unbearably boring": beige, tiny glows, the lame lightning, slow grey clouds',
      () {
    final look = _resolve(SceneLook(weather: const LookId('stormy')),
        story: const StoryLook(mood: LookId('boring')));
    expect(look.variants['lightning'], 'lightning.lame');
    expect(look.lightning.shape, BoltShape.zigzag);
    expect(look.variants['clouds'], 'clouds.plainGrey');
    expect(look.clouds!.speed, 5);
    expect(look.glow.core, 1);
    expect(look.glow.reach, lessThan(0.3));
    expect(look.bodies.droop, 0.85);
    expect(look.particles, 0.5);
    expect(look.variants['rain'], 'rain.drizzle');
    expect(look.rain!.count, 30); // the drizzle's 60, halved
    // Less colour, but never plain grey (the grade's floor).
    expect(look.grade.saturation, greaterThanOrEqualTo(0.45));
  });

  test(
      'the writer\'s variant comes first, then the mood\'s, the season\'s, the weather\'s',
      () {
    final chosen = _resolve(
        SceneLook(
            weather: const LookId('stormy'),
            variants: const {'lightning': LookId('lightning.sheet')}),
        story: const StoryLook(mood: LookIds.spooky));
    expect(chosen.variants['lightning'], 'lightning.sheet');
    final mood = _resolve(SceneLook(weather: const LookId('stormy')),
        story: const StoryLook(mood: LookIds.spooky));
    expect(mood.variants['lightning'], 'lightning.forked');
    final season = _resolve(SceneLook(weather: const LookId('snowy')),
        story: const StoryLook(season: LookId('winter')));
    expect(season.variants['snow'], 'snow.light');
    final weather = _resolve(SceneLook(weather: const LookId('snowy')));
    expect(weather.variants['snow'], 'snow.heavy');
    // A pick for another renderer is ignored.
    final wrong = _resolve(SceneLook(
        weather: const LookId('stormy'),
        variants: const {'lightning': LookId('clouds.storm')}));
    expect(wrong.variants['lightning'], 'lightning.diagonal');
  });

  test('a scene\'s mood and season override the story\'s', () {
    final look = _resolve(
        SceneLook(
            weather: const LookId('clear'),
            mood: LookIds.calm,
            season: const LookId('winter')),
        story:
            const StoryLook(mood: LookIds.exciting, season: LookId('summer')));
    expect(look.motion, EffectMood.calm);
    expect(look.grade.cool, greaterThan(1.3));
  });

  test('unknown ids play their axis\'s neutral look', () {
    final look = _resolve(
        SceneLook(
            weather: const LookId('volcanic'),
            time: const LookId('midnightSun'),
            mood: const LookId('grumpy')),
        mood: StoryMood.spookyButKind);
    expect(look.graded, isFalse); // the neutral weather
    expect(look.darkness, 0);
    expect(look.time, SceneTime.day);
    expect(look.motion,
        EffectMood.spookyButKind); // the story's mood moves the effects
    final mood = _resolve(SceneLook(weather: LookIds.clear),
        story: const StoryLook(mood: LookId('grumpy')));
    expect(mood.grade.grades, isFalse);
  });

  test(
      '"Weather looks: off" keeps the rain, the thunder and the night, not the tints',
      () {
    final on = _resolve(
        SceneLook(weather: const LookId('stormy'), time: LookIds.night),
        story: const StoryLook(mood: LookIds.spooky, season: LookId('autumn')));
    final off = _resolve(
        SceneLook(weather: const LookId('stormy'), time: LookIds.night),
        story: const StoryLook(mood: LookIds.spooky, season: LookId('autumn')),
        weatherLooks: false);
    expect(on.graded, isTrue);
    expect(off.graded, isFalse);
    expect(off.rain, isNotNull);
    expect(off.rain!.tint, 0);
    expect(off.clouds, isNotNull);
    expect(off.cloudTint, 0);
    expect(off.thunder, isTrue);
    expect(off.darkness, closeTo(0.78, 1e-9)); // no spooky darkening
    expect(off.grade.tintAmount, 0);
    expect(off.grade.vignette, 0);
    expect(off.glow.strength, 1);
    expect(on.grade.tintAmount, greaterThan(0.2));
    final foggy =
        _resolve(SceneLook(weather: LookIds.foggy), weatherLooks: false);
    expect(foggy.fog, 0);
  });

  test('a look step changes only the axes it names', () {
    final scene = SceneLook(
        weather: LookIds.rainy,
        time: LookIds.day,
        lightOn: const RoleId('fox'),
        mood: LookIds.calm);
    final after = lookAfter(
        scene,
        const LookStep(
            time: LookIds.night, nightStrength: TimeStrength.strong));
    expect(after.time, LookIds.night);
    expect(after.nightStrength, TimeStrength.strong);
    expect(after.weather, LookIds.rainy);
    expect(after.mood, LookIds.calm);
    expect(after.lightOn, const RoleId('fox'));
  });

  test('a step\'s own variant wins over the scene\'s pick', () {
    final look = _resolve(SceneLook(weather: const LookId('stormy')));
    expect(
        stepVariant(
                _catalog, look, 'lightning', const LookId('lightning.forked'),
                limits: AudienceLimits.asWritten)!
            .id,
        'lightning.forked');
    expect(
        stepVariant(_catalog, look, 'lightning', null,
                limits: AudienceLimits.asWritten)!
            .id,
        'lightning.diagonal');
    expect(
        stepVariant(_catalog, look, 'rainbow', const LookId('clouds.storm'),
                limits: AudienceLimits.asWritten)!
            .id,
        'rainbow.bright');
  });

  group('the audience\'s limits (plan audience-setting)', () {
    test('child: every scary variant plays its gentle one, softer flashes', () {
      final scary = [
        for (final id
            in _catalog.variantIds('lightning') + _catalog.variantIds('clouds'))
          if (_catalog.find(DefinitionAxis.variant, id)!.scary) id
      ];
      expect(
          scary,
          containsAll(
              ['lightning.diagonal', 'lightning.forked', 'clouds.storm']));
      for (final id in scary) {
        final renderer = id.split('.').first;
        final gentle =
            _catalog.forAudience(renderer, id, AudienceLimits.youngChildren);
        expect(gentle, isNot(id), reason: id);
        expect(_catalog.find(DefinitionAxis.variant, gentle)!.scary, isFalse,
            reason: id);
        expect(
            _catalog.forAudience(renderer, id, AudienceLimits.asWritten), id);
      }
      final look = resolveSceneLook(
          SceneLook(
              weather: const LookId('stormy'),
              variants: const {'lightning': LookId('lightning.forked')}),
          catalog: _catalog,
          limits: limitsFor(StoryAudience.child));
      expect(look.variants['lightning'], 'lightning.sheet');
      expect(look.variants['clouds'], 'clouds.rain');
      expect(look.lightning.flash, lessThanOrEqualTo(0.6));
      expect(look.lightning.sharp, isFalse);
      expect(look.lightning.darkSky, lessThanOrEqualTo(0.2));
      // A step asking for the forked lightning plays the sheet lightning too.
      expect(
          stepVariant(
                  _catalog, look, 'lightning', const LookId('lightning.forked'),
                  limits: AudienceLimits.youngChildren)!
              .id,
          'lightning.sheet');
    });

    test('the young children\'s flash: at most 0.6, no snap-on, a lighter sky',
        () {
      const bright = LightningLook(
          shape: BoltShape.forked, flash: 0.9, sharp: true, darkSky: 0.45);
      final soft = AudienceLimits.youngChildren.lightning(bright);
      expect(soft.flash, 0.6);
      expect(soft.sharp, isFalse);
      expect(soft.darkSky, 0.2);
      expect(soft.shape, BoltShape.forked);
      final same = AudienceLimits.asWritten.lightning(bright);
      expect((same.flash, same.sharp, same.darkSky), (0.9, true, 0.45));
    });

    test('teen and adult play as written; an unknown audience as child', () {
      for (final audience in [StoryAudience.teen, StoryAudience.adult]) {
        final look = resolveSceneLook(
            SceneLook(
                weather: const LookId('stormy'),
                variants: const {'lightning': LookId('lightning.forked')}),
            catalog: _catalog,
            limits: limitsFor(audience));
        expect(look.variants['lightning'], 'lightning.forked');
        expect(look.lightning.flash, 0.8);
        expect(look.lightning.sharp, isTrue);
      }
      expect(limitsFor(const StoryAudience('grown-ups-plus')),
          same(AudienceLimits.youngChildren));
      expect(
          limitsFor(StoryAudience.child), same(AudienceLimits.youngChildren));
    });

    test('a gentle variant of another renderer is not taken', () {
      final catalog = lookCatalogOf({
        'variants.json':
            '''{"format": "kritzel-theater.looks", "version": 1, "definitions": [
          {"id": "lightning.scary", "axis": "variant", "renderer": "lightning", "labels": {"de": "x", "en": "x"}, "writerHint": "x", "default": true, "scary": true, "gentle": "clouds.soft"},
          {"id": "clouds.soft", "axis": "variant", "renderer": "clouds", "labels": {"de": "x", "en": "x"}, "writerHint": "x"}
        ]}''',
      });
      expect(
          catalog.forAudience(
              'lightning', 'lightning.scary', AudienceLimits.youngChildren),
          'lightning.scary');
    });
  });
}
