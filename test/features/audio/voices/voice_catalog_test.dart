// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_catalog.dart';
import 'package:kritzel_theater/features/audio/voices/domain/personal_voice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';

const channel = MethodChannel('flutter_tts');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void answerVoices(Object? Function() voices) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getVoices') return voices();
        return 1;
      });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  test('maps iOS voices (quality, identifier, character voices)', () async {
    answerVoices(() => [
          {
            'name': 'Anna',
            'locale': 'de-DE',
            'quality': 'premium',
            'gender': 'female',
            'identifier': 'com.apple.voice.premium.de-DE.Anna',
          },
          {
            'name': 'Markus',
            'locale': 'de-DE',
            'quality': 'enhanced',
            'identifier': 'com.apple.voice.enhanced.de-DE.Markus',
          },
          {
            'name': 'Helena',
            'locale': 'de-DE',
            'quality': 'default',
            'identifier': 'com.apple.voice.compact.de-DE.Helena',
          },
          {
            'name': 'Grandpa',
            'locale': 'de-DE',
            'quality': 'default',
            'identifier': 'com.apple.eloquence.de-DE.Grandpa',
          },
          {
            'name': 'Bubbles',
            'locale': 'en-US',
            'quality': 'default',
            'identifier': 'com.apple.speech.synthesis.voice.Bubbles',
          },
        ]);
    final voices = await VoiceCatalog(FlutterTts()).voices();

    expect([
      for (final v in voices) v.id
    ], [
      'com.apple.voice.premium.de-DE.Anna',
      'com.apple.voice.enhanced.de-DE.Markus',
      'com.apple.voice.compact.de-DE.Helena',
      'com.apple.eloquence.de-DE.Grandpa',
      'com.apple.speech.synthesis.voice.Bubbles',
    ]);
    expect([
      for (final v in voices) v.quality
    ], [
      VoiceQuality.premium,
      VoiceQuality.enhanced,
      VoiceQuality.normal,
      VoiceQuality.normal,
      VoiceQuality.normal,
    ]);
    expect([for (final v in voices) v.character],
        [false, false, false, true, true]);
    expect(voices.first.name, 'Anna');
    expect(voices.first.locale, 'de-DE');
    expect(voices.every((v) => v.isLocal), isTrue);
  });

  test('maps Android voices (quality, network, not installed)', () async {
    answerVoices(() => [
          {
            'name': 'de-de-x-deb-local',
            'locale': 'de-DE',
            'quality': 'high',
            'latency': 'normal',
            'network_required': '0',
            'features': 'embeddedTts',
          },
          {
            'name': 'de-de-x-deb-network',
            'locale': 'de-DE',
            'quality': 'very high',
            'latency': 'normal',
            'network_required': '1',
            'features': 'networkTimeoutMs\tnetworkRetriesCount',
          },
          {
            'name': 'de-de-x-nfh-local',
            'locale': 'de-DE',
            'quality': 'low',
            'network_required': '0',
            'features': 'embeddedTts\tnotInstalled',
          },
          {
            'name': 'en-us-x-streamed',
            'locale': 'en-US',
            'quality': 'unknown',
            'network_required': '0',
            'features': 'networkTts',
          },
        ]);
    final voices = await VoiceCatalog(FlutterTts()).voices();

    expect([
      for (final v in voices) v.id
    ], [
      'de-de-x-deb-local',
      'de-de-x-deb-network',
      'de-de-x-nfh-local',
      'en-us-x-streamed',
    ]);
    expect([
      for (final v in voices) v.quality
    ], [
      VoiceQuality.enhanced,
      VoiceQuality.premium,
      VoiceQuality.compact,
      VoiceQuality.normal,
    ]);
    expect([for (final v in voices) v.isLocal], [true, false, false, false]);
    expect(voices[1].requiresNetwork, isTrue);
    expect(voices[2].installed, isFalse);
    expect(voices[3].requiresNetwork, isTrue);
  });

  test('skips entries without name or locale', () async {
    answerVoices(() => [
          {'name': 'x'},
          {'locale': 'de-DE'},
          'not a map',
          {'name': 'ok', 'locale': 'de_DE'},
        ]);
    final voices = await VoiceCatalog(FlutterTts()).voices();
    expect([for (final v in voices) (v.id, v.locale)], [('ok', 'de-DE')]);
  });

  test('gives no voices when the engine gives none or fails', () async {
    answerVoices(() => null);
    expect(await VoiceCatalog(FlutterTts()).voices(), isEmpty);
    answerVoices(() => throw PlatformException(code: 'no engine'));
    expect(await VoiceCatalog(FlutterTts()).voices(), isEmpty);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    expect(await VoiceCatalog(FlutterTts()).voices(), isEmpty);
  });

  group('Personal Voices', () {
    const zoe = {
      'name': 'Zoe',
      'locale': 'en-US',
      'quality': 'premium',
      'identifier': 'com.apple.voice.premium.en-US.Zoe',
    };
    const listed = VoiceOption(
        id: 'personal.listed',
        name: 'Me',
        locale: 'en-US',
        quality: VoiceQuality.normal,
        personal: true);
    const unlisted = VoiceOption(
        id: 'personal.unlisted',
        name: 'Me too',
        locale: 'de-DE',
        quality: VoiceQuality.normal,
        personal: true);

    test('marks the engine\'s Personal Voices and adds the ones it misses',
        () async {
      answerVoices(() => [
            zoe,
            {
              'name': 'Me',
              'locale': 'en-US',
              'quality': 'default',
              'identifier': 'personal.listed',
            },
          ]);
      final voices =
          await VoiceCatalog(FlutterTts(), const _Personal([listed, unlisted]))
              .voices();
      expect([
        for (final v in voices) (v.id, v.personal)
      ], [
        ('com.apple.voice.premium.en-US.Zoe', false),
        ('personal.listed', true),
        ('personal.unlisted', true),
      ]);
    });

    test(
        'gives no voices when the engine gives none, even with a Personal Voice',
        () async {
      answerVoices(() => null);
      expect(
          await VoiceCatalog(FlutterTts(), const _Personal([listed])).voices(),
          isEmpty);
    });

    test('lists only the engine\'s voices without a Personal Voice', () async {
      answerVoices(() => [zoe]);
      final voices =
          await VoiceCatalog(FlutterTts(), const NoPersonalVoice()).voices();
      expect([for (final v in voices) v.personal], [false]);
    });
  });
}

class _Personal implements PersonalVoicePort {
  const _Personal(this._voices);

  final List<VoiceOption> _voices;

  @override
  Future<PersonalVoiceAccess> access() async => PersonalVoiceAccess.authorized;

  @override
  Future<PersonalVoiceAccess> requestAccess() async =>
      PersonalVoiceAccess.authorized;

  @override
  Future<List<VoiceOption>> voices() async => _voices;
}
