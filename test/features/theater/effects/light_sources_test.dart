// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show EffectId, resolveEffect;
import 'package:kritzel_theater/features/stories/writing/domain/effect_menu_text.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show lightColourOf;
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';
import 'package:kritzel_theater/features/theater/effects/domain/indoors.dart'
    show isIndoors;
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart'
    show Practical, arcOfPlace, darkFade, placeOfArc;
import 'package:kritzel_theater/features/theater/effects/domain/light_source_look.dart'
    show sourceWordOf;
import 'package:kritzel_theater/features/theater/effects/domain/light_tint.dart'
    show TintContext;
import 'package:kritzel_theater/features/theater/effects/domain/practical_choice.dart'
    show PracticalCandidate, choosePracticals, lightLevelAt, shareFireLight;

/// The light sources by colour temperature (plan light-sources-and-shapes, T1): the source
/// table, the tint order, the key's arc from a drawn body, the choice of six practicals, the
/// indoor rule, the dark fade and the new definitions (offered to the stage, not yet to the
/// writer).
LookCatalog _shipped() => lookCatalogOf({
      for (final f in lookFileNames)
        f: File('$lookAssetDir/$f').readAsStringSync(),
    });

void main() {
  final catalog = _shipped();

  group('the source table', () {
    test('holds the plan\'s values', () {
      final t = builtInLightSources;
      expect({
        for (final MapEntry(:key, :value) in t.entries)
          key: (value.kelvin, value.radius, value.inner, value.flicker),
      }, {
        'light': (4500, 0.5, 0.35, SourceFlicker.none),
        'candle': (1900, 0.34, 0.35, SourceFlicker.soft),
        'fire': (2000, 0.55, 0.35, SourceFlicker.normal),
        'lamp': (2800, 0.6, 0.35, SourceFlicker.none),
        'cool': (5000, 0.6, 0.35, SourceFlicker.none),
        'torch': (6000, 0.17, 0.5, SourceFlicker.none),
        'moon': (4100, 0.5, 0.35, SourceFlicker.none),
        'lightning': (20000, 2.0, 0.35, SourceFlicker.flashes),
        'magic': (null, 0.2, 0.35, SourceFlicker.pulse),
        'star': (9000, 0.02, 0.2, SourceFlicker.breathing),
        'window': (2800, 0.22, 0.8, SourceFlicker.none),
      });
      expect(t['torch']!.radiusY, 0.26);
      expect(t['torch']!.spot, isTrue);
      expect(t['lamp']!.radiusMax, 0.85);
      expect(t['lamp']!.pool, isTrue);
      expect(t['candle']!.colour, 0xFFFFBB73);
      expect(t['cool']!.colour, 0xFFFFECDD);
      expect(t['moon']!.colour, 0xFFC9D9FF);
    });

    test(
        'the bundled sources are the built-in table, and the indoor words load',
        () {
      expect(catalog.notes, isEmpty);
      for (final MapEntry(:key, :value) in builtInLightSources.entries) {
        expect(catalog.lightSources[key], value, reason: key);
      }
      expect(catalog.indoorWords, containsAll(['room', 'kitchen', 'höhle']));
    });

    test('a word finds its source; other_light lights as a cool lamp', () {
      expect(sourceWordOf('light:candle'), 'candle');
      expect(sourceWordOf('light:torch:hard'), 'torch');
      expect(sourceWordOf('other_light'), 'cool');
      expect(sourceWordOf('otherLight'), 'cool');
      expect(sourceWordOf('rainbow'), 'light');
      expect(sourceWordOf(null), 'light');
      expect(catalog.lightSource('lamp').kelvin, 2800);
    });

    test('a drawn lamp grows with its drawing up to its largest radius', () {
      final lamp = builtInLightSources['lamp']!;
      expect(lamp.drawnRadius(0.1), 0.6);
      expect(lamp.drawnRadius(0.4), 0.8);
      expect(lamp.drawnRadius(0.9), 0.85);
      expect(builtInLightSources['fire']!.drawnRadius(0.9), 0.55);
    });

    test('a candle flickers 12 %, a fire 25 %, a lamp not at all', () {
      double low(LightSourceLook s) {
        var m = 1.0;
        for (var t = 0.0; t < 6; t += 0.01) {
          final v = s.flickerAt(t);
          if (v < m) m = v;
        }
        return m;
      }

      expect(low(builtInLightSources['lamp']!), 1);
      expect(low(builtInLightSources['candle']!), closeTo(0.88, 0.02));
      expect(low(builtInLightSources['fire']!), closeTo(0.75, 0.03));
    });
  });

  group('the tint order', () {
    TintContext ctx({String? preset, String? glow, String? mood}) => (
          glow: glow,
          preset: preset,
          mood: mood,
          weather: 'clear',
          time: 'noon',
          source: 'role',
        );
    final rules = catalog.tintRules;

    test('a bare light is neutral (4500 K), no longer warm', () {
      final c = lightColourOf(rules, ctx());
      expect(c.tint, isNull);
      expect(c.colour, 0xFFFFF1E4);
    });

    test('a preset plays its source\'s Kelvin: the moon cool, a candle warm',
        () {
      expect(
          lightColourOf(rules, ctx(preset: 'light:moon')).colour, 0xFFC9D9FF);
      expect(
          lightColourOf(rules, ctx(preset: 'light:candle')).colour, 0xFFFFBB73);
      expect(
          lightColourOf(rules, ctx(preset: 'light:torch')).colour, 0xFFFFF9F2);
    });

    test('a tint word wins over the Kelvin, the Kelvin over the source', () {
      final c = lightColourOf(rules, ctx(preset: 'light:candle'),
          tint: 'blue', kelvin: 6000);
      expect(c.tint, 'blue');
      final k = lightColourOf(rules, ctx(preset: 'light:candle'), kelvin: 6000);
      expect(k.colour, kelvinColour(6000, toWhite: 0.4));
      expect(
          lightColourOf(rules, ctx(preset: 'light:candle', glow: 'green')).tint,
          'green');
    });

    test('the scene\'s rules still colour a light without a source', () {
      expect(lightColourOf(rules, ctx(mood: 'spooky')).tint, 'cold');
      expect(lightColourOf(rules, ctx(preset: 'light:sun')).tint, 'golden');
      expect(lightColourOf(rules, ctx(preset: 'light:magic')).tint, 'changing');
    });
  });

  test('arcOfPlace: left, top and right', () {
    expect(arcOfPlace(0, 1), closeTo(0, 0.01));
    expect(arcOfPlace(0.5, 0), closeTo(90, 0.01));
    expect(arcOfPlace(1, 1), closeTo(180, 0.01));
    expect(arcOfPlace(0.1, 0.2), lessThan(70));
    expect(arcOfPlace(0.85, 0.1), closeTo(120, 10));
    // placeOfArc goes along the sun's path: the horizons, overhead, and on in order.
    expect(arcOfPlace(placeOfArc(0).x, placeOfArc(0).y), closeTo(0, 8));
    expect(arcOfPlace(placeOfArc(90).x, placeOfArc(90).y), closeTo(90, 0.01));
    expect(arcOfPlace(placeOfArc(180).x, placeOfArc(180).y), closeTo(180, 8));
    var last = -1.0;
    for (var a = 5.0; a < 180; a += 5) {
      final p = placeOfArc(a), arc = arcOfPlace(p.x, p.y);
      expect(arc, greaterThan(last), reason: '$a');
      last = arc;
    }
    expect(placeOfArc(90).y, lessThan(0.15));
    expect(placeOfArc(-10).y, greaterThan(1));
  });

  group('six practicals out of more', () {
    PracticalCandidate c(String name, double strength, double r) => (
          name: name,
          practical:
              Practical(x: 0.5, y: 0.5, rx: r, ry: r, strength: strength),
        );

    test(
        'the strongest by strength × area keep lighting, the rest keep their halo',
        () {
      final all = [
        c('a', 0.9, 0.1),
        c('b', 0.5, 0.6),
        c('c', 0.8, 0.4),
        c('d', 0.2, 0.2),
        c('e', 0.9, 0.3),
        c('f', 0.6, 0.3),
        c('g', 0.4, 0.5),
        c('h', 0.05, 0.1),
      ];
      final chosen = choosePracticals(all);
      expect(chosen.lit.map((p) => p.name), ['b', 'c', 'g', 'e', 'f', 'a']);
      expect(chosen.haloOnly, ['d', 'h']);
    });

    test('six or fewer all light; a light without strength asks for nothing',
        () {
      final chosen = choosePracticals([c('a', 0.5, 0.2), c('b', 0, 0.3)]);
      expect(chosen.lit.map((p) => p.name), ['a']);
      expect(chosen.haloOnly, isEmpty);
    });
  });

  test('fires beside each other share their light, a lone one keeps it', () {
    PracticalCandidate at(String name, double x, [double strength = 0.9]) => (
          name: name,
          practical: Practical(
              x: x, y: 0.7, rx: 0.6, ry: 0.6, strength: strength, inner: 0.15),
        );
    double most(List<PracticalCandidate> lights) => [
          for (var x = 0.0; x <= 1; x += 0.02)
            lightLevelAt([for (final l in lights) l.practical], x, 0.7)
        ].reduce((a, b) => a > b ? a : b);

    final lone = [at('fire:a', 0.3), at('lamp', 0.95, 0.5)];
    expect(shareFireLight(lone).first.practical.strength, closeTo(0.9, 1e-9));
    for (final fires in [
      [at('fire:a', 0.5), at('fire:b', 0.5)],
      [at('fire:a', 0.4), at('fire:b', 0.55)],
      [for (var i = 0; i < 6; i++) at('fire:$i', 0.35 + 0.05 * i)],
    ]) {
      expect(most(fires), greaterThan(1.3), reason: 'it would burn out');
      expect(most(shareFireLight(fires)), inInclusiveRange(0.7, 1.2));
    }
    // A lamp keeps its light; the fire at it gives way.
    final lamp = shareFireLight([at('lamp', 0.5, 0.7), at('fire:a', 0.5)]);
    expect(lamp.first.practical.strength, 0.7);
    expect(lamp.last.practical.strength, closeTo(0.9 / 1.7, 1e-9));
  });

  test('the indoor rule: the dark room, pitch black or a setting word', () {
    expect(isIndoors('darkRoom', const []), isTrue);
    expect(isIndoors('pitchBlack', const []), isTrue);
    expect(isIndoors('night', const []), isFalse);
    final words = catalog.indoorWords;
    expect(isIndoors('night', const ['A cosy kitchen'], indoorWords: words),
        isTrue);
    expect(isIndoors('noon', const ['the castle hall'], indoorWords: words),
        isTrue);
    expect(isIndoors('noon', const ['Eine dunkle Höhle'], indoorWords: words),
        isTrue);
    expect(
        isIndoors('noon', const ['a meadow under a rainbow'],
            indoorWords: words),
        isFalse);
    // A word inside another doesn't count (a "showroom" is a room, "mushroom" isn't).
    expect(isIndoors('noon', const ['mushrooms'], indoorWords: words), isFalse);
  });

  test('darkFade: 1 at the light, 0.70, 0.28, 0.06 and 0 along the reach', () {
    expect(darkFade(0, 4), 1);
    expect(darkFade(0.25, 4), closeTo(0.70, 0.01));
    expect(darkFade(0.5, 4), closeTo(0.28, 0.01));
    expect(darkFade(0.75, 4), closeTo(0.06, 0.01));
    expect(darkFade(1, 4), 0);
  });

  group('the new definitions', () {
    test(
        'light:torch, light:cool, light:lightning and the shapes side and patch resolve',
        () {
      final v = catalog.effects;
      for (final id in ['light:torch', 'light:cool', 'light:lightning']) {
        expect(v.entry(EffectId(id)), isNotNull, reason: id);
      }
      expect(
          resolveEffect('torch', v)!.entry?.id, const EffectId('light:torch'));
      expect(resolveEffect('flashlight', v)!.entry?.id,
          const EffectId('light:torch'));
      expect(resolveEffect('burning torch', v)!.entry?.id,
          const EffectId('light:fire'));
      final side = resolveEffect('light shape:side from:left', v)!;
      expect(side.settings.word('shape'), 'side');
      expect(side.settings.word('from'), 'left');
      final patch =
          resolveEffect('light:lamp shape:patch kelvin:2800 radius:0.4', v)!;
      expect(patch.settings.word('shape'), 'patch');
      expect(patch.settings.number('kelvin'), 2800);
      expect(patch.settings.number('radius'), 0.4);
      final beam = resolveEffect('light:torch beam:visible', v)!;
      expect(beam.settings.word('beam'), 'visible');
    });

    test(
        'light:star: its presets are details, its three settings stand alone, '
        'its words name it in German and English (owner, 2026-12-30)', () {
      final v = catalog.effects;
      final star = v.entry(const EffectId('light:star'))!;
      expect(star.settings.keys, ['stars', 'shine', 'starlight']);
      expect(star.settings['stars']!.values, ['few', 'some', 'many']);
      expect(star.settings['shine']!.values, ['faint', 'twinkling', 'shining']);
      expect(star.settings['starlight']!.values, ['yes', 'no']);
      expect(star.details.keys,
          containsAll(['faint', 'twinkling', 'starry', 'shining']));
      expect(catalog.effectPartsOf(const EffectId('light:star')).single,
          {'renderer': 'stars'});
      ({String? stars, String? shine, String? starlight}) read(String text) {
        final r = resolveEffect(text, v)!;
        expect(r.entry?.id, const EffectId('light:star'), reason: text);
        expect(r.unknownTail, isEmpty, reason: text);
        return (
          stars: r.settings.word('stars'),
          shine: r.settings.word('shine'),
          starlight: r.settings.word('starlight'),
        );
      }

      expect(read('light:star:faint'),
          (stars: null, shine: 'faint', starlight: null));
      expect(read('light:star:twinkling'),
          (stars: null, shine: 'twinkling', starlight: null));
      expect(read('light:star:starry'),
          (stars: 'many', shine: 'twinkling', starlight: null));
      expect(read('light:star:shining'),
          (stars: 'many', shine: 'shining', starlight: 'yes'));
      expect(read('light:star stars:few shine:shining starlight:yes'),
          (stars: 'few', shine: 'shining', starlight: 'yes'));
      expect(read('light:star:starry stars:some'),
          (stars: 'some', shine: 'twinkling', starlight: null));
      for (final text in [
        'starry sky',
        'Sternenhimmel',
        'sky full of stars starry'
      ]) {
        expect(read(text).stars, 'many', reason: text);
      }
      for (final text in ['twinkling stars', 'funkelnde Sterne']) {
        expect(read(text).shine, 'twinkling', reason: text);
      }
      expect(read('leuchtende Sterne'),
          (stars: 'many', shine: 'shining', starlight: 'yes'));
      expect(read('viele Sterne').stars, 'many');
      expect(read('stars'), (stars: null, shine: null, starlight: null));
      // A text that names the night keeps turning the scene to night (the night brings its
      // own stars): no alias of the stars holds a time's word.
      for (final text in ['starry night', 'night stars', 'Sternennacht']) {
        expect(resolveEffect(text, v)?.entry?.id,
            isNot(const EffectId('light:star')),
            reason: text);
      }
      expect(resolveEffect('starry night', v)!.entry?.id.id, contains('night'));
      // The other star words keep their effects.
      expect(resolveEffect('rising stars', v)!.entry?.id,
          const EffectId('magic:rising-stars'));
      // The writer is offered the settings.
      final menu = describeEffectMenu(catalog.writerEffects);
      expect(
          menu,
          contains('stars few/some/many; shine faint/twinkling/shining; '
              'starlight yes/no'));
    });

    test('the writer is offered them (plan writer-lights)', () {
      final writer = catalog.writerEffects;
      for (final id in ['light:torch', 'light:cool', 'light:lightning']) {
        expect(writer.entry(EffectId(id)), isNotNull, reason: id);
      }
      final light = writer.entry(const EffectId('light'))!;
      expect(light.settings.keys,
          containsAll(['kelvin', 'from', 'radius', 'beam']));
      expect(light.settings['shape']!.values,
          ['wash', 'pool', 'glow', 'beam', 'side', 'patch']);
      final menu = describeEffectMenu(writer, cap: 100000);
      for (final word in [
        'torch (',
        'cool (',
        'lightning (',
        'kelvin 1000-20000',
        'from left/right/above',
        'beam hidden/visible',
      ]) {
        expect(menu, contains(word), reason: word);
      }
      expect(menu, contains('shape wash/pool/glow/beam/side/patch;'));
    });

    test(
        'the hand torch\'s words name it for the writer; a burning torch is fire',
        () {
      final writer = catalog.writerEffects;
      for (final word in [
        'torch',
        'flashlight',
        'torchlight',
        'taschenlampe'
      ]) {
        expect(resolveEffect(word, writer)?.entry?.id,
            const EffectId('light:torch'),
            reason: word);
      }
      expect(resolveEffect('burning torch', writer)!.entry?.id,
          const EffectId('light:fire'));
      expect(resolveEffect('lamp', writer)!.entry?.id,
          const EffectId('light:lamp'));
    });
  });

  test(
      'every light effect the committed stories use, with the practical it gives',
      () {
    final ids = <String>{};
    final pattern = RegExp(r'"effect":\s*"(light[^"]*)"');
    for (final dir in ['assets/samples/stories', 'test/fixtures/stories']) {
      for (final f in Directory(dir).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        for (final m in pattern.allMatches(f.readAsStringSync())) {
          ids.add(m.group(1)!);
        }
      }
    }
    // id → the source it lights as, its radius (share of the stage height) and inner edge; the
    // colour comes from the source's Kelvin (or the tint word in the id).
    const expected = {
      'light': ('light', 0.5, 0.35),
      'light:lamp:cold': ('lamp', 0.6, 0.35),
    };
    expect(ids, expected.keys.toSet());
    for (final MapEntry(key: id, value: (word, radius, inner))
        in expected.entries) {
      expect(catalog.effects.entry(EffectId(id.split(':').take(2).join(':'))),
          isNotNull,
          reason: id);
      final look = catalog.lightSource(sourceWordOf(id));
      expect(sourceWordOf(id), word, reason: id);
      expect(look.radius, radius, reason: id);
      expect(look.inner, inner, reason: id);
    }
  });
}
