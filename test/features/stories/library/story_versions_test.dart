// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_versions.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

const a = StoryId('a'), b = StoryId('b'), c = StoryId('c'), d = StoryId('d');
const x = StoryId('x');

void main() {
  group('versionOf', () {
    test('a story made from nothing is version 1; each step adds one', () {
      final basedOn = {a: null, b: a, c: b};
      expect(versionOf(a, basedOn), 1);
      expect(versionOf(b, basedOn), 2);
      expect(versionOf(c, basedOn), 3);
    });

    test('branches count their own chain', () {
      final basedOn = {a: null, b: a, c: a, d: c};
      expect(versionOf(b, basedOn), 2);
      expect(versionOf(c, basedOn), 2);
      expect(versionOf(d, basedOn), 3);
    });

    test('a link to a story the library doesn\'t hold ends the chain', () {
      expect(versionOf(b, {b: x}), 1);
      expect(versionOf(c, {b: x, c: b}), 2);
      expect(versionOf(x, const {}), 1);
    });

    test('a cycle ends at the first story seen twice', () {
      expect(versionOf(a, {a: b, b: a}), 2);
      expect(versionOf(a, {a: a}), 1);
    });
  });

  group('rebaseAfterDelete', () {
    test('a chain: the next story is based on the deleted one\'s base', () {
      expect(rebaseAfterDelete({a: null, b: a, c: b}, b), {c: a});
    });

    test('the root: the stories based on it become first versions', () {
      expect(rebaseAfterDelete({a: null, b: a, c: b}, a), {b: null});
    });

    test('branches: every story based on the deleted one moves up', () {
      expect(rebaseAfterDelete({a: null, b: a, c: b, d: b}, b), {c: a, d: a});
    });

    test('a leaf or an unknown story changes nothing', () {
      expect(rebaseAfterDelete({a: null, b: a}, b), isEmpty);
      expect(rebaseAfterDelete({a: null, b: a}, x), isEmpty);
    });

    test('a deleted story the library doesn\'t hold leaves its children roots',
        () {
      // Only the links are known: x is gone already.
      expect(rebaseAfterDelete({b: x}, x), {b: null});
    });

    test('the chain persists: versions after the rebase', () {
      final basedOn = {a: null, b: a, c: b, d: c};
      final rebased = {...basedOn, ...rebaseAfterDelete(basedOn, b)}..remove(b);
      expect(rebased, {a: null, c: a, d: c});
      expect(versionOf(d, rebased), 3);
    });
  });
}
