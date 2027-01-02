// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show NarratorSpeaker, SpokenLine, VoiceUnavailable;
import 'package:kritzel_theater/features/audio/voices/data/flutter_tts_voice.dart';
import 'package:kritzel_theater/features/audio/voices/data/routing_voice.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/show_progress.dart';
import 'support/start_app.dart';

/// The player's pause on a real device (plan player-pause): the sample show from the home,
/// held at its first line with the pause mark (no show time passes, the caption stays), held
/// through the app leaving the foreground and coming back, then "Go on" plays it to its end
/// with the voice the device routes to. Screenshots `pause-paused` and `pause-playing`. The
/// device's text-to-speech is also held mid-line and finished after its resume.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  // The Flame stage animates continuously: show every frame, not only pumped ones.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final summary = <String>[];
  void report(String line) {
    debugPrint('player_pause: $line');
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  /// A screenshot while frames keep coming: Android captures the next rendered frame, and a
  /// held stage (its game loop paused) asks for none.
  Future<void> screenshot(WidgetTester tester, String name) async {
    var taken = false;
    final shot = binding.takeScreenshot(name).whenComplete(() => taken = true);
    final clock = Stopwatch()..start();
    while (!taken && clock.elapsed < const Duration(seconds: 30)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await shot.timeout(const Duration(seconds: 5));
  }

  testWidgets('pause holds the sample show; "Go on" plays it to its end',
      (tester) async {
    await binding.convertFlutterSurfaceToImage();
    final routes = <VoiceRoute>{};
    RoutingVoice.onRoute = routes.add;
    addTearDown(() => RoutingVoice.onRoute = null);

    Future<Duration> waitFor(String what, bool Function() found,
        {required Duration limit}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 100));
      }
      return clock.elapsed;
    }

    bool shows(Finder finder) => finder.evaluate().isNotEmpty;
    final caption = find.byKey(const ValueKey('caption'));
    final pauseMark = find.byKey(const ValueKey('pause'));
    final goOn = find.byKey(const ValueKey('goOn'));

    await pumpKritzelApp(tester);
    await tester.pumpAndSettle();
    final start = find.byKey(const ValueKey('playSampleShow'));
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await waitFor('theater', () => shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));
    TheaterProbe? probe;
    await waitFor('stage loaded', () {
      probe = TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen)));
      return probe != null;
    }, limit: const Duration(seconds: 30));
    final game = tester
        .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
        .game!;
    await waitFor('first caption', () => shows(caption),
        limit: const Duration(seconds: 60));
    // Into the line: its caption laid out, the voice speaking.
    await tester.pump(const Duration(milliseconds: 600));

    report('first caption shown');
    await tester.tap(pauseMark);
    await waitFor('held', () => probe!.showPaused && shows(goOn),
        limit: const Duration(seconds: 10));
    final heldAt = game.played;
    final line = game.caption.value?.text;
    await tester.pump(const Duration(seconds: 3));
    expect(game.played, heldAt, reason: 'no show time passes while held');
    expect(game.caption.value?.text, line, reason: 'the caption stays');
    report('held: no show time passed in 3 s');
    await screenshot(tester, 'pause-paused');
    report('held at ${heldAt.toStringAsFixed(2)} s of the show, line kept');

    // The app leaves the foreground and comes back: the show stays held.
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      // No pump: a hidden app draws no frames, so a pump would wait for one forever.
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(probe!.showPaused, isTrue);
    expect(game.played, heldAt);
    report('held through background and back');

    await tester.tap(goOn);
    await waitFor('going on', () => game.played > heldAt + 0.5,
        limit: const Duration(seconds: 30));
    expect(probe!.showPaused, isFalse);
    await tester.pump(const Duration(milliseconds: 300));
    await screenshot(tester, 'pause-playing');

    String voices() => routes.isEmpty
        ? 'timed captions'
        : routes.map((r) => r.name).join(', ');
    final toEnd = await showUntil(tester, probe!, 'the end',
        () => shows(find.byKey(const ValueKey('replay'))),
        note: () => 'voices: ${voices()}');
    expect(shows(pauseMark), isFalse);
    report('went on and reached the end ${toEnd.inSeconds} s later; voices: '
        '${voices()}');

    await tester.tap(find.byKey(const ValueKey('close')));
    await waitFor('home', () => !shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));
  });

  testWidgets('the device voice holds a line and finishes it after resume',
      (tester) async {
    final voice = FlutterTtsVoice();
    var ended = false;
    Object? failure;
    final line = voice
        .speak(const SpokenLine(
            text: 'Once upon a time a fox and a hedgehog walked through the '
                'woods, talking and laughing all the way to the old owl in '
                'the big oak tree.',
            language: 'en-US',
            speaker: NarratorSpeaker()))
        .then<void>((_) => ended = true, onError: (Object e) {
      failure = e;
    });
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (failure is VoiceUnavailable) {
      report('device voice: unavailable '
          '(${(failure as VoiceUnavailable).reason}); pause not checked');
      return;
    }
    expect(ended, isFalse, reason: 'the line is still being spoken');
    await voice.pause();
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(ended, isFalse, reason: 'a held line does not end');
    expect(failure, isNull);
    final resumed = Stopwatch()..start();
    await voice.resume();
    await line.timeout(const Duration(seconds: 40));
    expect(failure, isNull);
    expect(ended, isTrue);
    report('device voice: held 3 s, finished ${resumed.elapsed.inMilliseconds} '
        'ms after resume');
  });
}
