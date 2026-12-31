// SPDX-License-Identifier: AGPL-3.0-or-later

// Stage set drafts from the AI scan (plan stage-set-drafts, T1): the "stage set from an image"
// flow pre-filled from the analysis, one stage set or one per picture.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_results_pager.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_from_images.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/real_io.dart';
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();
  setUp(() => h.remover.painted = libraryRealJpeg);

  /// A title longer than the family may type (the AI's are never cut).
  final longTitle = 'The big ${'very ' * 12}long meadow';

  /// Analyses the room (title and setting suggested) and, with [sheet], the sheet.
  Future<void> analyse(WidgetTester tester, {bool sheet = false}) =>
      tester.runAsync(() async {
        await h.library.applyAnalysis(
            h.room.id,
            DrawingAnalysis(
                formatVersion: 2,
                model: 'test/model',
                language: 'en',
                drawing: DrawingFindings(
                    title: 'Room',
                    stageSetTitle: longTitle,
                    setting: 'a cosy room'),
                figures: const []));
        if (sheet) {
          await h.library.applyAnalysis(
              h.sheet.id,
              DrawingAnalysis(
                  formatVersion: 2,
                  model: 'test/model',
                  language: 'en',
                  drawing: DrawingFindings(
                      stageSetTitle: 'Sunny day', setting: 'outside'),
                  figures: const []));
        }
      });

  Future<void> start(WidgetTester tester, Size size, List<DrawingId> images,
      {String? locale, bool onePerPhoto = false}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openPage'),
                onPressed: () => makeStageSetDrafts(context, images,
                    onePerPhoto: onePerPhoto),
                child: const Text('open'))),
        locale: locale);
    await h.tapKey(tester, 'openPage');
  }

  bool takenOut(WidgetTester tester, String name) => tester
      .widget<DrawingFigureChooser>(find.byType(DrawingFigureChooser))
      .marked
      .contains(h.figures[name]!.id);

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      testWidgets(
          'an analysed image starts with its movable figures and actors taken '
          'out; the title and setting come from the AI ($label, $locale)',
          (tester) async {
        await h.fill(tester);
        await analyse(tester);
        final l10n = lookupAppLocalizations(Locale(locale));
        await start(tester, size, [h.room.id, h.sheet.id], locale: locale);

        // The room was analysed: Mia (actor) is taken out, the fixed Tree and House stay.
        expect(find.byKey(const ValueKey('fromImageAiChose')), findsOneWidget);
        expect(saying(l10n.fromImageAiChose), findsOneWidget);
        expect(takenOut(tester, 'Mia'), isTrue);
        expect(takenOut(tester, 'Tree'), isFalse);
        await h.tapKey(tester, 'fromImageNext');
        // The sheet wasn't analysed: nothing taken out, no hint.
        expect(find.byKey(const ValueKey('fromImageAiChose')), findsNothing);
        expect(takenOut(tester, 'Ball'), isFalse);
        // (Taken out here, so the plate isn't the tests' undecodable drawing.)
        await h.tapKey(tester, 'chooserFigure-${h.figures['Ball']!.id.value}');
        await h.tapKey(tester, 'fromImageNext');

        expect(find.byType(StageSetEditorScreen), findsOneWidget);
        final draft = tester
            .widget<StageSetEditorScreen>(find.byType(StageSetEditorScreen))
            .stageSet!;
        expect(draft.screens, hasLength(2));
        expect([for (final f in draft.screens[0].figures) f.name], ['Mia']);
        expect(draft.screens[0].figures.single.role, StageRole.actor);
        expect([for (final f in draft.screens[1].figures) f.name], ['Ball']);
        // The AI's title whole, though longer than the family may type.
        expect(draft.title, longTitle);
        expect(draft.setting, 'a cosy room');
        final title = tester
            .widget<TextField>(find.byKey(const ValueKey('stageSetTitle')));
        expect(title.controller!.text, longTitle);
        expect(title.maxLength, longTitle.length);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'saved: the flow ends on the stage set\'s page; discarded: back where '
        'it started (U28, $label)', (tester) async {
      await h.fill(tester);
      await analyse(tester);
      await start(tester, size, [h.room.id], locale: 'de');
      await h.tapKey(tester, 'fromImageNext');
      expect(find.byType(StageSetEditorScreen), findsOneWidget);

      // Discard: the starting screen, nothing saved, no note.
      await tester.binding.handlePopRoute();
      await h.settle(tester);
      await h.tapKey(tester, 'stageSetLeaveDiscard');
      expect(find.byType(StageSetEditorScreen), findsNothing);
      expect(find.byKey(const ValueKey('openPage')), findsOneWidget);
      expect(find.byKey(const ValueKey('stageSetSaved')), findsNothing);
      expect(await tester.runAsync(() => h.stageSets.stageSets()), isEmpty);

      // Save: the flow ends on the stage set's page (plan item-pages-and-links), on top of
      // the starting screen, with "Kulisse gespeichert".
      await h.tapKey(tester, 'openPage');
      await h.tapKey(tester, 'fromImageNext');
      await h.save(tester);
      expect(find.byType(StageSetEditorScreen), findsNothing);
      final [saved] = (await tester.runAsync(() => h.stageSets.stageSets()))!;
      expect(saying('Kulisse gespeichert'), findsOneWidget);
      expect(find.byKey(const ValueKey('stageSetSavedOpen')), findsNothing);
      expect(tester.widget<StageSetPage>(find.byType(StageSetPage)).stageSet,
          saved.id);
      // Its "Edit" opens the saved stage set, not the draft.
      await h.tapKey(tester, 'stageSetEdit');
      final editor = tester
          .widget<StageSetEditorScreen>(find.byType(StageSetEditorScreen));
      expect(editor.stageSet!.id, saved.id);
      expect(editor.fromImage, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'from the AI results\' last page: discard comes back to it, save opens '
      'the stage set\'s page on top of it (U28)', (tester) async {
    await h.fill(tester);
    await analyse(tester);
    await h.pump(
        tester,
        librarySizes.last.$1,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openPager'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => AiResultsPager(
                            drawings: [h.room],
                            onMakeStageSet: makeStageSetDrafts))),
                child: const Text('open'))),
        locale: 'en');
    await h.tapKey(tester, 'openPager');
    while (find.byKey(const ValueKey('aiResultsEnd')).evaluate().isEmpty) {
      await h.tapKey(tester, 'aiResultsNext');
    }
    Future<void> make() async {
      await h.tapKey(tester, 'aiResultsMakeStageSet');
      await h.tapKey(tester, 'fromImageNext');
      expect(find.byType(StageSetEditorScreen), findsOneWidget);
    }

    await make();
    await tester.binding.handlePopRoute();
    await h.settle(tester);
    await h.tapKey(tester, 'stageSetLeaveDiscard');
    expect(find.byKey(const ValueKey('aiResultsEnd')), findsOneWidget);

    await make();
    await h.save(tester);
    // Saved: the stage set's page, on top of the last page.
    expect(saying('Stage set saved'), findsOneWidget);
    expect(find.byKey(const ValueKey('stageSetPage')), findsOneWidget);
    await h.closeSheet(tester);
    expect(find.byKey(const ValueKey('aiResultsEnd')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final onePerPhoto in [false, true]) {
    testWidgets(
        'eight pictures: one stage set takes the first six and says so; one '
        'per picture takes all eight (onePerPhoto: $onePerPhoto)',
        (tester) async {
      await h.fill(tester);
      await analyse(tester, sheet: true);
      final l10n = lookupAppLocalizations(const Locale('en'));
      await start(
          tester,
          librarySizes.first.$1,
          [
            for (var i = 0; i < 4; i++) ...[h.room.id, h.sheet.id]
          ],
          locale: 'en',
          onePerPhoto: onePerPhoto);
      final max = StageSetLimits.maxScreens;
      expect(saying(l10n.fromImageProgress(1, onePerPhoto ? 8 : max)),
          findsOneWidget);
      expect(saying(l10n.fromImagesCapped(max)),
          onePerPhoto ? findsNothing : findsOneWidget);
    });
  }

  for (final locale in ['en', 'de']) {
    testWidgets(
        'one stage set per picture: saved at once with their titles '
        '($locale)', (tester) async {
      await h.fill(tester);
      await analyse(tester, sheet: true);
      final l10n = lookupAppLocalizations(Locale(locale));
      await start(tester, librarySizes.first.$1, [h.room.id, h.sheet.id],
          locale: locale, onePerPhoto: true);
      await h.tapKey(tester, 'fromImageNext');
      // The sheet's Ball (movable) is taken out, the fixed Sun stays.
      expect(takenOut(tester, 'Ball'), isTrue);
      expect(takenOut(tester, 'Sun'), isFalse);
      await h.tapKey(tester, 'fromImageNext');

      // Saving and painting the flat images is real I/O.
      final note = find.byKey(const ValueKey('stageSetDraftsSaved'));
      await pumpUntilRealIo(tester, () => note.evaluate().isNotEmpty,
          what: 'the note that the drafts are saved');
      expect(find.byType(StageSetEditorScreen), findsNothing);
      expect(saying(l10n.stageSetDraftsSaved(2)), findsOneWidget);
      final sets = (await tester.runAsync(() => h.stageSets.stageSets()))!;
      expect({for (final s in sets) s.title}, {longTitle, 'Sunny day'});
      final sunny = sets.firstWhere((s) => s.title == 'Sunny day');
      expect(sunny.setting, 'outside');
      expect(sunny.screens.single.figures.single.name, 'Ball');
      expect(sunny.screens.single.figures.single.role, StageRole.movable);
      final room = sets.firstWhere((s) => s.title == longTitle);
      expect(room.screens.single.figures.single.name, 'Mia');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('hints: only analysed images, movable figures and actors',
      (tester) async {
    await h.fill(tester);
    await analyse(tester);
    final hints = (await tester
        .runAsync(() => draftHints(h.library, [h.room.id, h.sheet.id])))!;
    expect(hints.keys, [h.room.id]);
    expect(hints[h.room.id]!.takenOut, {h.figures['Mia']!.id});
    expect(hints[h.room.id]!.title, longTitle);
    expect(hints[h.room.id]!.setting, 'a cosy room');
  });
}
