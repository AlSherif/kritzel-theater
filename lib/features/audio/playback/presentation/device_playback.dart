// SPDX-License-Identifier: AGPL-3.0-or-later

import '../data/audio_player_playback.dart';
import '../data/audio_player_quiet_playback.dart';
import '../domain/audio_playback.dart';
import '../domain/quiet_playback.dart';

/// The player for clips on this device ([AudioPlayback] over the platform's audio output; one per
/// show, with a native player of its own for each clip). [dispose] frees it when its user closes.
final class DevicePlayback implements AudioPlayback {
  final _player = AudioPlayerPlayback();

  @override
  Future<void> play(Clip clip) => _player.play(clip);

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.resume();

  /// Frees the native player (e.g. the theater screen closes).
  Future<void> dispose() => _player.dispose();
}

/// The quiet player for short bundled sounds on this device ([QuietPlayback] over the
/// platform's audio output). [dispose] frees its native players.
final class DeviceQuietPlayback implements QuietPlayback {
  final _player = AudioPlayerQuietPlayback();

  @override
  Future<void> playQuietly(String asset, {required double gain}) =>
      _player.playQuietly(asset, gain: gain);

  @override
  Future<void> stop() => _player.stop();

  /// Frees the native players.
  Future<void> dispose() => _player.dispose();
}
