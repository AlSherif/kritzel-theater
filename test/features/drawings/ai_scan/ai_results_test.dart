// SPDX-License-Identifier: AGPL-3.0-or-later

// The AI's results (plan ai-results-review): the shared figure and picture fields with their
// undo back to the values before the AI, in the library's figure sheet and in the pager.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show FigureField;
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_results_pager.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/drawing_fields.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/presentation/figure_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_analyzer.dart';
import '../library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  /// Mia (the room's actor at x 10, 40 × 120) in the 300 × 200 drawing, as the AI sees her.
  FigureFinding mia() => FigureFinding(
        box: NormRect(10 / 300, 10 / 200, 50 / 300, 130 / 200),
        name: 'Mira',
        role: DefaultRole.movable,
        makesSounds: false,
        orientation: FigureOrientation.front,
        sizeClass: SizeClass.medium,
        what: 'girl',
        summary: 'A girl with a red dress.',
        tags: TagSet({
          TagCategory.kind: ['person', 'girl'],
          TagCategory.mood: ['cheerful'],
        }),
      );

  Future<void> analyse(WidgetTester tester) async {
    await tester.runAsync(() => h.library
        .applyAnalysis(h.room.id, analysis([mia()], title: 'In the room')));
  }

  String nameShown(WidgetTester tester) => tester
      .widget<TextField>(find.byKey(const ValueKey('figureName')))
      .controller!
      .text;

  Finder undo(String field) => find.byKey(ValueKey('fieldUndo-$field'));

  Future<Figure> stored(WidgetTester tester, Figure figure) async =>
      (await tester.runAsync(() => h.library.figure(figure.id)))!;

  Future<FigureDescription?> description(
          WidgetTester tester, Figure figure) async =>
      (await tester.runAsync(() => h.library.figureMetadata(figure.id)))
          ?.description;

  group('the figure sheet', () {
    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'shows the AI\'s fields with undo; edits and undos are the '
            'family\'s ($label, $locale)', (tester) async {
          await h.fill(tester);
          await analyse(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          await h.pump(tester, size, const FiguresTab(), locale: locale);
          final girl = h.figures['Mia']!;
          await h.tapKey(tester, 'figure-${girl.id.value}');

          // The AI's values, each with its undo.
          expect(nameShown(tester), 'Mira');
          for (final field in [
            'name',
            'role',
            'orientation',
            'sizeClass',
            'what',
            'summary',
            'tags'
          ]) {
            expect(undo(field), findsOneWidget, reason: field);
          }
          expect(
              tester
                  .widget<ChoiceChip>(
                      find.byKey(const ValueKey('sizeClass-medium')))
                  .selected,
              isTrue);
          expect(find.text(l10n.sizeMedium), findsOneWidget);
          // Fixed tag words localized, open words as stored.
          expect(find.text(l10n.tagWordCheerful), findsOneWidget);
          expect(find.text('girl'), findsWidgets);
          expect(find.text(l10n.tagCategoryMood), findsOneWidget);

          // Undo the name: back to the name before the AI, as the family's.
          await h.tapKey(tester, 'fieldUndo-name');
          expect(undo('name'), findsNothing);
          expect(nameShown(tester), 'Mia');
          var figure = await stored(tester, girl);
          expect(figure.name, 'Mia');
          expect(figure.familyEdited, contains(FigureField.name));
          // Undo the role: actor and "makes sounds" again.
          await h.tapKey(tester, 'fieldUndo-role');
          figure = await stored(tester, girl);
          expect((figure.defaultRole, figure.makesSounds),
              (DefaultRole.actor, true));
          expect(undo('role'), findsNothing);
          // Another view: the family's choice, no undo.
          await h.tapKey(tester, 'view-side');
          expect(undo('orientation'), findsNothing);
          expect(
              (await stored(tester, girl)).orientation.view, FigureView.side);

          // Edit "what" in place.
          await tester.enterText(
              find.byKey(const ValueKey('figureWhat')), 'Mädchen');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await h.settle(tester);
          expect(undo('what'), findsNothing);
          expect((await description(tester, girl))!.what, 'Mädchen');
          // Remove a tag: the family's; undo the description.
          await h.tapKey(tester, 'aiTagRemove-mood-cheerful');
          expect(undo('tags'), findsNothing);
          expect((await description(tester, girl))!.tags.prefixed,
              ['kind:person', 'kind:girl']);
          await h.tapKey(tester, 'fieldUndo-summary');
          final described = (await description(tester, girl))!;
          expect(described.summary, isNull);
          expect(described.editedByFamily, {
            FigureDescriptionField.what,
            FigureDescriptionField.tags,
            FigureDescriptionField.summary
          });
          // A size: the family's.
          await h.tapKey(tester, 'sizeClass-large');
          expect(undo('sizeClass'), findsNothing);
          expect((await description(tester, girl))!.sizeClass, SizeClass.large);
          expect(tester.takeException(), isNull);
          await h.closeSheet(tester);
        });
      }
    }

    testWidgets(
        'without a scan record: the same fields, no undo; at text '
        'scale 1.3', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await h.fill(tester);
      await h.pump(tester, const Size(390, 844), const FiguresTab(),
          locale: 'de');
      await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
      for (final field in [
        'name',
        'role',
        'orientation',
        'sizeClass',
        'what'
      ]) {
        expect(find.byKey(ValueKey('field-$field')), findsOneWidget,
            reason: field);
        expect(undo(field), findsNothing, reason: field);
      }
      expect(find.text('Keine Tags'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await h.closeSheet(tester);
    });
  });

  group('the figure sheet before its description is read (code review)', () {
    Widget sheet(
            Future<FigureMetadata?> metadata, List<FigureDescription> writes) =>
        SingleChildScrollView(
          child: FigureSheet(
            figure: h.figures['Mia']!,
            suggestions: const [],
            onRename: (_) async {},
            onTags: (tags) async => tags,
            onDefaultRole: (_, __) async {},
            onDescription: (d) async {
              writes.add(d);
              return d;
            },
            metadata: metadata,
          ),
        );

    testWidgets('no description rows until it is read; then they show it',
        (tester) async {
      await h.fill(tester);
      final metadata = Completer<FigureMetadata?>();
      final writes = <FigureDescription>[];
      await h.pump(
          tester, const Size(390, 844), sheet(metadata.future, writes));
      expect(find.byKey(const ValueKey('field-what')), findsNothing);
      expect(find.byKey(const ValueKey('field-name')), findsOneWidget);
      metadata.complete(FigureMetadata(
          description:
              FigureDescription(what: 'girl', source: DescriptionSource.ai)));
      await h.settle(tester);
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('figureWhat')))
              .controller!
              .text,
          'girl');
      await h.tapKey(tester, 'sizeClass-small');
      expect(writes.single.what, 'girl', reason: 'the rest of it kept');
      expect(writes.single.sizeClass, SizeClass.small);
    });

    testWidgets(
        'a failed write puts back only its own field; text typed in another '
        'stays (code review of PR #86)', (tester) async {
      await h.fill(tester);
      final write = Completer<FigureDescription>();
      await h.pump(
          tester,
          const Size(390, 844),
          SingleChildScrollView(
            child: FigureSheet(
              figure: h.figures['Mia']!,
              suggestions: const [],
              onRename: (_) async {},
              onTags: (tags) async => tags,
              onDefaultRole: (_, __) async {},
              onDescription: (_) => write.future,
              metadata: Future.value(FigureMetadata(
                  description: FigureDescription(
                      what: 'girl',
                      summary: 'A girl.',
                      source: DescriptionSource.ai))),
            ),
          ));
      await h.settle(tester);
      await h.tapKey(tester, 'sizeClass-small');
      await tester.enterText(
          find.byKey(const ValueKey('figureSummary')), 'A girl in red, typ');
      await tester.pump();
      write.completeError(StateError('disk full'));
      await h.settle(tester);
      String text(String key) =>
          tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;
      expect(text('figureSummary'), 'A girl in red, typ');
      expect(text('figureWhat'), 'girl');
      expect(
          tester
              .widget<ChoiceChip>(find.byKey(const ValueKey('sizeClass-small')))
              .selected,
          isFalse,
          reason: 'the failed size goes back');
    });

    testWidgets('a failed read offers no description rows', (tester) async {
      await h.fill(tester);
      final writes = <FigureDescription>[];
      final metadata = Completer<FigureMetadata?>();
      await h.pump(
          tester, const Size(390, 844), sheet(metadata.future, writes));
      metadata.completeError(StateError('database closed'));
      await h.settle(tester);
      expect(find.byKey(const ValueKey('field-what')), findsNothing);
      expect(find.byKey(const ValueKey('field-sizeClass')), findsNothing);
      expect(find.byKey(const ValueKey('field-role')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets(
      'a picture\'s failed write puts back only its own field (code review of '
      'PR #86)', (tester) async {
    await h.fill(tester);
    final write = Completer<DrawingDescription>();
    await h.pump(
        tester,
        const Size(390, 844),
        SingleChildScrollView(
          child: DrawingFields(
            description: DrawingDescription(
                title: 'In the room',
                tags: TagSet({
                  TagCategory.theme: ['family']
                }),
                source: DescriptionSource.ai),
            onDescription: (_) => write.future,
          ),
        ));
    await h.tapKey(tester, 'aiTagRemove-theme-family');
    await tester.enterText(
        find.byKey(const ValueKey('drawingField-setting')), 'A bright ro');
    await tester.pump();
    write.completeError(StateError('disk full'));
    await h.settle(tester);
    String text(String key) =>
        tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;
    expect(text('drawingField-setting'), 'A bright ro');
    expect(text('drawingField-title'), 'In the room');
    expect(find.byKey(const ValueKey('aiTag-theme-family')), findsOneWidget,
        reason: 'the failed removal goes back');
  });

  group('the pager', () {
    String headingOf(WidgetTester tester) => tester
        .widgetList<Text>(find.byKey(const ValueKey('aiResultsHeading')))
        .map((t) => t.data!)
        .firstWhere(
            (text) => find.text(text).hitTestable().evaluate().isNotEmpty);

    Future<void> next(WidgetTester tester) => h.tapKey(tester, 'aiResultsNext');

    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'from the image menu: the picture, then each figure; edit, undo, '
            'swipe, done ($label, $locale)', (tester) async {
          await h.fill(tester);
          await analyse(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          await h.pump(tester, size, const ImagesTab(), locale: locale);
          await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
          expect(find.text(l10n.drawingAiResults), findsOneWidget);
          await h.tapKey(tester, 'drawingAiResults');
          expect(find.text(l10n.aiResultsTitle), findsOneWidget);

          // Page 1: the picture, its title from the AI with an undo.
          expect(headingOf(tester), l10n.aiResultsPicture);
          expect(find.byKey(const ValueKey('drawingFields')), findsOneWidget);
          expect(undo('title'), findsOneWidget);
          await h.tapKey(tester, 'fieldUndo-title');
          expect(undo('title'), findsNothing);
          final sheet = (await tester
                  .runAsync(() => h.library.drawingMetadata(h.room.id)))!
              .description!;
          expect(sheet.title, isNull);
          expect(find.byKey(const ValueKey('aiResultsPrevious')).hitTestable(),
              findsOneWidget);

          // Page 2: Mia (left), the AI's name; the family renames her.
          await next(tester);
          expect(headingOf(tester), l10n.aiResultsFigure(1, 3));
          expect(undo('name'), findsOneWidget);
          await tester.enterText(
              find.byKey(const ValueKey('figureName')).hitTestable(), 'Mimi');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await h.settle(tester);
          expect(undo('name').hitTestable(), findsNothing);
          expect((await stored(tester, h.figures['Mia']!)).name, 'Mimi');

          // Swipe on: the tree, which the AI didn't match: no undo.
          // (From the heading: a text field would take the drag.)
          await tester.flingFrom(
              tester.getCenter(
                  find.byKey(const ValueKey('aiResultsHeading')).hitTestable()),
              Offset(-size.width / 2, 0),
              1000);
          await h.settle(tester);
          expect(headingOf(tester), l10n.aiResultsFigure(2, 3));
          expect(undo('name').hitTestable(), findsNothing);
          await next(tester);
          expect(headingOf(tester), l10n.aiResultsFigure(3, 3));
          expect(
              tester
                  .widget<FilledButton>(
                      find.byKey(const ValueKey('aiResultsNext')))
                  .onPressed,
              isNull,
              reason: 'the last page');
          // Back keeps what was typed.
          await h.tapKey(tester, 'aiResultsPrevious');
          await h.tapKey(tester, 'aiResultsPrevious');
          expect(headingOf(tester), l10n.aiResultsFigure(1, 3));
          expect(
              tester
                  .widgetList<TextField>(
                      find.byKey(const ValueKey('figureName')).hitTestable())
                  .single
                  .controller!
                  .text,
              'Mimi');
          expect(tester.takeException(), isNull);
          await h.tapKey(tester, 'aiResultsDone');
          expect(find.byKey(const ValueKey('aiResultsPages')), findsNothing);
          expect(find.byKey(const ValueKey('libraryImages')), findsOneWidget);
        });
      }
    }

    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'the last page makes a stage set from the pictures, one or one per '
            'picture ($label, $locale)', (tester) async {
          await h.fill(tester);
          await analyse(tester);
          await tester.runAsync(() => h.library
              .applyAnalysis(h.sheet.id, analysis(const [], title: 'Sheet')));
          final l10n = lookupAppLocalizations(Locale(locale));
          final made = <(List<DrawingId>, bool)>[];
          await h.pump(
              tester,
              size,
              Builder(
                  builder: (context) => TextButton(
                      key: const ValueKey('openPager'),
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => AiResultsPager(
                                  drawings: [h.room, h.sheet],
                                  onMakeStageSet: (context, drawings,
                                          {required onePerPhoto}) =>
                                      made.add((drawings, onePerPhoto))))),
                      child: const Text('open'))),
              locale: locale);
          await h.tapKey(tester, 'openPager');
          // The room, its 3 figures, the sheet, its 2 figures, then the last page.
          for (var i = 0; i < 7; i++) {
            await next(tester);
          }
          expect(find.byKey(const ValueKey('aiResultsEnd')), findsOneWidget);
          expect(headingOf(tester), l10n.aiResultsEndTitle);
          expect(find.text(l10n.aiResultsEndText(2)), findsOneWidget);
          expect(find.text(l10n.aiResultsMakeStageSet), findsOneWidget);
          await h.tapKey(tester, 'aiResultsOnePerPhoto');
          expect(find.text(l10n.aiResultsMakeStageSets(2)), findsOneWidget);
          expect(tester.takeException(), isNull);
          await h.tapKey(tester, 'aiResultsMakeStageSet');
          // The pager closed, then the flow started with both pictures.
          expect(find.byKey(const ValueKey('aiResultsPages')), findsNothing);
          expect(made, hasLength(1));
          expect(made.single.$1, [h.room.id, h.sheet.id]);
          expect(made.single.$2, isTrue);
        });
      }
    }

    for (final (size, label) in librarySizes) {
      for (final locale in ['en', 'de']) {
        testWidgets(
            'a figure the cut assist made shows "found by the AI" ($label, '
            '$locale)', (tester) async {
          await h.fill(tester);
          await analyse(tester);
          await tester.runAsync(() => h.library.addFigures(h.room.id, [
                FigureDraft(
                  spritePng: libraryTestPng,
                  maskPng: libraryTestPng,
                  box: PixelBox(x: 200, y: 10, width: 40, height: 100),
                  defaultRole: DefaultRole.actor,
                  name: 'Princess',
                  foundByAi: true,
                ),
              ]));
          final l10n = lookupAppLocalizations(Locale(locale));
          await h.pump(tester, size, AiResultsPager(drawings: [h.room]),
              locale: locale);
          // Its label (the row's centre may fall between the sparkle and the text).
          final badge = find.descendant(
              of: find.byKey(const ValueKey('figureFoundByAi')),
              matching: find.text(l10n.reviewFoundByAiBadge));
          await next(tester);
          expect(headingOf(tester), l10n.aiResultsFigure(1, 4));
          expect(badge.hitTestable(), findsNothing, reason: 'Mia');
          for (var i = 0; i < 3; i++) {
            await next(tester);
          }
          expect(headingOf(tester), l10n.aiResultsFigure(4, 4));
          expect(badge.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('one picture: no switch; without the wiring no last page',
        (tester) async {
      await h.fill(tester);
      await analyse(tester);
      final made = <bool>[];
      await h.pump(
          tester,
          librarySizes.first.$1,
          AiResultsPager(
              drawings: [h.room],
              onMakeStageSet: (context, drawings, {required onePerPhoto}) =>
                  made.add(onePerPhoto)));
      for (var i = 0; i < 4; i++) {
        await next(tester);
      }
      expect(find.byKey(const ValueKey('aiResultsEnd')), findsOneWidget);
      expect(find.byKey(const ValueKey('aiResultsOnePerPhoto')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await h.pump(
          tester, librarySizes.first.$1, AiResultsPager(drawings: [h.room]));
      for (var i = 0; i < 3; i++) {
        await next(tester);
      }
      expect(find.byKey(const ValueKey('aiResultsEnd')), findsNothing);
      expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('aiResultsNext')))
              .onPressed,
          isNull);
    });

    testWidgets('at text scale 1.3 (phone portrait and tablet landscape, de)',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await h.fill(tester);
      await analyse(tester);
      for (final size in [const Size(390, 844), const Size(1366, 1024)]) {
        // A fresh pager for each size.
        await tester.pumpWidget(const SizedBox());
        await h.pump(tester, size, AiResultsPager(drawings: [h.room]),
            locale: 'de');
        expect(find.text('Das Bild'), findsOneWidget);
        await next(tester);
        expect(undo('name'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('right after an analysis: "Check the results"', (tester) async {
      await h.fill(tester);
      SharedPreferences.setMockInitialValues(aiTestConsent);
      final analyzer = FakeAnalyzer([
        analysis([mia()], title: 'Room')
      ]);
      await h.pump(tester, const Size(390, 844), const ImagesTab(),
          extra: [drawingAnalyzerProvider.overrideWithValue(analyzer)]);
      // Not analysed yet: no "AI results" in its menu.
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      expect(find.byKey(const ValueKey('drawingAiResults')), findsNothing);
      await h.tapKey(tester, 'drawingAnalyze');
      await h.tapKey(tester, 'aiAnalyzeConfirm');
      await h.tapKey(tester, 'aiAnalyzeCheck');
      expect(find.byKey(const ValueKey('aiResultsPages')), findsOneWidget);
      expect(undo('title'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
