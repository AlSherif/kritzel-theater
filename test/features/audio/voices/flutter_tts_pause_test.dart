// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/flutter_tts_voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flutter_tts_voice_test.dart' show channel, line;

/// The flutter_tts channel for the pause (plan player-pause): every `speak` is answered by the
/// test ([speaks]); `pause` answers [pauseAnswer] and, like Android, may answer the pending
/// `speak` with 0 ([androidLike]).
class PauseChannel {
  PauseChannel() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, _handle);
  }

  final calls = <MethodCall>[];
  final speaks = <Completer<Object?>>[];
  var pauseAnswer = 1;
  var androidLike = false;

  List<String> get methods => [
        for (final c in calls)
          if (const {'speak', 'pause', 'stop'}.contains(c.method)) c.method
      ];

  List<Object?> get spoken => [
        for (final c in calls)
          if (c.method == 'speak') c.arguments
      ];

  Future<Object?> _handle(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'isLanguageAvailable':
        return true;
      case 'getVoices':
        return const <Object?>[];
      case 'speak':
        final answer = Completer<Object?>();
        speaks.add(answer);
        return answer.future;
      case 'pause':
        if (androidLike && speaks.isNotEmpty && !speaks.last.isCompleted) {
          speaks.last.complete(0);
        }
        return pauseAnswer;
      default:
        return 1;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PauseChannel tts;

  setUp(() {
    tts = PauseChannel();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  /// Starts speaking [text] and waits until the engine was asked; the Future of the line and
  /// whether it ended.
  Future<(Future<void>, bool Function())> start(FlutterTtsVoice voice,
      [String text = 'Hello there']) async {
    var ended = false;
    final speaking = voice.speak(line(text))..then((_) => ended = true);
    await pumpEventQueue();
    expect(tts.spoken.last, text);
    return (speaking, () => ended);
  }

  for (final android in [false, true]) {
    final platform = android ? 'Android' : 'iOS';
    test(
        '$platform: a paused line is not ended by the answer to its paused '
        'speak; resume asks to speak it again and the line ends on that answer',
        () async {
      tts.androidLike = android;
      final voice = FlutterTtsVoice();
      final (speaking, ended) = await start(voice);
      await voice.pause();
      await voice.pause(); // a second pause does nothing
      await pumpEventQueue();
      expect(tts.methods, ['speak', 'pause']);
      expect(ended(), isFalse);

      await voice.resume();
      await pumpEventQueue();
      // iOS continues the held line, Android speaks its rest: both by speaking the same text.
      expect(tts.spoken, ['Hello there', 'Hello there']);
      expect(ended(), isFalse);
      tts.speaks.last.complete(1);
      await speaking;
      expect(ended(), isTrue);
    });
  }

  test('an engine that can\'t hold the line is quieted and speaks it again',
      () async {
    tts.pauseAnswer = 0;
    final voice = FlutterTtsVoice();
    final (speaking, ended) = await start(voice);
    await voice.pause();
    expect(tts.methods, ['speak', 'pause', 'stop']);
    // The answer to the first speak after its stop is not the line's end.
    tts.speaks.first.complete(0);
    await pumpEventQueue();
    expect(ended(), isFalse);
    await voice.resume();
    await pumpEventQueue();
    expect(tts.spoken, ['Hello there', 'Hello there']);
    tts.speaks.last.complete(1);
    await speaking;
  });

  test('a line asked for while paused starts on resume', () async {
    final voice = FlutterTtsVoice();
    await voice.pause();
    var ended = false;
    final speaking = voice.speak(line('Later'))..then((_) => ended = true);
    await pumpEventQueue();
    expect(tts.spoken, isEmpty);
    await voice.resume();
    await pumpEventQueue();
    expect(tts.spoken, ['Later']);
    expect(tts.methods, ['speak']); // nothing to pause when no line was spoken
    tts.speaks.single.complete(1);
    await speaking;
    expect(ended, isTrue);
  });

  test('stop while paused ends the line; resume then speaks nothing', () async {
    final voice = FlutterTtsVoice();
    final (speaking, _) = await start(voice);
    await voice.pause();
    await voice.stop();
    await speaking;
    await voice.resume();
    await pumpEventQueue();
    expect(tts.spoken, ['Hello there']);

    // and a line asked for while paused, then stopped, is never spoken
    await voice.pause();
    final waiting = voice.speak(line('Never'));
    await pumpEventQueue();
    await voice.stop();
    await waiting;
    await voice.resume();
    await pumpEventQueue();
    expect(tts.spoken, ['Hello there']);
  });
}
