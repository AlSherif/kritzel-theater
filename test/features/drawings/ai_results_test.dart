// SPDX-License-Identifier: AGPL-3.0-or-later

// The AI's results (plan ai-results-review): the shared figure and picture fields with their
// undo back to the values before the AI, in the library's figure sheet and in the pager.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/domain/figure.dart' show FigureField;
import 'package:kritzel_theater/features/drawings/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_analyzer.dart';
import 'library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  /// Mia (the room's actor at x 10, 40 × 120) in the 300 × 200 drawing, as the AI sees her.
  FigureFinding mia() => FigureFinding(
        box: NormRect(10 / 300, 10 / 200, 50 / 300, 130 / 200),
        name: 'Mira',
        role: DefaultRole.movable,
        makesSounds: false,
        orientation: FigureOrientation.front,
        sizeClass: SizeClass.medium,
        what: 'girl',
        summary: 'A girl with a red dress.',
        tags: TagSet({
          TagCategory.kind: ['person', 'girl'],
          TagCategory.mood: ['cheerful'],
        }),
      );

  Future<void> analyse(WidgetTester tester) async {
    await tester.runAsync(() => h.library
        .applyAnalysis(h.room.id, analysis([mia()], title: 'In the room')));
  }

  String nameShown(WidgetTester tester) => tester
      .widget<TextField>(find.byKey(const ValueKey('figureName')))
      .controller!
      .text;

  Finder undo(String field) => find.byKey(ValueKey('fieldUndo-$field'));

  Future<Figure> stored(WidgetTester tester, Figure figure) async =>
      (await tester.runAsync(() => h.library.figure(figure.id)))!;

  Future<FigureDescription?> description(
          WidgetTester tester, Figure figure) async =>
      (await tester.runAsync(() => h.library.figureMetadata(figure.id)))
          ?.description;

  group('the figure sheet', () {
    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'shows the AI\'s fields with undo; edits and undos are the '
            'family\'s ($label, $locale)', (tester) async {
          await h.fill(tester);
          await analyse(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          await h.pump(tester, size, const FiguresTab(), locale: locale);
          final girl = h.figures['Mia']!;
          await h.tapKey(tester, 'figure-${girl.id.value}');

          // The AI's values, each with its undo.
          expect(nameShown(tester), 'Mira');
          for (final field in [
            'name',
            'role',
            'orientation',
            'sizeClass',
            'what',
            'summary',
            'tags'
          ]) {
            expect(undo(field), findsOneWidget, reason: field);
          }
          expect(
              tester
                  .widget<ChoiceChip>(
                      find.byKey(const ValueKey('sizeClass-medium')))
                  .selected,
              isTrue);
          expect(find.text(l10n.sizeMedium), findsOneWidget);
          // Fixed tag words localized, open words as stored.
          expect(find.text(l10n.tagWordCheerful), findsOneWidget);
          expect(find.text('girl'), findsWidgets);
          expect(find.text(l10n.tagCategoryMood), findsOneWidget);

          // Undo the name: back to the name before the AI, as the family's.
          await h.tapKey(tester, 'fieldUndo-name');
          expect(undo('name'), findsNothing);
          expect(nameShown(tester), 'Mia');
          var figure = await stored(tester, girl);
          expect(figure.name, 'Mia');
          expect(figure.familyEdited, contains(FigureField.name));
          // Undo the role: actor and "makes sounds" again.
          await h.tapKey(tester, 'fieldUndo-role');
          figure = await stored(tester, girl);
          expect((figure.defaultRole, figure.makesSounds),
              (DefaultRole.actor, true));
          expect(undo('role'), findsNothing);
          // Another view: the family's choice, no undo.
          await h.tapKey(tester, 'view-side');
          expect(undo('orientation'), findsNothing);
          expect(
              (await stored(tester, girl)).orientation.view, FigureView.side);

          // Edit "what" in place.
          await tester.enterText(
              find.byKey(const ValueKey('figureWhat')), 'Mädchen');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await h.settle(tester);
          expect(undo('what'), findsNothing);
          expect((await description(tester, girl))!.what, 'Mädchen');
          // Remove a tag: the family's; undo the description.
          await h.tapKey(tester, 'aiTagRemove-mood-cheerful');
          expect(undo('tags'), findsNothing);
          expect((await description(tester, girl))!.tags.prefixed,
              ['kind:person', 'kind:girl']);
          await h.tapKey(tester, 'fieldUndo-summary');
          final described = (await description(tester, girl))!;
          expect(described.summary, isNull);
          expect(described.editedByFamily, {
            FigureDescriptionField.what,
            FigureDescriptionField.tags,
            FigureDescriptionField.summary
          });
          // A size: the family's.
          await h.tapKey(tester, 'sizeClass-large');
          expect(undo('sizeClass'), findsNothing);
          expect((await description(tester, girl))!.sizeClass, SizeClass.large);
          expect(tester.takeException(), isNull);
          await h.closeSheet(tester);
        });
      }
    }

    testWidgets(
        'without a scan record: the same fields, no undo; at text '
        'scale 1.3', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await h.fill(tester);
      await h.pump(tester, const Size(390, 844), const FiguresTab(),
          locale: 'de');
      await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
      for (final field in [
        'name',
        'role',
        'orientation',
        'sizeClass',
        'what'
      ]) {
        expect(find.byKey(ValueKey('field-$field')), findsOneWidget,
            reason: field);
        expect(undo(field), findsNothing, reason: field);
      }
      expect(find.text('Keine Tags'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await h.closeSheet(tester);
    });
  });
}
