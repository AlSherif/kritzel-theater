// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:record/record.dart';

import '../domain/recorder.dart';

/// [Recorder] over the `record` package (plan record-in-place, Decision 4; BSD-3-Clause, on
/// AVFoundation and Android's MediaCodec/MediaRecorder, no Play Services): AAC-LC in `.m4a`, mono,
/// 44.1 kHz, 64 kbit/s. The take stops when the system interrupts it (a call): the `record`
/// package pauses then, and a paused take is ended here. Logs nothing.
class RecordRecorder implements Recorder {
  RecordRecorder() : _recorder = AudioRecorder();

  final AudioRecorder _recorder;
  final _levels = StreamController<double>.broadcast();
  final _interrupted = StreamController<void>.broadcast();
  StreamSubscription<Amplitude>? _amplitude;
  StreamSubscription<RecordState>? _state;
  String? _path;

  static const _config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    sampleRate: 44100,
    numChannels: 1,
    bitRate: 64000,
    iosConfig: IosRecordConfig(categoryOptions: [
      IosAudioCategoryOption.defaultToSpeaker,
      IosAudioCategoryOption.allowBluetooth,
    ]),
  );

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Stream<void> get interrupted => _interrupted.stream;

  @override
  Future<void> start(String path) async {
    final bool allowed;
    try {
      allowed = await _recorder.hasPermission();
    } catch (_) {
      throw const RecorderFailure(RecorderProblem.unavailable);
    }
    if (!allowed) throw const RecorderFailure(RecorderProblem.permissionDenied);
    try {
      await File(path).parent.create(recursive: true);
      await _recorder.start(_config, path: path);
    } catch (_) {
      throw const RecorderFailure(RecorderProblem.unavailable);
    }
    _path = path;
    _amplitude = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 120))
        .listen((a) => _levels.add(_levelOf(a.current)));
    _state = _recorder.onStateChanged().listen((state) {
      // Interrupted (a call, another app took the microphone): the take ends here.
      if (state == RecordState.pause) {
        () async {
          await stop();
          if (!_interrupted.isClosed) _interrupted.add(null);
        }()
            .ignore();
      }
    });
  }

  /// dBFS (about -60 silence … 0 loudest) as 0..1.
  static double _levelOf(double dbfs) {
    if (!dbfs.isFinite) return 0;
    return math.max(0, math.min(1, (dbfs + 60) / 60));
  }

  @override
  Future<void> stop() async {
    await _end();
    try {
      await _recorder.stop();
    } catch (_) {
      // Not recording: nothing to end.
    }
  }

  @override
  Future<void> cancel() async {
    final path = _path;
    await _end();
    try {
      await _recorder.cancel();
    } catch (_) {
      // Not recording.
    }
    if (path != null) {
      try {
        final file = File(path);
        if (file.existsSync()) await file.delete();
      } on FileSystemException {
        // The takes folder is cleared at the next start.
      }
    }
  }

  Future<void> _end() async {
    _path = null;
    await _amplitude?.cancel();
    await _state?.cancel();
    _amplitude = null;
    _state = null;
  }

  @override
  Future<void> dispose() async {
    await _end();
    await _levels.close();
    await _interrupted.close();
    try {
      await _recorder.dispose();
    } catch (_) {
      // Already gone.
    }
  }
}
