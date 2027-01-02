// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:kritzel_theater/features/audio/voices/data/flutter_tts_voice.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

const channel = MethodChannel('flutter_tts');

/// The flutter_tts method channel, answered by the test.
class FakeTtsChannel {
  FakeTtsChannel() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, _handle);
  }

  final List<MethodCall> calls = [];
  bool languageAvailable = true;
  Object? setLanguageResult = 1;

  /// Answer of `getVoices` (flutter_tts sends maps of strings).
  Object? voices = const <Object?>[];

  /// Answer of `speak`; null keeps the call pending until [speakResult] completes.
  Object? speakAnswer = 1;
  Completer<Object?> speakResult = Completer<Object?>();

  /// Never answers `isLanguageAvailable` (an engine that doesn't start).
  bool hang = false;

  List<String> get methods => [for (final c in calls) c.method];

  Object? argumentOf(String method) =>
      calls.lastWhere((c) => c.method == method).arguments;

  Future<Object?> _handle(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'isLanguageAvailable':
        if (hang) return Completer<Object?>().future;
        return languageAvailable;
      case 'setLanguage':
        return setLanguageResult;
      case 'getVoices':
        return voices;
      case 'speak':
        return speakAnswer ?? speakResult.future;
      case 'stop':
        // Like iOS: a stopped line is never answered.
        return 1;
      default:
        return 1;
    }
  }

  /// Sends a callback from the platform to the plugin (e.g. `speak.onError`).
  Future<void> callBack(String method, [Object? arguments]) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        channel.name,
        const StandardMethodCodec()
            .encodeMethodCall(MethodCall(method, arguments)),
        (_) {},
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeTtsChannel tts;

  setUp(() {
    tts = FakeTtsChannel();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  Future<void> speak(FlutterTtsVoice voice,
          {String text = 'Hello', double pitch = 1.0, double speed = 1.0}) =>
      voice.speak(line(text, pitch: pitch, speed: speed));

  test('sets language, pitch and rate before speaking, and awaits completion',
      () async {
    await speak(FlutterTtsVoice(), pitch: 0.8, speed: 1.5);

    expect(tts.methods, [
      'awaitSpeakCompletion',
      'isLanguageAvailable',
      'setLanguage',
      'getVoices',
      'setPitch',
      'setSpeechRate',
      'speak',
    ]);
    expect(tts.argumentOf('awaitSpeakCompletion'), true);
    expect(tts.argumentOf('isLanguageAvailable'), 'en-US');
    expect(tts.argumentOf('setLanguage'), 'en-US');
    expect(tts.argumentOf('setPitch'), 0.8);
    expect(tts.argumentOf('setSpeechRate'), 0.75);
    expect(tts.argumentOf('speak'), 'Hello');
  });

  group('voice choice', () {
    const anna = {
      'name': 'Anna',
      'locale': 'en-US',
      'quality': 'default',
      'identifier': 'com.apple.voice.compact.en-US.Anna',
    };
    const zoe = {
      'name': 'Zoe',
      'locale': 'en-US',
      'quality': 'premium',
      'identifier': 'com.apple.voice.premium.en-US.Zoe',
    };
    const personal = {
      'name': 'Patric',
      'locale': 'en-US',
      'quality': 'default',
      'identifier': 'com.apple.speech.personalvoice.1234',
    };
    const network = {
      'name': 'en-us-x-network',
      'locale': 'en-US',
      'quality': 'very high',
      'network_required': '1',
    };

    test('sets the best local voice after the language', () async {
      tts.voices = [anna, zoe, network];
      await speak(FlutterTtsVoice());

      final methods = tts.methods;
      expect(methods.indexOf('setVoice'),
          greaterThan(methods.indexOf('setLanguage')));
      expect(tts.argumentOf('setVoice'), {
        'name': 'Zoe',
        'locale': 'en-US',
        'identifier': 'com.apple.voice.premium.en-US.Zoe',
      });
    });

    test('sets the family\'s preferred voice', () async {
      tts.voices = [anna, zoe];
      await VoicePreferences()
          .setVoiceFor('en-US', 'com.apple.voice.compact.en-US.Anna');
      await speak(FlutterTtsVoice());
      expect((tts.argumentOf('setVoice') as Map)['name'], 'Anna');
    });

    test('the narrator\'s own voice speaks only the narrator\'s lines',
        () async {
      tts.voices = [anna, zoe];
      await VoicePreferences()
          .setNarratorVoiceFor('en-US', 'com.apple.voice.compact.en-US.Anna');
      final voice = FlutterTtsVoice();

      await voice.speak(line('Once', narrator: true));
      expect((tts.argumentOf('setVoice') as Map)['name'], 'Anna');

      await speak(voice);
      expect((tts.argumentOf('setVoice') as Map)['name'], 'Zoe');
    });

    test('the narrator speaks with every part\'s voice without its own',
        () async {
      tts.voices = [anna, zoe];
      await VoicePreferences()
          .setVoiceFor('en-US', 'com.apple.voice.compact.en-US.Anna');
      await FlutterTtsVoice().speak(line('Once', narrator: true));
      expect((tts.argumentOf('setVoice') as Map)['name'], 'Anna');
    });

    test('reads the voices again once for a choice not in the list', () async {
      tts.voices = [zoe];
      final voice = FlutterTtsVoice();
      await speak(voice);
      expect(tts.methods.where((m) => m == 'getVoices'), hasLength(1));

      // A Personal Voice allowed and chosen after the list was read.
      tts.voices = [zoe, personal];
      await VoicePreferences().setVoiceFor('en-US', personal['identifier']);
      await speak(voice);
      expect(tts.methods.where((m) => m == 'getVoices'), hasLength(2));
      expect((tts.argumentOf('setVoice') as Map)['identifier'],
          personal['identifier']);

      // A choice that is gone is not read again for every line.
      await VoicePreferences().setVoiceFor('en-US', 'gone');
      await speak(voice);
      await speak(voice);
      expect(tts.methods.where((m) => m == 'getVoices'), hasLength(3));
    });

    test('sets only the language without a local voice', () async {
      tts.voices = [network];
      await speak(FlutterTtsVoice());
      expect(tts.methods, contains('setLanguage'));
      expect(tts.methods, isNot(contains('setVoice')));
      expect(tts.methods.last, 'speak');
    });

    test('sets only the language when the voice list fails', () async {
      tts.voices = 'not a list';
      await speak(FlutterTtsVoice());
      expect(tts.methods, isNot(contains('setVoice')));
      expect(tts.methods.last, 'speak');
    });

    test('reads the voice list again while it is empty', () async {
      tts.voices = null; // e.g. the engine is still binding
      final voice = FlutterTtsVoice();
      await speak(voice);
      expect(tts.methods, isNot(contains('setVoice')));

      tts.voices = [zoe];
      await speak(voice);
      expect(tts.methods.where((m) => m == 'getVoices'), hasLength(2));
      expect((tts.argumentOf('setVoice') as Map)['name'], 'Zoe');
    });

    test('reads the voice list once', () async {
      tts.voices = [zoe];
      final voice = FlutterTtsVoice();
      await speak(voice);
      await speak(voice);
      expect(tts.methods.where((m) => m == 'getVoices'), hasLength(1));
      expect(tts.methods.where((m) => m == 'setVoice'), hasLength(2));
    });
  });

  group('tempo', () {
    Future<Object?> rateWith(Tempo tempo, double speed) async {
      await VoicePreferences().setTempo(tempo);
      await speak(FlutterTtsVoice(), speed: speed);
      return tts.argumentOf('setSpeechRate');
    }

    test('multiplies the role speed', () async {
      expect(await rateWith(Tempo.slower, 1.0), 0.4);
      expect(await rateWith(Tempo.faster, 1.0), 0.6);
    });

    test('stays within the voice bounds', () async {
      // 2.0 × 1.2 is capped at speed 2.0 (rate 1.0), 0.5 × 0.8 at 0.5 (rate 0.25).
      expect(await rateWith(Tempo.faster, 2.0), 1.0);
      expect(await rateWith(Tempo.slower, 0.5), 0.25);
    });
  });

  test('sets up the engine once', () async {
    final voice = FlutterTtsVoice();
    await speak(voice);
    await speak(voice);
    expect(tts.methods.where((m) => m == 'awaitSpeakCompletion'), hasLength(1));
    expect(tts.methods.where((m) => m == 'speak'), hasLength(2));
  });

  test('sets the iOS audio category to playback', () async {
    final recording = _CategoryRecordingTts();
    await speak(FlutterTtsVoice(tts: recording));
    expect(recording.categories, [IosTextToSpeechAudioCategory.playback]);
  });

  test('maps voice speed to the plugin rate (0.5 = normal)', () {
    expect(speechRate(1.0), 0.5);
    expect(speechRate(0.5), 0.25);
    expect(speechRate(2.0), 1.0);
    expect(speechRate(3.0), 1.0);
  });

  group('throws VoiceUnavailable', () {
    test('when the language is not available', () async {
      tts.languageAvailable = false;
      await expectLater(
          speak(FlutterTtsVoice()), throwsA(isA<VoiceUnavailable>()));
      expect(tts.methods, isNot(contains('speak')));
    });

    test('when the language cannot be set', () async {
      tts.setLanguageResult = 0;
      await expectLater(
          speak(FlutterTtsVoice()), throwsA(isA<VoiceUnavailable>()));
    });

    test('when speaking does not succeed', () async {
      tts.speakAnswer = 0;
      await expectLater(
          speak(FlutterTtsVoice()), throwsA(isA<VoiceUnavailable>()));
    });

    test('when the engine reports an error during the line', () async {
      tts.speakAnswer = null;
      final line = expectLater(
          speak(FlutterTtsVoice()), throwsA(isA<VoiceUnavailable>()));
      await pumpEventQueue();
      await tts.callBack('speak.onError', 'synthesis failed');
      await line;
    });

    test('when the engine does not answer, and tries again next line',
        () async {
      tts.hang = true;
      final voice =
          FlutterTtsVoice(setupTimeout: const Duration(milliseconds: 50));
      await expectLater(speak(voice), throwsA(isA<VoiceUnavailable>()));

      tts.hang = false;
      await speak(voice);
      expect(
          tts.methods.where((m) => m == 'awaitSpeakCompletion'), hasLength(2));
      expect(tts.methods.last, 'speak');
    });

    test('when the engine never ends the line, which it is then told to stop',
        () async {
      tts.speakAnswer = null;
      final voice =
          FlutterTtsVoice(lineLimit: (_) => const Duration(milliseconds: 50));
      await expectLater(speak(voice).timeout(const Duration(seconds: 5)),
          throwsA(isA<VoiceUnavailable>()));
      expect(tts.methods.last, 'stop');
    });

    test('but not before the slowest voice could have spoken the line', () {
      const words = 40; // 200 letters and spaces
      final text = 'word ' * words;
      // Half the normal rate of 150 words a minute.
      const slowest = Duration(seconds: 60 * words ~/ 75);
      expect(FlutterTtsVoice.longestLine(text),
          greaterThan(slowest + const Duration(seconds: 30)));
    });

    test('when the plugin is missing', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await expectLater(
          speak(FlutterTtsVoice()), throwsA(isA<VoiceUnavailable>()));
    });
  });

  group('stop', () {
    test('completes a pending line normally', () async {
      tts.speakAnswer = null;
      final voice = FlutterTtsVoice();
      final line = speak(voice);
      await pumpEventQueue();
      expect(tts.methods.last, 'speak');

      await voice.stop();
      await line;
      expect(tts.methods.last, 'stop');
      // A late answer of the stopped line (Android answers 0) changes nothing.
      tts.speakResult.complete(0);
      await pumpEventQueue();
    });

    test('while a line is being prepared means it is not spoken', () async {
      final voice = FlutterTtsVoice();
      final line = speak(voice);
      await voice.stop();
      await line;
      expect(tts.methods, isNot(contains('speak')));
    });

    test('while the engine does not answer ends the line at once', () async {
      tts.hang = true;
      final voice = FlutterTtsVoice();
      final line = speak(voice);
      await pumpEventQueue();
      await voice.stop();
      await line.timeout(const Duration(seconds: 1));
      expect(tts.methods, isNot(contains('speak')));
    });

    test('a late cancel callback does not end the next line', () async {
      tts.speakAnswer = null;
      final voice = FlutterTtsVoice();
      final first = speak(voice);
      await pumpEventQueue();
      await voice.stop();
      await first;

      var secondDone = false;
      tts.speakResult = Completer<Object?>();
      final second = speak(voice).then((_) => secondDone = true);
      await pumpEventQueue();
      await tts.callBack('speak.onCancel'); // late, from the stopped first line
      await pumpEventQueue();
      expect(secondDone, isFalse);

      tts.speakResult.complete(1);
      await second;
    });
  });
}

/// Records the iOS audio category (the plugin itself only sends it on iOS).
class _CategoryRecordingTts extends FlutterTts {
  final List<IosTextToSpeechAudioCategory> categories = [];

  @override
  Future<dynamic> setIosAudioCategory(IosTextToSpeechAudioCategory category,
      List<IosTextToSpeechAudioCategoryOptions> options,
      [IosTextToSpeechAudioMode mode =
          IosTextToSpeechAudioMode.defaultMode]) async {
    categories.add(category);
  }
}

/// A line in en-US: the narrator's, or a role's with [pitch] and [speed].
SpokenLine line(String text,
        {double pitch = 1.0, double speed = 1.0, bool narrator = false}) =>
    SpokenLine(
      text: text,
      language: 'en-US',
      speaker: narrator
          ? const NarratorSpeaker()
          : RoleLineSpeaker('fox', VoiceShape(pitch: pitch, speed: speed)),
    );
