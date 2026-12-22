// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/domain/request_limits.dart';

import 'package:kritzel_theater/features/theater/looks/domain/look_definition.dart'
    show DefinitionAxis;
import 'package:kritzel_theater/features/theater/looks/domain/look_values.dart'
    show particlesFrom;

import 'toolkit_eval.dart';

/// The toolkit eval without a key (plan looks-spike, T5): its scenes, requests and scoring.
void main() {
  final lib = toolkitLibrary();
  final scenes = lookScenes();

  test('twelve scenes: eight from the stored stories, four written', () {
    expect(scenes, hasLength(12));
    expect(scenes.where((s) => s.source != 'written'), hasLength(8));
    expect({for (final s in scenes) s.id}, hasLength(12));
    for (final s in scenes) {
      expect(s.text, isNotEmpty, reason: s.id);
      expect(s.roles, isNotEmpty, reason: s.id);
      expect(toneMood.keys, contains(s.tone), reason: s.id);
    }
  });

  test('every request stays in the gateway limits, portable schema included',
      () {
    for (final tightened in [false, true]) {
      for (final s in scenes) {
        checkRequestLimits(toolkitRequest(lib, s, tightened: tightened));
      }
    }
  });

  test('the instructions name every id of every axis and every variant', () {
    final text = toolkitInstructions(lib);
    for (final axis in [
      DefinitionAxis.time,
      DefinitionAxis.season,
      DefinitionAxis.weather,
      DefinitionAxis.mood,
      DefinitionAxis.toolkit,
    ]) {
      for (final id in lib.ids(axis)) {
        expect(text, contains('- $id:'), reason: '${axis.name} $id');
      }
    }
    for (final r in variantRenderers) {
      for (final id in lib.variantIds(r)) {
        expect(text, contains(id));
      }
    }
    expect(
        toolkitInstructions(lib, tightened: true), contains('Rules learned'));
  });

  Map<String, Object?> answer({
    String mood = 'spooky',
    List<Object?> washes = const [],
    List<Object?> particles = const [],
    String lightning = 'auto',
  }) =>
      {
        'time': 'moonlitNight',
        'nightStrength': 'normal',
        'season': 'none',
        'weather': 'foggy',
        'mood': mood,
        'variants': {
          for (final r in variantRenderers) r: 'auto',
          'lightning': lightning,
        },
        'rainbow': false,
        'magicGlow': {'target': '', 'hint': 'none'},
        'washes': washes,
        'particles': particles,
        'why': 'Moonlit and a little spooky.',
      };

  final moonlit = scenes.firstWhere((s) => s.id == 'moonlit');

  test('a clean answer scores clean and fits its tone', () {
    final s = scoreLook(lib, moonlit, answer());
    expect(s.clean, isTrue, reason: s.problems.join('; '));
    expect(s.moodFitsTone, isTrue);
    expect(s.weatherFitsTone, isTrue);
  });

  test('unknown ids, values out of range and too many uses are found', () {
    final wash = {
      'preset': 'custom',
      'colours': ['#112233', 'blue'],
      'region': 'stage',
      'motion': 'still',
      'blend': 'tint',
      'strength': 0.9,
      'speed': 2,
      'target': '',
      'why': '',
    };
    final s = scoreLook(
        lib,
        moonlit,
        answer(
            mood: 'grumpy',
            lightning: 'lightning.purple',
            washes: [wash, wash, wash]));
    expect(s.clean, isFalse);
    expect(s.unknownIds, 2);
    expect(s.outOfRange, 3);
    expect(s.badColours, 3);
    expect(s.tooManyTools, isTrue);
    expect(scoreLook(lib, moonlit, {'time': 'day'}).valid, isFalse);
  });

  test('the lab gets the answer with its roles and toolkit uses', () {
    final look = labLook(
        moonlit,
        answer(particles: [
          {
            'preset': 'particles.hearts',
            'shape': 'heart',
            'colours': ['#FF6699'],
            'source': 'role',
            'from': moonlit.roles.first,
            'to': '',
            'speed': 200,
            'directionDeg': -1,
            'rate': 12,
            'reach': 500,
            'spread': 40,
            'gravity': -50,
            'size': 40,
            'burst': true,
            'why': 'love',
          }
        ]));
    expect(look['roles'], moonlit.roles);
    expect(look['variants'], isEmpty);
    final use = (look['toolkit']! as List).single as Map<String, Object?>;
    expect(use['from'], moonlit.roles.first);
    expect(use['to'], isNull);
    final particles = use['particles']! as Map<String, Object?>;
    expect(particles['directionDeg'], isNull);
    expect(particles.containsKey('preset'), isFalse);
    expect(particlesFrom(particles).shape.name, 'heart');
  });
}
