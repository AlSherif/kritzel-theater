// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';

import 'real_photos.dart';

/// The ground truth loader (expected.json versions 1 and 2) and the whole-figure check (plan
/// cut-out-quality-spike).
void main() {
  Map<String, dynamic> photo({Object? regions}) => {
        'quarterTurns': 0,
        'fullFrame': true,
        'corners': [
          [0, 0],
          [1, 0],
          [1, 1],
          [0, 1]
        ],
        'actors': [
          {
            'name': 'a',
            'box': [0.2, 0.2, 0.4, 0.8],
            'seed': [0.3, 0.5],
            if (regions != null) 'regions': regions,
          },
        ],
      };
  String file(int version, Map<String, dynamic> p) => jsonEncode({
        'version': version,
        'photos': {'p': p}
      });
  const regions = {
    'head': [0.3, 0.25],
    'middle': [0.3, 0.5],
    'lower': [0.3, 0.75],
  };

  group('parseTruth', () {
    test('reads version 1 without regions', () {
      final actor = parseTruth(file(1, photo())).single.actors.single;
      expect(actor.regions, isNull);
      expect(actor.seed, (x: 0.3, y: 0.5));
    });

    test('reads version 2 with regions, and actors without them', () {
      final actor =
          parseTruth(file(2, photo(regions: regions))).single.actors.single;
      expect(actor.regions?.head, (x: 0.3, y: 0.25));
      expect(actor.regions?.lower, (x: 0.3, y: 0.75));
      expect(parseTruth(file(2, photo())).single.actors.single.regions, isNull);
    });

    test('ignores regions in version 1 and refuses unknown versions', () {
      expect(
          parseTruth(file(1, photo(regions: regions)))
              .single
              .actors
              .single
              .regions,
          isNull);
      expect(() => parseTruth(file(3, photo())), throwsFormatException);
      expect(
          () => parseTruth(file(
              2,
              photo(regions: {
                'head': [0.1, 0.1]
              }))),
          throwsFormatException);
    });

    test(
        'the repository\'s expected.json is version 2 with regions for every actor',
        () {
      final json = jsonDecode(File('$realDir/expected.json').readAsStringSync())
          as Map<String, dynamic>;
      expect(json['version'], 2);
      final actors = [for (final p in loadTruth()) ...p.actors];
      expect(actors, hasLength(18));
      for (final a in actors) {
        final r = a.regions!;
        for (final p in [r.head, r.middle, r.lower]) {
          // Each point lies inside the actor's box, head above middle above lower.
          expect(p.x, inInclusiveRange(a.box.x0, a.box.x1), reason: a.name);
          expect(p.y, inInclusiveRange(a.box.y0, a.box.y1), reason: a.name);
        }
        expect(r.head.y, lessThan(r.middle.y), reason: a.name);
        expect(r.middle.y, lessThan(r.lower.y), reason: a.name);
      }
    });
  });

  group('checkWholeFigure', () {
    final target = TruthActor('a', (
      x0: 0.2,
      y0: 0.2,
      x1: 0.4,
      y1: 0.8
    ), (
      x: 0.3,
      y: 0.5
    ), regions: (
      head: (x: 0.3, y: 0.25),
      middle: (x: 0.3, y: 0.5),
      lower: (x: 0.3, y: 0.75),
    ));
    final other =
        TruthActor('b', (x0: 0.6, y0: 0.2, x1: 0.8, y1: 0.8), (x: 0.7, y: 0.5));
    Mask rect(int x0, int y0, int x1, int y1) {
      final m = Mask.empty(100, 100);
      for (var y = y0; y < y1; y++) {
        m.pixels.fillRange(y * 100 + x0, y * 100 + x1, 255);
      }
      return m;
    }

    test('passes a mask over the whole figure', () {
      final c = checkWholeFigure(target, [target, other], rect(22, 21, 38, 79));
      expect(c.pass, isTrue, reason: c.reason);
      expect(c.reason, 'pass');
    });

    test('fails a figure without its head, and one without its lower half', () {
      final headless =
          checkWholeFigure(target, [target, other], rect(22, 35, 38, 79));
      expect(headless.pass, isFalse);
      expect(headless.reason, 'head, top');
      final top =
          checkWholeFigure(target, [target, other], rect(22, 21, 38, 55));
      expect(top.reason, 'lower, bottom');
    });

    test('a region point within the finger radius counts as held', () {
      // The head point is at y 25; the mask starts 1 px below it, inside the radius (2 px of 100).
      final c = checkWholeFigure(target, [target, other], rect(22, 26, 38, 79));
      expect(c.head, isTrue);
    });

    test('fails a mask holding another figure', () {
      final c = checkWholeFigure(target, [target, other], rect(22, 21, 75, 79));
      expect(c.clean, isFalse);
      expect(c.reason, '+b');
    });

    test('no mask is no figure', () {
      expect(checkWholeFigure(target, [target], null).reason, 'no figure');
      expect(checkWholeFigure(target, [target], Mask.empty(100, 100)).found,
          isFalse);
    });
  });
}
