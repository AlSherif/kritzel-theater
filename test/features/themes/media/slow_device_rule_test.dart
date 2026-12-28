// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/media/domain/slow_device_rule.dart';

/// Plan media-painter, Decision 6: a device that stutters through its first two screens shows
/// everything finished for the rest of the run.
void main() {
  void screen(SlowDeviceRule rule, List<double> frames) {
    rule.spellStarted();
    frames.forEach(rule.frame);
    rule.spellEnded();
  }

  test('a fast device keeps drawing in', () {
    final rule = SlowDeviceRule();
    screen(rule, List.filled(120, 16.7));
    expect(rule.decided, isFalse, reason: 'one screen is not enough');
    screen(rule, [...List.filled(100, 16.7), ...List.filled(20, 40)]);
    expect(rule.decided, isTrue);
    expect(rule.finishedOnly, isFalse);
  });

  test('more than a third of slow frames over two screens switches it off', () {
    final rule = SlowDeviceRule();
    screen(rule, [...List.filled(30, 16.7), ...List.filled(30, 50)]);
    expect(rule.finishedOnly, isFalse);
    screen(rule, [...List.filled(30, 20), ...List.filled(30, 45)]);
    expect(rule.decided, isTrue);
    expect(rule.finishedOnly, isTrue);
    expect(rule.slowFramesSeen, 60);
    expect(rule.framesSeen, 120);
  });

  test('exactly a third is not more than a third; 33 ms is not over 33 ms', () {
    final rule = SlowDeviceRule();
    screen(rule, [...List.filled(20, 33), ...List.filled(10, 34)]);
    screen(rule, [...List.filled(20, 16), ...List.filled(10, 60)]);
    expect(rule.finishedOnly, isFalse);
  });

  test('once decided, nothing changes it', () {
    final slow = SlowDeviceRule();
    screen(slow, List.filled(40, 60));
    screen(slow, List.filled(40, 60));
    expect(slow.finishedOnly, isTrue);
    screen(slow, List.filled(500, 8));
    expect(slow.finishedOnly, isTrue);
    expect(slow.framesSeen, 80);
  });

  test('too few frames wait for another screen', () {
    final rule = SlowDeviceRule();
    screen(rule, [60, 60]);
    screen(rule, [60, 60]);
    expect(rule.decided, isFalse);
    screen(rule, List.filled(20, 60));
    expect(rule.finishedOnly, isTrue);
  });

  test('frames outside a spell of drawing are not counted', () {
    final rule = SlowDeviceRule();
    rule.frame(80);
    rule.spellEnded();
    expect(rule.framesSeen, 0);
    expect(rule.decided, isFalse);
  });
}
