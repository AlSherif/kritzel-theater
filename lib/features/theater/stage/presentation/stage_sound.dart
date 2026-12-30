// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio_model.dart'
    show AudioPlayback, SoundFocus, VoiceSource;

/// A player the stage made for one show's recorded lines, and how to free it when the show
/// closes.
typedef StagePlayback = ({
  AudioPlayback player,
  Future<void> Function() release
});

/// What the stage needs from the device to make sound (ADR-0040): the stage's sound port. The
/// theater doesn't know the device's voices and players (they belong to `audio`); a composition
/// root fills this port: the app with `audio`'s voice of a show, its sound focus and its device
/// player (`lib/app/stage_wiring.dart`), a second root such as the web stage with its own.
final class StageSound {
  const StageSound({
    required this.voice,
    required this.focus,
    required this.playback,
  });

  /// Makes the voice of a show, used when the caller passes none.
  final VoiceSource Function() voice;

  /// The sound focus a show holds while it plays, so no spoken screen hint talks over it.
  final SoundFocus focus;

  /// Makes the player of a show's recorded lines, used when the show has clips and the caller
  /// passes no player; the stage releases it when it closes.
  final StagePlayback Function() playback;
}

/// The [StageSound] of this composition root. Unwired it throws a [StateError]: a stage without
/// its sound wiring is a wiring mistake, not a silent show.
final stageSoundProvider = Provider<StageSound>((ref) => throw StateError(
    'stageSoundProvider is not wired: override it in the composition root '
    '(lib/app/stage_wiring.dart, stageSoundOverrides())'));
