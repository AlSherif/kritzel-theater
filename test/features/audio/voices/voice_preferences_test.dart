// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults to automatic voices and the normal tempo', () async {
    final preferences = VoicePreferences();
    expect(await preferences.voiceFor('de-DE'), isNull);
    expect(await preferences.tempo(), Tempo.normal);
  });

  test('stores the voice per language and the tempo', () async {
    final preferences = VoicePreferences();
    await preferences.setVoiceFor(
        'de-DE', 'com.apple.voice.premium.de-DE.Anna');
    await preferences.setVoiceFor('en-US', 'Samantha');
    await preferences.setTempo(Tempo.slower);

    // A new instance reads the same store.
    final again = VoicePreferences();
    expect(await again.voiceFor('de-AT'), 'com.apple.voice.premium.de-DE.Anna');
    expect(await again.voiceFor('en-GB'), 'Samantha');
    expect(await again.tempo(), Tempo.slower);

    final store = await SharedPreferences.getInstance();
    expect(store.getKeys(),
        {'theater.voice.de', 'theater.voice.en', 'theater.tempo'});
  });

  test('automatic removes the preferred voice', () async {
    final preferences = VoicePreferences();
    await preferences.setVoiceFor('de-DE', 'Anna');
    await preferences.setVoiceFor('de-DE', null);
    expect(await preferences.voiceFor('de-DE'), isNull);
  });

  test('stores the narrator\'s own voice per language', () async {
    final preferences = VoicePreferences();
    expect(await preferences.narratorVoiceFor('en-US'), isNull);
    await preferences.setNarratorVoiceFor('en-US', 'me');
    expect(await VoicePreferences().narratorVoiceFor('en-GB'), 'me');
    expect(await preferences.voiceFor('en-US'), isNull);
    final store = await SharedPreferences.getInstance();
    expect(store.getKeys(), {'theater.narratorVoice.en'});
    await preferences.setNarratorVoiceFor('en-US', null);
    expect(await preferences.narratorVoiceFor('en-US'), isNull);
  });

  test('an unknown tempo value reads as normal', () async {
    SharedPreferences.setMockInitialValues({'theater.tempo': 'warp'});
    expect(await VoicePreferences().tempo(), Tempo.normal);
  });

  test('reads give defaults when the store is unavailable', () async {
    final preferences =
        VoicePreferences(() => Future.error(StateError('no store')));
    expect(await preferences.voiceFor('de-DE'), isNull);
    expect(await preferences.narratorVoiceFor('de-DE'), isNull);
    expect(await preferences.tempo(), Tempo.normal);
    await expectLater(preferences.setTempo(Tempo.faster), throwsStateError);
  });
}
