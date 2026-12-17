// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/tags.dart';

void main() {
  group('normalizeTag', () {
    test('trims, collapses inner whitespace and drops empty tags', () {
      expect(normalizeTag('  Oma\'s \t  visit\n'), "Oma's visit");
      expect(normalizeTag('   '), isNull);
      expect(normalizeTag(''), isNull);
    });

    test('cuts to 30 code points', () {
      final long = '🐉' * 40;
      expect(normalizeTag(long)!.runes, hasLength(TagLimits.maxLength));
      expect(normalizeTag('${'a' * 29} b'), 'a' * 29);
    });
  });

  group('normalizeTags', () {
    test('keeps the first spelling of case-insensitive duplicates, sorted', () {
      expect(normalizeTags(['knights', 'Zoo', 'Knights', ' zoo ', 'apple']),
          ['apple', 'knights', 'Zoo']);
    });

    test('sorts letters with diacritics next to their base letter', () {
      expect(normalizeTags(['Zoo', 'Oma', 'Äpfel', 'apfel', 'Straße', 'Stroh']),
          ['apfel', 'Äpfel', 'Oma', 'Straße', 'Stroh', 'Zoo']);
    });

    test('keeps at most 20 tags', () {
      final tags = normalizeTags([for (var i = 0; i < 25; i++) 'tag $i']);
      expect(tags, hasLength(TagLimits.maxPerItem));
      expect(tags, isNot(contains('tag 20')));
    });

    test('items normalize their tags', () {
      final figure = Figure(
        id: const FigureId('f'),
        drawing: const DrawingId('d'),
        defaultRole: DefaultRole.actor,
        box: PixelBox(x: 0, y: 0, width: 1, height: 1),
        createdAt: DateTime.utc(2026),
        tags: [' b ', 'A', 'a'],
      );
      expect(figure.tags, ['A', 'b']);
      expect(figure.withChanges(name: 'Fox').tags, ['A', 'b']);
      expect(figure.withChanges(tags: ['c']).tags, ['c']);
      expect(() => figure.tags.add('x'), throwsUnsupportedError);
    });
  });

  test('countTags counts case-insensitively under the first-sorting spelling',
      () {
    expect(
        countTags([
          ['knights', 'zoo'],
          ['Knights'],
          ['apple'],
        ]),
        [
          (tag: 'apple', count: 1),
          (tag: 'Knights', count: 2),
          (tag: 'zoo', count: 1),
        ]);
  });

  group('groupByTag', () {
    test('one section per tag, an item under each of its tags, no tag last',
        () {
      final items = {
        'fox': ['knights', 'forest'],
        'owl': ['Forest'],
        'sun': <String>[],
        'tree': ['forest'],
      };
      final sections = groupByTag(items.keys.toList(), (i) => items[i]!);
      expect([for (final s in sections) '${s.key}: ${s.items.join(', ')}'],
          ['Forest: fox, owl, tree', 'knights: fox', 'null: sun']);
    });

    test('no "no tag" section if every item has a tag', () {
      final sections = groupByTag(['a'], (_) => ['x']);
      expect([for (final s in sections) s.key], ['x']);
    });
  });

  test('groupByDrawing keeps the drawing order and puts the rest last', () {
    final sections = groupByDrawing<String, (String, String?)>(
      ['d2', 'd1', 'd3'],
      [('a', 'd1'), ('b', null), ('c', 'd2'), ('d', 'd1'), ('e', 'gone')],
      (item) => item.$2,
    );
    expect([
      for (final s in sections)
        '${s.key}: ${[for (final i in s.items) i.$1].join(', ')}'
    ], [
      'd2: c',
      'd1: a, d',
      'null: b, e'
    ]);
  });

  test('groupByDrawing puts the first drawing at the front', () {
    List<String?> keys(String? first) => [
          for (final s in groupByDrawing<String, (String, String?)>([
            'd2',
            'd1',
            'd3'
          ], [
            ('a', 'd1'),
            ('b', null),
            ('c', 'd2'),
            ('d', 'd3')
          ], (item) => item.$2, first: first))
            s.key
        ];
    expect(keys('d3'), ['d3', 'd2', 'd1', null]);
    expect(keys('d1'), ['d1', 'd2', 'd3', null]);
    expect(keys('gone'), ['d2', 'd1', 'd3', null], reason: 'not listed');
  });
}
