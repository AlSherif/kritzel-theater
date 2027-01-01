// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import 'tapping.dart';

/// Passes the open parent gate on a device (plan audience-setting): reads its question, types
/// the answer on the number pad and confirms; pumps frames instead of settling (a show's
/// animations may run behind it).
Future<void> passParentGate(WidgetTester tester) async {
  final gate = find.byType(ParentGateDialog);
  for (var i = 0; i < 100 && gate.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  final answer = tester.state<ParentGateDialogState>(gate).question.answer;
  for (final digit in '$answer'.split('')) {
    final key = find.byKey(ValueKey('parentGateDigit$digit'));
    await tapWhenFree(tester, key, settles: false);
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tapWhenFree(tester, find.byKey(const ValueKey('parentGateConfirm')),
      settles: false);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
