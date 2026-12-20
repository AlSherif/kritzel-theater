// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show Clip, RecordingId;
import 'package:kritzel_theater/features/audio/recordings/data/audio_database.dart';
import 'package:kritzel_theater/features/audio/recordings/data/drift_recording_library.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/performance/domain/recorded_clips.dart';
import 'package:kritzel_theater/features/theater/stage/domain/timeline_runner.dart';

import '../../stories/script/sample_script.dart';
import '../stage/runner_effects_clips_test.dart' show FakePlayback;
import '../stage/theater_fakes.dart';
import '../stage/timeline_runner_test.dart' show valid;

/// The runner with `audio`'s real recordings (plan record-in-place, T3): a line with a kept
/// recording plays its file with the trim; a deleted recording leaves the line to the voice.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory root;
  late DriftRecordingLibrary library;
  late CallLog log;

  setUp(() async {
    log = CallLog();
    root = await Directory.systemTemp.createTemp('recorded_clips');
    library = DriftRecordingLibrary(AudioDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/audio'));
  });

  tearDown(() async {
    await library.close();
    await root.delete(recursive: true);
  });

  Future<String> keep() async {
    final take = await library.newTakePath();
    await File(take).writeAsString('aac');
    final r = await library.add(take,
        name: 'Hello',
        duration: const Duration(seconds: 3),
        trimStart: const Duration(milliseconds: 500),
        trimEnd: const Duration(milliseconds: 2500));
    return r.id.value;
  }

  StoryScript script(String recording) => oneScene(timeline: [
        SayStep(const RoleSpeaker(fox), 'Hello', recording: ClipRef(recording)),
        SayStep(const Narrator(), 'The end'),
      ]);

  test('a recorded line plays its file, the other lines speak', () async {
    final id = await keep();
    final voice = FakeVoice(log);
    final playback = _ClipLog(log);
    await TimelineRunner(
      stage: FakeStage(log),
      voice: voice,
      language: 'en',
      clips: RecordedClips(library),
      playback: playback,
    ).play(valid(script(id)));
    expect(playback.clips.single.path, '${root.path}/audio/$id.m4a');
    expect(playback.clips.single.start, const Duration(milliseconds: 500));
    expect(playback.clips.single.end, const Duration(milliseconds: 2500));
    // The bound: the trimmed length (2 s) plus the margin.
    expect(log.calls, contains('wait 3000ms'));
    expect(voice.lines.map((l) => l.text), ['The end']);
  });

  test('a deleted recording, or an unknown one, is spoken', () async {
    final id = await keep();
    await library.delete(RecordingId(id));
    for (final ref in [id, 'unknown']) {
      final voice = FakeVoice(log);
      await TimelineRunner(
        stage: FakeStage(log),
        voice: voice,
        language: 'en',
        clips: RecordedClips(library),
        playback: FakePlayback(log),
      ).play(valid(script(ref)));
      expect(voice.lines.map((l) => l.text), ['Hello', 'The end']);
    }
  });
}

/// Logs the clips it plays and completes at once.
class _ClipLog extends FakePlayback {
  _ClipLog(super.log);
  final clips = <Clip>[];

  @override
  Future<void> play(Clip clip) {
    clips.add(clip);
    return super.play(clip);
  }
}
