// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/clip_cache.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('clips'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  String key(String phonemes, {int version = 1, double pitch = 1.0}) =>
      ClipCache.key(
          pack: 'p',
          version: version,
          phonemes: phonemes,
          lengthScale: 1.0,
          pitch: pitch);

  test('the key changes with what decides the sound, never shows the text', () {
    expect(key('a'), key('a'));
    expect(key('a'), isNot(key('b')));
    expect(key('a'), isNot(key('a', version: 2)));
    expect(key('a'), isNot(key('a', pitch: 1.2)));
    expect(key('hello'), isNot(contains('hello')));
  });

  test('a stored clip is a hit; a missing one is not', () {
    final cache = ClipCache(Directory('${dir.path}/c'));
    expect(cache.hit(key('a')), isNull);
    cache.put(key('a'), [1, 2, 3]);
    expect(cache.hit(key('a'))!.readAsBytesSync(), [1, 2, 3]);
  });

  test('the least recently used clips go first beyond the limit', () {
    final cache = ClipCache(dir, maxBytes: 35);
    for (final (i, name) in ['a', 'b', 'c'].indexed) {
      final file = cache.put(key(name), List.filled(10, 0));
      file.setLastModifiedSync(DateTime(2026, 1, 1 + i));
    }
    // a is used again: b is now the oldest.
    cache.hit(key('a'));
    cache.put(key('d'), List.filled(10, 0));
    expect(cache.hit(key('b')), isNull);
    for (final name in ['a', 'c', 'd']) {
      expect(cache.hit(key(name)), isNotNull, reason: name);
    }
  });

  test('clear deletes every clip', () {
    final cache = ClipCache(dir)..put(key('a'), [1]);
    cache.clear();
    expect(dir.existsSync(), isFalse);
  });
}
