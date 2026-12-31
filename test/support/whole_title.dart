// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show WrittenText;
import 'package:material_ui/material_ui.dart';

/// The look's heading [text] is shown whole (usability review U6): written once, on screen,
/// with room of its own, and none of the widgets with [beside] keys lies over it.
void expectWholeHeading(WidgetTester tester, String text,
    {List<String> beside = const []}) {
  final shown =
      find.byWidgetPredicate((w) => w is WrittenText && w.text == text);
  expect(shown, findsOneWidget);
  final rect = tester.getRect(shown);
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(rect.width, greaterThan(80), reason: 'room to write in: $rect');
  expect(rect.left >= 0 && rect.right <= screen.width && rect.top >= 0, isTrue,
      reason: '$rect');
  for (final key in beside) {
    final other = tester.getRect(find.byKey(ValueKey(key)));
    expect(rect.overlaps(other), isFalse,
        reason: '$key at $other, title $rect');
  }
}
