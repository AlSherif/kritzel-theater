// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/flutter_tts_voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flutter_tts_voice_test.dart' show channel, line;

/// The flutter_tts channel for the pause (plan player-pause): every `speak` is answered by the
/// test ([speaks]); `stop` answers the pending `speak` with 0 like Android ([androidLike]), or
/// with 1 a moment after its own answer like the iOS simulator ([iosLike]); [word] reports the
/// engine's current word.
class PauseChannel {
  PauseChannel() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, _handle);
  }

  final calls = <MethodCall>[];
  final speaks = <Completer<Object?>>[];
  var androidLike = false;
  var iosLike = false;

  List<String> get methods => [
        for (final c in calls)
          if (const {'speak', 'pause', 'stop'}.contains(c.method)) c.method
      ];

  List<Object?> get spoken => [
        for (final c in calls)
          if (c.method == 'speak') c.arguments
      ];

  /// The engine reports that it starts the word at [start] of the text it speaks.
  Future<void> word(int start) async {
    final text = spoken.last! as String;
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(MethodCall('speak.onProgress', {
              'text': text,
              'start': '$start',
              'end': '${text.length}',
              'word': text.substring(start),
            })),
            (_) {});
  }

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
      case 'stop':
        if (speaks.isNotEmpty && !speaks.last.isCompleted) {
          final stopped = speaks.last;
          if (androidLike) stopped.complete(0);
          if (iosLike) {
            Future<void>.delayed(const Duration(milliseconds: 1), () {
              if (!stopped.isCompleted) stopped.complete(1);
            });
          }
        }
        return 1;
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
        '$platform: a pause stops the engine without ending the line; resume '
        'speaks its rest from the current word, and the line ends on that answer',
        () async {
      tts
        ..androidLike = android
        ..iosLike = !android;
      final voice = FlutterTtsVoice();
      final (speaking, ended) = await start(voice, 'Once upon a time a fox');
      await tts.word(5); // "upon"
      await voice.pause();
      await voice.pause(); // a second pause does nothing
      await pumpEventQueue();
      expect(tts.methods, ['speak', 'stop']);
      expect(ended(), isFalse);

      await voice.resume();
      await pumpEventQueue();
      expect(tts.spoken, ['Once upon a time a fox', 'upon a time a fox']);
      expect(ended(), isFalse);

      // Held again before the rest reported a word: the same rest, nothing lost.
      await voice.pause();
      await voice.resume();
      await pumpEventQueue();
      expect(tts.spoken.last, 'upon a time a fox');
      await tts.word(7); // "time"
      await voice.pause();
      await voice.resume();
      await pumpEventQueue();
      expect(tts.spoken.last, 'time a fox');
      expect(ended(), isFalse);
      tts.speaks.last.complete(1);
      await speaking;
      expect(ended(), isTrue);
    });
  }

  test('a pause does not use up the time a line may take', () async {
    final voice =
        FlutterTtsVoice(lineLimit: (_) => const Duration(milliseconds: 200));
    final (speaking, ended) = await start(voice);
    await voice.pause();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await voice.resume();
    await pumpEventQueue();
    expect(ended(), isFalse);
    tts.speaks.last.complete(1);
    await speaking;
  });

  test('an engine that reports no words speaks the line again from its start',
      () async {
    final voice = FlutterTtsVoice();
    final (speaking, ended) = await start(voice);
    await voice.pause();
    await voice.resume();
    await pumpEventQueue();
    expect(tts.spoken, ['Hello there', 'Hello there']);
    expect(ended(), isFalse);
    tts.speaks.last.complete(1);
    await speaking;
  });

  test('a line that ends just as the pause comes is not spoken again',
      () async {
    final voice = FlutterTtsVoice();
    final (speaking, ended) = await start(voice);
    tts.speaks.single.complete(1); // its end, on its way when the pause came
    await voice.pause();
    await speaking;
    expect(ended(), isTrue);
    await voice.resume();
    await pumpEventQueue();
    expect(tts.spoken, ['Hello there']);
  });

  test('a quick pause and resume asks for the rest once, after the stop',
      () async {
    final voice = FlutterTtsVoice();
    final (speaking, _) = await start(voice);
    unawaited(voice.pause());
    await voice.resume();
    await pumpEventQueue();
    expect(tts.methods, ['speak', 'stop', 'speak']);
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
