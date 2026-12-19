// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/personal_voice_channel.dart';
import 'package:kritzel_theater/features/audio/voices/domain/personal_voice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';

const channel = MethodChannel('kritzel/audio/personal_voice');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];

  void answer(Object? Function(MethodCall call) handler) {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return handler(call);
    });
  }

  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  test('maps the access the runner reports', () async {
    for (final access in PersonalVoiceAccess.values) {
      answer((_) => access.name);
      expect(await PersonalVoiceChannel().access(), access);
    }
    expect(calls, ['status']);
  });

  test('asks iOS only on request', () async {
    answer((call) => call.method == 'request' ? 'authorized' : 'notDetermined');
    final port = PersonalVoiceChannel();
    expect(await port.access(), PersonalVoiceAccess.notDetermined);
    expect(await port.requestAccess(), PersonalVoiceAccess.authorized);
    expect(calls, ['status', 'request']);
  });

  test('an unknown answer, an error or no runner channel is unsupported',
      () async {
    answer((_) => 'restricted');
    expect(
        await PersonalVoiceChannel().access(), PersonalVoiceAccess.unsupported);
    answer((_) => throw PlatformException(code: 'boom'));
    expect(await PersonalVoiceChannel().requestAccess(),
        PersonalVoiceAccess.unsupported);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    expect(
        await PersonalVoiceChannel().access(), PersonalVoiceAccess.unsupported);
    expect(await PersonalVoiceChannel().voices(), isEmpty);
  });

  test('lists the Personal Voices, marked', () async {
    answer((_) => [
          {
            'identifier': 'com.apple.speech.personalvoice.1',
            'name': 'Patric',
            'locale': 'en-US',
            'quality': 'enhanced',
          },
          {'identifier': 'no name or locale'},
        ]);
    final voices = await PersonalVoiceChannel().voices();
    expect([
      for (final v in voices) (v.id, v.name, v.locale, v.quality)
    ], [
      (
        'com.apple.speech.personalvoice.1',
        'Patric',
        'en-US',
        VoiceQuality.enhanced
      ),
    ]);
    expect(voices.single.personal, isTrue);
    expect(voices.single.isLocal, isTrue);
  });

  test('only iOS has a Personal Voice', () {
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      expect(devicePersonalVoice() is PersonalVoiceChannel,
          platform == TargetPlatform.iOS,
          reason: platform.name);
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
