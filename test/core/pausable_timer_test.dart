// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/pausable_timer.dart';

void main() {
  // testWidgets runs in fake time: pump advances the timers and the binding's clock.
  PausableTimer timer(WidgetTester tester, Duration d, void Function() f,
          {bool paused = false}) =>
      PausableTimer(d, f, paused: paused, now: tester.binding.clock.now);

  testWidgets('fires once after its running time', (tester) async {
    var fired = 0;
    final t = timer(tester, const Duration(seconds: 2), () => fired++);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(fired, 0);
    expect(t.remaining, const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(fired, 1);
    expect(t.isDone, isTrue);
    await tester.pump(const Duration(seconds: 5));
    expect(fired, 1);
  });

  testWidgets('a pause holds its time; resume goes on with the rest',
      (tester) async {
    var fired = 0;
    final t = timer(tester, const Duration(seconds: 2), () => fired++);
    await tester.pump(const Duration(milliseconds: 500));
    t.pause();
    expect(t.isPaused, isTrue);
    expect(t.remaining, const Duration(milliseconds: 1500));
    await tester.pump(const Duration(seconds: 10));
    expect(fired, 0);
    expect(t.remaining, const Duration(milliseconds: 1500));
    t.pause(); // twice: no change
    t.resume();
    t.resume(); // twice: one timer
    await tester.pump(const Duration(milliseconds: 1499));
    expect(fired, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(fired, 1);
  });

  testWidgets('starts held when asked; cancel drops it', (tester) async {
    var fired = 0;
    final held =
        timer(tester, const Duration(seconds: 1), () => fired++, paused: true);
    await tester.pump(const Duration(seconds: 3));
    expect(fired, 0);
    held.resume();
    await tester.pump(const Duration(milliseconds: 400));
    held.cancel();
    await tester.pump(const Duration(seconds: 3));
    expect(fired, 0);
    expect(held.isDone, isTrue);
    expect(held.isPaused, isFalse);
    held.resume();
    held.pause();
    await tester.pump(const Duration(seconds: 3));
    expect(fired, 0);
  });

  testWidgets('a negative duration fires at once on the next tick',
      (tester) async {
    var fired = 0;
    timer(tester, const Duration(seconds: -1), () => fired++);
    expect(fired, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(fired, 1);
  });
}
