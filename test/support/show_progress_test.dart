// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/captions/captions.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

import '../../integration_test/support/show_progress.dart';

/// The device tests' wait for a show (`showUntil`): as long as it moves, not longer.
void main() {
  const step = Duration(milliseconds: 10);
  const still = Duration(milliseconds: 150);

  testWidgets('a slow show that moves is waited for', (tester) async {
    final probe = _Probe();
    final clock = Stopwatch()..start();
    await tester.runAsync(() => showUntil(tester, probe, 'the end', () {
          // A new scene every 50 ms, for far longer than it may stand still.
          probe.sceneIndex = clock.elapsedMilliseconds ~/ 50;
          return clock.elapsedMilliseconds > 600;
        }, step: step, still: still));
    expect(clock.elapsed, greaterThan(still * 3));
  });

  testWidgets('a show that stands still fails and says where', (tester) async {
    final probe = _Probe()..sceneIndex = 2;
    Object? failure;
    await tester.runAsync(() async {
      try {
        await showUntil(tester, probe, 'the end', () => false,
            step: step, still: still, note: () => 'voices: app');
      } on TestFailure catch (error) {
        failure = error.message;
      }
    });
    expect(
        failure,
        allOf(startsWith('the end: the show has stood still'),
            contains('scene 2, idle, no line; voices: app')));
  });
}

class _Probe implements TheaterProbe {
  @override
  int? sceneIndex = 0;
  @override
  StageActivity get activity => StageActivity.idle;
  @override
  CaptionLayout? get captionLayout => null;
  @override
  CaptionFacts get captionFacts => CaptionFacts.none;
  @override
  Null get speakerCue => null;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
