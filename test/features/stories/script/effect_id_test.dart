// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

void main() {
  group('EffectId', () {
    test('accepts one to five segments, general to specific', () {
      for (final id in [
        'light',
        'weather:storm',
        'weather:storm:rain',
        'weather:storm:rain:lightning',
        'transition:day-to-night',
        'a:b:c:d:e',
        'magic:rising-stars',
      ]) {
        expect(EffectId(id).wellFormed, isTrue, reason: id);
      }
    });

    test('rejects malformed ids', () {
      for (final id in [
        '',
        'Weather:rain',
        'weather:',
        ':rain',
        'weather::rain',
        'a:b:c:d:e:f',
        'weather:day_to_night',
        'weather:-rain',
        'weather:rain-',
        'weather:1rain',
        'x' * 81,
      ]) {
        expect(EffectId(id).wellFormed, isFalse, reason: id);
      }
    });

    test('knows its category, word, parent and segments', () {
      const id = EffectId('weather:storm:rain');
      expect(id.category, 'weather');
      expect(id.word, 'rain');
      expect(id.parent, const EffectId('weather:storm'));
      expect(id.parent!.parent, const EffectId('weather'));
      expect(const EffectId('weather').parent, isNull);
      expect(id.segments, ['weather', 'storm', 'rain']);
      expect(id.startsWith(const EffectId('weather:storm')), isTrue);
      expect(id.startsWith(const EffectId('weather:sto')), isFalse);
    });

    test('repairs the form only', () {
      expect(EffectId.repaired('Transition:dayToNight'),
          const EffectId('transition:day-to-night'));
      expect(EffectId.repaired(' Weather : Heavy rain '),
          const EffectId('weather:heavy-rain'));
      expect(EffectId.repaired('weather:rain_storm'),
          const EffectId('weather:rain-storm'));
      expect(EffectId.repaired('weather:!!'), isNull);
    });
  });

  group('EffectSettings', () {
    test('checks names and values', () {
      expect(EffectSettings.isWellFormedName('flicker'), isTrue);
      expect(EffectSettings.isWellFormedName('Flicker'), isFalse);
      expect(EffectSettings.isWellFormedName('a' * 41), isFalse);
      expect(EffectSettings.isWellFormedValue('tint', 'red'), isTrue);
      expect(EffectSettings.isWellFormedValue('tint', ''), isFalse);
      expect(EffectSettings.isWellFormedValue('tint', 'x' * 41), isFalse);
      expect(EffectSettings.isWellFormedValue('more', 'x' * 41), isTrue);
      expect(EffectSettings.isWellFormedValue('size', 0.4), isTrue);
      expect(EffectSettings.isWellFormedValue('size', double.nan), isFalse);
      expect(EffectSettings.isWellFormedValue('size', true), isFalse);
    });

    test('compares by value', () {
      expect(EffectSettings({'tint': 'red', 'size': 2}),
          EffectSettings({'size': 2, 'tint': 'red'}));
      expect(EffectSettings({'tint': 'red'}).word('tint'), 'red');
      expect(EffectSettings({'size': 2}).number('size'), 2);
    });
  });
}
