// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show WrittenText;
import 'package:material_ui/material_ui.dart';

/// The app bar title [text] is shown whole (usability review U6): laid out at its full width,
/// not cut or ellipsized, possibly scaled down, and on screen.
void expectWholeTitle(WidgetTester tester, String text,
    {double minScale = 0.6}) {
  final shown = find.descendant(
      of: find.byKey(const ValueKey('roomyTitle')), matching: find.text(text));
  expect(shown, findsOneWidget);
  final paragraph = tester.renderObject<RenderParagraph>(shown);
  expect(paragraph.didExceedMaxLines, isFalse);
  expect(
      paragraph.size.width,
      greaterThanOrEqualTo(
          paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5),
      reason: 'laid out whole');
  final rect = tester.getRect(shown);
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  // Shrunk at most to [minScale]. The test font draws every glyph one em wide, about twice
  // the app's font, so 0.6 here means no shrinking on a device.
  expect(rect.width / paragraph.size.width, greaterThanOrEqualTo(minScale),
      reason: 'readable: $rect');
  expect(rect.left >= 0 && rect.right <= screen.width, isTrue, reason: '$rect');
}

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
