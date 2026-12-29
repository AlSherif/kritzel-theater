// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

/// The most stage time one frame plays in the device tests that read moments as they pass
/// (seconds; `StageClock.maxFrameStep`). CI's software-rendered emulators stall for 0.3 to 13 s
/// a frame, which stepped over the sparks (alive 0.5 to 1.3 s), the shadow's far side during a
/// change of time, the rain still in the air and a `shadow:none` shown for under two seconds;
/// capped, a slow emulator plays those tests in slow motion and every such moment falls in
/// several frames (fix lights-stage-device-tests).
const stageFrameCap = 0.25;

/// Pumps frames until [found] holds. Fails once [game] has played [within] seconds of its show
/// without it (`StageClock.played`, the show's own time: a stage in slow motion is not late), or
/// after [wall] on the clock (a stage that stands still; well under the runner's per-file attempt
/// limit, 600 s on Android).
Future<void> untilPlayed(
    WidgetTester tester, TheaterGame game, String what, bool Function() found,
    {double within = 30,
    Duration wall = const Duration(seconds: 150),
    Duration pump = const Duration(milliseconds: 16)}) async {
  final start = game.played;
  final clock = Stopwatch()..start();
  while (!found()) {
    final played = game.played - start;
    if (played > within || clock.elapsed > wall) {
      fail('$what: not within ${within}s of the show (played '
          '${played.toStringAsFixed(1)}s in ${clock.elapsed})');
    }
    await tester.pump(pump);
  }
}
