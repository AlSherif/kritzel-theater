// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/look_sound_wiring.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../support/look_app.dart';

/// The look's sounds on `audio` (plan motion-and-sound, Decisions 6 to 8): a look sound never
/// takes the sound focus, plays only while nobody holds it and stops when somebody claims it.
final class _Quiet implements QuietPlayback {
  final List<(String, double)> played = [];
  int stops = 0;
  bool broken = false;

  @override
  Future<void> playQuietly(String asset, {required double gain}) async {
    if (broken) throw StateError('no audio');
    played.add((asset, gain));
  }

  @override
  Future<void> stop() async {
    if (broken) throw StateError('no audio');
    stops++;
  }
}

void main() {
  FocusedLookSounds wired(SoundFocus focus, _Quiet quiet) {
    final sounds = FocusedLookSounds(
        focus: focus, playback: quiet, assetOf: testSounds.assetOf);
    addTearDown(sounds.dispose);
    return sounds;
  }

  test('a sound plays quietly from its file while nobody holds the focus',
      () async {
    final focus = SoundFocus(), quiet = _Quiet();
    wired(focus, quiet).play(SoundId.rip);
    await pumpEventQueue();
    expect(quiet.played, [('assets/themes/sounds/rip.m4a', 0.5)]);
    expect(FocusedLookSounds.gain, lessThanOrEqualTo(0.5),
        reason: 'well below a voice');
    // it took no focus itself
    expect(focus.isFree, isTrue);
  });

  test('none while a hint, a recording, dictation or a show holds the focus',
      () async {
    for (final use in SoundUse.values) {
      final focus = SoundFocus(), quiet = _Quiet();
      final sounds = wired(focus, quiet);
      final claim = focus.claim(use);
      sounds
        ..play(SoundId.tap)
        ..play(SoundId.pageTurn);
      await pumpEventQueue();
      expect(quiet.played, isEmpty, reason: use.name);
      // given back: the look sounds again
      claim.release();
      sounds.play(SoundId.tap);
      await pumpEventQueue();
      expect(quiet.played, hasLength(1), reason: use.name);
    }
  });

  test('a sound that plays stops when somebody claims the focus', () async {
    final focus = SoundFocus(), quiet = _Quiet();
    wired(focus, quiet).play(SoundId.pageTurn);
    await pumpEventQueue();
    expect(quiet.stops, 0);
    final claim = focus.claim(SoundUse.hint);
    await pumpEventQueue();
    expect(quiet.stops, 1);
    // a release stops nothing
    claim.release();
    await pumpEventQueue();
    expect(quiet.stops, 1);
  });

  test('a sound without a file and a player that fails are simply not heard',
      () async {
    final focus = SoundFocus(), quiet = _Quiet();
    final sounds = wired(focus, quiet);
    sounds.play(const SoundId('later'));
    await pumpEventQueue();
    expect(quiet.played, isEmpty);
    quiet.broken = true;
    sounds.play(SoundId.tap);
    focus.claim(SoundUse.show);
    await pumpEventQueue();
  });

  test('the shell wires the port to the app\'s one sound focus', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer(overrides: [
      ...lookSoundOverrides(),
      soundMapProvider.overrideWith((ref) => testSounds),
    ]);
    addTearDown(container.dispose);
    expect(
        ProviderContainer().read(interfaceSoundsProvider), isA<SilentSounds>());
    final sounds = container.read(interfaceSoundsProvider);
    expect(sounds, isA<FocusedLookSounds>());
    // held: nothing reaches the device's player
    final claim = container.read(soundFocusProvider).claim(SoundUse.show);
    sounds.play(SoundId.tap);
    claim.release();
    // free: the port never throws and never waits, whatever the device's player does (in a
    // test there is none)
    await container.read(soundMapProvider.future);
    sounds.play(SoundId.tap);
    await pumpEventQueue();
  });
}
