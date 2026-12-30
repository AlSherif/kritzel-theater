// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider;
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show FigureField;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';
import 'support/item_pages.dart';
import 'support/own_ai_account.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/start_app.dart';

/// The AI scan on a real device with the real OpenCV and a fake AI (no key, no request leaves
/// the device): the fake "sees" what the segmenter finds and names each figure. (a) Two demo
/// drawings are scanned and analysed at the end of the scan; the review shows the AI's names
/// and roles; after saving, the library shows the names and the analysed mark. (b) A drawing
/// saved without the AI is analysed from its menu: the AI's names fill the unnamed figures, the
/// family's name stays; analysing again asks first, and cancel sends nothing. In (a) the
/// review then goes on to "Check the AI's results" (plan ai-results-review): the family undoes
/// the AI's name (redoes and undoes it again, plan ai-review-fixes) and role or view of the
/// first figure, swipes on, renames the next, goes back a page with the app bar's back and
/// pages to the end, putting the second picture's first figure back into the background on the
/// way; the library keeps it. (c) The cut
/// assist (plan ai-cut-assist): the AI sees one figure as two, the review splits it on the
/// device and marks both "found by the AI"; after one of them is deleted, the image's menu
/// offers to cut out the figure the AI found, in a "Cut more" round with only that. (c) runs
/// the cut assist without the cut-out model (`noFigureModel`): the split it tests is the
/// fallback's (plan cut-out-fix, Decision 13; with the model every finding is cut by its box,
/// `cut_out_model_test.dart`); (a) and (b) run with the model the build carries. Screenshots
/// `ai-scan-notice-<locale>`, `ai-scan-progress-<locale>`, `ai-scan-review-<locale>`,
/// `ai-results-<locale>`, `ai-cut-assist-review-en` and `ai-cut-assist-more-en`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<void> takeScreenshot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  /// Waits for the background work (OpenCV in an isolate, database, files) to finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 600; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      if (i >= 3 &&
          find
              .byType(CircularProgressIndicator, skipOffstage: false)
              .evaluate()
              .isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    // A page's rarer actions are under "more"; a tile of the library is below the pages.
    await reach(tester, key);
    final finder = find.byKey(ValueKey(key));
    await bringIntoReach(tester, finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// The widget with [key] on the shown page (the pager keeps the others alive off screen).
  Finder visible(String key) => find.byKey(ValueKey(key)).hitTestable();

  Future<void> tapVisible(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)).first);
    await tester.pumpAndSettle();
    await tester.tap(visible(key));
    await settle(tester);
  }

  ReviewController controllerOf(WidgetTester tester) => tester
      .state<FigureReviewScreenState>(find.byType(FigureReviewScreen))
      .controller;

  /// The two demo drawings as photos (rendered once).
  Future<List<Uint8List>> photos(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final sheets = await separateSheets(width: 1000, height: 714);
        return [
          for (final sheet in sheets.take(2))
            (await syntheticPhoto(sheet: sheet.png)).jpeg,
        ];
      }))!;

  Future<(DriftDrawingLibrary, _SeeingAnalyzer)> startApp(
      WidgetTester tester, Locale locale, List<Uint8List> photos,
      {bool seesFirstAsTwo = false,
      FigureModel? model,
      bool connected = true}) async {
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    // The parent's consent, as given before.
    SharedPreferences.setMockInitialValues(ownAiAccountPrefs());
    final root = await Directory.systemTemp.createTemp('ai_scan_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final analyzer =
        _SeeingAnalyzer(locale.languageCode, seesFirstAsTwo: seesFirstAsTwo);
    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      photoSourceProvider
          .overrideWithValue(_Source([for (final p in photos) _Photo(p)])),
      drawingAnalyzerProvider.overrideWithValue(analyzer),
      if (model != null) figureModelProvider.overrideWithValue(model),
      // An AI account is connected (the key itself is never read here).
      aiAccountConnectedProvider.overrideWith((ref) async => connected),
    ]);
    await tester.pumpAndSettle();
    return (library, analyzer);
  }

  Future<void> scanAll(WidgetTester tester, int count) async {
    await tapKey(tester, 'scanDrawing');
    await tapKey(tester, 'scanPickPhotos');
    for (var i = 0; i < count; i++) {
      await tapKey(tester, 'scanSave');
    }
  }

  Future<void> openImages(WidgetTester tester) async {
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-images');
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'scan two drawings, let the AI analyse them, review its names, save '
        '(${locale.languageCode})', (tester) async {
      final l10n = lookupAppLocalizations(locale);
      final (library, analyzer) =
          await startApp(tester, locale, await photos(tester));
      await scanAll(tester, 2);
      expect(find.text(l10n.scanSaved(2)), findsOneWidget);
      // One "Find figures" with the AI (plan one-tap-story).
      expect(find.text(l10n.scanReviewFigures), findsOneWidget);
      expect(find.text(l10n.findFiguresWithAi), findsOneWidget);
      expect(find.textContaining(l10n.aiSendNoticePictures(2)), findsOneWidget);
      await takeScreenshot(tester, 'ai-scan-notice-${locale.languageCode}');

      // The AI first, then the review shows its names (and roles) on the figures it found.
      await tapKey(tester, 'scanReviewFigures');
      for (var i = 0;
          i < 100 &&
              (analyzer.sent < 2 ||
                  find.byType(FigureReviewScreen).evaluate().isEmpty);
          i++) {
        await settle(tester);
      }
      await settle(tester);
      expect(analyzer.sent, 2);
      expect(find.byType(FigureReviewScreen), findsOneWidget);
      final figures = controllerOf(tester).session!.figures;
      expect(figures, isNotEmpty);
      expect([for (final f in figures) f.name.isNotEmpty], everyElement(true),
          reason: 'every figure the segmenter found was named');
      expect(figures.any((f) => f.ai != null), isTrue);
      await takeScreenshot(tester, 'ai-scan-review-${locale.languageCode}');

      // Saving keeps the names; the next drawing follows, then the AI's results open.
      while (find.byType(FigureReviewScreen).evaluate().isNotEmpty) {
        await tapKey(tester, 'reviewSave');
      }
      final drawings = await library.drawings();
      expect(drawings, hasLength(2));
      expect(drawings.every((d) => d.analysedAt != null), isTrue);
      final saved = await library.figures();
      expect(saved, isNotEmpty);
      expect(saved.every((f) => f.namedByAi), isTrue,
          reason: 'named by the AI, not by the family');

      // Check the AI's results (plan ai-results-review): the first picture, then its figures.
      expect(find.text(l10n.aiResultsTitle), findsOneWidget);
      expect(find.text(l10n.aiScanPicture(1)), findsOneWidget);
      // What the AI said that the app doesn't use yet (ADR-0026, rule 4).
      expect(visible('aiResultsUnknowns'), findsOneWidget);
      expect(find.text(l10n.aiResultsUnknowns(1)), findsWidgets);
      expect(visible('fieldUndo-title'), findsOneWidget);
      final first = (await library.figures(drawing: drawings.last.id))
        ..sort((a, b) => a.box.x.compareTo(b.box.x));
      final firstRecord = (await library.analysis(drawings.last.id))!;
      await tapVisible(tester, 'aiResultsNext');
      expect(find.text(l10n.aiResultsFigure(1, first.length)), findsOneWidget);
      // Undo the AI's name: the figure has none again, as the family's choice; and the role or
      // view the AI changed goes back as well.
      await tapVisible(tester, 'fieldUndo-name');
      // Redo puts the AI's name back, then undo takes it away again (plan ai-review-fixes).
      expect(visible('fieldUndo-name'), findsNothing);
      await tapVisible(tester, 'fieldRedo-name');
      expect((await library.figure(first.first.id))!.name,
          firstRecord.applied.of(first.first.id)!.aiName);
      expect(visible('fieldRedo-name'), findsNothing);
      await tapVisible(tester, 'fieldUndo-name');
      expect(visible('fieldRedo-name'), findsOneWidget);
      for (final field in ['role', 'orientation']) {
        if (visible('fieldUndo-$field').evaluate().isNotEmpty) {
          await tapVisible(tester, 'fieldUndo-$field');
        }
      }
      await takeScreenshot(tester, 'ai-results-${locale.languageCode}');
      // Swipe on and rename the next figure.
      if (first.length > 1) {
        // From the heading (a text field would take the drag), scrolled back into view.
        await tester.ensureVisible(
            find.byKey(const ValueKey('aiResultsHeading')).first);
        await tester.pumpAndSettle();
        // Three quarters of the width: past the page's snap point even when a slow emulator
        // loses the fling's speed (half the width failed once on CI's tablet).
        await tester.flingFrom(
            tester.getCenter(visible('aiResultsHeading')),
            Offset(
                -tester.view.physicalSize.width /
                    tester.view.devicePixelRatio *
                    0.75,
                0),
            1000);
        await settle(tester);
        expect(
            find.text(l10n.aiResultsFigure(2, first.length)), findsOneWidget);
        // Typed so the device's own keyboard can't put the AI's name back before it is saved
        // (nightly iOS phone runs: saved as 'Figure 2').
        await typeInto(tester, visible('figureName'), 'Lotta',
            submit: TextInputAction.done);
        await settle(tester);
        // The app bar's back goes to the previous page (plan ai-review-fixes), not out.
        await tester.tap(find.byType(BackButton));
        await settle(tester);
        expect(
            find.text(l10n.aiResultsFigure(1, first.length)), findsOneWidget);
        await tapVisible(tester, 'aiResultsNext');
      }
      // Through every page to the end, then done; the second picture's first figure goes
      // back into the background on the way (plain confirmation, no parent gate).
      final second = (await library.figures(drawing: drawings.first.id))
        ..sort((a, b) => a.box.x.compareTo(b.box.x));
      expect(second, isNotEmpty);
      var putBack = false;
      while (tester
              .widget<FilledButton>(find.byKey(const ValueKey('aiResultsNext')))
              .onPressed !=
          null) {
        final atSecondPicture = find
            .text(l10n.aiScanPicture(2))
            .hitTestable()
            .evaluate()
            .isNotEmpty;
        await tapVisible(tester, 'aiResultsNext');
        if (atSecondPicture) {
          expect(find.text(l10n.aiResultsFigure(1, second.length)),
              findsOneWidget);
          await tapVisible(tester, 'aiResultsToBackground');
          expect(
              find.byKey(const ValueKey('notAFigureDialog')), findsOneWidget);
          expect(find.byKey(const ValueKey('parentGate')), findsNothing);
          await tapKey(tester, 'notAFigureYes');
          expect(await library.figure(second.first.id), isNull);
          expect(await library.figures(drawing: drawings.first.id),
              hasLength(second.length - 1));
          putBack = true;
        }
      }
      expect(putBack, isTrue, reason: 'a figure went back into the background');
      await tapKey(tester, 'aiResultsDone');
      expect(find.byKey(const ValueKey('aiResultsPages')), findsNothing);
      // The scan ends on what it made (plan item-pages-and-links).
      expect(find.byKey(const ValueKey('scanWhatNext')), findsOneWidget);
      await takeScreenshot(tester, 'scan-what-next-${locale.languageCode}');
      final checked = {
        for (final f in await library.figures(drawing: drawings.last.id))
          f.id: f
      };
      final undone = checked[first.first.id]!;
      final applied = firstRecord.applied.of(undone.id)!;
      expect(undone.name, isNull);
      expect(undone.familyEdited, contains(FigureField.name));
      for (final field in [FigureField.defaultRole, FigureField.orientation]) {
        if (applied.fields[field] case final change?) {
          expect(
              field == FigureField.defaultRole
                  ? undone.defaultRole
                  : undone.orientation,
              change.before,
              reason: '$field back to the value before the AI');
        }
      }
      if (first.length > 1) {
        expect(checked[first[1].id]!.name, 'Lotta');
        expect(checked[first[1].id]!.namedByAi, isFalse);
      }

      await openImages(tester);
      for (final drawing in drawings) {
        expect(find.byKey(ValueKey('analysedMark-${drawing.id.value}')),
            findsOneWidget);
      }
    });
  }

  testWidgets(
      'an image saved without the AI: analysed from its menu, the family\'s '
      'name stays; analysing again asks first (en)', (tester) async {
    const locale = Locale('en');
    final l10n = lookupAppLocalizations(locale);
    final (library, analyzer) = await startApp(
        tester, locale, (await photos(tester)).take(1).toList(),
        connected: false);
    await scanAll(tester, 1);
    // Without the AI: straight into the review and saved as found.
    await tapKey(tester, 'scanReviewFigures');
    await tapKey(tester, 'reviewSave');
    expect(analyzer.sent, 0);
    final drawing = (await library.drawings()).single;
    final unnamed = await library.figures(drawing: drawing.id);
    expect(unnamed.length, greaterThanOrEqualTo(2));
    expect(unnamed.every((f) => f.name == null), isTrue);
    // The family names one figure themselves (as in its sheet).
    final family = unnamed.first;
    await library.updateFigure(family.id, name: 'Lotta');

    await openImages(tester);
    await tapKey(tester, 'openDrawing-${drawing.id.value}');
    await tapKey(tester, 'drawingAnalyze');
    expect(find.byKey(const ValueKey('aiAnalyzeQuestion')), findsOneWidget);
    await tapKey(tester, 'aiAnalyzeConfirm');
    for (var i = 0; i < 100 && analyzer.sent < 1; i++) {
      await settle(tester);
    }
    await settle(tester);
    expect(analyzer.sent, 1);
    expect(find.textContaining(l10n.aiScanNamed(unnamed.length - 1)),
        findsOneWidget);
    // Right after the analysis: check the results, the same pager.
    await tapKey(tester, 'aiAnalyzeCheck');
    expect(find.text(l10n.aiResultsTitle), findsOneWidget);
    await tapKey(tester, 'aiResultsDone');
    // Back on the picture's page, where the analysis was started; the tab is below it.
    expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
    await backToLibrary(tester);

    final named = await library.figures(drawing: drawing.id);
    expect(named.singleWhere((f) => f.id == family.id).name, 'Lotta');
    expect(named.where((f) => f.id != family.id).every((f) => f.namedByAi),
        isTrue);
    expect(find.byKey(ValueKey('analysedMark-${drawing.id.value}')),
        findsOneWidget);

    // Analysing again asks first; cancel sends nothing.
    await tapKey(tester, 'openDrawing-${drawing.id.value}');
    await tapKey(tester, 'drawingAnalyze');
    expect(find.byKey(const ValueKey('aiAnalyzedOn')), findsOneWidget);
    await tapKey(tester, 'aiAnalyzeCancel');
    expect(analyzer.sent, 1);
  });

  testWidgets(
      'the cut assist: a figure the AI sees as two is split and marked; a '
      'deleted one is offered again from the image menu, one put back into '
      'the background never (en)', (tester) async {
    const locale = Locale('en');
    final l10n = lookupAppLocalizations(locale);
    final (library, analyzer) = await startApp(
        tester, locale, (await photos(tester)).take(1).toList(),
        seesFirstAsTwo: true, model: noFigureModel);
    await scanAll(tester, 1);
    // A new photo: the AI first, then the review splits the first figure at the AI's two
    // findings, on the device.
    await tapKey(tester, 'scanReviewFigures');
    for (var i = 0;
        i < 100 &&
            (analyzer.sent < 1 ||
                find.byType(FigureReviewScreen).evaluate().isEmpty);
        i++) {
      await settle(tester);
    }
    await settle(tester);
    expect(analyzer.sent, 1);
    final figures = controllerOf(tester).session!.figures;
    final found = [
      for (final f in figures)
        if (f.foundByAi) f
    ];
    expect(found, isNotEmpty);
    expect(
        {for (final f in found) f.name}, everyElement(isIn(['Left', 'Right'])));
    for (final f in found) {
      expect(find.byKey(ValueKey('aiBadge-${f.key}')), findsOneWidget);
    }
    expect(
        find.byTooltip(l10n.reviewFoundByAiBadge), findsNWidgets(found.length));
    await takeScreenshot(tester, 'ai-cut-assist-review-en');
    await tapKey(tester, 'reviewSave');
    // An analysed photo: the review goes on to the AI's results, where the cut assist's
    // figures keep their mark (stored with the figure, plan scan-follow-ups).
    final badge = find
        .descendant(
            of: find.byKey(const ValueKey('figureFoundByAi')),
            matching: find.text(l10n.reviewFoundByAiBadge))
        .hitTestable();
    var pagesWithBadge = 0;
    for (var i = 0; i < 30; i++) {
      if (badge.evaluate().isNotEmpty) pagesWithBadge++;
      final next = find.byKey(const ValueKey('aiResultsNext'));
      if (next.evaluate().isEmpty ||
          tester.widget<FilledButton>(next).onPressed == null) {
        break;
      }
      await tapKey(tester, 'aiResultsNext');
    }
    expect(pagesWithBadge, found.length);
    await tapKey(tester, 'aiResultsDone');
    final drawing = (await library.drawings()).single;
    final saved = await library.figures(drawing: drawing.id);
    final halves = [
      for (final f in saved)
        if (f.name == 'Left' || f.name == 'Right') f
    ];
    expect(halves, isNotEmpty);
    expect(halves.every((f) => f.foundByAi), isTrue);
    expect(saved.where((f) => f.foundByAi), hasLength(found.length));

    // An existing image: one of the AI's figures is deleted, so its finding is open again and
    // the menu offers to cut it out.
    await library.deleteFigure(halves.first.id);
    expect((await library.analysis(drawing.id))!.findingsToCut(), isNotEmpty);
    await openImages(tester);
    await tapKey(tester, 'openDrawing-${drawing.id.value}');
    await openMoreFor(tester, 'drawingCutAiFound');
    expect(find.byKey(const ValueKey('drawingCutAiFound')), findsOneWidget);
    await tapKey(tester, 'drawingCutAiFound');
    final controller = controllerOf(tester);
    expect(controller.aiFoundOnly, isTrue);
    expect(controller.mode, ReviewMode.more);
    final proposals = controller.session!.figures;
    expect(proposals, isNotEmpty);
    expect(proposals.every((f) => f.ai != null), isTrue,
        reason: 'only the figures the AI found');
    await takeScreenshot(tester, 'ai-cut-assist-more-en');
    await tapKey(tester, 'reviewSave');
    expect(find.byType(FigureReviewScreen), findsNothing);
    expect((await library.figures(drawing: drawing.id)).map((f) => f.name),
        contains(halves.first.name));

    // "Not a figure: back to the background" on one of the AI's figures in its results: its
    // finding is rejected, so the cut assist never offers it again (plan exploration-fixes).
    final matched = (await library.analysis(drawing.id))!;
    final before = matched.findingsToCut();
    final putBack = matched.applied.figures.first.figure;
    await tapKey(tester, 'openDrawing-${drawing.id.value}');
    await tapKey(tester, 'drawingAiResults');
    final page = find
        .byKey(ValueKey('aiResultsPage-figure-${putBack.value}'))
        .hitTestable();
    for (var i = 0; i < 30 && page.evaluate().isEmpty; i++) {
      await tapKey(tester, 'aiResultsNext');
    }
    final toBackground = find.descendant(
        of: find.byKey(ValueKey('aiResultsPage-figure-${putBack.value}')),
        matching: find.byKey(const ValueKey('aiResultsToBackground')));
    await tester.ensureVisible(toBackground);
    await tester.pumpAndSettle();
    await tester.tap(toBackground);
    await tester.pumpAndSettle();
    await tapKey(tester, 'notAFigureYes');
    await tapKey(tester, 'aiResultsDone');
    final record = (await library.analysis(drawing.id))!;
    expect(await library.figure(putBack), isNull);
    expect(record.rejectedFindings, hasLength(1));
    expect(record.findingsToCut(), before,
        reason: 'the rejected finding is not offered');
    await tapKey(tester, 'openDrawing-${drawing.id.value}');
    await openMoreFor(tester, 'drawingCutAiFound');
    expect(find.byKey(const ValueKey('drawingCutAiFound')),
        before.isEmpty ? findsNothing : findsOneWidget);
  });
}

/// A fake AI that "sees" what the on-device segmenter finds in the picture it gets and names
/// each figure ("Figure 1", …; the first an actor that faces left). With [seesFirstAsTwo] it
/// sees the first figure as two, its box's left and right halves ("Left", "Right"). Nothing
/// leaves the device.
class _SeeingAnalyzer implements DrawingAnalyzer {
  _SeeingAnalyzer(this.language, {this.seesFirstAsTwo = false});

  final String language;
  final bool seesFirstAsTwo;
  int sent = 0;

  @override
  Future<DrawingAnalysis> analyze(AnalysisInput input) async {
    sent++;
    final candidates = await const OpenCvSegmenter().segment(input.jpeg);
    final word = language == 'de' ? 'Figur' : 'Figure';
    return DrawingAnalysis(
      formatVersion: 2,
      model: 'test/seeing',
      language: input.language,
      // One field the app doesn't use yet: the AI results say so (plan one-tap-story).
      drawing: DrawingFindings(
          title: language == 'de' ? 'Tiere' : 'Animals',
          extras: const {'lighting': 'evening'}),
      figures: [
        if (seesFirstAsTwo && candidates.isNotEmpty)
          for (final (half, name) in const [(0, 'Left'), (1, 'Right')])
            FigureFinding(
              box: NormRect(
                  (candidates.first.box.x +
                          half * candidates.first.box.width / 2) /
                      input.width,
                  candidates.first.box.y / input.height,
                  (candidates.first.box.x +
                          (half + 1) * candidates.first.box.width / 2) /
                      input.width,
                  (candidates.first.box.y + candidates.first.box.height) /
                      input.height),
              name: name,
              role: DefaultRole.actor,
            ),
        for (final (i, c) in candidates.indexed.skip(seesFirstAsTwo ? 1 : 0))
          FigureFinding(
            box: NormRect(
                c.box.x / input.width,
                c.box.y / input.height,
                (c.box.x + c.box.width) / input.width,
                (c.box.y + c.box.height) / input.height),
            name: '$word ${i + 1}',
            role: i == 0 ? DefaultRole.actor : null,
            orientation: i == 0 ? FigureOrientation.sideLeft : null,
          ),
      ],
    );
  }

  @override
  Future<AnalysisCost?> estimate(AnalysisInput input) async =>
      const AnalysisCost(minUsd: 0.001, maxUsd: 0.003);

  @override
  Future<FigureParts> findParts(PartsInput input) => throw UnimplementedError();

  @override
  Future<AnalysisCost?> estimateParts(PartsInput input) =>
      throw UnimplementedError();

  @override
  Future<List<FigureParts?>> findDrawingParts(DrawingPartsInput input) =>
      throw UnimplementedError('no per-drawing parts in this test');

  @override
  Future<AnalysisCost?> estimatePartsBound(
          {required PartsAsking asking,
          required String language,
          int figures = 1}) async =>
      null;

  @override
  Future<FigureAssessment> assessFigure(FigureInput input) =>
      throw UnimplementedError('no assessment in this test');

  @override
  Future<AnalysisCost?> estimateFigure(FigureInput input) async => null;
}

class _Photo implements PickedPhoto {
  _Photo(this.bytes);

  final Uint8List bytes;

  @override
  Future<Uint8List> readBytes() async => bytes;

  @override
  Future<void> discard() async {}
}

class _Source implements PhotoSource {
  _Source(this.photos);

  final List<_Photo> photos;

  @override
  Future<PickedPhoto?> takePhoto() async => photos.first;

  @override
  Future<List<PickedPhoto>> pickPhotos(
          {int limit = maxPhotosPerSession}) async =>
      photos;
}
