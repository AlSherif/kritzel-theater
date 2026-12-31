// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show Redrawing;
import 'package:material_ui/material_ui.dart';

/// Waits in widget tests for work that runs outside the test's fake clock: real I/O such as a
/// drift database, files in a temp folder or OpenCV. That work only moves on inside
/// [WidgetTester.runAsync], so `pumpAndSettle` can't wait for it (a spinner turns until its
/// timeout), and a fixed number of `runAsync` rounds runs out on a loaded CI runner. These
/// helpers wait by wall clock instead and fail with what they were still waiting for
/// (architecture review "Story foundations", C10).
///
/// New widget tests should prefer in-memory stores and fakes, so that nothing needs real I/O;
/// these helpers are for the tests that drive real stores on purpose.

/// The longest (real time) a helper waits before it fails.
const realIoTimeout = Duration(seconds: 30);

/// The screens' sign of being busy: an indeterminate progress indicator on stage, or the
/// look's own sign of a wait ([Redrawing]: a `WaitingMark`, a busy button).
final Finder spinners = find.byWidgetPredicate(isBusyMark,
    description: 'indeterminate progress indicator or waiting mark');

/// Whether [w] says its screen is busy: a spinner, or what the look draws again while it
/// waits (a `WaitingMark`, a busy button).
bool isBusyMark(Widget w) =>
    (w is ProgressIndicator && w.value == null) || w is Redrawing;

/// Lets real I/O run for a moment, then pumps one [frame] of fake time.
Future<void> _round(WidgetTester tester, Duration frame) async {
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump(frame);
}

/// Lets real I/O finish and the UI settle, like `pumpAndSettle` for screens that wait for
/// real I/O: pumps [frame]s of fake time (animations and route transitions end) with slices of
/// real time in between, until for [quietRounds] rounds in a row nothing matches [busy]
/// (default: [spinners]) and no frame is scheduled. Fails after [timeout] of real time, naming
/// what was still busy.
///
/// [busy] can name more than spinners, e.g. offstage ones (`skipOffstage: false`) or the keys
/// of a screen's painting state; [frame] must be longer than zero, or animations never end.
Future<void> settleRealIo(WidgetTester tester,
    {Finder? busy,
    Duration frame = const Duration(milliseconds: 50),
    int quietRounds = 3,
    Duration timeout = realIoTimeout}) async {
  assert(frame > Duration.zero, 'animations only end when fake time passes');
  final busyFinder = busy ?? spinners;
  final waited = Stopwatch()..start();
  var quiet = 0;
  while (quiet < quietRounds) {
    if (waited.elapsed > timeout) {
      fail('settleRealIo: still busy after $timeout of real time: '
          '${_stillBusy(tester, busyFinder)}');
    }
    await _round(tester, frame);
    final idle =
        busyFinder.evaluate().isEmpty && !tester.binding.hasScheduledFrame;
    quiet = idle ? quiet + 1 : 0;
  }
}

/// Pumps [frame]s of fake time with slices of real time in between until [done] holds (it is
/// checked first). Fails after [timeout] of real time, naming [what] it waited for.
///
/// For a wait whose end shows in the UI or the data, e.g. "the editor has closed" after a save.
/// [frame] may be zero to keep fake time (and fake timers) where they are.
Future<void> pumpUntilRealIo(WidgetTester tester, bool Function() done,
    {required String what,
    Duration frame = const Duration(milliseconds: 50),
    Duration timeout = realIoTimeout}) async {
  final waited = Stopwatch()..start();
  while (!done()) {
    if (waited.elapsed > timeout) {
      fail('pumpUntilRealIo: waited $timeout of real time for $what');
    }
    await _round(tester, frame);
  }
}

String _stillBusy(WidgetTester tester, Finder busy) {
  final found = busy.evaluate().toList();
  return [
    if (found.isNotEmpty)
      '${found.length} ${busy.describeMatch(found.length == 1 ? Plurality.one : Plurality.many)} '
          '(${[
        for (final e in found) e.widget.key ?? e.widget.runtimeType
      ].join(', ')})',
    if (tester.binding.hasScheduledFrame)
      'a frame is still scheduled '
          '(${tester.binding.transientCallbackCount} animation callbacks)',
  ].join('; ');
}
