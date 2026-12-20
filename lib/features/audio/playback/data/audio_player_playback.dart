// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';

import '../domain/audio_playback.dart';

/// [AudioPlayback] over `audioplayers` (ADR-0010, ADR-0021): plays a clip file as it is, never
/// changed in pitch or rate, from its start point to its end point (a recording's trim). One
/// player for the whole show, created on the first clip.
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
  // When the current clip may report its end at the earliest: a completion event before that
  // is a late one of an earlier clip.
  DateTime _endsNotBefore = DateTime(0);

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
      if (playing.isCompleted) return; // stopped while starting
      final length = clip.playedLength;
      _endsNotBefore = DateTime.now().add(length - _earlyEnd);
      await player.play(DeviceFileSource(clip.path),
          position: clip.start == Duration.zero ? null : clip.start);
      if (playing.isCompleted) {
        // Stopped while starting: the clip must not go on after the stop.
        await player.stop();
        return;
      }
    } on Object catch (error) {
      _finish(playing);
      throw PlaybackUnavailable('playing failed: $error');
    }
    // A trimmed clip is stopped at its end point; any clip ends at the latest [grace] after
    // its length (a missed completion event must not stall the show).
    final end = clip.end;
    final timer = end == null || end >= clip.duration
        ? Timer(clip.playedLength + grace, () => _finish(playing))
        : Timer(clip.playedLength, () {
            if (identical(playing, _clip)) _player?.stop().ignore();
            _finish(playing);
          });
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
    _completions = player.onPlayerComplete.listen((_) {
      if (DateTime.now().isBefore(_endsNotBefore)) return;
      _finish(_clip);
    });
    return player;
  }

  /// How much earlier than its duration a clip's real end may be reported.
  static const _earlyEnd = Duration(milliseconds: 300);

  void _finish(Completer<void>? clip) {
    if (clip == null || clip.isCompleted) return;
    if (identical(clip, _clip)) _clip = null;
    clip.complete();
  }
}
