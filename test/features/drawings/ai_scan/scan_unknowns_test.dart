// SPDX-License-Identifier: AGPL-3.0-or-later

// What the AI said that the app doesn't use (plan one-tap-story, ADR-0026 rule 4): the summary
// and the short note on a picture's AI results, at phone and tablet sizes in both languages.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/scan_unknowns.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_results_pager.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;
import 'package:material_ui/material_ui.dart';

import '../library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

DrawingAnalysis _withUnknowns() => DrawingAnalysis(
      formatVersion: 2,
      model: 'test/model',
      language: 'en',
      drawing: DrawingFindings(
        title: 'Garden',
        tags: TagSet({
          TagCategory.mood: ['cheerful'],
        }, extra: {
          'weather': ['sunny', 'warm'],
        }),
        extras: {'lighting': 'evening'},
      ),
      figures: [
        FigureFinding(name: 'Mimi', extras: {'mood_score': 7}),
        FigureFinding(extras: {'friends_with': 'Mimi'}),
        FigureFinding(name: 'Tree'),
      ],
      extras: {'confidence': 0.8},
    );

void main() {
  group('scanUnknownsOf', () {
    test('lists the answer\'s, the picture\'s and each figure\'s extras', () {
      final unknowns = scanUnknownsOf(_withUnknowns());
      expect([
        for (final u in unknowns) (u.figure, u.field, u.valueText)
      ], [
        (null, 'confidence', '0.8'),
        (null, 'lighting', 'evening'),
        (null, 'tags.weather', 'sunny, warm'),
        (1, 'mood_score', '7'),
        (2, 'friends_with', 'Mimi'),
      ]);
      expect(unknowns[3].figureName, 'Mimi');
      expect(unknowns[4].figureName, isNull);
    });

    test('an answer the app reads fully has none', () {
      expect(
          scanUnknownsOf(DrawingAnalysis(
              formatVersion: 2,
              model: 'm',
              language: 'en',
              drawing: DrawingFindings(title: 'x'),
              figures: [FigureFinding(name: 'a')])),
          isEmpty);
    });
  });

  final h = LibraryTabHarness.install();

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'the note on the picture\'s results lists them ($label, '
        '$locale)', (tester) async {
      await h.fill(tester);
      await tester
          .runAsync(() => h.library.applyAnalysis(h.room.id, _withUnknowns()));
      final l10n = lookupAppLocalizations(Locale(locale));
      await h.pump(tester, size, AiResultsPager(drawings: [h.room]),
          locale: locale);
      final note = find.byKey(const ValueKey('aiResultsUnknowns'));
      expect(note, findsOneWidget);
      expect(actionSaying(l10n.aiResultsUnknowns(5)), findsOneWidget);
      expect(tester.getSize(note).height, greaterThanOrEqualTo(48));
      await h.tapKey(tester, 'aiResultsUnknowns');
      expect(saying(l10n.aiResultsUnknownsTitle), findsOneWidget);
      expect(saying('${l10n.aiResultsUnknownsFigure(1)} (Mimi) · mood_score'),
          findsOneWidget);
      expect(saying('sunny, warm'), findsOneWidget);
      await h.tapKey(tester, 'aiResultsUnknownsClose');
      expect(saying(l10n.aiResultsUnknownsTitle), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no note without unknowns', (tester) async {
    await h.fill(tester);
    await tester.runAsync(() => h.library.applyAnalysis(
        h.room.id,
        DrawingAnalysis(
            formatVersion: 2,
            model: 'm',
            language: 'en',
            drawing: DrawingFindings(title: 'x'),
            figures: const [])));
    await h.pump(
        tester, librarySizes.first.$1, AiResultsPager(drawings: [h.room]));
    expect(find.byKey(const ValueKey('aiResultsUnknowns')), findsNothing);
  });
}
