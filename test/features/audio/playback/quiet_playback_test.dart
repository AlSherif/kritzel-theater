// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/playback/data/audio_player_quiet_playback.dart';

/// The quiet player (plan motion-and-sound, Decision 8): on Android a low-latency player per
/// sound that takes no audio focus; on iOS nothing yet (one audio session for the app).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    for (final channel in [
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global'
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (call) async {
        calls.add(call);
        return null;
      });
    }
  });

  test('iOS: nothing is played and the app\'s audio session is not touched',
      () async {
    final playback = AudioPlayerQuietPlayback(platform: TargetPlatform.iOS);
    expect(playback.supported, isFalse);
    await playback.playQuietly('assets/themes/sounds/tap.m4a', gain: 0.5);
    await playback.stop();
    await playback.dispose();
    expect(calls, isEmpty);
  });

  test(
      'Android: an interface sound without audio focus, at the given gain; a '
      'player that fails is not heard', () async {
    final playback = AudioPlayerQuietPlayback(platform: TargetPlatform.android);
    expect(playback.supported, isTrue);
    // whatever the platform side does (in a test: no asset, no player), nothing is thrown
    await playback
        .playQuietly('assets/themes/sounds/tap.m4a', gain: 0.5)
        .timeout(const Duration(seconds: 5), onTimeout: () {});
    final context = calls.where((c) => c.method == 'setAudioContext').toList();
    expect(context, hasLength(1));
    final args = context.single.arguments as Map<Object?, Object?>;
    expect(args['audioFocus'], 0, reason: 'AUDIOFOCUS_NONE');
    expect(args['usageType'], 13, reason: 'USAGE_ASSISTANCE_SONIFICATION');
    expect(args['contentType'], 4, reason: 'CONTENT_TYPE_SONIFICATION');
    expect(calls.map((c) => c.method), contains('setPlayerMode'));
    // a sound asks for no frames (the default position updater would, for ever)
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    // a stop that comes while a sound is being started: the sound is not started after it
    // (the look is quiet at once when somebody claims the sound focus)
    calls.clear();
    final late =
        playback.playQuietly('assets/themes/sounds/rip.m4a', gain: 0.5);
    await playback.stop();
    await late.timeout(const Duration(seconds: 5), onTimeout: () {});
    expect(calls.map((c) => c.method),
        isNot(anyOf(contains('setSourceUrl'), contains('resume'))));
    // two plays that meet while the player is made share one player
    calls.clear();
    await Future.wait([
      playback.playQuietly('assets/themes/sounds/dab.m4a', gain: 0.5),
      playback.playQuietly('assets/themes/sounds/dab.m4a', gain: 0.5),
    ]).timeout(const Duration(seconds: 5), onTimeout: () => []);
    expect(calls.where((c) => c.method == 'create'), hasLength(1));
    await playback.stop();
    await playback.dispose();
    // disposed: silent
    final before = calls.length;
    await playback.playQuietly('assets/themes/sounds/tap.m4a', gain: 0.5);
    expect(calls.length, before);
  });
}
