// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fixtures/drawings/synthetic.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';

/// "Ask the AI again" on a real device with a fake AI (no key, no request leaves the device;
/// plan ask-the-ai-again): the AI scan found a fox in a drawing and called it "Foxy"; the
/// family renamed it "Rusty". In its sheet the family asks the AI again: the AI now sees a
/// dragon, the description changes, the family's name stays; the undo goes back to the value
/// before any AI answer. Screenshot
/// `ask-the-ai-again-<locale>`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Waits (bounded by real time) for database and file work to finish.
  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(find.byType(CircularProgressIndicator, skipOffstage: false))
          ? 0
          : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  for (final locale in ['en', 'de']) {
    testWidgets('ask again: the description changes, the name stays ($locale)',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [Locale(locale)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(Locale(locale));
      final de = locale == 'de';
      // The parent's consent, as given before.
      SharedPreferences.setMockInitialValues({
        // The family's own OpenRouter account is the chosen way (the store build's default
        // would be Kritzel AI without an own key; plan kritzel-ai-provider).
        'ai_access.provider': 'openrouter-own',
        'ai_access.consent.version': 1,
        'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
        'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
      });
      final root = await Directory.systemTemp.createTemp('ask_the_ai_again');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);

      // One drawing (a synthetic sheet, 1000 × 714) with the demo fox as a sprite (dart:ui
      // work, so in runAsync); the AI scan found it and named it.
      final fox = (await tester.runAsync(() async {
        final sheets = await separateSheets(width: 1000, height: 714);
        final png = await renderPng(paintFox, const ui.Size(200, 200));
        final drawing = await library.addDrawing(sheets[0].jpeg);
        final [fox] = await library.saveFigures(drawing.id, [
          FigureDraft(
            spritePng: png,
            maskPng: png,
            box: PixelBox(x: 100, y: 100, width: 200, height: 200),
            defaultRole: DefaultRole.actor,
          ),
        ]);
        await library.applyAnalysis(
            drawing.id,
            DrawingAnalysis(
              formatVersion: 2,
              model: 'fake/model',
              language: locale,
              drawing: DrawingFindings(),
              figures: [
                FigureFinding(
                  box: NormRect(0.1, 0.14, 0.3, 0.42),
                  name: 'Foxy',
                  role: DefaultRole.actor,
                  what: de ? 'Fuchs' : 'fox',
                ),
              ],
            ),
            analysedAt: DateTime.utc(2026, 12, 21, 8));
        // The family renames it.
        await library.updateFigure(fox.id, name: 'Rusty');
        return fox;
      }))!;
      final analyzer = _AssessAnalyzer(locale);

      await binding.convertFlutterSurfaceToImage();
      await pumpKritzelApp(tester, overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        drawingAnalyzerProvider.overrideWithValue(analyzer),
      ]);
      await tester.pumpAndSettle();
      await tapKey(tester, 'library');
      await tapKey(tester, 'libraryTab-figures');
      await tapKey(tester, 'figure-${fox.id.value}');
      expect(find.text(de ? 'Fuchs' : 'fox'), findsWidgets);

      await tapKey(tester, 'figureAskAgain');
      expect(find.byKey(const ValueKey('askAgainQuestion')), findsOneWidget);
      await tapKey(tester, 'askAgainConfirm');
      // The family's name goes along; the scan's "what" not (the model would only repeat it).
      expect(analyzer.sent, [('Rusty', null)]);
      expect(find.byKey(const ValueKey('askAgainError-0')), findsNothing);
      await tapKey(tester, 'askAgainClose');

      final dragon = de ? 'Drache' : 'dragon';
      expect(find.text(dragon), findsWidgets);
      expect((await library.figure(fox.id))!.name, 'Rusty',
          reason: 'the family\'s name stays');
      expect((await library.figureMetadata(fox.id))!.description!.what, dragon);
      final whatRow = find.byKey(const ValueKey('field-what'));
      await tester.ensureVisible(whatRow);
      await tester.pumpAndSettle();
      await binding.takeScreenshot('ask-the-ai-again-$locale');

      // The undo goes back to the value before any AI answer (ADR-0017: the scan's word was
      // the AI's too), here none.
      await tapKey(tester, 'fieldUndo-what');
      expect((await library.figureMetadata(fox.id))!.description!.what, isNull);
      expect(find.text(dragon), findsNothing);
      expect(find.text(l10n.askAgainButton), findsOneWidget);
    });
  }
}

/// Answers every assessment with a dragon (no request leaves the device); records the name and
/// "what" sent.
class _AssessAnalyzer implements DrawingAnalyzer {
  _AssessAnalyzer(this.language);

  final String language;
  final sent = <(String?, String?)>[];

  @override
  Future<FigureAssessment> assessFigure(FigureInput input) async {
    sent.add((input.name, input.what));
    final de = language == 'de';
    return FigureAssessment(
      formatVersion: 1,
      model: 'fake/model',
      language: language,
      finding: FigureFinding(
        name: input.name ?? 'Glut',
        role: DefaultRole.actor,
        what: de ? 'Drache' : 'dragon',
        summary: de ? 'Ein kleiner Drache.' : 'A little dragon.',
      ),
    );
  }

  @override
  Future<AnalysisCost?> estimateFigure(FigureInput input) async =>
      const AnalysisCost(minUsd: 0.001, maxUsd: 0.003);

  @override
  Future<FigureParts> findParts(PartsInput input) =>
      throw UnimplementedError('no parts in this test');

  @override
  Future<AnalysisCost?> estimateParts(PartsInput input) async => null;

  @override
  Future<DrawingAnalysis> analyze(AnalysisInput input) =>
      throw UnimplementedError('no scan in this test');

  @override
  Future<AnalysisCost?> estimate(AnalysisInput input) async => null;

  @override
  Future<List<FigureParts?>> findDrawingParts(DrawingPartsInput input) =>
      throw UnimplementedError('no per-drawing parts in this test');

  @override
  Future<AnalysisCost?> estimatePartsBound(
          {required PartsAsking asking,
          required String language,
          int figures = 1}) async =>
      null;
}
