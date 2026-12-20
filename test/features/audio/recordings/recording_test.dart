// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/recordings/domain/recording.dart';

void main() {
  const s = Duration(seconds: 1);
  const ms = Duration(milliseconds: 1);

  test('trimmed keeps the trim inside the sound and long enough', () {
    expect(
        trimmed(s * 4, Duration.zero, null), (start: Duration.zero, end: null));
    expect(trimmed(s * 4, s, s * 3), (start: s, end: s * 3));
    // An end at or past the sound's end is no end.
    expect(trimmed(s * 4, s, s * 4), (start: s, end: null));
    expect(trimmed(s * 4, s, s * 9), (start: s, end: null));
    // Negative start, start past the end.
    expect(trimmed(s * 4, -s, null), (start: Duration.zero, end: null));
    expect(
        trimmed(s * 4, s * 5, null).start, s * 4 - RecordingLimits.minTrimmed);
    // Too short a part grows to the minimum.
    final tight = trimmed(s * 4, s, s + ms * 10);
    expect(tight.end! - tight.start, RecordingLimits.minTrimmed);
    // A sound shorter than the minimum plays whole.
    expect(trimmed(ms * 200, ms * 50, ms * 100),
        (start: Duration.zero, end: null));
  });

  test('a recording normalizes its name and tags and knows its played length',
      () {
    final r = Recording(
      id: const RecordingId('r'),
      name: '  ${'a' * 300}  ',
      description: '   ',
      tags: const ['Owl', 'owl', ''],
      duration: s * 10,
      trimStart: s * 2,
      trimEnd: s * 7,
      createdAt: DateTime.utc(2026),
    );
    expect(r.name.length, RecordingLimits.maxNameLength);
    expect(r.description, isNull);
    expect(r.tags, ['Owl']);
    expect(r.playedLength, s * 5);
    expect(r.withChanges(untrimmedEnd: true).playedLength, s * 8);
    expect(r.withChanges(name: 'New').name, 'New');
    expect(r.withChanges(name: 'New').id, r.id);
  });

  test('new ids are 16 hex digits', () {
    final id = newRecordingId(Random(3)).value;
    expect(id, matches(RegExp(r'^[0-9a-f]{16}$')));
    expect(newRecordingId(Random(3)).value, id);
  });

  test('a clip plays from its start to its end', () {
    const whole = Clip(path: 'p', format: ClipFormat.m4a, duration: s);
    expect(whole.playedLength, s);
    final part = Clip(
        path: 'p',
        format: ClipFormat.m4a,
        duration: s * 4,
        start: s,
        end: s * 3);
    expect(part.playedLength, s * 2);
    final tail =
        Clip(path: 'p', format: ClipFormat.m4a, duration: s * 4, start: s);
    expect(tail.playedLength, s * 3);
    final odd = Clip(
        path: 'p',
        format: ClipFormat.m4a,
        duration: s * 4,
        start: s * 3,
        end: s);
    expect(odd.playedLength, Duration.zero);
  });
}
