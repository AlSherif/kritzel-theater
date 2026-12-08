// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

void main() {
  final box = PixelBox(x: 1, y: 2, width: 30, height: 40);
  final createdAt = DateTime.utc(2026, 12, 8);

  Figure figure(FigureKind kind, {String? name, bool? canSpeak}) => Figure(
        id: const FigureId('f'),
        drawing: const DrawingId('d'),
        kind: kind,
        name: name,
        canSpeak: canSpeak,
        box: box,
        createdAt: createdAt,
      );

  group('names', () {
    test('are trimmed', () {
      expect(normalizeName('  Fuchs Fred \n'), 'Fuchs Fred');
      expect(figure(FigureKind.character, name: ' Fred ').name, 'Fred');
    });

    test('empty or blank becomes null', () {
      expect(normalizeName(null), isNull);
      expect(normalizeName(''), isNull);
      expect(normalizeName('   '), isNull);
      expect(figure(FigureKind.prop, name: ' ').name, isNull);
    });

    test('are cut to 40 code points without splitting a character', () {
      expect(normalizeName('a' * 40), 'a' * 40);
      expect(normalizeName('a' * 41), 'a' * 40);
      final fox = '🦊' * 45; // surrogate pairs in UTF-16
      expect(normalizeName(fox), '🦊' * 40);
      expect(normalizeName('${'a' * 39} b'), 'a' * 39);
    });
  });

  group('can speak', () {
    test('a new character can speak by default', () {
      expect(figure(FigureKind.character).canSpeak, isTrue);
      expect(normalizeCanSpeak(FigureKind.character, null), isTrue);
    });

    test('a character can be mute', () {
      expect(figure(FigureKind.character, canSpeak: false).canSpeak, isFalse);
    });

    test('props and scenery never speak', () {
      expect(figure(FigureKind.prop, canSpeak: true).canSpeak, isFalse);
      expect(figure(FigureKind.scenery, canSpeak: true).canSpeak, isFalse);
      expect(figure(FigureKind.scenery).canSpeak, isFalse);
    });

    test('making a character a prop or scenery clears it', () {
      final speaker = figure(FigureKind.character);
      expect(speaker.withChanges(kind: FigureKind.prop).canSpeak, isFalse);
      expect(
          speaker
              .withChanges(kind: FigureKind.scenery, canSpeak: true)
              .canSpeak,
          isFalse);
    });

    test('making scenery a character lets it speak unless told otherwise', () {
      final bush = figure(FigureKind.scenery, name: 'Bush');
      expect(bush.withChanges(kind: FigureKind.character).canSpeak, isTrue);
      expect(
          bush
              .withChanges(kind: FigureKind.character, canSpeak: false)
              .canSpeak,
          isFalse);
    });

    test('a mute character stays mute when other fields change', () {
      final mute = figure(FigureKind.character, canSpeak: false);
      expect(mute.withChanges(name: 'Mo').canSpeak, isFalse);
      expect(mute.withChanges(kind: FigureKind.character).canSpeak, isFalse);
    });
  });

  group('withChanges', () {
    test('keeps fields that are not given and clears the name with ""', () {
      final fox = figure(FigureKind.character, name: 'Fred');
      final turned = fox.withChanges(facing: FigureFacing.left);
      expect(turned.name, 'Fred');
      expect(turned.facing, FigureFacing.left);
      expect(turned.kind, FigureKind.character);
      expect(turned.box, box);
      expect(fox.withChanges(name: '').name, isNull);
      expect(fox.withChanges(name: ' Frida ').name, 'Frida');
    });
  });

  group('pixel boxes', () {
    test('start inside and have a positive size', () {
      expect(() => PixelBox(x: -1, y: 0, width: 1, height: 1),
          throwsArgumentError);
      expect(
          () => PixelBox(x: 0, y: 0, width: 0, height: 1), throwsArgumentError);
      expect(() => PixelBox(x: 0, y: 0, width: 1, height: -2),
          throwsArgumentError);
    });

    test('fit in an image', () {
      expect(box.fitsIn(31, 42), isTrue);
      expect(box.fitsIn(30, 42), isFalse);
      expect(box.fitsIn(31, 41), isFalse);
    });
  });

  group('layouts', () {
    LayoutItem item({double x = 0.5, double y = 0.9, double scale = 1}) =>
        LayoutItem(figure: const FigureId('tree'), x: x, y: y, scale: scale);

    test('items lie on the stage', () {
      expect(item(x: 0, y: 0).x, 0);
      expect(item(x: 1, y: 1).y, 1);
      expect(() => item(x: -0.01), throwsArgumentError);
      expect(() => item(x: 1.01), throwsArgumentError);
      expect(() => item(y: -0.01), throwsArgumentError);
      expect(() => item(y: 1.5), throwsArgumentError);
      expect(() => item(x: double.nan), throwsArgumentError);
    });

    test('item scale is 0.1 to 3.0', () {
      expect(item(scale: 0.1).scale, 0.1);
      expect(item(scale: 3).scale, 3);
      expect(() => item(scale: 0.09), throwsArgumentError);
      expect(() => item(scale: 3.01), throwsArgumentError);
      expect(() => item(scale: double.infinity), throwsArgumentError);
    });

    test('hold at most 24 items', () {
      SceneryLayout layout(int count) => SceneryLayout(
            id: const LayoutId('l'),
            fill: const SolidLayoutFill(0xFFFFFFFF),
            items: List.generate(count, (_) => item()),
            createdAt: createdAt,
          );
      expect(layout(24).items, hasLength(24));
      expect(() => layout(25), throwsArgumentError);
    });

    test('names are normalized and items cannot be changed afterwards', () {
      final layout = SceneryLayout(
        id: const LayoutId('l'),
        name: '  Forest ',
        fill: const GradientLayoutFill(topArgb: 1, bottomArgb: 2),
        items: [item()],
        createdAt: createdAt,
      );
      expect(layout.name, 'Forest');
      expect(() => layout.items.add(item()), throwsUnsupportedError);
    });

    test('only props and scenery can be placed', () {
      expect(FigureKind.scenery.canBeScenery, isTrue);
      expect(FigureKind.prop.canBeScenery, isTrue);
      expect(FigureKind.character.canBeScenery, isFalse);
    });
  });

  group('ids', () {
    test('are 128-bit hex strings', () {
      final id = newRandomId();
      expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
    });

    test('differ', () {
      final ids = {for (var i = 0; i < 1000; i++) newRandomId()};
      expect(ids, hasLength(1000));
    });

    test('come from the given random source', () {
      expect(newRandomId(Random(1)), newRandomId(Random(1)));
    });
  });

  group('origins', () {
    test('compare by value', () {
      expect(const Scanned(), const Scanned());
      expect(const WithoutActors(DrawingId('a')),
          const WithoutActors(DrawingId('a')));
      expect(const WithoutActors(DrawingId('a')),
          isNot(const WithoutActors(DrawingId('b'))));
    });
  });
}
