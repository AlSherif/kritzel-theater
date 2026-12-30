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
  final field = _Field(finder);
  String current() => tester
      .state<EditableTextState>(find.descendant(
          of: field, matching: find.byType(EditableText), matchRoot: true))
      .textEditingValue
      .text;
  final clock = Stopwatch()..start();
  // The field can be gone after any pump (replaced while [finder] finds nothing): then the
  // pass starts again, waiting for it at the top.
  bool found() => field.tryEvaluate();
  do {
    if (!found()) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      continue;
    }
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    if (!found()) continue;
    // The binding remembers the field it focused last, also after that field lost the focus,
    // and `showKeyboard` then doesn't focus it again: the text would go nowhere (a second
    // word typed into the library's search field stayed the first, plan library-filter-sort).
    final editable = tester.state<EditableTextState>(find.descendant(
        of: field, matching: find.byType(EditableText), matchRoot: true));
    if (!editable.widget.focusNode.hasFocus &&
        tester.binding.focusedEditable == editable) {
      tester.binding.focusedEditable = null;
    }
    await tester.showKeyboard(field);
    await settleKeyboard(tester);
    if (!found()) continue;
    await tester.enterText(field, text);
    await settleKeyboard(tester);
    if (!found() || current() != text) continue;
    if (submit != null) {
      await tester.testTextInput.receiveAction(submit);
      await tester.pump();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await settleKeyboard(tester);
    if (found() && current() == text) return;
  } while (clock.elapsed < limit);
  fail(found()
      ? '$finder never kept "$text" (holds "${current()}")'
      : '$finder found nothing');
}

/// The first field [finder] finds, found again each time it is used: opening the keyboard can
/// rebuild the layout around the field and so replace its element (the stage set editor on an
/// iPhone turns to its wide layout). While [finder] finds nothing (one that depends on the
/// layout, e.g. `hitTestable`, while the keyboard moves the page), the element it found last,
/// as long as that is still mounted.
class _Field extends ChainedFinder {
  _Field(this.finder) : super(finder);

  final Finder finder;
  Element? _last;

  @override
  String describeMatch(Plurality plurality) => finder.describeMatch(plurality);

  @override
  String get description => describeMatch(Plurality.many);

  @override
  Iterable<Element> filter(Iterable<Element> parentCandidates) {
    final found = parentCandidates.firstOrNull ?? _last;
    if (found == null || !found.mounted) return const [];
    _last = found;
    return [found];
  }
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
