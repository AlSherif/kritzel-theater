// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio_model.dart';
import 'package:kritzel_web_stage/src/browser_voice.dart';
import 'package:kritzel_web_stage/src/page_port.dart';
import 'package:kritzel_web_stage/src/voice_choice.dart';

final class FakeSpeech implements SpeechEngine {
  final spoken =
      <({String text, String lang, String uri, double pitch, double rate})>[];
  var cancelled = 0;
  var answer = true;

  @override
  Future<bool> speak(String text,
      {required String lang,
      required String voiceUri,
      required double pitch,
      required double rate}) async {
    spoken
        .add((text: text, lang: lang, uri: voiceUri, pitch: pitch, rate: rate));
    return answer;
  }

  @override
  void cancel() => cancelled++;

  var pauses = 0, resumes = 0;

  @override
  void pause() => pauses++;

  @override
  void resume() => resumes++;
}

const voices = [
  BrowserVoiceInfo(name: 'Anna', uri: 'anna-plain', lang: 'de-DE', local: true),
  BrowserVoiceInfo(
      name: 'Anna (Enhanced)', uri: 'anna-better', lang: 'de-DE', local: true),
  BrowserVoiceInfo(
      name: 'Google US English', uri: 'google', lang: 'en-US', local: false),
];

SpokenLine line(String language, {double pitch = 1, double speed = 1}) =>
    SpokenLine(
        text: 'Hallo',
        language: language,
        speaker:
            RoleLineSpeaker('fox', VoiceShape(pitch: pitch, speed: speed)));

void main() {
  test('speaks a line with the best local voice, its pitch and speed',
      () async {
    final speech = FakeSpeech();
    await BrowserVoice(speech, voices, const VoiceSettings())
        .speak(line('de-DE', pitch: 1.4, speed: 0.8));
    expect(speech.spoken.single, (
      text: 'Hallo',
      lang: 'de-DE',
      uri: 'anna-better',
      pitch: 1.4,
      rate: 0.8
    ));
  });

  test('the picked voice speaks its language', () async {
    final speech = FakeSpeech();
    await BrowserVoice(
            speech, voices, const VoiceSettings(picked: {'de': 'anna-plain'}))
        .speak(line('de-DE'));
    expect(speech.spoken.single.uri, 'anna-plain');
  });

  test('unavailable with the sound off, without a local voice, or on failure',
      () async {
    final speech = FakeSpeech();
    await expectLater(
        BrowserVoice(speech, voices, const VoiceSettings(sound: false))
            .speak(line('de-DE')),
        throwsA(isA<VoiceUnavailable>()));
    // English has only a network voice here: never used.
    await expectLater(
        BrowserVoice(speech, voices, const VoiceSettings())
            .speak(line('en-US')),
        throwsA(isA<VoiceUnavailable>()));
    expect(speech.spoken, isEmpty);
    speech.answer = false;
    await expectLater(
        BrowserVoice(speech, voices, const VoiceSettings())
            .speak(line('de-DE')),
        throwsA(isA<VoiceUnavailable>()));
  });

  test('a live voice speaks with a list that arrived after the show started',
      () async {
    final speech = FakeSpeech();
    var listed = const <BrowserVoiceInfo>[];
    final voice =
        BrowserVoice.live(speech, () => listed, const VoiceSettings());
    await expectLater(
        voice.speak(line('de-DE')), throwsA(isA<VoiceUnavailable>()));
    listed = voices;
    await voice.speak(line('de-DE'));
    expect(speech.spoken.single.uri, 'anna-better');
  });

  test('stop cancels the browser\'s speech', () async {
    final speech = FakeSpeech();
    await BrowserVoice(speech, voices, const VoiceSettings()).stop();
    expect(speech.cancelled, 1);
  });

  test(
      'pause and resume hold and continue the browser\'s speech (plan player-pause)',
      () async {
    final speech = FakeSpeech();
    final voice = BrowserVoice(speech, voices, const VoiceSettings());
    await voice.pause();
    await voice.resume();
    expect((speech.pauses, speech.resumes), (1, 1));
  });
}
