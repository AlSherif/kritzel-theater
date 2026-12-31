// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'look_finders.dart';

/// How often [tapWhenFree] looks at least, however long a look takes: on a stalling emulator
/// the first one alone can use up its time.
const _minLooks = 5;

/// Taps the first widget [finder] finds, once it can take the tap: the one way a device test
/// taps what may still move or be covered.
///
/// On a device a screen can move after `pumpAndSettle` said it was still: the platform's
/// keyboard opens and closes in its own time and changes the screen's height (a slow CI
/// emulator shows it seconds late), a list drops what is then far below the fold, a notice
/// pushes a button down, a note lies over it. A tap aimed before such a move hits something
/// else (PRs #306, #310 and #311). So this looks again, each time from a fresh layout: it brings
/// the widget into view ([bringIntoReach]) and asks whether its centre would take a tap now
/// (the check `tester.tap` only warns about); the tap follows at once, with no frame in between.
///
/// It taps exactly once and never looks at what the tap did, so a button that is there but does
/// nothing (disabled, broken) still fails the test's next check. One that is missing, covered or
/// off the screen fails here after [limit] of real time (and a few looks), naming [what]
/// (default: [finder]), where it is and what lies on it. It doesn't wait for what the tap
/// starts: the caller settles.
///
/// With [settles] false it pumps single frames instead of settling (the theater's game loop
/// never settles). [whileMissing] runs before each new look while [finder] finds nothing, e.g.
/// to scroll a lazy list.
Future<void> tapWhenFree(WidgetTester tester, Finder finder,
    {String? what,
    Duration limit = const Duration(seconds: 30),
    bool settles = true,
    Future<void> Function()? whileMissing}) async {
  final free = finder.hitTestable();
  final clock = Stopwatch()..start();
  for (var looks = 1;; looks++) {
    final there = _finds(finder);
    if (there) {
      await bringIntoReach(tester, finder.first, settles: settles);
      if (_finds(free)) break;
    }
    if (clock.elapsed > limit && looks >= _minLooks) {
      fail('No tap on ${what ?? finder} within $limit: '
          '${_whyNotFree(tester, finder)}');
    }
    if (!there) await whileMissing?.call();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await tester.pump();
  }
  await tester.tap(free.first);
}

/// Scrolls [finder] to the middle of its page and takes a note ("… saved") away that lies
/// over it: the look's note lies at the top edge of a screen in the look, a snack bar over
/// the bottom edge of the others, where a plain `ensureVisible` would leave the widget. When
/// [finder] finds nothing any more after a frame, the rest is left out. Fails when the screen
/// doesn't come to rest within [settleLimit] of real time (`pumpAndSettle` waits ten minutes,
/// as long as the runner gives a whole test file); with [settles] false it doesn't wait for that.
Future<void> bringIntoReach(WidgetTester tester, Finder finder,
    {bool settles = true,
    Duration settleLimit = const Duration(minutes: 1)}) async {
  Future<void> frames() async {
    final clock = Stopwatch()..start();
    await tester.pump();
    while (settles && tester.binding.hasScheduledFrame) {
      if (clock.elapsed > settleLimit) {
        fail('The screen with $finder did not come to rest within '
            '$settleLimit: does something on it move all the time (then '
            '`settles: false`)?');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  bool under(Finder note) =>
      find.descendant(of: note, matching: finder).evaluate().isEmpty &&
      tester.getRect(note.first).overlaps(tester.getRect(finder.first));

  await Scrollable.ensureVisible(finder.evaluate().first, alignment: 0.5);
  await frames();
  if (!_finds(finder)) return;
  if (_finds(lookNote) && under(lookNote)) {
    // A tap takes the look's note away.
    await tester.tap(lookNote.first, warnIfMissed: false);
    await frames();
    if (!_finds(finder)) return;
  }
  final note = find.byType(SnackBar);
  if (!_finds(note) || !under(note)) return;
  ScaffoldMessenger.of(note.evaluate().first).removeCurrentSnackBar();
  await frames();
}

/// Whether [finder] finds anything now. A `.first` or `.last` finder throws when it doesn't
/// (PR #311: a button gone for a moment while the keyboard moved the list).
bool _finds(Finder finder) {
  try {
    return finder.evaluate().isNotEmpty;
  } on StateError {
    return false;
  }
}

/// Where the widget [finder] finds is and what lies on it, for a tap that never came.
String _whyNotFree(WidgetTester tester, Finder finder) {
  if (!_finds(finder)) return 'it is not on the screen.';
  final view = tester.view;
  final rect = tester.getRect(finder.first);
  final hit = tester
      .hitTestOnBinding(rect.center)
      .path
      .map((entry) => entry.target)
      .whereType<RenderObject>()
      .firstOrNull;
  return 'it is at $rect on a screen of ${view.physicalSize / view.devicePixelRatio}, '
      'whose lowest ${view.viewInsets.bottom / view.devicePixelRatio} the keyboard '
      'covers; at its centre lies ${hit?.debugCreator ?? 'nothing'}.';
}
