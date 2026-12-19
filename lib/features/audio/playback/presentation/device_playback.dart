// SPDX-License-Identifier: AGPL-3.0-or-later

import '../data/audio_player_playback.dart';
import '../domain/audio_playback.dart';

/// The player for clips on this device ([AudioPlayback] over the platform's audio output; one per
/// show, it keeps one native player while it plays). [dispose] frees it when its user closes.
final class DevicePlayback implements AudioPlayback {
  final _player = AudioPlayerPlayback();

  @override
  Future<void> play(Clip clip) => _player.play(clip);

  @override
  Future<void> stop() => _player.stop();

  /// Frees the native player (e.g. the theater screen closes).
  Future<void> dispose() => _player.dispose();
}
