// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

/// The sample show on a real device (iOS simulator, Android emulator), in English: open it from
/// the start screen, watch it to the end with the device voice (or timed captions when the
/// device has none), replay, close. Screenshots `sample-start-en`, `sample-caption-en`,
/// `sample-together-en` and `sample-end-en`; timings and the orientation go into the job
/// summary.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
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
    Future<void> screenshot(String name) async {
      await tester.pump();
      await binding.takeScreenshot('sample-$name-${locale.languageCode}');
    }

    /// Pumps live frames until [found] is true; fails after [limit].
    Future<Duration> waitFor(String what, bool Function() found,
        {Duration limit = const Duration(minutes: 3)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 200));
      }
      return clock.elapsed;
    }

    bool shows(Finder finder) => finder.evaluate().isNotEmpty;
    final caption = find.byKey(const ValueKey('caption'));
    final replay = find.byKey(const ValueKey('replay'));

    await tester.pumpWidget(const KritzelTheaterApp());
    await tester.pumpAndSettle();
    final start = find.text(l10n.playSampleShow);
    expect(start, findsOneWidget);
    await screenshot('start');

    await tester.tap(start);
    await waitFor('theater', () => shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));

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

    final firstCaption = await waitFor('first caption', () => shows(caption),
        limit: const Duration(seconds: 30));
    report('first caption after ${firstCaption.inMilliseconds} ms');
    await screenshot('caption');

    // The first `together` group (fox spins, hedgehog wiggles) follows the hedgehog's line.
    await waitFor('together moment',
        () => shows(find.textContaining('I would love to', findRichText: true)),
        limit: const Duration(seconds: 90));
    await waitFor('end of the line', () => !shows(caption),
        limit: const Duration(seconds: 30));
    await tester.pump(const Duration(milliseconds: 300));
    await screenshot('together');

    final toEnd = await waitFor('replay button', () => shows(replay));
    report('show ended ${toEnd.inSeconds} s after the together moment');
    expect(find.text(l10n.theaterReplay), findsOneWidget);
    await screenshot('end');

    await tester.tap(replay);
    await tester.pump();
    expect(shows(replay), isFalse);
    await waitFor('caption after replay', () => shows(caption),
        limit: const Duration(seconds: 30));
    report('replay started');

    await tester.tap(find.byKey(const ValueKey('close')));
    await waitFor('start screen', () => !shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(l10n.playSampleShow), findsOneWidget);
    report('closed back to the start screen');
  });
}
