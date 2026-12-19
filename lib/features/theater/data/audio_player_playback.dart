// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';

import '../domain/audio_playback.dart';

/// [AudioPlayback] over `audioplayers` (ADR-0010, ADR-0021): plays a clip file as it is, never
/// changed in pitch or rate. One player for the whole show, created on the first clip.
///
/// A line completes on the player's completion event, on [stop], or at the latest [grace] after
/// the clip's own duration (a missed completion event must not stall the show). On iOS the
/// playback category keeps the show audible with the silent switch on, like the text-to-speech
/// voice.
class AudioPlayerPlayback implements AudioPlayback {
  AudioPlayerPlayback({this.grace = const Duration(seconds: 2)});

  /// How long past a clip's duration the line waits for the completion event.
  final Duration grace;

  AudioPlayer? _player;
  StreamSubscription<void>? _completions;
  Completer<void>? _clip;

  @override
  Future<void> play(Clip clip) async {
    if (!File(clip.path).existsSync()) {
      throw const PlaybackUnavailable('clip file missing');
    }
    _finish(_clip);
    final playing = _clip = Completer<void>();
    final player = _player ??= _create();
    try {
      await player.stop();
      await player.play(DeviceFileSource(clip.path));
    } on Object catch (error) {
      _finish(playing);
      throw PlaybackUnavailable('playing failed: $error');
    }
    final timer = Timer(clip.duration + grace, () => _finish(playing));
    try {
      await playing.future;
    } finally {
      timer.cancel();
    }
  }

  @override
  Future<void> stop() async {
    _finish(_clip);
    try {
      await _player?.stop();
    } on Object {
      // Nothing playing or no player: the clip is ended either way.
    }
  }

  /// Frees the player (the theater screen closes).
  Future<void> dispose() async {
    _finish(_clip);
    await _completions?.cancel();
    await _player?.dispose();
    _player = null;
  }

  AudioPlayer _create() {
    AudioLogger.logLevel = AudioLogLevel.error;
    final player = AudioPlayer();
    player
        .setAudioContext(AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
          android: const AudioContextAndroid(
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
          ),
        ))
        .ignore();
    _completions = player.onPlayerComplete.listen((_) => _finish(_clip));
    return player;
  }

  void _finish(Completer<void>? clip) {
    if (clip == null || clip.isCompleted) return;
    if (identical(clip, _clip)) _clip = null;
    clip.complete();
  }
}
