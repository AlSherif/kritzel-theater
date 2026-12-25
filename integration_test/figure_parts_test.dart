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
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/presentation/find_parts_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fixtures/drawings/synthetic.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';

/// "Find parts" on a real device with a fake AI (no key, no request leaves the device; plan
/// figure-parts): a drawing with a fox and an owl (actors, 200 px) and a tree is in the
/// library. The image's menu opens "Find parts of figures" with both actors chosen; the family
/// finds their parts, the list marks both; in the fox's sheet the parts show on the sprite;
/// the undo empties them again. Screenshots `figure-parts-chooser-<locale>` and
/// `figure-parts-<locale>`.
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
    testWidgets('find the parts of two figures, see them, undo ($locale)',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [Locale(locale)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(Locale(locale));
      // The parent's consent, as given before.
      SharedPreferences.setMockInitialValues({
        // The family's own OpenRouter account is the chosen way (the store build's default
        // would be Kritzel AI without an own key; plan kritzel-ai-provider).
        'ai_access.provider': 'openrouter-own',
        'ai_access.consent.version': 1,
        'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
        'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
      });
      final root = await Directory.systemTemp.createTemp('figure_parts');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);

      // One drawing (a synthetic sheet) with demo figures as sprites (dart:ui work, so in
      // runAsync).
      final (drawing, fox, owl) = (await tester.runAsync(() async {
        final sheets = await separateSheets(width: 1000, height: 714);
        Future<FigureDraft> draft(
            DemoPainter paint, DefaultRole role, String name, int x) async {
          final png = await renderPng(paint, const ui.Size(200, 200));
          return FigureDraft(
            spritePng: png,
            maskPng: png,
            box: PixelBox(x: x, y: 100, width: 200, height: 200),
            defaultRole: role,
            name: name,
          );
        }

        final drawing = await library.addDrawing(sheets[0].jpeg);
        final [fox, owl, _] = await library.saveFigures(drawing.id, [
          await draft(paintFox, DefaultRole.actor, 'Fox', 50),
          await draft(paintOwl, DefaultRole.actor, 'Owl', 300),
          await draft(paintTree, DefaultRole.fixed, 'Tree', 600),
        ]);
        return (drawing, fox, owl);
      }))!;
      final analyzer = _PartsAnalyzer(locale);

      await binding.convertFlutterSurfaceToImage();
      await pumpKritzelApp(tester, overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        drawingAnalyzerProvider.overrideWithValue(analyzer),
      ]);
      await tester.pumpAndSettle();
      await tapKey(tester, 'library');
      await tapKey(tester, 'libraryTab-images');
      await tapKey(tester, 'openDrawing-${drawing.id.value}');
      await tapKey(tester, 'drawingFindParts');
      // Both actors are chosen at first, the tree not.
      expect(find.text(l10n.findPartsButton(2)), findsOneWidget);
      await binding.takeScreenshot('figure-parts-chooser-$locale');
      await tapKey(tester, 'findPartsStart');
      expect(find.byKey(const ValueKey('findPartsQuestion')), findsOneWidget);
      await tapKey(tester, 'findPartsConfirm');
      expect(analyzer.sent, ['Fox', 'Owl']);
      await tapKey(tester, 'findPartsClose');
      expect(
          find.byKey(ValueKey('findPartsHas-${fox.id.value}')), findsOneWidget);
      expect(
          find.byKey(ValueKey('findPartsHas-${owl.id.value}')), findsOneWidget);

      // The fox's sheet shows its parts on the sprite.
      expect(find.byKey(const ValueKey('findPartsProgress')), findsNothing);
      // Back to the library (the back button's tooltip is localized, so no pageBack).
      Navigator.of(tester.element(find.byType(FindPartsScreen))).pop();
      await settle(tester);
      await tapKey(tester, 'libraryTab-figures');
      await tapKey(tester, 'figure-${fox.id.value}');
      final partsRow = find.byKey(const ValueKey('field-parts'));
      await tester.ensureVisible(partsRow);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('partsOverlay')), findsOneWidget);
      expect(find.byKey(const ValueKey('figurePart-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('figurePart-1')), findsOneWidget);
      await binding.takeScreenshot('figure-parts-$locale');

      // Remove a part (its 48 px ×), then the snack bar's Undo puts it back (plan
      // exploration-fixes, U18 and U26).
      final remove = find.byKey(const ValueKey('figurePartRemove-1'));
      expect(tester.getSize(remove).height, greaterThanOrEqualTo(48));
      await tapKey(tester, 'figurePartRemove-1');
      expect(find.byKey(const ValueKey('figurePart-1')), findsNothing);
      expect((await library.figureMetadata(fox.id))!.description!.parts,
          hasLength(1));
      expect(find.text(l10n.partRemoved), findsOneWidget);
      await tapKey(tester, 'figurePartRemovedUndo');
      expect(find.byKey(const ValueKey('figurePart-1')), findsOneWidget);
      expect((await library.figureMetadata(fox.id))!.description!.parts,
          hasLength(2));

      // Undo: no parts again, as the family's.
      await tapKey(tester, 'fieldUndo-parts');
      expect(find.byKey(const ValueKey('figurePartsNone')), findsOneWidget);
      final description = (await library.figureMetadata(fox.id))!.description!;
      expect(description.parts, isEmpty);
      expect((await library.figureMetadata(owl.id))!.description!.parts,
          hasLength(2));
    });
  }
}

/// Answers every parts request with a head and a tail on the figure (no request leaves the
/// device); records the names sent.
class _PartsAnalyzer implements DrawingAnalyzer {
  _PartsAnalyzer(this.language);

  final String language;
  final sent = <String?>[];

  @override
  Future<FigureParts> findParts(PartsInput input) async {
    sent.add(input.name);
    final de = language == 'de';
    return FigureParts(
      formatVersion: 1,
      model: 'fake/model',
      language: language,
      parts: [
        PartFinding(
          label: de ? 'Kopf' : 'head',
          summary: de ? 'Der Kopf' : 'The head',
          box: NormRect(0.3, 0.05, 0.7, 0.4),
          attach: NormPoint(0.5, 0.4),
          link: PartLink.joint,
        ),
        PartFinding(
          label: de ? 'Schwanz' : 'tail',
          summary: de ? 'Der buschige Schwanz' : 'The bushy tail',
          box: NormRect(0.05, 0.5, 0.35, 0.9),
          attach: NormPoint(0.3, 0.6),
          link: PartLink.joint,
        ),
      ],
    );
  }

  @override
  Future<AnalysisCost?> estimateParts(PartsInput input) async =>
      const AnalysisCost(minUsd: 0.0005, maxUsd: 0.001);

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

  @override
  Future<FigureAssessment> assessFigure(FigureInput input) =>
      throw UnimplementedError('no assessment in this test');

  @override
  Future<AnalysisCost?> estimateFigure(FigureInput input) async => null;
}
