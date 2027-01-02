// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:kritzel_theater/core/pausable_timer.dart';

import '../domain/audio_playback.dart';

/// [AudioPlayback] over `audioplayers` (ADR-0010, ADR-0021): plays a clip file as it is, never
/// changed in pitch or rate, from its start point to its end point (a recording's trim).
///
/// Each clip gets a native player of its own, freed when the clip ends. One player for all clips
/// stalls a show on iOS: the plugin (audioplayers_darwin 6.5.0, `onSoundComplete`) reports a
/// clip's end, seeks, and only then releases the player; the next clip, asked for in between,
/// is wiped while it loads and its `play` never answers (the likely cause of two nightly runs whose
/// show stood still).
///
/// A line completes on its player's completion event, on [stop], or at the latest [grace] after
/// the clip's own duration (a missed completion event must not stall the show). A player that is
/// stuck while it starts makes the clip unavailable, for the same reason ([startAnswers]). On iOS
/// the playback category keeps the show audible with the silent switch on, like the
/// text-to-speech voice.
///
/// [pause] holds the native player and the clip's own timers (plan player-pause); a clip asked
/// for while paused starts on [resume].
class AudioPlayerPlayback implements AudioPlayback {
  AudioPlayerPlayback(
      {this.grace = const Duration(seconds: 2),
      this.startCheck = const Duration(milliseconds: 500),
      this.startAnswers = 30});

  /// How long past a clip's duration the line waits for the completion event.
  final Duration grace;

  /// While a clip starts, its player is asked where it is, once per [startCheck]. After
  /// [startAnswers] answers without a start it is stuck: the device has had the time to load a
  /// small local file. A device that is only busy doesn't get there: while the app or its
  /// platform side stands still, nothing is asked or answered.
  final Duration startCheck;
  final int startAnswers;

  /// The current clip's player, and the freeing of the one before it.
  AudioPlayer? _player;
  Future<void> _freed = Future.value();
  Completer<void>? _clip;

  /// Whether [pause] holds the player, and what a clip waiting to start waits for.
  var _paused = false;
  Completer<void>? _resumed;

  /// Whether the native player holds the current clip (started, not yet ended or stopped).
  var _started = false;

  /// Whether the iOS audio session is set ([_setContext]).
  var _sessionSet = false;

  /// The current clip's end or grace timer.
  PausableTimer? _timer;

  @override
  Future<void> play(Clip clip) async {
    if (!File(clip.path).existsSync()) {
      throw const PlaybackUnavailable('clip file missing');
    }
    _finish(_clip);
    final playing = _clip = Completer<void>();
    // A clip asked for while paused starts when the show goes on (or never, after a stop).
    while (_paused) {
      await (_resumed ??= Completer<void>()).future;
      if (playing.isCompleted) return;
    }
    final player = _player = _create(playing);
    try {
      await _start(player, clip, playing);
    } on Object catch (error) {
      if (playing.isCompleted) return; // stopped while starting
      _finish(playing);
      throw error is PlaybackUnavailable
          ? error
          : PlaybackUnavailable('playing failed: $error');
    }
    if (playing.isCompleted) return; // stopped while starting
    _started = true;
    // Paused while starting: the clip holds at once.
    if (_paused) player.pause().ignore();
    // A trimmed clip is stopped at its end point; any clip ends at the latest [grace] after
    // its length (a missed completion event must not stall the show).
    final end = clip.end;
    final timer = _timer = PausableTimer(
        end == null || end >= clip.duration
            ? clip.playedLength + grace
            : clip.playedLength,
        () => _finish(playing),
        paused: _paused);
    try {
      await playing.future;
    } finally {
      timer.cancel();
      if (identical(_timer, timer)) _timer = null;
    }
  }

  /// Loads and starts [clip]; returns early when [playing] ends meanwhile, and fails when the
  /// player is stuck ([startAnswers]; a pause doesn't count).
  Future<void> _start(
      AudioPlayer player, Clip clip, Completer<void> playing) async {
    final stuck = Completer<void>();
    var answers = 0;
    var asking = false;
    final checks = Timer.periodic(startCheck, (_) async {
      if (_paused || asking) return;
      asking = true;
      try {
        await player.getCurrentPosition();
      } on Object {
        // An error is an answer, too.
      }
      asking = false;
      if (++answers == startAnswers) {
        stuck.completeError(
            const PlaybackUnavailable('the player did not start'));
      }
    });
    try {
      await Future.any([
        player.play(DeviceFileSource(clip.path),
            position: clip.start == Duration.zero ? null : clip.start),
        playing.future,
        stuck.future,
      ]);
    } finally {
      checks.cancel();
    }
  }

  @override
  Future<void> pause() async {
    if (_paused) return;
    _paused = true;
    _timer?.pause();
    if (!_started) return;
    try {
      await _player?.pause();
    } on Object {
      // No player or nothing to hold: the clip is held either way by its timer.
    }
  }

  @override
  Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    _timer?.resume();
    _release();
    if (!_started) return;
    try {
      await _player?.resume();
    } on Object {
      // The player failed to go on: the clip's timer still ends the line.
    }
  }

  /// Lets a clip waiting for [resume] go on (it starts, or ends when it was stopped).
  void _release() {
    final waiting = _resumed;
    _resumed = null;
    waiting?.complete();
  }

  @override
  Future<void> stop() async {
    _paused = false;
    _finish(_clip);
    _release();
    await _freed;
  }

  /// Frees the player (the theater screen closes).
  Future<void> dispose() => stop();

  /// The player of the clip [playing], which its completion event ends.
  AudioPlayer _create(Completer<void> playing) {
    AudioLogger.logLevel = AudioLogLevel.error;
    final player = AudioPlayer()
      // Nobody reads the position; the default updater would ask for it every frame.
      ..positionUpdater = null;
    _setContext(player);
    // Errors come with `play`, too.
    player.onPlayerComplete
        .listen((_) => _finish(playing), onError: (Object _) {});
    return player;
  }

  /// On Android the context is each player's own. On iOS it is the app's one audio session, set
  /// with the first clip only: the call waits for the native player, so a clip that is stopped
  /// for the microphone could still set the session back while a dictation or recording starts.
  void _setContext(AudioPlayer player) {
    if (_sessionSet && defaultTargetPlatform == TargetPlatform.iOS) return;
    _sessionSet = true;
    player
        .setAudioContext(AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
          android: const AudioContextAndroid(
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
          ),
        ))
        .ignore();
  }

  /// Ends [clip] and frees its player: nothing of it is heard or reported any more.
  void _finish(Completer<void>? clip) {
    if (clip == null || clip.isCompleted) return;
    if (identical(clip, _clip)) {
      final player = _player;
      _clip = null;
      _player = null;
      _started = false;
      if (player != null) {
        _freed = player.dispose().then((_) {}, onError: (Object _) {
          // No audio output or already gone: the clip is ended either way.
        });
      }
    }
    clip.complete();
  }
}
