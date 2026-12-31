// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show BackButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/components/presentation/parts.dart'
    show Pressable;
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnIcon, IconId, WrittenText;

// What the tests of the library's tabs share for the find bar (plan library-filter-sort):
// opening the filter sheet and choosing in it, the sort dialog, and whether one of the look's
// actions can be pressed. [settle] is the test's own way to let the screen come to rest.

Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle();

Future<void> _tap(WidgetTester tester, String key,
    Future<void> Function(WidgetTester) settle) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

/// Opens the filter sheet, taps the chips with [keys] (`filter-<group>-<choice>`,
/// `group-<id>`, `group-none`) and closes it with "Done".
Future<void> inFilterSheet(WidgetTester tester, List<String> keys,
    {Future<void> Function(WidgetTester) settle = _settle}) async {
  await _tap(tester, 'filterBarFilter', settle);
  for (final key in keys) {
    await _tap(tester, key, settle);
  }
  await _tap(tester, 'filterSheetDone', settle);
}

/// Groups the tab by the grouping [id] (null: not grouped).
Future<void> groupBy(WidgetTester tester, String? id,
        {Future<void> Function(WidgetTester) settle = _settle}) =>
    inFilterSheet(tester, ['group-${id ?? 'none'}'], settle: settle);

/// Sets or removes the filter [choice] of [group].
Future<void> toggleFilter(WidgetTester tester, String group, String choice,
        {Future<void> Function(WidgetTester) settle = _settle}) =>
    inFilterSheet(tester, ['filter-$group-$choice'], settle: settle);

/// Sorts by the key [id], [descending] if not null.
Future<void> sortBy(WidgetTester tester, String id,
    {bool? descending,
    Future<void> Function(WidgetTester) settle = _settle}) async {
  await _tap(tester, 'filterBarSort', settle);
  await _tap(tester, 'sort-$id', settle);
  if (descending != null) {
    await _tap(
        tester, descending ? 'sort-descending' : 'sort-ascending', settle);
  }
  await _tap(tester, 'sortDone', settle);
}

/// Types [text] into the search field.
Future<void> searchFor(WidgetTester tester, String text,
    {Future<void> Function(WidgetTester) settle = _settle}) async {
  await tester.enterText(
      find.descendant(
          of: find.byKey(const ValueKey('filterBarSearch')),
          matching: find.byType(EditableText)),
      text);
  await settle(tester);
}

/// The look's action that says [label] (a written label is strokes, not a `Text`).
Finder actionSaying(String label) =>
    find.byWidgetPredicate((w) => w is Pressable && w.label == label);

/// What says [text] on the screen: written by the look (a heading, a dialog's title: strokes,
/// not a `Text`), set as a `Text` or typed into a field.
Finder saying(String text) => find.byWidgetPredicate((w) =>
    (w is WrittenText && w.text == text) ||
    (w is Text && w.data == text) ||
    (w is EditableText && w.controller.text == text));

/// The look's action with [key]: the key is on the action itself or on the component around
/// it (a `KritzelButton`, a `DrawnTile`).
Pressable _action(WidgetTester tester, String key) {
  final keyed = find.byKey(ValueKey(key));
  final widget = tester.widget(keyed);
  return widget is Pressable
      ? widget
      : tester.widget<Pressable>(
          find.descendant(of: keyed, matching: find.byType(Pressable)).first);
}

/// Whether the look's action with [key] can be pressed.
bool actionEnabled(WidgetTester tester, String key) =>
    _action(tester, key).onPressed != null;

/// What the look's action with [key] is called (its label; an action shown as its icon alone
/// still says it).
String actionLabel(WidgetTester tester, String key) =>
    _action(tester, key).label;

/// Scrolls [finder] (already built) into the middle of its list: clear of a pick bar pinned at
/// the list's top.
Future<void> showInMiddle(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pump();
}

/// The look's drawn icon [id] (the icons are drawings, not glyphs of an icon font).
Finder drawnIcon(IconId id) =>
    find.byWidgetPredicate((w) => w is DrawnIcon && w.id == id);

/// The back mark of the screen on top: the look's heading's, else Material's back button (a
/// screen that isn't converted yet).
Finder backMark() {
  final look = find.byKey(const ValueKey('screenHeadingBack'));
  return look.evaluate().isNotEmpty ? look.last : find.byType(BackButton).last;
}
