// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Types [text] into the text field [finder] on a device and returns once the field keeps it;
/// fails after [limit].
///
/// On a device the integration binding talks to the platform's real keyboard: it doesn't
/// register flutter_test's fake one (`registerTestTextInput` is false), so `tester.enterText`
/// only injects one keyboard update next to the real keyboard's connection. On an Android
/// phone emulator the real keyboard syncs its own state for the field later and puts the old
/// text back (PR #86: a cleared stage set title saved as before; PR #80 and #86: a placed
/// figure's typed name back to the figure's). So the field is focused and the keyboard given
/// time to settle before and after the text goes in, then the keyboard is closed (no later
/// sync reaches the field) and the text is checked once more; a lost text is typed again. The
/// same on the iPhone simulator (nightly runs: a figure's typed name back to the AI's).
///
/// With [submit] the keyboard's action button (e.g. done) is pressed instead of only closing
/// the keyboard, once the field holds [text], so a field that saves when submitted saves it.
Future<void> typeInto(WidgetTester tester, Finder finder, String text,
    {Duration limit = const Duration(seconds: 30),
    TextInputAction? submit}) async {
  // Resolved once: a finder that depends on the layout (e.g. `hitTestable`) may find nothing
  // while the keyboard moves things.
  final element = finder.evaluate().first;
  final field = find.byElementPredicate((e) => identical(e, element),
      description: '$finder');
  String current() => tester
      .state<EditableTextState>(find.descendant(
          of: field, matching: find.byType(EditableText), matchRoot: true))
      .textEditingValue
      .text;
  final clock = Stopwatch()..start();
  do {
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.showKeyboard(field);
    await settleKeyboard(tester);
    await tester.enterText(field, text);
    await settleKeyboard(tester);
    if (current() != text) continue;
    if (submit != null) {
      await tester.testTextInput.receiveAction(submit);
      await tester.pump();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await settleKeyboard(tester);
    if (current() == text) return;
  } while (clock.elapsed < limit);
  fail('$finder never kept "$text" (holds "${current()}")');
}

/// Pumps in real time until the keyboard's inset has stayed the same for a while (at least
/// [quiet]), so the platform keyboard's messages have arrived.
Future<void> settleKeyboard(WidgetTester tester,
    {Duration quiet = const Duration(milliseconds: 600)}) async {
  final clock = Stopwatch()..start();
  var inset = tester.view.viewInsets.bottom;
  var since = Duration.zero;
  while (clock.elapsed < const Duration(seconds: 5)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await tester.pump();
    final now = tester.view.viewInsets.bottom;
    if (now != inset) {
      inset = now;
      since = clock.elapsed;
    } else if (clock.elapsed - since >= quiet) {
      break;
    }
  }
  await tester.pumpAndSettle();
}
