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
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/rendering/data/imaging/opencv_contact_sheet.dart';
import 'package:kritzel_theater/features/drawings/rendering/domain/contact_sheets.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart'
    show StageRole;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';
import 'support/item_pages.dart';
import 'support/own_ai_account.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/look_finders.dart';
import 'support/start_app.dart';

/// Stage set drafts from the AI scan (plan stage-set-drafts) on a real device with the real
/// OpenCV and fake AIs (no key, no request leaves the device): the scan's fake "sees" what the
/// segmenter finds, makes the first figure of each drawing an actor of size class "large" and
/// proposes a stage set title. (a) Two photos are scanned and analysed; at the end of "Check
/// the AI's results" one stage set is made from both: the chooser shows the actors taken out,
/// the editor two scenes with them at their places and the AI's title (screenshot
/// `stage-set-drafts-<locale>`). After saving, "Let the AI describe this stage set" (the
/// contact sheet laid out with the real OpenCV) fills the title the family left empty and the
/// description; the title's undo takes it back. (b) With "One stage set per photo" two stage
/// sets are saved after the choices, without the editor; the actor added to one again starts at
/// its size class.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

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
          !shows(find.byType(CircularProgressIndicator, skipOffstage: false))) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  /// Pumps until [finder] shows; fails when it hasn't after [limit] of real time.
  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration limit = const Duration(seconds: 30)}) async {
    final clock = Stopwatch()..start();
    while (!shows(finder) && clock.elapsed < limit) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    if (!shows(finder)) fail('$finder did not show within $limit');
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    // A page's rarer actions are under "more"; a tile of the library is below the pages.
    await reach(tester, key);
    // The library tabs and the pager's pages stay alive offscreen: the first match on screen.
    await waitFor(tester, find.byKey(ValueKey(key)));
    await bringIntoReach(tester, find.byKey(ValueKey(key)).first);
    await tester.pumpAndSettle();
    final onScreen = find.byKey(ValueKey(key)).hitTestable();
    await tester.tap(
        shows(onScreen) ? onScreen.first : find.byKey(ValueKey(key)).first);
    await settle(tester);
  }

  String fieldText(WidgetTester tester, String key) =>
      tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

  /// The two demo drawings as photos (rendered once).
  Future<List<Uint8List>> photos() async {
    final sheets = await separateSheets(width: 1000, height: 714);
    return [
      for (final sheet in sheets.take(2))
        (await syntheticPhoto(sheet: sheet.png)).jpeg,
    ];
  }

  Future<(DriftDrawingLibrary, DriftStageSetLibrary, _SheetAnalyzer)> startApp(
      WidgetTester tester, Locale locale) async {
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    // The parent's consent, as given before.
    SharedPreferences.setMockInitialValues(ownAiAccountPrefs());
    final root = await Directory.systemTemp.createTemp('stage_set_drafts');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final stageSets = DriftStageSetLibrary(
        StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    final describer = _SheetAnalyzer(locale.languageCode);
    final shots = await photos();
    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      photoSourceProvider
          .overrideWithValue(_Source([for (final p in shots) _Photo(p)])),
      drawingAnalyzerProvider
          .overrideWithValue(_SeeingAnalyzer(locale.languageCode)),
      stageSetAnalyzerProvider.overrideWithValue(describer),
      // An AI account is connected (the key itself is never read here).
      aiAccountConnectedProvider.overrideWith((ref) async => true),
    ]);
    await tester.pumpAndSettle();
    return (library, stageSets, describer);
  }

  /// Scans both photos, lets the AI analyse them, saves the reviews and pages through "Check
  /// the AI's results" to its end.
  Future<void> scanToTheEnd(
      WidgetTester tester, DriftDrawingLibrary library) async {
    await tapKey(tester, 'scanDrawing');
    await tapKey(tester, 'scanPickPhotos');
    await tapKey(tester, 'scanSave');
    await tapKey(tester, 'scanSave');
    // One "Find figures" with the AI (plan one-tap-story): the AI first, then the review.
    await tapKey(tester, 'scanReviewFigures');
    final clock = Stopwatch()..start();
    while (((await library.drawings()).any((d) => d.analysedAt == null) ||
            !shows(find.byType(FigureReviewScreen))) &&
        clock.elapsed < const Duration(seconds: 60)) {
      await settle(tester);
    }
    while (shows(find.byType(FigureReviewScreen))) {
      await tapKey(tester, 'reviewSave');
    }
    await waitFor(tester, find.byKey(const ValueKey('aiResultsNext')));
    while (tester
            .widget<FilledButton>(find.byKey(const ValueKey('aiResultsNext')))
            .onPressed !=
        null) {
      await tapKey(tester, 'aiResultsNext');
    }
    await waitFor(tester, find.byKey(const ValueKey('aiResultsEnd')));
  }

  /// The actors the AI found, by drawing (the first figure of each).
  Future<Map<DrawingId, Figure>> actors(DriftDrawingLibrary library) async => {
        for (final f in await library.figures())
          if (f.defaultRole == DefaultRole.actor) f.drawing: f,
      };

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'two analysed photos make one stage set; the AI describes it '
        '(${locale.languageCode})', (tester) async {
      final lang = locale.languageCode;
      final l10n = lookupAppLocalizations(locale);
      final (library, stageSets, describer) = await startApp(tester, locale);
      await scanToTheEnd(tester, library);
      final found = await actors(library);
      expect(found, hasLength(2), reason: 'an actor on each drawing');

      // One stage set (the switch is off): the chooser has the actors taken out already.
      expect(
          find.byKey(const ValueKey('aiResultsOnePerPhoto')), findsOneWidget);
      expect(saying(l10n.aiResultsMakeStageSet), findsOneWidget);
      Future<void> makeDraft() async {
        await tapKey(tester, 'aiResultsMakeStageSet');
        for (var image = 0; image < 2; image++) {
          await waitFor(tester, find.byKey(const ValueKey('fromImagePreview')));
          expect(
              find.byKey(const ValueKey('fromImageAiChose')), findsOneWidget);
          await tapKey(tester, 'fromImageNext');
        }
        await waitFor(tester, find.byType(StageSetEditorScreen));
        await settle(tester);
      }

      // Discarding the draft comes back to the AI results' last page (plan
      // exploration-fixes, U28).
      await makeDraft();
      // The system back (the app bar's tooltip is localized).
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapKey(tester, 'stageSetLeaveDiscard');
      await waitFor(tester, find.byKey(const ValueKey('aiResultsEnd')));
      expect(await stageSets.stageSets(), isEmpty);

      await makeDraft();
      expect(find.byKey(const ValueKey('stageSetScreen-1')), findsOneWidget);
      expect(fieldText(tester, 'stageSetTitle'), _stageSetTitle[lang]);
      await takeScreenshot(tester, 'stage-set-drafts-$lang');

      // The family leaves the title for the AI to give, and saves.
      await typeInto(tester, find.byKey(const ValueKey('stageSetTitle')), '');
      await tapKey(tester, 'stageSetSave');
      final clock = Stopwatch()..start();
      while (shows(find.byType(StageSetEditorScreen)) &&
          clock.elapsed < const Duration(seconds: 30)) {
        await settle(tester);
      }
      // Saved: the flow ends on the stage set's page, on top of the last page (plan
      // item-pages-and-links, U28); its "Edit" opens the saved stage set.
      await waitFor(tester, find.byKey(const ValueKey('stageSetPage')));
      final set = (await stageSets.stageSets()).single;
      await tapKey(tester, 'stageSetEdit');
      await waitFor(tester, find.byType(StageSetEditorScreen));
      expect(
          tester
              .widget<StageSetEditorScreen>(find.byType(StageSetEditorScreen))
              .stageSet!
              .id,
          set.id);
      expect(set.screens, hasLength(2));
      for (final (i, screen) in set.screens.indexed) {
        final placed = {for (final f in screen.figures) f.figure.id};
        expect(placed, contains(found.values.elementAt(i).id.value),
            reason: 'scene ${i + 1} has its actor at its place');
        // Balanced as drafted (plan figure-balancing).
        for (final f
            in screen.figures.where((f) => f.role == StageRole.actor)) {
          expect(f.scale * StageFrame.figureHeightShare,
              inInclusiveRange(0.12 - 1e-9, 0.46 + 1e-9),
              reason: 'scene ${i + 1}: ${f.figure.id}');
        }
      }

      // Let the AI describe it: from the library's Stage sets tab (back through the editor
      // and the AI results' pages; the system back, as the app bar's tooltip is localized).
      while (!shows(find.byKey(const ValueKey('library')))) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await tapKey(tester, 'library');
      await tapKey(tester, 'libraryTab-stageSets');
      await tapKey(tester, 'stageSet-${set.id.value}');
      await tapKey(tester, 'stageSetDescribe');
      expect(find.byKey(const ValueKey('stageSetDescribeQuestion')),
          findsOneWidget);
      await tapKey(tester, 'stageSetDescribeConfirm');
      await waitFor(
          tester, find.byKey(const ValueKey('stageSetDescribeSummary')));
      // One contact sheet: two scenes side by side, as wide as allowed.
      expect(describer.sheets, hasLength(1));
      final (width, height) = describer.sheets.single;
      expect(
          width,
          inInclusiveRange(
              ContactSheetLimits.longSide - 8, ContactSheetLimits.longSide));
      expect(height, lessThan(width / 2));
      await tapKey(tester, 'stageSetDescribeCheck');
      await waitFor(tester, find.byType(StageSetEditorScreen));
      expect(fieldText(tester, 'stageSetTitle'), _aiTitle[lang]);
      expect(fieldText(tester, 'stageSetSummary'), _summary[lang]);
      await tapKey(tester, 'fieldUndo-stageSetTitle');
      expect(fieldText(tester, 'stageSetTitle'), isEmpty);
      expect((await stageSets.stageSet(set.id))!.title, isNull);
      expect((await stageSets.description(set.id))!.description.summary,
          _summary[lang]);
    });
  }

  testWidgets(
      'one stage set per photo; an actor added again starts at its size (en)',
      (tester) async {
    final (library, stageSets, _) = await startApp(tester, const Locale('en'));
    await scanToTheEnd(tester, library);
    await tapKey(tester, 'aiResultsOnePerPhoto');
    await tapKey(tester, 'aiResultsMakeStageSet');
    // Each picture's choice as before (the actors taken out), then both are saved at once.
    for (var image = 0; image < 2; image++) {
      await waitFor(tester, find.byKey(const ValueKey('fromImagePreview')));
      await tapKey(tester, 'fromImageNext');
    }
    await waitFor(tester, find.byKey(const ValueKey('stageSetDraftsSaved')));
    expect(find.byType(StageSetEditorScreen), findsNothing);
    final clock = Stopwatch()..start();
    while ((await stageSets.stageSets()).length < 2 &&
        clock.elapsed < const Duration(seconds: 60)) {
      await settle(tester);
    }
    final sets = await stageSets.stageSets();
    expect(sets, hasLength(2));
    expect(sets.every((s) => s.screens.length == 1), isTrue);
    expect([for (final s in sets) s.title], everyElement(_stageSetTitle['en']));

    // Open one in the editor and add its actor (size class "large") again.
    final found = await actors(library);
    final set = sets.first;
    final actor = found.values.firstWhere((a) =>
        set.screens.single.figures.any((f) => f.figure.id == a.id.value));
    while (!shows(find.byKey(const ValueKey('library')))) {
      // The system back: it also leaves a thing's page and the scan's "What next?".
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stageSets');
    await tapKey(tester, 'stageSet-${set.id.value}');
    await tapKey(tester, 'stageSetEdit');
    await tapKey(tester, 'stageSetAdd-${actor.id.value}');
    await tapKey(tester, 'stageSetSave');
    final saving = Stopwatch()..start();
    while (shows(find.byType(StageSetEditorScreen)) &&
        saving.elapsed < const Duration(seconds: 30)) {
      await settle(tester);
    }
    final placed = (await stageSets.stageSet(set.id))!
        .screens
        .single
        .figures
        .where((f) => f.figure.id == actor.id.value)
        .toList();
    expect(placed, hasLength(2));
    expect(placed.last.scale, closeTo(0.55 / 0.35, 1e-9),
        reason: 'large, live: 0.55 of the stage height');
  });
}

const _stageSetTitle = {'en': 'At the zoo', 'de': 'Im Zoo'};
const _aiTitle = {'en': 'Animal friends', 'de': 'Tierfreunde'};
const _summary = {
  'en': 'Animals meet on a sunny day.',
  'de': 'Tiere treffen sich an einem sonnigen Tag.',
};

/// Sees what the segmenter finds: the first figure an actor of size class "large", the
/// others unnamed scenery; proposes a stage set title.
class _SeeingAnalyzer implements DrawingAnalyzer {
  _SeeingAnalyzer(this.language);

  final String language;

  @override
  Future<DrawingAnalysis> analyze(AnalysisInput input) async {
    final candidates = await const OpenCvSegmenter().segment(input.jpeg);
    return DrawingAnalysis(
      formatVersion: 2,
      model: 'test/seeing',
      language: input.language,
      drawing: DrawingFindings(
          title: language == 'de' ? 'Tiere' : 'Animals',
          stageSetTitle: _stageSetTitle[language]),
      figures: [
        for (final (i, c) in candidates.indexed)
          FigureFinding(
            box: NormRect(
                c.box.x / input.width,
                c.box.y / input.height,
                (c.box.x + c.box.width) / input.width,
                (c.box.y + c.box.height) / input.height),
            name: '${language == 'de' ? 'Figur' : 'Figure'} ${i + 1}',
            role: i == 0 ? DefaultRole.actor : DefaultRole.fixed,
            sizeClass: i == 0 ? SizeClass.large : null,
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

/// Describes a stage set after laying its painted scenes out as the real request would (the
/// contact sheet, with the real OpenCV); records the sheets' sizes.
class _SheetAnalyzer implements StageSetAnalyzer {
  _SheetAnalyzer(this.language);

  final String language;
  final sheets = <(int, int)>[];

  @override
  Future<StageSetAnalysis> analyze(StageSetAnalysisInput input) async {
    final sheet = await const OpenCvContactSheets().compose(input.scenes);
    final mat = cv.imdecode(sheet, cv.IMREAD_COLOR);
    sheets.add((mat.cols, mat.rows));
    mat.dispose();
    return StageSetAnalysis(
      summary: _summary[language],
      tags: TagSet.fromPrefixed(const ['mood:cheerful', 'theme:animals']),
      title: _aiTitle[language],
      setting: null,
      model: 'test/describing',
      language: input.language,
    );
  }

  @override
  Future<StageSetAnalysisCost?> estimate(StageSetAnalysisInput input) async =>
      const StageSetAnalysisCost(minUsd: 0.001, maxUsd: 0.002);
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
