// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/voices/presentation/voice_providers.dart'
    show ownVoiceProvider;

import 'voice_fakes.dart';

/// The voice packs are chosen in one place (review C3): the licences, the own voice, the voice
/// of a show and the Voices settings all read [voicePacksProvider].
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one VoicePacks for the licences, the own voice and every show',
      () async {
    final packs = FakeVoicePacks(const [thorstenPack, coriPack]);
    final container = ProviderContainer(
        overrides: [voicePacksProvider.overrideWithValue(packs)]);
    addTearDown(container.dispose);

    expect(container.read(voicePacksProvider), same(packs));
    registerVoiceLicences(container.read(voicePacksProvider));
    expect(packs.licencesRegistered, 1);

    // The own voice speaks with exactly these packs, and the app keeps one.
    final own = container.read(ownVoiceProvider);
    expect(container.read(ownVoiceProvider), same(own));
    expect((await own.options()).map((voice) => voice.id),
        ['app:de-thorsten-medium', 'app:en-hifi-tts-92-medium']);

    // Each show gets its own voice over that own voice.
    final makeVoice = container.read(deviceVoiceProvider);
    expect(makeVoice(), isNot(same(makeVoice())));
  });
}
