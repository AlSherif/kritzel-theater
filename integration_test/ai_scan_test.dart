// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/presentation/drawings_providers.dart';
import 'package:kritzel_theater/features/drawings/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/presentation/review_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';

/// The AI scan on a real device with the real OpenCV and a fake AI (no key, no request leaves
/// the device): the fake "sees" what the segmenter finds and names each figure. (a) Two demo
/// drawings are scanned and analysed at the end of the scan; the review shows the AI's names
/// and roles; after saving, the library shows the names and the analysed mark. (b) A drawing
/// saved without the AI is analysed from its menu: the AI's names fill the unnamed figures, the
/// family's name stays; analysing again asks first, and cancel sends nothing. Screenshots
/// `ai-scan-notice-<locale>`, `ai-scan-progress-<locale>` and `ai-scan-review-<locale>`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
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
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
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
      WidgetTester tester, Locale locale, List<Uint8List> photos) async {
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    // The parent's consent, as given before.
    SharedPreferences.setMockInitialValues({
      'ai_access.consent.version': 1,
      'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
      'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
    });
    final root = await Directory.systemTemp.createTemp('ai_scan_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final analyzer = _SeeingAnalyzer(locale.languageCode);
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        photoSourceProvider
            .overrideWithValue(_Source([for (final p in photos) _Photo(p)])),
        drawingAnalyzerProvider.overrideWithValue(analyzer),
      ],
      child: const KritzelTheaterApp(),
    ));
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
      expect(find.text(l10n.scanAnalyze), findsOneWidget);
      expect(find.textContaining(l10n.aiSendNoticePictures(2)), findsOneWidget);
      await takeScreenshot(tester, 'ai-scan-notice-${locale.languageCode}');

      await tapKey(tester, 'scanAnalyze');
      for (var i = 0; i < 100 && analyzer.sent < 2; i++) {
        await settle(tester);
      }
      await settle(tester);
      expect(analyzer.sent, 2);
      expect(find.byKey(const ValueKey('aiScanProgress')), findsOneWidget);
      expect(find.byKey(const ValueKey('scanAnalyze')), findsNothing);
      await takeScreenshot(tester, 'ai-scan-progress-${locale.languageCode}');

      // The review shows the AI's names (and roles) on the figures it found.
      await tapKey(tester, 'scanReviewFigures');
      expect(find.byType(FigureReviewScreen), findsOneWidget);
      final figures = controllerOf(tester).session!.figures;
      expect(figures, isNotEmpty);
      expect([for (final f in figures) f.name.isNotEmpty], everyElement(true),
          reason: 'every figure the segmenter found was named');
      expect(figures.any((f) => f.ai != null), isTrue);
      await takeScreenshot(tester, 'ai-scan-review-${locale.languageCode}');

      // Saving keeps the names; the next drawing follows, then the review closes.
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
    final (library, analyzer) =
        await startApp(tester, locale, (await photos(tester)).take(1).toList());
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
    await tapKey(tester, 'aiAnalyzeClose');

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
}

/// A fake AI that "sees" what the on-device segmenter finds in the picture it gets and names
/// each figure ("Figure 1", …; the first an actor that faces left). Nothing leaves the device.
class _SeeingAnalyzer implements DrawingAnalyzer {
  _SeeingAnalyzer(this.language);

  final String language;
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
      drawing: DrawingFindings(title: language == 'de' ? 'Tiere' : 'Animals'),
      figures: [
        for (final (i, c) in candidates.indexed)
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
