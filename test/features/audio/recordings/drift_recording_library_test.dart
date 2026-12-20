// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/recordings/data/audio_database.dart';
import 'package:kritzel_theater/features/audio/recordings/data/drift_recording_library.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory root;
  late DriftRecordingLibrary library;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('recordings');
    library = DriftRecordingLibrary(AudioDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/audio'),
        random: Random(1));
  });

  tearDown(() async {
    await library.close();
    await root.delete(recursive: true);
  });

  Future<String> take([String bytes = 'sound']) async {
    final path = await library.newTakePath();
    await File(path).writeAsString(bytes);
    return path;
  }

  test('a kept take moves into the folder and is listed, newest first',
      () async {
    final changes = <void>[];
    final sub = library.changes.listen(changes.add);
    final path = await take();
    expect(path, startsWith('${root.path}/audio/takes/'));
    final first = await library.add(path,
        name: '  Hello, I am the fox  ',
        duration: const Duration(seconds: 3),
        trimStart: const Duration(milliseconds: 500));
    expect(File(path).existsSync(), isFalse);
    expect(File('${root.path}/audio/${first.id.value}.m4a').readAsStringSync(),
        'sound');
    expect(first.name, 'Hello, I am the fox');
    expect(first.kind, RecordingKind.line);
    expect(first.format, ClipFormat.m4a);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final second = await library.add(await take(),
        name: 'Second', duration: const Duration(seconds: 1));
    expect([for (final r in await library.recordings()) r.id],
        [second.id, first.id]);
    final stored = (await library.recording(first.id))!;
    expect(stored.duration, const Duration(seconds: 3));
    expect(stored.trimStart, const Duration(milliseconds: 500));
    expect(stored.trimEnd, isNull);
    expect(stored.createdAt.isUtc, isTrue);
    await pumpEventQueue();
    expect(changes, hasLength(2));
    await sub.cancel();
  });

  test('the clip carries the trim; a missing file or recording gives none',
      () async {
    final r = await library.add(await take(),
        name: 'Line',
        duration: const Duration(seconds: 4),
        trimStart: const Duration(seconds: 1),
        trimEnd: const Duration(seconds: 3));
    final clip = (await library.clipOf(r.id))!;
    expect(clip.path, '${root.path}/audio/${r.id.value}.m4a');
    expect(clip.format, ClipFormat.m4a);
    expect(clip.duration, const Duration(seconds: 4));
    expect(clip.start, const Duration(seconds: 1));
    expect(clip.end, const Duration(seconds: 3));
    expect(clip.playedLength, const Duration(seconds: 2));
    File(clip.path).deleteSync();
    expect(await library.clipOf(r.id), isNull);
    expect(await library.clipOf(const RecordingId('nope')), isNull);
  });

  test('update stores the name, tags and trim', () async {
    final r = await library.add(await take(),
        name: 'Line', duration: const Duration(seconds: 4));
    final updated = await library.update(r.withChanges(
        name: 'Fox greets',
        tags: ['Fox', 'fox', ' hello '],
        trimStart: const Duration(milliseconds: 200),
        trimEnd: const Duration(seconds: 2)));
    expect(updated.name, 'Fox greets');
    expect(updated.tags, ['Fox', 'hello']);
    expect(updated.trimStart, const Duration(milliseconds: 200));
    expect(updated.trimEnd, const Duration(seconds: 2));
    final untrimmed = await library.update(
        updated.withChanges(trimStart: Duration.zero, untrimmedEnd: true));
    expect(untrimmed.trimEnd, isNull);
    expect(untrimmed.tags, ['Fox', 'hello']);
    expect(
        () => library.update(Recording(
            id: const RecordingId('gone'),
            name: 'x',
            duration: const Duration(seconds: 1),
            createdAt: DateTime.utc(2026))),
        throwsStateError);
  });

  test('duplicate copies the file with new trim points; the original stays',
      () async {
    final r = await library.add(await take('voice'),
        name: 'Line', duration: const Duration(seconds: 4));
    await library.update(r.withChanges(tags: ['fox']));
    final copy = await library.duplicate(r.id,
        trimStart: const Duration(milliseconds: 300),
        trimEnd: const Duration(seconds: 3));
    expect(copy.id, isNot(r.id));
    expect(copy.name, 'Line');
    expect(copy.duration, const Duration(seconds: 4));
    final stored = (await library.recording(copy.id))!;
    expect(stored.tags, ['fox']);
    expect(stored.trimStart, const Duration(milliseconds: 300));
    expect(stored.trimEnd, const Duration(seconds: 3));
    expect(File('${root.path}/audio/${copy.id.value}.m4a').readAsStringSync(),
        'voice');
    final original = (await library.recording(r.id))!;
    expect(original.trimStart, Duration.zero);
    expect(original.trimEnd, isNull);
    expect(
        () => library.duplicate(const RecordingId('gone'),
            trimStart: Duration.zero),
        throwsStateError);
  });

  test('delete removes the row, its tags and its file', () async {
    final r = await library.add(await take(),
        name: 'Line', duration: const Duration(seconds: 1));
    await library.update(r.withChanges(tags: ['a']));
    final file = File('${root.path}/audio/${r.id.value}.m4a');
    expect(file.existsSync(), isTrue);
    await library.delete(r.id);
    expect(file.existsSync(), isFalse);
    expect(await library.recording(r.id), isNull);
    expect(await library.recordings(), isEmpty);
    await library.delete(r.id); // unknown: ignored
  });

  test('takes are discarded; leftovers are cleared when the library opens',
      () async {
    final path = await take();
    await library.discardTake(path);
    expect(File(path).existsSync(), isFalse);
    // A file outside the takes folder is never deleted.
    final outside = File('${root.path}/keep.m4a')..writeAsStringSync('x');
    await library.discardTake(outside.path);
    expect(outside.existsSync(), isTrue);

    final left = await take();
    final reopened = DriftRecordingLibrary(
        AudioDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/audio'));
    addTearDown(reopened.close);
    await reopened.recordings();
    await reopened.newTakePath();
    expect(File(left).existsSync(), isFalse);
  });
}
