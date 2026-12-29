// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../domain/quiet_playback.dart';

/// [QuietPlayback] over `audioplayers`: one low-latency player per sound, kept loaded, so a
/// tap is heard at once.
///
/// Android: the sounds are interface sounds (`assistanceSonification`), which follow the
/// device's ringer mode, and take no audio focus, so music and the app's own voices play on.
///
/// iOS: nothing is played yet. `audioplayers` has one audio session for the whole app, and the
/// app keeps it in the `playback` category so shows and hints are heard with the silent switch
/// on; a sound played there would ignore the silent switch and stop the family's music, and
/// switching the category for it would silence the voices. A player of its own for ambient
/// sounds is a follow-up (`TASKS.md`).
class AudioPlayerQuietPlayback implements QuietPlayback {
  AudioPlayerQuietPlayback({TargetPlatform? platform}) : _platform = platform;

  final TargetPlatform? _platform;
  final Map<String, Future<AudioPlayer>> _players = {};
  bool _disposed = false;

  /// Counts the stops: a sound asked for before a stop is not started after it.
  int _stops = 0;

  /// Whether this device plays quiet sounds at all.
  bool get supported =>
      (_platform ?? defaultTargetPlatform) == TargetPlatform.android;

  static const _assetsPrefix = 'assets/';

  @override
  Future<void> playQuietly(String asset, {required double gain}) async {
    if (!supported || _disposed) return;
    try {
      final stops = _stops;
      // one player per sound, also when two plays meet while it is made
      final player = await (_players[asset] ??= _create());
      if (_disposed || stops != _stops) return;
      await player.stop();
      if (_disposed || stops != _stops) return;
      // `AssetSource` adds the bundle's `assets/` itself
      final path = asset.startsWith(_assetsPrefix)
          ? asset.substring(_assetsPrefix.length)
          : asset;
      await player.play(AssetSource(path), volume: gain.clamp(0.0, 1.0));
    } on Object {
      // a sound that can't be played is not heard; nothing is logged
    }
  }

  Future<AudioPlayer> _create() async {
    final player = AudioPlayer();
    // No position updates: nobody reads them, and the default updater asks for a frame as
    // long as a sound counts as playing. A low-latency player never reports its end, so the
    // app would draw frames for ever after the first sound.
    player.positionUpdater = null;
    await player.setAudioContext(AudioContext(
      android: const AudioContextAndroid(
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.assistanceSonification,
        audioFocus: AndroidAudioFocus.none,
      ),
    ));
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setReleaseMode(ReleaseMode.stop);
    return player;
  }

  @override
  Future<void> stop() async {
    _stops++;
    for (final made in _players.values.toList()) {
      try {
        await (await made).stop();
      } on Object {
        // nothing playing: ended either way
      }
    }
  }

  /// Frees the native players.
  Future<void> dispose() async {
    _disposed = true;
    final players = _players.values.toList();
    _players.clear();
    for (final made in players) {
      try {
        await (await made).dispose();
      } on Object {
        // already gone
      }
    }
  }
}
