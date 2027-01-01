// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_run.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/figure_parts_run.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_widgets.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_analyzer.dart';
import '../library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();

  group('AiScanRun', () {
    late Directory root;
    late DriftDrawingLibrary library;
    late List<Drawing> drawings;

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      root = Directory.systemTemp.createTempSync('ai_scan_run');
      library = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root),
          inspect: (_) async =>
              (width: 300, height: 200, thumbnail: libraryTestPng));
      drawings = [
        for (var i = 0; i < 3; i++) await library.addDrawing(libraryTestJpeg)
      ];
    });
    tearDown(() async {
      await library.close();
      root.deleteSync(recursive: true);
    });

    AiScanRun runWith(FakeAnalyzer analyzer) => AiScanRun(
        drawings: drawings,
        analyzer: analyzer,
        library: library,
        language: 'de');

    test('one request per picture in order; each result is stored at once',
        () async {
      final analyzer = FakeAnalyzer([
        analysis([FigureFinding(name: 'Oma')]),
        const AnalysisOffline(),
        analysis(const []),
      ]);
      final run = runWith(analyzer);
      expect(
          await run.estimate(),
          isA<AnalysisCost>()
              .having((c) => c.maxUsd, 'max', closeTo(0.012, 1e-9)));
      await run.start();
      expect([for (final i in run.items) i.status],
          [AiScanStatus.done, AiScanStatus.failed, AiScanStatus.done]);
      expect([for (final input in analyzer.sent) input.language],
          ['de', 'de', 'de']);
      expect(analyzer.sent.first.width, 300);
      expect(run.items[1].failure, isA<AnalysisOffline>());
      expect(
          (await library.analysis(drawings[0].id))!
              .analysis
              .figures
              .single
              .name,
          'Oma');
      expect(await library.analysis(drawings[1].id), isNull);
      expect(run.remaining, 1);
      // Try again sends only that picture.
      analyzer.answers
        ..clear()
        ..add(analysis([FigureFinding(name: 'Hund')]));
      await run.retry(1);
      expect(run.allDone, isTrue);
      expect(analyzer.sent, hasLength(4));
      expect((await library.drawing(drawings[1].id))!.analysedAt, isNotNull);
    });

    test('"Stop" ends after the running request; its answer is still stored',
        () async {
      final analyzer = FakeAnalyzer([
        analysis([FigureFinding(name: 'A')])
      ])
        ..gate = Completer<void>();
      final run = runWith(analyzer);
      final started = run.start();
      await pumpEventQueue();
      expect(run.running, isTrue);
      run.stop();
      analyzer.gate!.complete();
      await started;
      expect([for (final i in run.items) i.status],
          [AiScanStatus.done, AiScanStatus.stopped, AiScanStatus.stopped]);
      expect(analyzer.sent, hasLength(1));
      // Going on sends the stopped ones.
      await run.start();
      expect(run.allDone, isTrue);
    });

    test('leaving (dispose) stops after the running request', () async {
      final analyzer = FakeAnalyzer([analysis(const [])])
        ..gate = Completer<void>();
      final run = runWith(analyzer);
      final started = run.start();
      await pumpEventQueue();
      run.dispose();
      analyzer.gate!.complete();
      await started;
      expect(analyzer.sent, hasLength(1));
      expect(await library.analysis(drawings[0].id), isNotNull,
          reason: 'the paid answer is kept');
    });

    test('a picture that is gone fails without sending', () async {
      final analyzer = FakeAnalyzer([analysis(const [])]);
      await library.deleteDrawing(drawings[0].id);
      final run = runWith(analyzer);
      await run.retry(0);
      expect(run.items[0].failure, isA<AnalysisImageUnusable>());
      expect(analyzer.sent, isEmpty);
    });

    test(
        'a scan record of a newer version is left as it is, nothing is sent: '
        '"That didn\'t work" (architecture review A8)', () async {
      final analyzer = FakeAnalyzer([analysis(const [])]);
      final db = DrawingsDatabase(NativeDatabase.memory());
      final guarded = DriftDrawingLibrary(db, DrawingFiles(() async => root),
          inspect: (_) async =>
              (width: 300, height: 200, thumbnail: libraryTestPng));
      addTearDown(guarded.close);
      final drawing = await guarded.addDrawing(libraryTestJpeg);
      await guarded.applyAnalysis(drawing.id, analysis(const []));
      await (db.update(db.drawingAnalyses)).write(
          const DrawingAnalysesCompanion(resultJson: Value('{"version":99}')));
      final run = AiScanRun(
          drawings: [drawing],
          analyzer: analyzer,
          library: guarded,
          language: 'de');
      await run.start();
      expect(run.items.single.failure, isA<AnalysisNotStored>());
      expect(analyzer.sent, isEmpty,
          reason: 'nothing is paid for that could not be stored');
      final en = lookupAppLocalizations(const Locale('en'));
      expect(aiScanFailureMessage(en, run.items.single.failure!, 'en'),
          en.actionFailed);
    });

    test(
        'parts over a parts record of a newer version: nothing is sent, '
        '"That didn\'t work" (architecture review A8)', () async {
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['arm'])
      ]);
      final db = DrawingsDatabase(NativeDatabase.memory());
      final guarded = DriftDrawingLibrary(db, DrawingFiles(() async => root),
          inspect: (_) async =>
              (width: 300, height: 200, thumbnail: libraryTestPng));
      addTearDown(guarded.close);
      final drawing = await guarded.addDrawing(libraryTestJpeg);
      final knight = (await guarded.addFigures(drawing.id, [
        FigureDraft(
          spritePng: libraryTestPng,
          maskPng: libraryTestPng,
          box: PixelBox(x: 0, y: 0, width: 200, height: 200),
          defaultRole: DefaultRole.actor,
        )
      ]))
          .single;
      await guarded.applyParts(knight.id, partsAnswer(['sword']));
      await (db.update(db.figurePartAnalyses)).write(
          const FigurePartAnalysesCompanion(
              resultJson: Value('{"version":99}')));
      final run = FigurePartsRun(
          figures: [knight],
          analyzer: analyzer,
          library: guarded,
          language: 'de');
      await run.start();
      expect(run.items.single.failure, isA<AnalysisNotStored>());
      expect(analyzer.partsSent, isEmpty,
          reason: 'nothing is paid for that could not be stored');
    });
  });

  group('failure messages', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final de = lookupAppLocalizations(const Locale('de'));
    setUpAll(initializeDateFormatting);

    test('every failure has its own message; some lead to the AI settings', () {
      const failures = <AnalysisFailure>[
        AnalysisNotConnected(),
        AnalysisNoConsent(),
        AnalysisInvalidKey(),
        AnalysisNoCredit(),
        AnalysisRateLimited(),
        AnalysisRateLimited(freeModelBusy: true),
        AnalysisOffline(),
        AnalysisProviderUnavailable(),
        AnalysisModelUnsupported(),
        AnalysisInvalidOutput(),
        AnalysisImageUnusable(),
        AnalysisNotStored(),
      ];
      for (final l10n in [en, de]) {
        final messages = {
          for (final f in failures) aiScanFailureMessage(l10n, f, 'en')
        };
        expect(messages, hasLength(failures.length));
      }
      expect(aiScanFailureMessage(en, const AnalysisModelUnsupported(), 'en'),
          contains('AI settings'));
      expect([
        for (final f in failures) aiScanFailureNeedsSettings(f)
      ], [
        true,
        false,
        true,
        true,
        false,
        true,
        false,
        false,
        true,
        false,
        false,
        false
      ]);
    });

    test('the free models\' daily limit says when it resets', () {
      final failure =
          AnalysisRateLimited(dailyLimitResetsAt: DateTime.utc(2026, 12, 17));
      expect(aiScanFailureMessage(en, failure, 'en'), contains('daily limit'));
      expect(aiScanFailureNeedsSettings(failure), isTrue);
    });
  });

  group('the image menu', () {
    setUp(() => SharedPreferences.setMockInitialValues(aiTestConsent));

    // The room's figures: Mia (10–50 × 10–130), Tree (80–120 × 10–190), House (160–200 ×
    // 10–110) in a 300 × 200 drawing.
    FigureFinding at(int x, int height, String name, {DefaultRole? role}) =>
        FigureFinding(
            box: NormRect(
                x / 300, 10 / 200, (x + 40) / 300, (10 + height) / 200),
            name: name,
            role: role);

    for (final (size, label) in librarySizes) {
      testWidgets(
          '"Let the AI analyze" names the figures, keeps the family\'s and marks '
          'the image ($label)', (tester) async {
        await h.fill(tester);
        // The family renamed Mia themselves.
        await tester.runAsync(
            () => h.library.updateFigure(h.figures['Mia']!.id, name: 'Mimi'));
        final analyzer = FakeAnalyzer([
          analysis([
            at(10, 120, 'Girl', role: DefaultRole.actor),
            at(80, 180, 'Oak'),
            at(160, 100, 'Cottage'),
            FigureFinding(box: NormRect(0.9, 0.9, 0.95, 0.95), name: 'Cat'),
          ]),
        ]);
        await h.pump(tester, size, const ImagesTab(),
            extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
        await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
        await h.openMore(tester);
        expect(find.text('Let the AI analyze'), findsOneWidget);
        await h.tapKey(tester, 'drawingAnalyze');
        expect(find.byKey(const ValueKey('aiAnalyzeQuestion')), findsOneWidget);
        expect(find.byKey(const ValueKey('aiAnalyzedOn')), findsNothing);
        expect(find.textContaining('One picture'), findsOneWidget);
        expect(find.textContaining('less than 1 cent'), findsOneWidget);
        expect(analyzer.sent, isEmpty);
        await h.tapKey(tester, 'aiAnalyzeConfirm');
        expect(analyzer.sent, hasLength(1));
        expect(find.byKey(const ValueKey('aiAnalyzeProgress')), findsOneWidget);
        expect(find.text('2 figures named, 1 more found'), findsOneWidget,
            reason: 'Mimi stays the family\'s');
        // The cat isn't cut out yet: the result offers it (plan ai-cut-assist).
        expect(find.bySemanticsLabel('Cut out the figure the AI found'),
            findsOneWidget);
        await h.tapKey(tester, 'aiAnalyzeClose');
        expect(find.byKey(const ValueKey('aiAnalyzeProgress')), findsNothing);

        final figures = (await tester.runAsync(h.library.figures))!;
        expect({for (final f in figures) f.name},
            containsAll(['Mimi', 'Oak', 'Cottage', 'Sun', 'Ball']));
        // Back from the picture's page, the tab marks the picture.
        await h.closeSheet(tester);
        expect(find.byKey(ValueKey('analysedMark-${h.room.id.value}')),
            findsOneWidget);
        expect(find.byKey(ValueKey('analysedMark-${h.sheet.id.value}')),
            findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    for (final locale in ['en', 'de']) {
      testWidgets('analysing again asks first; cancel sends nothing ($locale)',
          (tester) async {
        await h.fill(tester);
        await tester.runAsync(() => h.library.applyAnalysis(
            h.room.id, analysis(const []),
            analysedAt: DateTime(2026, 12, 14, 10)));
        final analyzer = FakeAnalyzer([analysis(const [])]);
        await h.pump(tester, const Size(390, 844), const ImagesTab(),
            locale: locale,
            extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
        final l10n = lookupAppLocalizations(Locale(locale));
        await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
        await h.tapKey(tester, 'drawingAnalyze');
        expect(
            find.bySemanticsLabel(l10n.drawingAnalyzeAgainTitle), findsWidgets);
        expect(
            find.text(l10n.drawingAnalyzedOn(
                locale == 'en' ? 'Dec 14, 2026' : '14. Dez. 2026')),
            findsOneWidget);
        expect(find.bySemanticsLabel(l10n.drawingAnalyzeAgain), findsOneWidget);
        await h.tapKey(tester, 'aiAnalyzeCancel');
        expect(find.byKey(const ValueKey('aiAnalyzeQuestion')), findsNothing);
        expect(analyzer.sent, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }

    for (final locale in ['en', 'de']) {
      testWidgets(
          '"Cut out the figures the AI found" opens a "Cut more" round with '
          'only those, from the menu and from the result ($locale)',
          (tester) async {
        await h.fill(tester);
        final l10n = lookupAppLocalizations(Locale(locale));
        final analyzer = FakeAnalyzer([
          analysis([
            at(10, 120, 'Girl'),
            FigureFinding(box: NormRect(0.9, 0.8, 0.95, 0.9), name: 'Cat'),
            FigureFinding(box: NormRect(0.8, 0.8, 0.85, 0.9), name: 'Dog'),
            FigureFinding(name: 'No box'),
          ]),
        ]);
        await h.pump(tester, const Size(390, 844), const ImagesTab(),
            locale: locale,
            extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
        await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
        await h.openMore(tester);
        expect(find.byKey(const ValueKey('drawingCutAiFound')), findsNothing,
            reason: 'not analysed yet');
        await h.tapKey(tester, 'drawingAnalyze');
        await h.tapKey(tester, 'aiAnalyzeConfirm');
        expect(find.bySemanticsLabel(l10n.drawingCutAiFound(2)), findsOneWidget,
            reason: 'the finding without a box can\'t be cut');
        await h.tapKey(tester, 'aiAnalyzeCutFound');
        FigureReviewScreen review() =>
            tester.widget<FigureReviewScreen>(find.byType(FigureReviewScreen));
        expect(review().aiFoundOnly, isTrue);
        expect(review().mode, ReviewMode.more);
        expect(review().drawings.single.id, h.room.id);
        await tester.binding.handlePopRoute();
        await h.settle(tester);

        // The page is still open and has followed the library: the action is there now.
        expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
        await h.openMore(tester);
        expect(find.text(l10n.drawingCutAiFound(2)), findsOneWidget);
        await h.tapKey(tester, 'drawingCutAiFound');
        expect(review().aiFoundOnly, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'while a one-tap run works on the picture, its figures the AI found '
        'are not cut beside it: the result and the menu hold it back',
        (tester) async {
      await h.fill(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));
      final analyzer = FakeAnalyzer([
        analysis([
          FigureFinding(box: NormRect(0.9, 0.8, 0.95, 0.9), name: 'Cat'),
        ]),
      ]);
      await h.pump(tester, const Size(390, 844), const ImagesTab(),
          locale: 'en',
          extra: [
            drawingAnalyzerProvider.overrideWithValue(analyzer),
            picturesInOneTapProvider.overrideWithValue({h.room.id}),
          ]);
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      await h.tapKey(tester, 'drawingAnalyze');
      await h.tapKey(tester, 'aiAnalyzeConfirm');
      expect(actionEnabled(tester, 'aiAnalyzeCutFound'), isFalse);
      expect(find.byKey(const ValueKey('aiAnalyzeInOneTap')), findsOneWidget);
      await h.tapKey(tester, 'aiAnalyzeClose');
      await h.openMore(tester);
      await tester.tap(find.text(l10n.drawingCutAiFound(1)));
      await h.settle(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'without consent the parent gate comes first; closing it '
        'sends nothing', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await h.fill(tester);
      final analyzer = FakeAnalyzer([analysis(const [])]);
      await h.pump(tester, const Size(390, 844), const ImagesTab(),
          extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      await h.tapKey(tester, 'drawingAnalyze');
      await h.tapKey(tester, 'aiAnalyzeConfirm');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      await h.tapKey(tester, 'parentGateCancel');
      expect(analyzer.sent, isEmpty);
      expect(find.byKey(const ValueKey('aiAnalyzeProgress')), findsNothing);
    });

    testWidgets('a failure shows its message, "try again" and the AI settings',
        (tester) async {
      await h.fill(tester);
      final analyzer = FakeAnalyzer([
        const AnalysisModelUnsupported(),
        analysis([at(10, 120, 'Girl')]),
      ]);
      await h.pump(tester, const Size(1366, 1024), const ImagesTab(),
          extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
      final l10n = lookupAppLocalizations(const Locale('en'));
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      await h.tapKey(tester, 'drawingAnalyze');
      await h.tapKey(tester, 'aiAnalyzeConfirm');
      expect(find.text(l10n.aiScanErrorModel), findsOneWidget);
      expect(find.byKey(const ValueKey('aiScanSettings-0')), findsOneWidget);
      await h.tapKey(tester, 'aiScanSettings-0');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      await h.tapKey(tester, 'parentGateCancel');
      await h.tapKey(tester, 'aiScanRetry-0');
      expect(analyzer.sent, hasLength(2));
      expect(find.text('1 figure named'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the figure sheet', () {
    for (final locale in ['en', 'de']) {
      testWidgets(
          'says the AI named a figure until the family renames it ($locale)',
          (tester) async {
        await h.fill(tester);
        final ball = h.figures['Ball']!;
        // The sheet's Ball (x 10, height 30) in a 300 × 200 drawing.
        await tester.runAsync(() => h.library.applyAnalysis(
            h.sheet.id,
            analysis([
              FigureFinding(
                  box: NormRect(10 / 300, 10 / 200, 50 / 300, 40 / 200),
                  name: 'Red ball'),
            ])));
        await h.pump(tester, const Size(390, 844), const FiguresTab(),
            locale: locale);
        final l10n = lookupAppLocalizations(Locale(locale));
        await h.tapKey(tester, 'figure-${ball.id.value}');
        expect(find.text(l10n.figureNamedByAi), findsOneWidget);
        await tester.enterText(
            find.byKey(const ValueKey('figureName')), 'Kugel');
        await tester.pump();
        expect(find.text(l10n.figureNamedByAi), findsNothing);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await h.settle(tester);
        await h.closeSheet(tester);
        final renamed =
            (await tester.runAsync(() => h.library.figure(ball.id)))!;
        expect(renamed.name, 'Kugel');
        expect(renamed.namedByAi, isFalse);
        // Analysing again keeps the family's name. (Started in the test's zone and pumped: the
        // sheet's last write may still hold the database there.)
        var again = false;
        unawaited(h.library
            .applyAnalysis(
                h.sheet.id,
                analysis([
                  FigureFinding(
                      box: NormRect(10 / 300, 10 / 200, 50 / 300, 40 / 200),
                      name: 'Ball'),
                ]))
            .then((_) => again = true));
        for (var i = 0; i < 100 && !again; i++) {
          await h.settle(tester);
        }
        expect(again, isTrue);
        expect((await tester.runAsync(() => h.library.figure(ball.id)))!.name,
            'Kugel');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
