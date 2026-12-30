// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'look_finders.dart';

/// Helpers for the things' pages (plan item-pages-and-links): a thing's tile opens its page, a
/// page keeps its rarer actions under "more", and a flow started from a page returns to it.

bool _shown(String key) => find.byKey(ValueKey(key)).evaluate().isNotEmpty;

/// Opens the "more" menu of the page on top when [key] is not on screen (an entry of that
/// menu). Nothing when [key] is there already or no page with a menu is on top.
Future<void> openMoreFor(WidgetTester tester, String key) async {
  if (_shown(key)) return;
  final more = find.byKey(const ValueKey('itemPageMore'));
  if (more.evaluate().isEmpty) return;
  await bringIntoReach(tester, more.last);
  await tester.tap(more.last);
  await tester.pumpAndSettle();
}

/// Scrolls [finder] to the middle of its page and takes a note ("… saved") away that lies
/// over it: the look's note lies at the top edge of a screen in the look, a snack bar over
/// the bottom edge of the others, where a plain `ensureVisible` would leave the widget.
Future<void> bringIntoReach(WidgetTester tester, Finder finder) async {
  final element = finder.evaluate().first;
  await Scrollable.ensureVisible(element, alignment: 0.5);
  await tester.pumpAndSettle();
  if (lookNote.evaluate().isNotEmpty &&
      find.descendant(of: lookNote, matching: finder).evaluate().isEmpty &&
      tester.getRect(lookNote.first).overlaps(tester.getRect(finder.first))) {
    await dismissNote(tester);
  }
  final note = find.byType(SnackBar);
  if (note.evaluate().isEmpty) return;
  if (find.descendant(of: note, matching: finder).evaluate().isNotEmpty) return;
  final covered =
      tester.getRect(note.first).overlaps(tester.getRect(finder.first));
  if (!covered) return;
  ScaffoldMessenger.of(note.evaluate().first).removeCurrentSnackBar();
  await tester.pumpAndSettle();
}

/// Whether a thing's page is the screen on top.
bool onItemPage() => _shown('itemPageAbout');

/// Leaves the page on top (as its back button does).
Future<void> leavePage(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pumpAndSettle();
}

/// Back to the library from wherever a flow ended: "Done" on the scan's "What next?", then
/// every thing's page on top, until the screen on top is neither.
Future<void> backToLibrary(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    final done = find.byKey(const ValueKey('whatNextDone'));
    if (done.evaluate().isNotEmpty) {
      await tester.ensureVisible(done);
      await tester.pumpAndSettle();
      await tester.tap(done);
      await tester.pumpAndSettle();
    } else if (onItemPage()) {
      await leavePage(tester);
    } else {
      return;
    }
  }
}

/// Gets [key] within reach before a tap: opens the page's "more" menu when it is an entry
/// there; when it is neither on the page nor in the menu, it is on the library below, so the
/// pages on top are left ([backToLibrary]).
Future<void> reach(WidgetTester tester, String key) async {
  if (_shown(key)) return;
  await openMoreFor(tester, key);
  if (_shown(key)) return;
  // The menu is open without it: close it (a tap beside it).
  if (find
      .byWidgetPredicate((w) => w is PopupMenuEntry)
      .evaluate()
      .isNotEmpty) {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  }
  await backToLibrary(tester);
}
