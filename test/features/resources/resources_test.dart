// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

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

  group('addTags', () {
    test('adds what is new and says that all fit', () {
      final added = addTags(['Wald', 'ritter'], ['Ritter', ' burg ']);
      expect(added.tags, ['burg', 'ritter', 'Wald']);
      expect(added.allFit, isTrue);
    });

    test('a full item keeps its tags and says that not all fit', () {
      final full = [for (var i = 10; i < 30; i++) 'tag $i'];
      final added = addTags(full, ['aaa', 'tag 12']);
      expect(added.tags, normalizeTags(full));
      expect(added.allFit, isFalse);
      // What it already has fits.
      expect(addTags(full, ['TAG 12', '  ']).allFit, isTrue);
      // One free place takes the first new tag only.
      final almost = addTags(full.sublist(1), ['new', 'newer']);
      expect(almost.tags, contains('new'));
      expect(almost.tags, isNot(contains('newer')));
      expect(almost.allFit, isFalse);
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

  test('a resource reference is a value of kind and id', () {
    const a = ResourceRef(ResourceKind.figure, 'f1');
    expect(a, const ResourceRef(ResourceKind.figure, 'f1'));
    expect(a.hashCode, const ResourceRef(ResourceKind.figure, 'f1').hashCode);
    expect(a, isNot(const ResourceRef(ResourceKind.plate, 'f1')));
    expect(a, isNot(const ResourceRef(ResourceKind.figure, 'f2')));
    expect('$a', 'ResourceRef(figure, f1)');
  });

  group('SystemMark', () {
    test(
        'open: the app knows draft and sample and keeps any well-formed word (ADR-0026)',
        () {
      expect(SystemMark.known.map((m) => m.name), ['draft', 'sample']);
      expect(SystemMark.draft.isKnown, isTrue);
      expect(const SystemMark('one-picture').isKnown, isFalse);
      for (final good in ['draft', 'one-picture', 'v2', 'a-b-c', 'x' * 40]) {
        expect(SystemMark.isWellFormed(good), isTrue, reason: good);
      }
      for (final bad in [
        '',
        'Draft',
        '2nd',
        'one--picture',
        'one-',
        '-one',
        'one picture',
        'one_picture',
        'x' * 41,
      ]) {
        expect(SystemMark.isWellFormed(bad), isFalse, reason: bad);
      }
    });

    test('sorted: by name, each once, unmodifiable', () {
      final sorted = SystemMark.sorted(
          [SystemMark.sample, SystemMark.draft, SystemMark.sample]);
      expect(sorted, [SystemMark.draft, SystemMark.sample]);
      expect(() => sorted.add(SystemMark.draft), throwsUnsupportedError);
      expect(SystemMark.sorted(const []), isEmpty);
    });
  });
}
