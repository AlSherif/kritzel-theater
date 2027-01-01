// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/recordings/domain/recording_catalog.dart';
import 'package:kritzel_theater/features/audio/recordings/presentation/recording_providers.dart';

/// A recorder that records nothing: [start] fails with [problem] when set, [stop] "writes" the
/// take into [library]'s files.
class FakeRecorder implements Recorder {
  FakeRecorder(this.library, {this.problem});

  final FakeRecordingLibrary library;
  RecorderProblem? problem;
  String? recordingTo;
  final levelsController = StreamController<double>.broadcast();
  final interruptions = StreamController<void>.broadcast();
  var starts = 0;
  var cancels = 0;
  var disposed = false;

  @override
  Stream<double> get levels => levelsController.stream;

  @override
  Stream<void> get interrupted => interruptions.stream;

  /// The system ends the take (a call): the file is written, as [stop] does.
  Future<void> interrupt() async {
    await stop();
    interruptions.add(null);
  }

  @override
  Future<void> start(String path) async {
    starts++;
    if (problem case final problem?) throw RecorderFailure(problem);
    recordingTo = path;
  }

  @override
  Future<void> stop() async {
    final path = recordingTo;
    recordingTo = null;
    if (path != null) library.files.add(path);
  }

  @override
  Future<void> cancel() async {
    cancels++;
    recordingTo = null;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await levelsController.close();
    await interruptions.close();
  }
}

/// The family's recordings in memory; files are paths in [files].
class FakeRecordingLibrary implements RecordingLibrary {
  final recordingsById = <RecordingId, Recording>{};
  final files = <String>{};
  final _changes = StreamController<void>.broadcast();
  var _next = 0;
  var _clock = DateTime.utc(2026, 12, 20, 10);

  @override
  Stream<void> get changes => _changes.stream;

  /// Adds a stored recording directly (a test's starting state).
  Recording seed(String id,
      {String name = 'Seeded',
      Duration duration = const Duration(seconds: 3),
      List<String> tags = const []}) {
    final r = Recording(
        id: RecordingId(id),
        name: name,
        tags: tags,
        duration: duration,
        createdAt: _clock = _clock.add(const Duration(minutes: 1)));
    recordingsById[r.id] = r;
    files.add('/audio/$id.m4a');
    return r;
  }

  @override
  Future<String> newTakePath() async => '/audio/takes/take${_next++}.m4a';

  @override
  Future<void> discardTake(String path) async {
    if (path.startsWith('/audio/takes/')) files.remove(path);
  }

  @override
  Future<Recording> add(String takePath,
      {required String name,
      required Duration duration,
      RecordingKind kind = RecordingKind.line,
      Duration trimStart = Duration.zero,
      Duration? trimEnd}) async {
    final id = RecordingId('rec${_next++}');
    files
      ..remove(takePath)
      ..add('/audio/${id.value}.m4a');
    final r = Recording(
        id: id,
        name: name,
        kind: kind,
        duration: duration,
        trimStart: trimStart,
        trimEnd: trimEnd,
        createdAt: _clock = _clock.add(const Duration(minutes: 1)));
    recordingsById[id] = r;
    _changes.add(null);
    return r;
  }

  @override
  Future<Recording> duplicate(RecordingId id,
      {required Duration trimStart, Duration? trimEnd}) async {
    final from = recordingsById[id];
    if (from == null || !files.contains('/audio/${id.value}.m4a')) {
      throw StateError('gone');
    }
    final copy = Recording(
        id: RecordingId('rec${_next++}'),
        name: from.name,
        tags: from.tags,
        kind: from.kind,
        duration: from.duration,
        trimStart: trimStart,
        trimEnd: trimEnd,
        createdAt: _clock = _clock.add(const Duration(minutes: 1)));
    recordingsById[copy.id] = copy;
    files.add('/audio/${copy.id.value}.m4a');
    _changes.add(null);
    return copy;
  }

  @override
  Future<Recording> update(Recording recording) async {
    if (!recordingsById.containsKey(recording.id)) throw StateError('gone');
    recordingsById[recording.id] = recording;
    _changes.add(null);
    return recording;
  }

  @override
  Future<void> delete(RecordingId id) async {
    if (recordingsById.remove(id) != null) _changes.add(null);
    files.remove('/audio/${id.value}.m4a');
  }

  @override
  Future<List<Recording>> recordings() async => [...recordingsById.values]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<Recording?> recording(RecordingId id) async => recordingsById[id];

  @override
  Future<Clip?> clipOf(RecordingId id) async {
    final r = recordingsById[id];
    final path = '/audio/${id.value}.m4a';
    if (r == null || !files.contains(path)) return null;
    return Clip(
        path: path,
        format: r.format,
        duration: r.duration,
        start: r.trimStart,
        end: r.trimEnd);
  }
}

/// A player that logs what it plays; with [manual] a clip plays until [stop].
class ListenLog implements AudioPlayback {
  ListenLog({this.manual = false});

  final bool manual;
  final played = <Clip>[];
  var stops = 0;
  Completer<void>? _playing;

  @override
  Future<void> play(Clip clip) {
    played.add(clip);
    if (!manual) return Future.value();
    return (_playing = Completer<void>()).future;
  }

  @override
  Future<void> stop() async {
    stops++;
    final p = _playing;
    if (p != null && !p.isCompleted) p.complete();
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
}

/// The overrides that put [library], a fake recorder and [playback] behind `audio`'s
/// recordings providers.
List<Override> recordingOverrides(FakeRecordingLibrary library,
        {FakeRecorder? recorder, AudioPlayback? playback}) =>
    [
      recordingLibraryProvider.overrideWithValue(library),
      recorderProvider
          .overrideWithValue(() => recorder ?? FakeRecorder(library)),
      recordingPlaybackProvider
          .overrideWithValue(() => playback ?? ListenLog()),
    ];
