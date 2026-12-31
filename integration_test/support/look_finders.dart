// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

// What the device tests need on screens in the look (plan design-home-library): a written
// heading, a look's button and a dialog's title are strokes, not `Text`, and a screen's back
// mark is the look's own; a note lies at the top edge.

/// What says [label] to the screen reader: a look's button, tile, heading or dialog title
/// (their words are written, so `find.text` doesn't find them).
Finder saying(String label) => find.bySemanticsLabel(label);

/// What shows [text] on a screen in the look: written by the look (a heading, a dialog's
/// title, an action's label: strokes, not a `Text`), set as a `Text` or typed into a field.
Finder shown(String text) => find.byWidgetPredicate((w) =>
    (w is WrittenText && w.text == text) ||
    (w is Text && w.data == text) ||
    (w is EditableText && w.controller.text == text) ||
    (w is Pressable && w.label == text));

/// Leaves the screen on top the way its back mark does: the look's back mark on a screen in
/// the look, else the app bar's back button (whose tooltip is localized, so no `pageBack`).
Future<void> goBack(WidgetTester tester) async {
  for (final key in const [
    'screenHeadingBack',
    'editorLineClose',
    'figureSheetClose',
    'stageSetSheetClose',
  ]) {
    final mark = find.byKey(ValueKey(key));
    if (mark.evaluate().isNotEmpty) {
      await tester.tap(mark.last);
      return;
    }
  }
  await tester.tap(find.byType(BackButton).last);
}

/// The look's note on screen ("Saved", "… is used in …"), if one shows.
final Finder lookNote = find.byKey(const ValueKey('lookNote'));

/// Takes the note on screen away (a tap does), so it covers nothing.
Future<void> dismissNote(WidgetTester tester) async {
  if (lookNote.evaluate().isEmpty) return;
  await tester.tap(lookNote.first, warnIfMissed: false);
  await tester.pumpAndSettle();
}

/// A harness app the way the shell builds the real one: the look's scope above a
/// `MaterialApp` with the look's theme, so a dialog or notice in the look (the consent, "Send
/// to the AI") can be shown from a test's own [home].
Widget lookHarnessApp({Locale? locale, required Widget home}) =>
    KritzelThemeScope(
      child: Builder(
        builder: (context) => MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: KritzelThemeScope.of(context).material,
          home: home,
        ),
      ),
    );
