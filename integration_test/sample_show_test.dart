// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/look_finders.dart';
import 'support/tapping.dart';
import 'support/stage_orientation.dart' show takeStageScreenshot;

/// The sample show on a real device (iOS simulator, Android emulator), in English: open it from
/// the start screen, watch it to the end with the device voice (or timed captions when the
/// device has none), replay, close. Screenshots `sample-start-en`, `sample-caption-en`,
/// `sample-together-en` and `sample-end-en`, and of the scenery: `scenery-image-en` (meadow,
/// image backdrop), `scenery-pan-en` (mid-pan, the fox carried over between the views),
/// `scenery-travel-en` (mid-travel), `scenery-canvas-en` (the composed forest canvas),
/// `scenery-fade-en` (mid-change) and `scenery-opening-en` (mid-opening, on replay). Moments inside
/// a transition are frozen with `TheaterProbe.pauseWhen` while the screenshot is taken. Timings
/// and the orientation go into the job summary.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  // The Flame stage animates continuously: show every frame, not only pumped ones.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  testWidgets('plays the sample show, replays it and closes', (tester) async {
    const locale = Locale('en');
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final l10n = lookupAppLocalizations(locale);

    // Android can only capture the Flutter surface after converting it to an image; once per
    // test (a no-op on iOS). Never pumpAndSettle while the stage runs: it never settles.
    await binding.convertFlutterSurfaceToImage();
    Future<void> screenshot(String name, {String flow = 'sample'}) async {
      await tester.pump();
      await takeStageScreenshot(
          binding, tester, '$flow-$name-${locale.languageCode}');
    }

    /// Pumps live frames until [found] is true; fails after [limit].
    Future<Duration> waitFor(String what, bool Function() found,
        {Duration limit = const Duration(minutes: 3),
        Duration step = const Duration(milliseconds: 200)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(step);
      }
      return clock.elapsed;
    }

    bool shows(Finder finder) => finder.evaluate().isNotEmpty;
    final caption = find.byKey(const ValueKey('caption'));
    final replay = find.byKey(const ValueKey('replay'));

    await pumpKritzelApp(tester);
    await tester.pumpAndSettle();
    final start = find.byKey(const ValueKey('playSampleShow'));
    expect(start, findsOneWidget);
    await screenshot('start');

    // At the bottom of the home (plan one-tap-story).
    await tapWhenFree(tester, start);
    await waitFor('theater', () => shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));
    TheaterProbe? probe;
    await waitFor('stage loaded', () {
      probe = TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen)));
      return probe != null;
    }, limit: const Duration(seconds: 30));
    final game = probe!;
    // No story, so the family's audience setting decides: kids by default, the normal stage.
    // (The stage is soft until the setting is read.)
    await waitFor('the normal stage', () => !game.softStage,
        limit: const Duration(seconds: 30));

    /// Arms a freeze of the stage at [moment] (inside a transition); the returned function
    /// waits for it, takes the scenery screenshot [name] and lets the show go on. Arm it before
    /// whatever leads to the moment (a tap, a screenshot): on CI's slow emulators one frame can
    /// take seconds (the replay's first frame did), and a moment that passes before the stage
    /// is asked to stop at it is never seen.
    Future<void> Function() sceneryAt(String name, bool Function() moment) {
      var paused = false;
      game.pauseWhen((_) => moment()).then((_) => paused = true);
      return () async {
        await waitFor('scenery $name', () => paused,
            limit: const Duration(minutes: 2),
            step: const Duration(milliseconds: 50));
        await screenshot(name, flow: 'scenery');
        game.resume();
        report('scenery $name: scene ${game.sceneIndex}, '
            '${game.activity.name} ${game.activityProgress.toStringAsFixed(2)}');
      };
    }

    // Landscape: phones rotate. Tablets may keep portrait (iPadOS ignores orientation locks of
    // apps that support multitasking), and the letterboxed stage still fits.
    final view = tester.view;
    final shortest = view.physicalSize.shortestSide / view.devicePixelRatio;
    final isTablet = shortest >= 600;
    bool landscape() => view.physicalSize.width > view.physicalSize.height;
    if (isTablet) {
      await waitFor('landscape', landscape, limit: const Duration(seconds: 5))
          .then((_) => true, onError: (_) => false);
      report('orientation (tablet): ${landscape() ? 'landscape' : 'portrait'}');
    } else {
      await waitFor('landscape', landscape, limit: const Duration(seconds: 10));
      report('orientation (phone): landscape');
    }

    // Let the route transition and the rotation settle before the first screenshot of the show.
    final route = ModalRoute.of(tester.element(find.byType(TheaterScreen)))!;
    await waitFor(
        'route transition', () => route.animation?.isCompleted ?? true,
        limit: const Duration(seconds: 10));
    var size = view.physicalSize;
    final steady = Stopwatch()..start();
    await waitFor('steady view size', () {
      if (view.physicalSize != size) {
        size = view.physicalSize;
        steady.reset();
      }
      return steady.elapsed > const Duration(milliseconds: 800);
    }, limit: const Duration(seconds: 15));

    final firstCaption = await waitFor('first caption', () => shows(caption),
        limit: const Duration(seconds: 30));
    report('first caption after ${firstCaption.inMilliseconds} ms');
    await screenshot('caption');

    // The meadow (an image backdrop with the demo meadow drawing) with both roles, while the fox
    // speaks.
    await waitFor('fox on the meadow',
        () => shows(find.textContaining('Will you come', findRichText: true)),
        limit: const Duration(seconds: 60));
    await screenshot('image', flow: 'scenery');

    // The first `together` group (fox spins, hedgehog wiggles) follows the hedgehog's line.
    await waitFor('together moment',
        () => shows(find.textContaining('I would love to', findRichText: true)),
        limit: const Duration(seconds: 90));
    await waitFor('end of the line', () => !shows(caption),
        limit: const Duration(seconds: 30));
    final pan = sceneryAt(
        'pan',
        () =>
            game.activity == StageActivity.pan && game.activityProgress >= 0.5);
    await tester.pump(const Duration(milliseconds: 300));
    await screenshot('together');
    await pan();
    await sceneryAt(
        'travel',
        () =>
            game.activity == StageActivity.travel &&
            game.activityProgress >= 0.5)();
    await waitFor('forest canvas',
        () => shows(find.textContaining('dark forest', findRichText: true)),
        limit: const Duration(seconds: 30));
    final fade = sceneryAt(
        'fade',
        () =>
            game.activity == StageActivity.change &&
            game.activityProgress >= 0.3);
    await screenshot('canvas', flow: 'scenery');
    await fade();

    final toEnd = await waitFor('replay button', () => shows(replay));
    report('show ended ${toEnd.inSeconds} s after the together moment');
    expect(shown(l10n.theaterReplay), findsOneWidget);
    await screenshot('end');

    // The replay opens again from the closing's cover (format v5: no curtain); armed before
    // the tap, since the replay's first frame can outlast the whole opening on CI.
    final opening = sceneryAt(
        'opening',
        () =>
            game.activity == StageActivity.opening &&
            game.activityProgress >= 0.35);
    await tester.tap(replay);
    await tester.pump();
    expect(shows(replay), isFalse);
    await opening();
    await waitFor('caption after replay', () => shows(caption),
        limit: const Duration(seconds: 30));
    report('replay started');

    await tapWhenFree(tester, find.byKey(const ValueKey('close')),
        settles: false);
    await waitFor('start screen', () => !shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('playSampleShow')), findsOneWidget);
    report('closed back to the start screen');
  });
}
