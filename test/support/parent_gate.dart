// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

/// The parent gate's open dialog (plan audience-setting): its state, to read the question.
ParentGateDialogState parentGateOf(WidgetTester tester) =>
    tester.state<ParentGateDialogState>(find.byType(ParentGateDialog));

/// Types [answer] on the open parent gate's number pad and confirms it.
Future<void> answerParentGate(WidgetTester tester, int answer) async {
  for (final digit in '$answer'.split('')) {
    final key = find.byKey(ValueKey('parentGateDigit$digit'));
    await tester.ensureVisible(key);
    await tester.tap(key);
    await tester.pump();
  }
  final confirm = find.byKey(const ValueKey('parentGateConfirm'));
  await tester.ensureVisible(confirm);
  await tester.tap(confirm);
  await tester.pump();
}

/// Passes the open parent gate: answers its question right, then settles.
Future<void> passParentGate(WidgetTester tester) async {
  await answerParentGate(tester, parentGateOf(tester).question.answer);
  await tester.pumpAndSettle();
}
