// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/clip_cache.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural_voice.dart';
import 'package:kritzel_theater/features/audio/voices/data/routing_voice.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'neural_voice_test.dart' show FakeEngine, FakePlayback, OpenPacks;
import 'voice_fakes.dart';

const anna = VoiceOption(
    id: 'de.anna', name: 'Anna', locale: 'de-DE', quality: VoiceQuality.normal);
const mine = VoiceOption(
    id: 'de.mine',
    name: 'Me',
    locale: 'de-DE',
    quality: VoiceQuality.premium,
    personal: true);

void main() {
  late Directory dir;
  late List<String> engineLog;
  late FakeVoice system;
  late FakePlayback playback;
  late List<VoiceRoute> routes;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('clips');
    engineLog = [];
    system = FakeVoice(CallLog());
    playback = FakePlayback([]);
    routes = [];
    RoutingVoice.onRoute = routes.add;
  });
  tearDown(() {
    RoutingVoice.onRoute = null;
    dir.deleteSync(recursive: true);
  });

  RoutingVoice routing(
          {bool packs = true,
          bool failing = false,
          Future<List<VoiceOption>> Function()? systemVoices}) =>
      RoutingVoice(
        neural: NeuralVoice(
          packs: packs ? OpenPacks(const [thorstenPack]) : noVoicePacks,
          playback: playback,
          cache: () async => ClipCache(dir),
          load: (pack, files) async => FakeEngine(engineLog, failing: failing),
          tempo: () async => Tempo.normal,
          encode: (samples, pitch, rate) async => Uint8List(44 + 2),
        ),
        system: system,
        preferences: VoicePreferences(),
        systemVoices: systemVoices ?? () async => const [anna, mine],
      );

  SpokenLine say(String text, {bool narrator = false}) => SpokenLine(
        text: text,
        language: 'de-DE',
        speaker: narrator
            ? const NarratorSpeaker()
            : const RoleLineSpeaker('fox', VoiceShape.standard),
      );

  test('automatic: the app voice speaks and prepares the show', () async {
    final voice = routing();
    await voice.prepare([say('one'), say('two')]);
    await voice.speak(say('one'));
    await pumpEventQueue();
    expect(routes, [VoiceRoute.app]);
    expect(engineLog, ['render p:one x1.0', 'render p:two x1.0']);
    expect(system.lines, isEmpty);
  });

  test('without the voice files the system voice speaks', () async {
    await routing(packs: false).speak(say('one'));
    expect(routes, [VoiceRoute.system]);
    expect(system.lines.single.text, 'one');
  });

  test('a system voice the family chose speaks', () async {
    await VoicePreferences().setVoiceFor('de-DE', 'de.anna');
    final voice = routing();
    await voice.prepare([say('one')]);
    await voice.speak(say('one'));
    expect(routes, [VoiceRoute.system]);
    expect(engineLog, isEmpty, reason: 'nothing rendered for it');
  });

  test('a chosen voice that is gone falls back to the app voice', () async {
    await VoicePreferences().setVoiceFor('de-DE', 'de.gone');
    await routing().speak(say('one'));
    expect(routes, [VoiceRoute.app]);
  });

  test(
      '"Narrator only": the Personal Voice speaks the narrator, the app voice the parts',
      () async {
    await VoicePreferences().setNarratorVoiceFor('de-DE', 'de.mine');
    final voice = routing();
    await voice.speak(say('Once', narrator: true));
    await voice.speak(say('Hi'));
    expect(routes, [VoiceRoute.system, VoiceRoute.app]);
  });

  test('after the own voice fails, the system voice speaks the rest', () async {
    final voice = routing(failing: true);
    await voice.speak(say('one'));
    await voice.speak(say('two'));
    expect(routes, [VoiceRoute.system, VoiceRoute.system]);
    expect(system.lines.map((l) => l.text), ['one', 'two']);
  });

  test('stop stops both voices', () async {
    await routing().stop();
    expect(system.stops, 1);
  });

  test('a chosen system voice speaks while the device list reads empty',
      () async {
    await VoicePreferences().setVoiceFor('de-DE', 'de.anna');
    var reads = 0;
    final voice = routing(systemVoices: () async {
      reads++;
      return reads == 1 ? const <VoiceOption>[] : const [anna];
    });
    await voice.speak(say('one'));
    await voice.speak(say('two'));
    expect(routes, [VoiceRoute.system, VoiceRoute.system]);
    expect(reads, 2, reason: 'an empty list is read again');
  });

  test('a chosen voice missing from the list is looked for once more',
      () async {
    await VoicePreferences().setVoiceFor('de-DE', 'de.mine');
    var reads = 0;
    final voice = routing(systemVoices: () async {
      reads++;
      return reads == 1 ? const [anna] : const [anna, mine];
    });
    await voice.speak(say('one'));
    expect(routes, [VoiceRoute.system]);
    expect(reads, 2);
  });

  test('a stop while a line is being routed speaks nothing', () async {
    await VoicePreferences().setVoiceFor('de-DE', 'de.anna');
    final list = Completer<List<VoiceOption>>();
    final voice = routing(systemVoices: () => list.future);
    final speaking = voice.speak(say('one'));
    final preparing = voice.prepare([say('one')]);
    await pumpEventQueue();
    await voice.stop();
    list.complete(const [anna]);
    await speaking;
    await preparing;
    expect(routes, isEmpty);
    expect(system.lines, isEmpty);
  });

  test('pause and resume reach both voices (plan player-pause)', () async {
    final voice = routing();
    await voice.pause();
    await voice.resume();
    expect((system.pauses, system.resumes), (1, 1));
    expect(playback.log, ['pause playback', 'resume playback']);
  });
}
