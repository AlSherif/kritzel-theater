// SPDX-License-Identifier: AGPL-3.0-or-later

// The light and glow tag categories (plan glow-tags, Decision 1) and their one reading,
// LightTags (plan review-fixes-lighting-looks, F2).

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

void main() {
  test('light and glow are figure categories with fixed words', () {
    expect(TagCategory.figureCategories,
        containsAll([TagCategory.lightsource, TagCategory.glow]));
    expect(TagCategory.drawingCategories,
        isNot(contains(TagCategory.lightsource)));
    expect(TagCategory.lightCategories,
        [TagCategory.lightsource, TagCategory.glow]);
    expect(TagCategory.lightsource.fixedWords, [
      'sun', 'moon', 'star', 'lamp', 'candle', 'fire', 'window', 'rainbow', //
      'magic', 'other_light',
    ]);
    expect(TagCategory.glow.fixedWords, [
      'optional', 'warm', 'golden', 'white', 'silver', 'blue', 'green', //
      'pink', 'purple', 'red', 'changing', 'yellow', 'orange', 'colourful', //
      'cold',
    ]);
    expect(TagCategory.byId('light'), TagCategory.lightsource);
    expect(TagCategory.byId('glow'), TagCategory.glow);
  });

  test('an answer\'s light words become their ids; others stay as written', () {
    final tags = TagSet.fromAnswer({
      'light': ['Other light', 'lantern'],
      'glow': ['Optional', 'golden'],
      'shine': ['yes'],
    });
    expect(tags.words[TagCategory.lightsource], ['other_light', 'lantern']);
    expect(tags.words[TagCategory.glow], ['optional', 'golden']);
    expect(tags.extra, {
      'shine': ['yes']
    });
  });

  test(
      'a stored light word reads as a light source and is written back as one '
      '(plan effects-round-2, T6)', () {
    final prefixed = TagSet.fromPrefixed(['light:lamp', 'glow:warm']);
    expect(prefixed.words[TagCategory.lightsource], ['lamp']);
    expect(prefixed.prefixed, ['lightsource:lamp', 'glow:warm']);
    final answered = TagSet.fromAnswer({
      'light': ['Lamp'],
      'lightsource': ['window'],
    });
    expect(answered.words[TagCategory.lightsource], ['lamp', 'window']);
    expect(TagCategory.byId('light'), TagCategory.lightsource);
    expect(TagCategory.byId('lightsource'), TagCategory.lightsource);
    expect(LightTags.of(prefixed), LightTags('lamp', glow: ['warm']));
  });

  test('the glow words name the writer\'s tints', () {
    expect(TagCategory.glow.fixedWords,
        containsAll(['yellow', 'orange', 'colourful', 'cold']));
  });

  test('the new categories come after the older ones in prefixed order', () {
    final tags = TagSet({
      TagCategory.glow: ['warm'],
      TagCategory.lightsource: ['lamp'],
      TagCategory.kind: ['lamp'],
    });
    expect(tags.prefixed, ['kind:lamp', 'lightsource:lamp', 'glow:warm']);
  });

  test('a set takes some categories\' words from another', () {
    final mine = TagSet({
      TagCategory.kind: ['lamp'],
      TagCategory.lightsource: ['lamp'],
    }, extra: {
      'shine': ['yes']
    });
    final ai = TagSet({
      TagCategory.lightsource: ['window'],
      TagCategory.glow: ['optional'],
      TagCategory.mood: ['calm'],
    });
    final taken = mine.withCategoriesFrom(ai, TagCategory.lightCategories);
    expect(taken.prefixed,
        ['kind:lamp', 'lightsource:window', 'glow:optional', 'shine:yes']);
    expect(taken.sameIn(ai, TagCategory.lightCategories), isTrue);
    expect(taken.sameIn(ai, [TagCategory.mood]), isFalse);
    expect(
        mine.withCategoriesFrom(
            TagSet.empty, [TagCategory.lightsource]).prefixed,
        ['kind:lamp', 'shine:yes']);
  });

  group('LightTags', () {
    test('of: null without tags or without a light word', () {
      expect(LightTags.of(null), isNull);
      expect(LightTags.of(TagSet.empty), isNull);
      expect(
          LightTags.of(TagSet({
            TagCategory.kind: ['lamp'],
            TagCategory.glow: ['warm'],
          })),
          isNull);
    });

    test('of: the first light word, the glow words as stored', () {
      final light = LightTags.of(TagSet({
        TagCategory.lightsource: ['lantern', 'lamp'],
        TagCategory.glow: ['optional', 'sparkly', 'golden'],
      }))!;
      expect(light.kind, 'lantern', reason: 'an unknown word is kept');
      expect(light.glow, ['optional', 'sparkly', 'golden']);
      expect(() => light.glow.add('x'), throwsUnsupportedError);
    });

    test('fromWords: the finding\'s lists; null without a light word', () {
      expect(LightTags.fromWords(const [], const ['warm']), isNull);
      expect(LightTags.fromWords(const ['sun', 'star'], const ['warm']),
          LightTags('sun', glow: const ['warm']));
    });

    test('optional and colour', () {
      expect(LightTags('lamp').optional, isFalse);
      expect(LightTags('lamp').colour, isNull);
      final window = LightTags('window', glow: const ['optional']);
      expect(window.optional, isTrue);
      expect(window.colour, isNull, reason: 'optional is no colour');
      final candle =
          LightTags('candle', glow: const ['optional', 'warm', 'golden']);
      expect(candle.optional, isTrue);
      expect(candle.colour, 'warm');
      expect(LightTags.optionalWord, 'optional');
    });

    test('equality over kind and glow in order', () {
      expect(LightTags('sun', glow: const ['warm', 'optional']),
          LightTags('sun', glow: const ['warm', 'optional']));
      expect(LightTags('sun', glow: const ['warm', 'optional']).hashCode,
          LightTags('sun', glow: const ['warm', 'optional']).hashCode);
      expect(LightTags('sun', glow: const ['warm', 'optional']),
          isNot(LightTags('sun', glow: const ['optional', 'warm'])));
      expect(LightTags('sun'), isNot(LightTags('moon')));
      expect(LightTags('sun', glow: const ['warm']), isNot(LightTags('sun')));
      expect(LightTags('sun', glow: const ['warm']).toString(),
          'LightTags(sun [warm])');
    });
  });
}
