// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/audio/audio.dart'
    show DeviceQuietPlayback, QuietPlayback, SoundFocus, soundFocusProvider;
import '../features/themes/themes.dart'
    show
        InterfaceSounds,
        SoundId,
        SoundMap,
        interfaceSoundsProvider,
        soundMapProvider;

/// The look's sounds on `audio`'s quiet playback (plan motion-and-sound, Decisions 6 to 8;
/// ADR-0031: `themes` uses no module, the shell wires its port). A look sound never takes the
/// app's sound focus: it plays only while nobody holds it (a spoken hint, a recording,
/// dictation, a show) and stops when somebody claims it. Its level is fixed and low.
final class FocusedLookSounds implements InterfaceSounds {
  FocusedLookSounds({
    required SoundFocus focus,
    required QuietPlayback playback,
    required String? Function(SoundId id) assetOf,
  })  : _focus = focus,
        _playback = playback,
        _assetOf = assetOf {
    // somebody speaks, records or plays: the look is quiet at once
    _claims = focus.changes.listen((claim) {
      if (claim != null) unawaited(_quietly(_playback.stop));
    });
  }

  /// A share of the files' own level, which peaks at −12 dBFS or lower: together about
  /// 18 dB under a voice at full level (Decision 6). No setting: one switch is enough.
  static const gain = 0.5;

  final SoundFocus _focus;
  final QuietPlayback _playback;
  final String? Function(SoundId id) _assetOf;
  late final StreamSubscription<Object?> _claims;

  @override
  void play(SoundId id) {
    if (!_focus.isFree) return;
    final asset = _assetOf(id);
    if (asset == null) return;
    unawaited(_quietly(() => _playback.playQuietly(asset, gain: gain)));
  }

  /// Never throws and never waits: a sound that fails is not heard.
  static Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object {
      // not heard
    }
  }

  Future<void> dispose() => _claims.cancel();
}

/// Wires `themes`' [interfaceSoundsProvider] to `audio` (see [FocusedLookSounds]); the sound
/// files are the ones `assets/themes/sounds.json` names ([soundMapProvider]).
List<Override> lookSoundOverrides() => [
      interfaceSoundsProvider.overrideWith((ref) {
        final playback = DeviceQuietPlayback();
        // read when a sound is asked for: the map loads after the first frame
        SoundMap map() => ref.read(soundMapProvider).value ?? SoundMap.empty;
        final sounds = FocusedLookSounds(
          focus: ref.watch(soundFocusProvider),
          playback: playback,
          assetOf: (id) => map().assetOf(id),
        );
        ref.onDispose(() {
          unawaited(sounds.dispose());
          unawaited(playback.dispose());
        });
        return sounds;
      }),
    ];
