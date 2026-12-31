// SPDX-License-Identifier: AGPL-3.0-or-later

// "Ask the AI again" about one figure (plan ask-the-ai-again): the use case, the run, the button
// in the figure sheet and on the AI results' figure page with the undo, cancel and failures.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/reassess_figure_use_case.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/sent_texts.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_results_pager.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/figure_assessment_run.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef, TagCategory, TagSet;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_analyzer.dart';
import '../library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

/// The AI's new look at the knight: a dragon in German or English, with one field the app
/// doesn't know.
FigureAssessment dragonAnswer(String locale, {String? name}) =>
    assessmentAnswer(FigureFinding(
      name: name ?? (locale == 'de' ? 'Fauchi' : 'Puff'),
      role: DefaultRole.actor,
      makesSounds: true,
      orientation: FigureOrientation.sideLeft,
      sizeClass: SizeClass.large,
      what: locale == 'de' ? 'Drache' : 'dragon',
      summary: locale == 'de'
          ? 'Ein grüner Drache mit Flügeln.'
          : 'A green dragon with wings.',
      tags: TagSet({
        TagCategory.kind: ['creature', 'dragon'],
      }),
      extras: const {'light': 'glows'},
    ));

void main() {
  final h = LibraryTabHarness.install();
  setUp(() => SharedPreferences.setMockInitialValues(aiTestConsent));

  /// A knight big enough to be asked about (100 × 200 in the 300 × 200 room), next to Mia
  /// (40 × 120, too small); a movable thing at first.
  Future<Figure> addKnight(WidgetTester tester) async {
    await h.fill(tester);
    return (await tester.runAsync(() => h.library.addFigures(h.room.id, [
              FigureDraft(
                spritePng: libraryTestPng,
                maskPng: libraryTestPng,
                box: PixelBox(x: 200, y: 0, width: 100, height: 200),
                defaultRole: DefaultRole.movable,
              )
            ])))!
        .single;
  }

  Future<Figure> stored(WidgetTester tester, Figure f) async =>
      (await tester.runAsync(() => h.library.figure(f.id)))!;

  Future<FigureDescription?> described(WidgetTester tester, Figure f) async =>
      (await tester.runAsync(() => h.library.figureMetadata(f.id)))
          ?.description;

  group('ReassessFigure', () {
    testWidgets(
        'sends the sprite with the current name (and only the family\'s what), '
        'stores and applies the answer, counts what changed', (tester) async {
      final knight = await addKnight(tester);
      await tester.runAsync(() async {
        await h.library.updateFigure(knight.id, name: 'Rex');
        await h.library.setFigureDescription(knight.id,
            FigureDescription(what: 'dino', source: DescriptionSource.ai),
            byFamily: false);
      });
      final analyzer = FakeAnalyzer(const [],
          assessmentAnswers: [dragonAnswer('en'), dragonAnswer('en')]);
      final reassess = ReassessFigure(analyzer: analyzer, library: h.library);
      final outcome =
          (await tester.runAsync(() => reassess.call(knight, language: 'en')))!;
      final input = analyzer.assessmentsSent.single;
      expect((input.width, input.height), (100, 200));
      // The AI's earlier "what" isn't sent: the model would only repeat it.
      expect((input.name, input.what, input.language), ('Rex', null, 'en'));
      expect(input.image, libraryTestPng);
      final result = outcome as Reassessed;
      expect(result.figure.name, 'Rex', reason: 'the family\'s name stays');
      expect(result.figure.defaultRole, DefaultRole.actor);
      expect(result.description!.what, 'dragon');
      // Role, makes sounds, orientation; what, summary, size class, tags.
      expect(result.changed, 7);
      expect((await stored(tester, knight)).defaultRole, DefaultRole.actor);
      expect(
          (await tester.runAsync(() => h.library.assessmentRecord(knight.id)))!
              .assessment
              .extras,
          {'light': 'glows'});

      // The family's "what" is sent, and it stays.
      final d = result.description!;
      await tester.runAsync(() => h.library.setFigureDescription(
          knight.id,
          FigureDescription(
              what: 'dino',
              summary: d.summary,
              sizeClass: d.sizeClass,
              tags: d.tags,
              source: d.source)));
      final again =
          (await tester.runAsync(() => reassess.call(knight, language: 'en')))!;
      expect(analyzer.assessmentsSent.last.what, 'dino');
      expect((again as Reassessed).description!.what, 'dino');
    });

    testWidgets(
        'a failure, a newer record and a small figure send or keep '
        'nothing', (tester) async {
      final knight = await addKnight(tester);
      final analyzer =
          FakeAnalyzer(const [], assessmentAnswers: [const AnalysisNoCredit()]);
      final reassess = ReassessFigure(analyzer: analyzer, library: h.library);
      final failed =
          (await tester.runAsync(() => reassess.call(knight, language: 'de')))!;
      expect((failed as ReassessFailed).failure, isA<AnalysisNoCredit>());
      expect((await stored(tester, knight)).defaultRole, DefaultRole.movable);

      // A state error on the way (not a newer record) is an ordinary failure: try again.
      final odd = ReassessFigure(
          analyzer:
              FakeAnalyzer(const [], assessmentAnswers: [StateError('closed')]),
          library: h.library);
      final failedOdd =
          (await tester.runAsync(() => odd.call(knight, language: 'de')))!;
      expect((failedOdd as ReassessFailed).failure,
          isNot(isA<AnalysisNotStored>()));

      final small = await tester
          .runAsync(() => reassess.call(h.figures['Mia']!, language: 'de'));
      expect((small as ReassessFailed).failure, isA<AnalysisImageUnusable>());
      expect(analyzer.assessmentsSent, hasLength(1), reason: 'Mia not sent');

      final estimate = await tester.runAsync(
          () => reassess.estimate(() => reassess.inputOf(knight, 'de')));
      expect(estimate!.maxUsd, 0.003);
      analyzer.figureEstimate = null;
      expect(
          await tester.runAsync(
              () => reassess.estimate(() => reassess.inputOf(knight, 'de'))),
          isNull);
    });
  });

  group('FigureAssessmentRun', () {
    testWidgets('one request per figure; a failure keeps its retry',
        (tester) async {
      final knight = await addKnight(tester);
      final big =
          (await tester.runAsync(() => h.library.addFigures(h.sheet.id, [
                    FigureDraft(
                      spritePng: libraryTestPng,
                      maskPng: libraryTestPng,
                      box: PixelBox(x: 0, y: 0, width: 250, height: 150),
                      defaultRole: DefaultRole.movable,
                    )
                  ])))!
              .single;
      final analyzer = FakeAnalyzer(const [], assessmentAnswers: [
        dragonAnswer('en'),
        const AnalysisOffline(),
      ]);
      final run = FigureAssessmentRun(
          figures: [knight, big],
          reassess: ReassessFigure(analyzer: analyzer, library: h.library),
          language: 'en');
      addTearDown(run.dispose);
      expect(
          (await tester.runAsync(run.estimate))!.maxUsd, closeTo(0.006, 1e-9));
      await tester.runAsync(run.start);
      expect([for (final i in run.items) i.status],
          [AssessStatus.done, AssessStatus.failed]);
      expect(run.items.first.result!.figure.name, 'Puff');
      expect(run.items[1].failure, isA<AnalysisOffline>());
      await tester.runAsync(() => run.retry(1));
      expect(run.items[1].status, AssessStatus.done);
      expect(analyzer.assessmentsSent, hasLength(3));
      expect(
          () => FigureAssessmentRun(
              figures: [h.figures['Mia']!],
              reassess: ReassessFigure(analyzer: analyzer, library: h.library),
              language: 'en'),
          throwsArgumentError,
          reason: 'too small');
    });
  });

  group('the figure sheet', () {
    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'renamed, asked again: the description changes, the name stays, '
            'undo works; a small figure says so ($label, $locale)',
            (tester) async {
          final knight = await addKnight(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final analyzer = FakeAnalyzer(const [],
              assessmentAnswers: [dragonAnswer(locale, name: 'Glutzahn')]);
          await h.pump(tester, size, const FiguresTab(),
              locale: locale,
              extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
          await h.tapKey(tester, 'figure-${knight.id.value}');
          // The family names it.
          await tester.enterText(
              find.byKey(const ValueKey('figureName')), 'Rex');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await h.settle(tester);
          expect(find.byKey(const ValueKey('fieldUndo-role')), findsNothing);

          await h.tapKey(tester, 'figureAskAgain');
          expect(
              find.byKey(const ValueKey('askAgainQuestion')), findsOneWidget);
          expect(saying(l10n.askAgainQuestionText(1)), findsOneWidget);
          expect(analyzer.assessmentsSent, isEmpty);
          await h.tapKey(tester, 'askAgainConfirm');
          expect(analyzer.assessmentsSent.single.name, 'Rex');
          expect(saying(l10n.askAgainDone(7)), findsOneWidget);
          await h.tapKey(tester, 'askAgainClose');

          final summary = locale == 'de'
              ? 'Ein grüner Drache mit Flügeln.'
              : 'A green dragon with wings.';
          expect(saying(summary), findsOneWidget);
          expect(saying('Rex'), findsWidgets);
          expect((await stored(tester, knight)).name, 'Rex');
          expect((await stored(tester, knight)).defaultRole, DefaultRole.actor);
          // The undo goes back to the value before the AI.
          await h.tapKey(tester, 'fieldUndo-role');
          final back = await stored(tester, knight);
          expect(back.defaultRole, DefaultRole.movable);
          expect(back.makesSounds, isFalse);
          await h.tapKey(tester, 'fieldUndo-summary');
          expect((await described(tester, knight))!.summary, isNull);
          expect(tester.takeException(), isNull);

          // Mia is too small: a note, no button.
          await h.closeSheet(tester);
          await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
          expect(find.byKey(const ValueKey('figureAskAgainTooSmall')),
              findsOneWidget);
          expect(find.byKey(const ValueKey('figureAskAgain')), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('cancel sends nothing; a failure says why and tries again',
        (tester) async {
      final knight = await addKnight(tester);
      final analyzer = FakeAnalyzer(const [], assessmentAnswers: [
        const AnalysisNoCredit(),
        dragonAnswer('en'),
      ]);
      await h.pump(tester, const Size(390, 844), const FiguresTab(),
          extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
      await h.tapKey(tester, 'figure-${knight.id.value}');
      await h.tapKey(tester, 'figureAskAgain');
      await h.tapKey(tester, 'askAgainCancel');
      expect(analyzer.assessmentsSent, isEmpty);

      await h.tapKey(tester, 'figureAskAgain');
      await h.tapKey(tester, 'askAgainConfirm');
      expect(find.byKey(const ValueKey('askAgainError-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('askAgainSettings-0')), findsOneWidget);
      await h.tapKey(tester, 'askAgainRetry-0');
      expect(find.byKey(const ValueKey('askAgainError-0')), findsNothing);
      await h.tapKey(tester, 'askAgainClose');
      expect(saying('A green dragon with wings.'), findsOneWidget);
      expect((await stored(tester, knight)).name, 'Puff',
          reason: 'no name of the family\'s: the AI\'s is taken');
      expect(tester.takeException(), isNull);
    });
  });

  group('the language check blocks a figure\'s name (review G9)', () {
    for (final (size, label) in [librarySizes.first, librarySizes.last]) {
      testWidgets(
          '"Show where" offers "Rename the figure", which opens the figure '
          'through the door; back, "Try again" sends the new name ($label)',
          (tester) async {
        final knight = await addKnight(tester);
        await tester
            .runAsync(() => h.library.updateFigure(knight.id, name: 'Rex'));
        final l10n = lookupAppLocalizations(const Locale('en'));
        final analyzer = FakeAnalyzer(const [], assessmentAnswers: [
          AnalysisUnsuitableInput([
            (kind: ScanTextKind.figureName, ref: null, words: ['Rex']),
          ], audience: 'child'),
          dragonAnswer('en'),
        ]);
        final opened = <ResourceRef>[];
        await h.pump(tester, size, const FiguresTab(), extra: [
          drawingAnalyzerProvider.overrideWithValue(analyzer),
          drawingsItemLinksProvider.overrideWithValue(ItemLinks(
              open: (context, item) async {
                opened.add(item);
                // What the family does on the figure's page.
                await h.library.updateFigure(knight.id, name: 'Rumpel');
              },
              preview: (item, {double size = 72}) => const SizedBox.shrink())),
        ]);
        await h.tapKey(tester, 'figure-${knight.id.value}');
        await h.tapKey(tester, 'figureAskAgain');
        await h.tapKey(tester, 'askAgainConfirm');
        expect(find.byKey(const ValueKey('askAgainError-0')), findsOneWidget);
        await h.tapKey(tester, 'askAgainShowWhere-0');
        expect(saying(l10n.unsuitablePlaceFigure('Rex')), findsOneWidget);
        expect(actionSaying(l10n.unsuitableFixFigure), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('unsuitableFix-0-0')));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await h.settle(tester);
        expect(opened, [ResourceRef(ResourceKind.figure, knight.id.value)]);

        // The run read the figure again: the next try sends the new name.
        await h.tapKey(tester, 'askAgainRetry-0');
        expect(analyzer.assessmentsSent.last.name, 'Rumpel');
        expect(find.byKey(const ValueKey('askAgainError-0')), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('unwired, the place is named without a fix', (tester) async {
      final knight = await addKnight(tester);
      final analyzer = FakeAnalyzer(const [], assessmentAnswers: [
        AnalysisUnsuitableInput([
          (kind: ScanTextKind.figureName, ref: null, words: ['Rex']),
        ], audience: 'child'),
      ]);
      await h.pump(tester, const Size(390, 844), const FiguresTab(),
          extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
      await h.tapKey(tester, 'figure-${knight.id.value}');
      await h.tapKey(tester, 'figureAskAgain');
      await h.tapKey(tester, 'askAgainConfirm');
      await h.tapKey(tester, 'askAgainShowWhere-0');
      expect(find.byKey(const ValueKey('unsuitablePlace-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('unsuitableFix-0-0')), findsNothing);
    });
  });

  group('the AI results', () {
    for (final (size, label) in [librarySizes.first, librarySizes.last]) {
      testWidgets(
          'a figure page asks again next to "back to the background" and '
          'lists what the app doesn\'t use ($label)', (tester) async {
        final knight = await addKnight(tester);
        // The scan found the knight (its box) and named it.
        await tester.runAsync(() => h.library.applyAnalysis(
            h.room.id,
            analysis([
              FigureFinding(
                  box: NormRect(200 / 300, 0, 1, 1),
                  name: 'Ritter',
                  role: DefaultRole.actor,
                  what: 'knight'),
            ])));
        final analyzer =
            FakeAnalyzer(const [], assessmentAnswers: [dragonAnswer('en')]);
        await h.pump(tester, size, AiResultsPager(drawings: [h.room]),
            extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
        // The picture, then its figures from left to right: the knight is the last.
        for (var i = 0; i < 4; i++) {
          await h.tapKey(tester, 'aiResultsNext');
        }
        expect(find.byKey(const ValueKey('aiResultsToBackground')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('aiResultsUnknowns')), findsNothing);
        await h.tapKey(tester, 'figureAskAgain');
        await h.tapKey(tester, 'askAgainConfirm');
        await h.tapKey(tester, 'askAgainClose');
        expect(analyzer.assessmentsSent.single.name, 'Ritter');
        expect(saying('A green dragon with wings.'), findsOneWidget);
        expect(find.byKey(const ValueKey('aiResultsUnknowns')), findsOneWidget);
        // The scan's name was the AI's: the new one replaces it; its undo goes back to none.
        expect((await stored(tester, knight)).name, 'Puff');
        await h.tapKey(tester, 'fieldUndo-name');
        expect((await stored(tester, knight)).name, isNull);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
