// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

/// Pumps until [done] while the show of [probe] goes on, however long a slow device takes for
/// it: the wait fails once nothing of the show has moved for [still] (its scene, the line being
/// spoken and its page, an opening, a change or the closing). The failure says where the show
/// stands, and [note] more. Returns how long it took.
///
/// A line that can't be spoken takes at most 15 s to render and 10 s to start before the device's
/// voice speaks it, so [still] is well above that.
Future<Duration> showUntil(
    WidgetTester tester, TheaterProbe probe, String what, bool Function() done,
    {Duration step = const Duration(milliseconds: 100),
    Duration still = const Duration(seconds: 60),
    String Function()? note}) async {
  ({Object? line, int? page, int? scene, StageActivity activity}) now() => (
        line: probe.captionFacts.line,
        page: probe.captionLayout?.page,
        scene: probe.sceneIndex,
        activity: probe.activity,
      );
  final clock = Stopwatch()..start();
  var last = now();
  var movedAt = Duration.zero;
  var moves = 0;
  while (!done()) {
    final state = now();
    if (state != last) {
      last = state;
      movedAt = clock.elapsed;
      moves++;
    }
    if (clock.elapsed - movedAt > still) {
      final cue = probe.speakerCue;
      fail('$what: the show has stood still for ${still.inSeconds} s, after '
          '$moves moves in ${movedAt.inSeconds} s: scene ${state.scene}, '
          '${state.activity.name}, '
          '${cue == null ? 'no line' : 'line of ${cue.role?.value ?? 'the narrator'}'}'
          '${note == null ? '' : '; ${note()}'}');
    }
    await tester.pump(step);
  }
  return clock.elapsed;
}
