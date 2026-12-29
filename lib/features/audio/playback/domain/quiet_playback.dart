// SPDX-License-Identifier: AGPL-3.0-or-later

/// Plays a short sound from the app's bundle quietly, beside whatever else sounds (plan
/// motion-and-sound, Decision 8): it takes no audio focus from another app or from the app's
/// own voices, and it never claims the app's `SoundFocus`. Whoever uses it asks the focus
/// first (`SoundFocus.isFree`) and stops it when the focus is claimed. `audio` knows nothing
/// about what the sounds are for.
abstract interface class QuietPlayback {
  /// Plays the bundled sound [asset] (its asset key, e.g. `assets/…/tap.m4a`) at [gain]
  /// (0 to 1, a share of the file's own level). A sound that can't be played is simply not
  /// heard: this never throws. A sound still playing is not waited for.
  Future<void> playQuietly(String asset, {required double gain});

  /// Ends whatever is playing at once.
  Future<void> stop();
}
