// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/saved_backdrop.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

void main() {
  final box = PixelBox(x: 1, y: 2, width: 30, height: 40);
  final createdAt = DateTime.utc(2026, 12, 8);

  Figure figure(DefaultRole role, {String? name, bool? speaks}) => Figure(
        id: const FigureId('f'),
        drawing: const DrawingId('d'),
        defaultRole: role,
        name: name,
        makesSounds: speaks,
        box: box,
        createdAt: createdAt,
      );

  group('names', () {
    test('are trimmed', () {
      expect(normalizeName('  Fuchs Fred \n'), 'Fuchs Fred');
      expect(figure(DefaultRole.actor, name: ' Fred ').name, 'Fred');
    });

    test('empty or blank becomes null', () {
      expect(normalizeName(null), isNull);
      expect(normalizeName(''), isNull);
      expect(normalizeName('   '), isNull);
      expect(figure(DefaultRole.movable, name: ' ').name, isNull);
    });

    test(
        'are cut only beyond the stored limit (above any AI name), without '
        'splitting a character', () {
      const max = FigureLimits.maxNameLength;
      expect(normalizeName('a' * 41), 'a' * 41, reason: 'an AI name is kept');
      expect(normalizeName('a' * max), 'a' * max);
      expect(normalizeName('a' * (max + 1)), 'a' * max);
      final fox = '🦊' * (max + 5); // surrogate pairs in UTF-16
      expect(normalizeName(fox), '🦊' * max);
      expect(normalizeName('${'a' * (max - 1)} b'), 'a' * (max - 1));
    });
  });

  group('makes sounds (a starting value for stage sets)', () {
    test('defaults to the default role: actors make sounds, the others not',
        () {
      expect(figure(DefaultRole.actor).makesSounds, isTrue);
      expect(figure(DefaultRole.movable).makesSounds, isFalse);
      expect(figure(DefaultRole.fixed).makesSounds, isFalse);
      expect(defaultMakesSounds(DefaultRole.actor), isTrue);
      expect(defaultMakesSounds(DefaultRole.movable), isFalse);
      expect(defaultMakesSounds(DefaultRole.fixed), isFalse);
    });

    test(
        'any role may be chosen otherwise (a silent actor, a fixed figure that speaks)',
        () {
      expect(figure(DefaultRole.actor, speaks: false).makesSounds, isFalse);
      expect(figure(DefaultRole.fixed, speaks: true).makesSounds, isTrue);
      expect(figure(DefaultRole.movable, speaks: true).makesSounds, isTrue);
    });

    test('a changed role switches it to the new role\'s default', () {
      final speaker = figure(DefaultRole.actor);
      expect(speaker.withChanges(defaultRole: DefaultRole.movable).makesSounds,
          isFalse);
      final bush = figure(DefaultRole.fixed, name: 'Bush');
      expect(
          bush.withChanges(defaultRole: DefaultRole.actor).makesSounds, isTrue);
    });

    test('an explicit choice wins over the role change', () {
      final speaker = figure(DefaultRole.actor);
      expect(
          speaker
              .withChanges(defaultRole: DefaultRole.fixed, makesSounds: true)
              .makesSounds,
          isTrue);
      expect(
          figure(DefaultRole.fixed)
              .withChanges(defaultRole: DefaultRole.actor, makesSounds: false)
              .makesSounds,
          isFalse);
    });

    test('stays as chosen when other fields or the same role are given', () {
      final mute = figure(DefaultRole.actor, speaks: false);
      expect(mute.withChanges(name: 'Mo').makesSounds, isFalse);
      expect(mute.withChanges(defaultRole: DefaultRole.actor).makesSounds,
          isFalse);
      final talkingTree = figure(DefaultRole.fixed, speaks: true);
      expect(talkingTree.withChanges(name: 'Oak').makesSounds, isTrue);
    });
  });

  group('withChanges', () {
    test('keeps fields that are not given and clears the name with ""', () {
      final fox = figure(DefaultRole.actor, name: 'Fred');
      final turned = fox.withChanges(orientation: FigureOrientation.top(90));
      expect(turned.name, 'Fred');
      expect(turned.orientation, FigureOrientation.top(90));
      expect(turned.defaultRole, DefaultRole.actor);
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
      SavedBackdrop layout(int count) => SavedBackdrop(
            id: const BackdropId('l'),
            base: const PaperBase(SolidLayoutFill(0xFFFFFFFF)),
            items: List.generate(count, (_) => item()),
            createdAt: createdAt,
            updatedAt: createdAt,
          );
      expect(layout(24).items, hasLength(24));
      expect(() => layout(25), throwsArgumentError);
    });

    test('names are normalized and items cannot be changed afterwards', () {
      final layout = SavedBackdrop(
        id: const BackdropId('l'),
        name: '  Forest ',
        base: const PaperBase(GradientLayoutFill(topArgb: 1, bottomArgb: 2)),
        items: [item()],
        createdAt: createdAt,
        updatedAt: createdAt,
      );
      expect(layout.name, 'Forest');
      expect(() => layout.items.add(item()), throwsUnsupportedError);
    });

    test('items keep their id when changed and get a new one when copied', () {
      final first = item();
      final moved = first.withChanges(x: 0.2, facing: StageFacing.left);
      expect(moved.id, first.id);
      expect((moved.x, moved.facing), (0.2, StageFacing.left));
      final copy = moved.copied();
      expect(copy.id, isNot(first.id));
      expect((copy.figure, copy.x, copy.facing),
          (moved.figure, 0.2, StageFacing.left));
      final again = SavedBackdrop(
        id: const BackdropId('l'),
        base: const PaperBase(SolidLayoutFill(0)),
        items: [first],
        createdAt: createdAt,
        updatedAt: createdAt,
      );
      expect(again.items.single.id, first.id);
      expect(
          () => SavedBackdrop(
                id: const BackdropId('l'),
                base: const PaperBase(SolidLayoutFill(0)),
                items: [first, moved],
                createdAt: createdAt,
                updatedAt: createdAt,
              ),
          throwsArgumentError);
    });

    test(
        'a drawing base removes actors and movable figures by default (M2.5 rule)',
        () {
      expect(defaultChoice(figure(DefaultRole.actor)), BaseFigureChoice.remove);
      expect(
          defaultChoice(figure(DefaultRole.movable)), BaseFigureChoice.remove);
      expect(defaultChoice(figure(DefaultRole.fixed)), BaseFigureChoice.keep);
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
