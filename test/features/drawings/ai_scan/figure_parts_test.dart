// SPDX-License-Identifier: AGPL-3.0-or-later

// A figure's parts (plan figure-parts): the size rule and removing a part, the parts run, the
// parts row with its overlay and undo in the figure sheet and the AI results, and "Find parts of
// figures" from the image menu.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/removable_chip.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_results_pager.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/figure_parts_run.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/parts_overlay.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show KritzelButton;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_analyzer.dart';
import '../library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();
  setUp(() => SharedPreferences.setMockInitialValues(aiTestConsent));

  /// A knight big enough for parts (100 × 200 in the 300 × 200 room), next to Mia (40 × 120,
  /// too small).
  Future<Figure> addKnight(WidgetTester tester) async {
    await h.fill(tester);
    return (await tester.runAsync(() => h.library.addFigures(h.room.id, [
              FigureDraft(
                spritePng: libraryTestPng,
                maskPng: libraryTestPng,
                box: PixelBox(x: 200, y: 0, width: 100, height: 200),
                defaultRole: DefaultRole.actor,
                name: 'Knight',
              )
            ])))!
        .single;
  }

  Future<FigureDescription?> stored(WidgetTester tester, Figure f) async =>
      (await tester.runAsync(() => h.library.figureMetadata(f.id)))
          ?.description;

  List<String?> labels(FigureDescription? d) =>
      [for (final p in d?.parts ?? const <PartFinding>[]) p.label];

  group('the rules', () {
    test('parts are asked for only for cut-outs of at least 200 px', () {
      Figure figure(int w, int height, {PlateRecipe? plate}) => Figure(
            id: const FigureId('f'),
            drawing: const DrawingId('d'),
            defaultRole: DefaultRole.actor,
            box: PixelBox(x: 0, y: 0, width: w, height: height),
            createdAt: DateTime.utc(2026),
            plate: plate,
          );
      expect(canFindParts(figure(40, 120)), isFalse);
      expect(canFindParts(figure(199, 150)), isFalse);
      expect(canFindParts(figure(80, 200)), isTrue);
      expect(canFindParts(figure(400, 300, plate: const AllCutOutsRemoved())),
          isFalse);
    });

    test('removing a part relinks the parts attached to it', () {
      final parts = partsAnswer(['arm', 'hand>0', 'sword>1', 'leg']).parts;
      final rest = withoutPart(parts, 1);
      expect([for (final p in rest) p.label], ['arm', 'sword', 'leg']);
      expect([for (final p in rest) p.attachedTo], [null, 0, null],
          reason: 'the sword goes to the hand\'s arm');
      expect(rest[1].box, parts[2].box);
      expect(withoutPart(parts, 0)[0].attachedTo, isNull);
      expect(withoutPart(parts, 0)[1].attachedTo, 0);
      expect(() => withoutPart(parts, 4), throwsRangeError);
    });
  });

  group('FigurePartsRun', () {
    testWidgets(
        'one request per figure with its sprite, name and what; results stored '
        'at once; a failure keeps its retry; stop ends after the running one',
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
      await tester.runAsync(() => h.library.setFigureDescription(knight.id,
          FigureDescription(what: 'knight', source: DescriptionSource.ai)));
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['arm', 'sword>0']),
        const AnalysisOffline(),
      ]);
      final run = FigurePartsRun(
          figures: [knight, big],
          analyzer: analyzer,
          library: h.library,
          language: 'en');
      addTearDown(run.dispose);
      final cost = (await tester.runAsync(run.estimate))!;
      expect(cost.maxUsd, closeTo(0.004, 1e-9));
      await tester.runAsync(run.start);
      expect([for (final i in run.items) i.status],
          [PartsStatus.done, PartsStatus.failed]);
      final input = analyzer.partsSent.first;
      expect((input.width, input.height), (100, 200));
      expect(
          (input.name, input.what, input.language), ('Knight', 'knight', 'en'));
      expect(input.image, libraryTestPng);
      expect(labels(await stored(tester, knight)), ['arm', 'sword']);
      expect(run.items[1].failure, isA<AnalysisOffline>());

      // Try again: the second answer this time is the first in the list again.
      await tester.runAsync(() => run.retry(1));
      expect(run.items[1].status, PartsStatus.done);
      expect(analyzer.partsSent, hasLength(3));

      expect(
          () => FigurePartsRun(
              figures: [h.figures['Mia']!],
              analyzer: analyzer,
              library: h.library,
              language: 'en'),
          throwsArgumentError,
          reason: 'too small');
    });
  });

  group('the figure sheet', () {
    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'finds parts, shows them on the sprite with undo; a small figure '
            'says so ($label, $locale)', (tester) async {
          final knight = await addKnight(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final analyzer = FakeAnalyzer(const [], partsAnswers: [
            partsAnswer(['arm', 'sword>0'])
          ]);
          await h.pump(tester, size, const FiguresTab(),
              locale: locale,
              extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
          await h.tapKey(tester, 'figure-${knight.id.value}');
          expect(find.text(l10n.figurePartsLabel), findsOneWidget);
          expect(find.byKey(const ValueKey('figurePartsNone')), findsOneWidget);
          expect(find.byKey(const ValueKey('fieldUndo-parts')), findsNothing);
          await h.tapKey(tester, 'figureFindParts');
          expect(
              find.byKey(const ValueKey('findPartsQuestion')), findsOneWidget);
          expect(find.byKey(const ValueKey('findPartsReplace')), findsNothing);
          expect(analyzer.partsSent, isEmpty);
          await h.tapKey(tester, 'findPartsConfirm');
          expect(analyzer.partsSent, hasLength(1));
          expect(
              find.text(l10n.findPartsFound(2, 'arm, sword')), findsOneWidget);
          await h.tapKey(tester, 'findPartsClose');

          expect(find.byKey(const ValueKey('partsOverlay')), findsOneWidget);
          expect(find.byKey(const ValueKey('figurePart-0')), findsOneWidget);
          expect(find.byKey(const ValueKey('figurePart-1')), findsOneWidget);
          expect(find.byKey(const ValueKey('fieldUndo-parts')), findsOneWidget);
          await h.tapKey(tester, 'figurePart-1');
          expect(
              tester
                  .widget<RemovableChip>(
                      find.byKey(const ValueKey('figurePart-1')))
                  .selected,
              isTrue);
          expect(labels(await stored(tester, knight)), ['arm', 'sword'],
              reason: 'a tap on the chip selects, never removes');
          await h.tapKey(tester, 'fieldUndo-parts');
          expect(find.byKey(const ValueKey('figurePartsNone')), findsOneWidget);
          final d = await stored(tester, knight);
          expect(d!.parts, isEmpty);
          expect(d.editedByFamily, contains(FigureDescriptionField.parts));
          expect(tester.takeException(), isNull);

          // Mia is too small: no button, a note.
          await h.closeSheet(tester);
          await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
          expect(find.byKey(const ValueKey('figurePartsTooSmall')),
              findsOneWidget);
          expect(find.byKey(const ValueKey('figureFindParts')), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets(
        'removing a part is the family\'s; "Find again" asks and replaces '
        'them; cancel sends nothing', (tester) async {
      final knight = await addKnight(tester);
      await tester.runAsync(() =>
          h.library.applyParts(knight.id, partsAnswer(['arm', 'sword>0'])));
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        partsAnswer(['head', 'tail'])
      ]);
      await h.pump(tester, const Size(390, 844), const FiguresTab(),
          extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
      await h.tapKey(tester, 'figure-${knight.id.value}');
      expect(find.byKey(const ValueKey('fieldUndo-parts')), findsOneWidget);
      await h.tapKey(tester, 'figurePartRemove-0');
      expect(find.byKey(const ValueKey('figurePart-1')), findsNothing);
      expect(find.byKey(const ValueKey('fieldUndo-parts')), findsNothing);
      final d = (await stored(tester, knight))!;
      expect(labels(d), ['sword']);
      expect(d.parts.single.attachedTo, isNull);

      // The snack bar's "Undo" puts the parts back as they were, the undo to the AI's answer
      // with them (plan exploration-fixes, U18).
      final undo = find.byKey(const ValueKey('figurePartRemovedUndo'));
      expect(find.text('Part removed'), findsOneWidget);
      expect(undo.hitTestable(), findsOneWidget, reason: 'above the sheet');
      await h.tapKey(tester, 'figurePartRemovedUndo');
      final back = (await stored(tester, knight))!;
      expect(labels(back), ['arm', 'sword']);
      expect(back.parts[1].attachedTo, 0);
      expect(find.byKey(const ValueKey('figurePart-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('fieldUndo-parts')), findsOneWidget);

      // The chips' remove targets are 48 px; a tap next to the × (on the label) keeps the part.
      for (final i in [0, 1]) {
        final target =
            tester.getSize(find.byKey(ValueKey('figurePartRemove-$i')));
        expect(target.width, greaterThanOrEqualTo(48));
        expect(target.height, greaterThanOrEqualTo(48));
      }
      final chip = tester.getRect(find.byKey(const ValueKey('figurePart-0')));
      final remove =
          tester.getRect(find.byKey(const ValueKey('figurePartRemove-0')));
      await tester.tapAt(Offset(remove.left - 6, chip.center.dy));
      await tester.pumpAndSettle();
      expect(labels(await stored(tester, knight)), ['arm', 'sword']);

      await h.tapKey(tester, 'figurePartRemove-0');
      expect(labels(await stored(tester, knight)), ['sword']);

      await h.tapKey(tester, 'figurePartsMenu');
      await h.tapKey(tester, 'figureFindPartsAgain');
      expect(find.byKey(const ValueKey('findPartsReplace')), findsOneWidget);
      await h.tapKey(tester, 'findPartsCancel');
      expect(analyzer.partsSent, isEmpty);

      await h.tapKey(tester, 'figurePartsMenu');
      await h.tapKey(tester, 'figureFindPartsAgain');
      await h.tapKey(tester, 'findPartsConfirm');
      await h.tapKey(tester, 'findPartsClose');
      expect(labels(await stored(tester, knight)), ['head', 'tail']);
      // Its undo goes back to the family's one part.
      await h.tapKey(tester, 'fieldUndo-parts');
      expect(labels(await stored(tester, knight)), ['sword']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed request says why and offers to try again',
        (tester) async {
      final knight = await addKnight(tester);
      final analyzer = FakeAnalyzer(const [], partsAnswers: [
        const AnalysisNoCredit(),
        partsAnswer(['arm']),
      ]);
      await h.pump(tester, const Size(390, 844), const FiguresTab(),
          extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
      await h.tapKey(tester, 'figure-${knight.id.value}');
      await h.tapKey(tester, 'figureFindParts');
      await h.tapKey(tester, 'findPartsConfirm');
      expect(find.byKey(const ValueKey('findPartsError-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('findPartsSettings-0')), findsOneWidget);
      await h.tapKey(tester, 'findPartsRetry-0');
      expect(find.text('1 part: arm'), findsOneWidget);
      await h.tapKey(tester, 'findPartsClose');
      expect(find.byKey(const ValueKey('figurePart-0')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the mouth (plan mouths)', () {
    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'found with the parts, shown on the sprite and removable with '
            'undo ($label, $locale)', (tester) async {
          final knight = await addKnight(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final analyzer = FakeAnalyzer(const [], partsAnswers: [
            partsAnswer(['arm'], mouth: NormRect(0.4, 0.2, 0.6, 0.3))
          ]);
          await h.pump(tester, size, const FiguresTab(),
              locale: locale,
              extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
          await h.tapKey(tester, 'figure-${knight.id.value}');
          await h.tapKey(tester, 'figureFindParts');
          await h.tapKey(tester, 'findPartsConfirm');
          expect(analyzer.partsSent, hasLength(1),
              reason: 'one request for the parts and the mouth');
          await h.tapKey(tester, 'findPartsClose');

          expect(find.byKey(const ValueKey('figureMouth')), findsOneWidget);
          expect(find.text(l10n.mouthLabel), findsOneWidget);
          expect((await stored(tester, knight))!.mouth,
              NormRect(0.4, 0.2, 0.6, 0.3));
          await h.tapKey(tester, 'figureMouth');
          expect(
              tester
                  .widget<RemovableChip>(
                      find.byKey(const ValueKey('figureMouth')))
                  .selected,
              isTrue);
          expect(
              tester
                  .widget<PartsOverlay>(find.byType(PartsOverlay).first)
                  .highlighted,
              mouthHighlighted);

          await h.tapKey(tester, 'figureMouthRemove');
          expect(find.byKey(const ValueKey('figureMouth')), findsNothing);
          expect(find.text(l10n.mouthRemoved), findsOneWidget);
          final removed = (await stored(tester, knight))!;
          expect(removed.mouth, isNull);
          expect(labels(removed), ['arm'], reason: 'the parts stay');
          expect(
              removed.editedByFamily, contains(FigureDescriptionField.parts));

          await h.tapKey(tester, 'figureMouthRemovedUndo');
          expect(find.byKey(const ValueKey('figureMouth')), findsOneWidget);
          expect((await stored(tester, knight))!.mouth,
              NormRect(0.4, 0.2, 0.6, 0.3));

          // Removing a part keeps the mouth.
          await h.tapKey(tester, 'figurePartRemove-0');
          final noArm = (await stored(tester, knight))!;
          expect(noArm.parts, isEmpty);
          expect(noArm.mouth, NormRect(0.4, 0.2, 0.6, 0.3));
          expect(find.byKey(const ValueKey('figureMouth')), findsOneWidget,
              reason: 'a mouth alone still shows the row');
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the parts\' undo puts the mouth back with them',
        (tester) async {
      final knight = await addKnight(tester);
      await tester.runAsync(() => h.library.applyParts(knight.id,
          partsAnswer(['arm'], mouth: NormRect(0.4, 0.2, 0.6, 0.3))));
      await h.pump(tester, const Size(390, 844), const FiguresTab());
      await h.tapKey(tester, 'figure-${knight.id.value}');
      expect(find.byKey(const ValueKey('figureMouth')), findsOneWidget);
      await h.tapKey(tester, 'fieldUndo-parts');
      expect(find.byKey(const ValueKey('figureMouth')), findsNothing);
      expect((await stored(tester, knight))!.mouth, isNull);
      await h.tapKey(tester, 'fieldRedo-parts');
      expect(find.byKey(const ValueKey('figureMouth')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the AI results', () {
    for (final (size, label) in [librarySizes.first, librarySizes.last]) {
      testWidgets('a figure page finds and shows parts ($label)',
          (tester) async {
        final knight = await addKnight(tester);
        await tester.runAsync(
            () => h.library.applyAnalysis(h.room.id, analysis(const [])));
        final analyzer = FakeAnalyzer(const [], partsAnswers: [
          partsAnswer(['arm'])
        ]);
        await h.pump(tester, size, AiResultsPager(drawings: [h.room]),
            extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
        // The picture, then its figures from left to right: the knight is the last.
        for (var i = 0; i < 4; i++) {
          await h.tapKey(tester, 'aiResultsNext');
        }
        expect(find.text('Knight'), findsWidgets);
        await h.tapKey(tester, 'figureFindParts');
        await h.tapKey(tester, 'findPartsConfirm');
        await h.tapKey(tester, 'findPartsClose');
        expect(find.byKey(const ValueKey('figurePart-0')), findsOneWidget);
        expect(labels(await stored(tester, knight)), ['arm']);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('"Find parts of figures" from the image menu', () {
    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'chooses the actors big enough, asks before replacing, finds and '
            'marks ($label, $locale)', (tester) async {
          final knight = await addKnight(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final analyzer = FakeAnalyzer(const [], partsAnswers: [
            partsAnswer(['arm', 'sword>0'])
          ]);
          await h.pump(tester, size, const ImagesTab(),
              locale: locale,
              extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
          await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
          await h.openMore(tester);
          expect(find.text(l10n.drawingFindParts), findsOneWidget);
          await h.tapKey(tester, 'drawingFindParts');
          expect(find.bySemanticsLabel(l10n.findPartsTitle), findsOneWidget);
          expect(find.byKey(const ValueKey('hint-findParts')), findsOneWidget);
          expect(find.bySemanticsLabel(l10n.findPartsButton(1)), findsOneWidget,
              reason: 'the knight; Mia is too small');
          expect(
              find.byKey(
                  ValueKey('findPartsTooSmall-${h.figures['Mia']!.id.value}')),
              findsOneWidget);
          expect(find.byKey(ValueKey('findPartsHas-${knight.id.value}')),
              findsNothing);
          await h.tapKey(tester, 'findPartsStart');
          await h.tapKey(tester, 'findPartsConfirm');
          expect(analyzer.partsSent, hasLength(1));
          await h.tapKey(tester, 'findPartsClose');
          expect(find.byKey(ValueKey('findPartsHas-${knight.id.value}')),
              findsOneWidget);

          // Again: the question says it replaces them.
          await h.tapKey(tester, 'findPartsStart');
          expect(find.text(l10n.findPartsReplace(1, 1)), findsOneWidget);
          await h.tapKey(tester, 'findPartsCancel');
          // Leaving the knight out leaves nothing to send.
          await h.tapKey(tester, 'findPartsFigure-${knight.id.value}');
          expect(
              find.bySemanticsLabel(l10n.findPartsButton(0)), findsOneWidget);
          expect(
              tester
                  .widget<KritzelButton>(
                      find.byKey(const ValueKey('findPartsStart')))
                  .onPressed,
              isNull);
          expect(analyzer.partsSent, hasLength(1));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('an image without a figure big enough says so', (tester) async {
      await h.fill(tester);
      await h.pump(tester, const Size(390, 844), const ImagesTab());
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      await h.tapKey(tester, 'drawingFindParts');
      expect(find.byKey(const ValueKey('findPartsNothing')), findsOneWidget);
      expect(find.byKey(const ValueKey('findPartsStart')), findsNothing);
    });
  });
}
