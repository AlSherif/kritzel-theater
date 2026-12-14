// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The app bar title [text] is shown whole (usability review U6): laid out at its full width,
/// not cut or ellipsized, possibly scaled down, and on screen.
void expectWholeTitle(WidgetTester tester, String text) {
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
  // Shrunk at most to 60 % (the test font is much wider than the app's).
  expect(rect.width / paragraph.size.width, greaterThanOrEqualTo(0.6),
      reason: 'readable: $rect');
  expect(rect.left >= 0 && rect.right <= screen.width, isTrue, reason: '$rect');
}
