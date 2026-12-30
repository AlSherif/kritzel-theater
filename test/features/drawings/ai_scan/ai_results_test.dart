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
import 'package:kritzel_theater/features/drawings/library/domain/figure_deleter.dart'
    show FigureDeleter;
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart'
    show figureDeleterProvider;
import 'package:kritzel_theater/features/drawings/library_tabs/presentation/figure_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import 'fake_analyzer.dart';
import '../library_tabs/library_tab_harness.dart';
import '../../../support/real_io.dart';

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

  Finder redo(String field) => find.byKey(ValueKey('fieldRedo-$field'));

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

    for (final (size, label) in librarySizes) {
      testWidgets(
          'undo turns into a redo to the AI\'s value and back; a hand edit '
          'ends both ($label)', (tester) async {
        await h.fill(tester);
        await analyse(tester);
        final l10n = lookupAppLocalizations(const Locale('en'));
        await h.pump(tester, size, const FiguresTab());
        final girl = h.figures['Mia']!;
        await h.tapKey(tester, 'figure-${girl.id.value}');

        // The name: undo, redo, undo again.
        expect(redo('name'), findsNothing);
        await h.tapKey(tester, 'fieldUndo-name');
        expect(undo('name'), findsNothing);
        expect(redo('name'), findsOneWidget);
        expect(
            tester.widget<IconButton>(redo('name')).tooltip, l10n.aiFieldRedo);
        await h.tapKey(tester, 'fieldRedo-name');
        expect(nameShown(tester), 'Mira');
        expect((await stored(tester, girl)).name, 'Mira');
        expect(redo('name'), findsNothing);
        expect(undo('name'), findsOneWidget);
        await h.tapKey(tester, 'fieldUndo-name');
        expect(nameShown(tester), 'Mia');
        expect(redo('name'), findsOneWidget);
        // A hand edit to another name ends both.
        await tester.enterText(
            find.byKey(const ValueKey('figureName')), 'Lena');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await h.settle(tester);
        expect(undo('name'), findsNothing);
        expect(redo('name'), findsNothing);

        // The role with "makes sounds".
        await h.tapKey(tester, 'fieldUndo-role');
        expect(redo('role'), findsOneWidget);
        await h.tapKey(tester, 'fieldRedo-role');
        var figure = await stored(tester, girl);
        expect((figure.defaultRole, figure.makesSounds),
            (DefaultRole.movable, false));
        expect(undo('role'), findsOneWidget);
        expect(redo('role'), findsNothing);

        // A description field.
        await h.tapKey(tester, 'fieldUndo-what');
        expect((await description(tester, girl))!.what, isNull);
        expect(redo('what'), findsOneWidget);
        await h.tapKey(tester, 'fieldRedo-what');
        expect((await description(tester, girl))!.what, 'girl');
        expect(
            tester
                .widget<TextField>(find.byKey(const ValueKey('figureWhat')))
                .controller!
                .text,
            'girl');
        expect(undo('what'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await h.closeSheet(tester);

        // Opened again: the redo is the family's pick of the AI's value, no undo then.
        await h.tapKey(tester, 'figure-${girl.id.value}');
        expect(undo('what'), findsNothing);
        expect(redo('what'), findsNothing);
        await h.closeSheet(tester);
      });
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

    /// The widgets of [key] on the page in view (scrolled up or down).
    List<T> allInView<T extends Widget>(WidgetTester tester, String key) {
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      final all = find.byKey(ValueKey(key));
      return [
        for (final element in all.evaluate())
          if (tester.getCenter(find.byElementPredicate((e) => e == element))
              case Offset(:final dx) when dx >= 0 && dx <= width)
            element.widget as T
      ];
    }

    T inView<T extends Widget>(WidgetTester tester, String key) =>
        allInView<T>(tester, key).single;

    String shownHeading(WidgetTester tester) =>
        inView<Text>(tester, 'aiResultsHeading').data!;

    String shownName(WidgetTester tester) =>
        inView<TextField>(tester, 'figureName').controller!.text;

    /// Confirms "back to the background" for the figure in view and waits until its page has
    /// gone. The delete is real I/O without a spinner, so a settle of a fixed number of quiet
    /// rounds can end before it on a loaded runner (the flaky "Picture 2" vs. "Figure 1 of 1",
    /// and a figure still stored).
    Future<void> confirmToBackground(WidgetTester tester) async {
      final name = shownName(tester);
      await h.tapKey(tester, 'notAFigureYes');
      await pumpUntilRealIo(
          tester,
          () => !allInView<TextField>(tester, 'figureName')
              .any((field) => field.controller!.text == name),
          what: "$name's page to go");
      await h.settle(tester);
    }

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
          await h.openMore(tester);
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
          // Back on the page it was started from (plan item-pages-and-links).
          expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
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
          // The flow started with both pictures on top of the pager, which stays (plan
          // exploration-fixes, U28).
          expect(find.byKey(const ValueKey('aiResultsEnd')), findsOneWidget);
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
          expect(find.byKey(const ValueKey('hint-aiResults')), findsOneWidget);
          expect(find.byTooltip(l10n.hintAgain), findsOneWidget);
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

    for (final (size, label) in librarySizes) {
      testWidgets(
          'a figure goes back into the background after a plain confirmation: '
          'the next page shows, the plate is painted again ($label)',
          (tester) async {
        await h.fill(tester);
        // The AI sees every figure (only figures it found can go back).
        FigureFinding seen(String name, int x, int height) => FigureFinding(
            box: NormRect(
                x / 300, 10 / 200, (x + 40) / 300, (10 + height) / 200),
            name: name);
        await tester.runAsync(() async {
          await h.library.applyAnalysis(
              h.room.id,
              analysis([
                mia(),
                seen('Tree', 80, 180),
                seen('House', 160, 100),
              ], title: 'In the room'));
          await h.library.applyAnalysis(h.sheet.id,
              analysis([seen('Sun', 10, 60), seen('Ball', 10, 30)]));
        });
        final l10n = lookupAppLocalizations(const Locale('en'));
        await h.pump(tester, size, AiResultsPager(drawings: [h.room, h.sheet]));
        Future<Figure?> figure(String name) => tester
            .runAsync<Figure?>(() => h.library.figure(h.figures[name]!.id));
        Future<void> paintedOnce(int calls) async {
          for (var i = 0; i < 200 && h.remover.calls < calls; i++) {
            await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)));
          }
          // Settled: no repaint beyond the one per figure.
          await h.settle(tester);
          expect(h.remover.calls, calls);
        }

        // Mia, figure 1 of 3: "No" keeps her.
        await next(tester);
        expect(shownHeading(tester), l10n.aiResultsFigure(1, 3));
        await h.tapKey(tester, 'aiResultsToBackground');
        expect(find.byKey(const ValueKey('notAFigureDialog')), findsOneWidget);
        expect(find.byKey(const ValueKey('parentGate')), findsNothing,
            reason: 'a correction of the scan: no parent gate');
        await h.tapKey(tester, 'notAFigureNo');
        expect(await figure('Mia'), isNotNull);
        expect(shownHeading(tester), l10n.aiResultsFigure(1, 3));
        expect(h.remover.calls, 0);

        // "Yes": she goes, the room's plate is painted again once, the tree follows.
        final miaFinding =
            (await tester.runAsync(() => h.library.analysis(h.room.id)))!
                .applied
                .of(h.figures['Mia']!.id)!
                .finding;
        await h.tapKey(tester, 'aiResultsToBackground');
        await confirmToBackground(tester);
        expect(await figure('Mia'), isNull);
        // Her finding is rejected: the cut assist never offers it again (plan
        // exploration-fixes, Decision 1).
        final record =
            (await tester.runAsync(() => h.library.analysis(h.room.id)))!;
        expect(record.rejectedFindings, [miaFinding]);
        expect(record.unmatchedFindings, isNot(contains(miaFinding)));
        expect(record.findingsToCut(), isNot(contains(miaFinding)));
        await paintedOnce(1);
        // The tree and the house painted out, not Mia.
        expect([for (final c in h.remover.last) c.box.x],
            unorderedEquals([80, 160]));
        expect(shownHeading(tester), l10n.aiResultsFigure(1, 2));
        expect(shownName(tester), 'Tree');

        // The room's last figure (the house): the sheet's picture follows.
        await next(tester);
        expect(shownHeading(tester), l10n.aiResultsFigure(2, 2));
        await h.tapKey(tester, 'aiResultsToBackground');
        await confirmToBackground(tester);
        expect(await figure('House'), isNull);
        await paintedOnce(2);
        expect(shownHeading(tester), l10n.aiScanPicture(2));

        // The very last page (the ball): the page before it shows.
        await next(tester);
        await next(tester);
        expect(shownHeading(tester), l10n.aiResultsFigure(2, 2));
        expect(shownName(tester), 'Ball');
        await h.tapKey(tester, 'aiResultsToBackground');
        await confirmToBackground(tester);
        expect(await figure('Ball'), isNull);
        expect(shownHeading(tester), l10n.aiResultsFigure(1, 1));
        expect(shownName(tester), 'Sun');

        // The room's last figure: its picture page stays.
        await h.tapKey(tester, 'aiResultsPrevious');
        await h.tapKey(tester, 'aiResultsPrevious');
        expect(shownHeading(tester), l10n.aiResultsFigure(1, 1));
        expect(shownName(tester), 'Tree');
        await h.tapKey(tester, 'aiResultsToBackground');
        await confirmToBackground(tester);
        expect(await figure('Tree'), isNull);
        expect(shownHeading(tester), l10n.aiScanPicture(2));
        await h.tapKey(tester, 'aiResultsPrevious');
        expect(shownHeading(tester), l10n.aiScanPicture(1));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'every cut-out has "Not a figure", one the AI didn\'t find as well '
        '(owner, 2026-12-25)', (tester) async {
      await h.fill(tester);
      await analyse(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));
      await h.pump(
          tester, librarySizes.first.$1, AiResultsPager(drawings: [h.room]));
      await next(tester);
      expect(shownName(tester), 'Mira');
      expect(allInView<Widget>(tester, 'aiResultsToBackground'), hasLength(1),
          reason: 'Mia, matched by the AI');
      expect(find.text(l10n.notAFigure), findsWidgets);
      // The tree: the AI didn't match it.
      await next(tester);
      expect(shownName(tester), 'Tree');
      expect(allInView<Widget>(tester, 'aiResultsToBackground'), hasLength(1));
    });

    testWidgets('a failed delete keeps the page and says so', (tester) async {
      await h.fill(tester);
      await analyse(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));
      await h.pump(
          tester, librarySizes.first.$1, AiResultsPager(drawings: [h.room]),
          extra: [figureDeleterProvider.overrideWithValue(_FailingDeleter())]);
      await next(tester);
      await h.tapKey(tester, 'aiResultsToBackground');
      await h.tapKey(tester, 'notAFigureYes');
      expect(find.text(l10n.actionFailed), findsOneWidget);
      expect(shownHeading(tester), l10n.aiResultsFigure(1, 3));
    });

    for (final (size, label) in librarySizes) {
      testWidgets(
          'back goes to the previous page and leaves on the first; Done leaves '
          'from any page ($label)', (tester) async {
        await h.fill(tester);
        await analyse(tester);
        final l10n = lookupAppLocalizations(const Locale('en'));
        await h.pump(
            tester,
            size,
            Builder(
                builder: (context) => TextButton(
                    key: const ValueKey('openPager'),
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) =>
                                AiResultsPager(drawings: [h.room]))),
                    child: const Text('open'))));
        Future<void> back() async {
          await tester.tap(find.byType(BackButton));
          await h.settle(tester);
        }

        await h.tapKey(tester, 'openPager');
        await next(tester);
        await next(tester);
        expect(shownHeading(tester), l10n.aiResultsFigure(2, 3));
        // The app bar's back arrow.
        await back();
        expect(shownHeading(tester), l10n.aiResultsFigure(1, 3));
        // The system back.
        await tester.binding.handlePopRoute();
        await h.settle(tester);
        expect(shownHeading(tester), l10n.aiResultsPicture);
        // On the first page back leaves.
        await back();
        expect(find.byKey(const ValueKey('aiResultsPages')), findsNothing);
        // "Done" leaves from a later page.
        await h.tapKey(tester, 'openPager');
        await next(tester);
        await h.tapKey(tester, 'aiResultsDone');
        expect(find.byKey(const ValueKey('aiResultsPages')), findsNothing);
        expect(find.byKey(const ValueKey('openPager')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'with "then", "Done" goes on to that screen in the pager\'s '
        'place', (tester) async {
      await h.fill(tester);
      await analyse(tester);
      await h.pump(
          tester,
          librarySizes.first.$1,
          AiResultsPager(
              drawings: [h.room],
              then: (_) => const Scaffold(
                  key: ValueKey('whatNextStandIn'), body: Text('next'))));
      await h.tapKey(tester, 'aiResultsDone');
      expect(find.byKey(const ValueKey('whatNextStandIn')), findsOneWidget);
      expect(find.byKey(const ValueKey('aiResultsPages')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a picture\'s field: undo, redo, undo', (tester) async {
      await h.fill(tester);
      await analyse(tester);
      await h.pump(
          tester, librarySizes.first.$1, AiResultsPager(drawings: [h.room]));
      Future<String?> title() async =>
          (await tester.runAsync(() => h.library.drawingMetadata(h.room.id)))!
              .description!
              .title;
      await h.tapKey(tester, 'fieldUndo-title');
      expect(await title(), isNull);
      expect(undo('title'), findsNothing);
      await h.tapKey(tester, 'fieldRedo-title');
      expect(await title(), 'In the room');
      expect(redo('title'), findsNothing);
      await h.tapKey(tester, 'fieldUndo-title');
      expect(await title(), isNull);
      expect(redo('title'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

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
      await h.openMore(tester);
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

/// Deletes nothing: every delete fails.
class _FailingDeleter implements FigureDeleter {
  @override
  Future<void> delete(Figure figure) async => throw StateError('failed');

  @override
  Future<void> putBackIntoBackground(Figure figure) async =>
      throw StateError('failed');
}
