// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import '../../../support/finding.dart';
import '../../../support/real_io.dart';
import 'library_tab_harness.dart';

/// Pick mode on the Figures and the Pictures tab (plan library-filter-sort, Decision 6): a
/// long press or "Pick" starts it, one bar acts on all picked.
void main() {
  final h = LibraryTabHarness.install();

  ResourceUse story(String id, String title) =>
      ResourceUse(ResourceRef(ResourceKind.story, id), title);
  ResourceUse stageSet(String id, String title) =>
      ResourceUse(ResourceRef(ResourceKind.stageSet, id), title);
  ResourceRef figure(String name) =>
      ResourceRef(ResourceKind.figure, h.figures[name]!.id.value);

  Future<void> tapFigure(WidgetTester tester, String name,
      {bool long = false}) async {
    final tile = find.byKey(ValueKey('figure-${h.figures[name]!.id.value}'));
    await tester.scrollUntilVisible(tile, 100,
        scrollable: h.scrollableOf('libraryFigures'));
    final at = tester.getTopLeft(tile) + const Offset(24, 24);
    long ? await tester.longPressAt(at) : await tester.tapAt(at);
    await h.settle(tester);
  }

  Future<List<String>> tagsOf(WidgetTester tester, String name) async =>
      (await tester.runAsync(() => h.library.figure(h.figures[name]!.id)))!
          .tags;

  /// Waits until the picked pictures are deleted: one after another, each with its row and its
  /// files (real I/O), and nothing on screen says it is under way; then the bar goes (PR #297:
  /// the second picture was still there when the library was read).
  Future<void> picturesDeleted(WidgetTester tester) => pumpUntilRealIo(tester,
      () => find.byKey(const ValueKey('imagesPickBar')).evaluate().isEmpty,
      what: 'the picked pictures to be deleted and the bar to go');

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'figures: a long press picks, "All" and "None", tags for all picked '
        '($label, $locale)', (tester) async {
      await h.fillForViews(tester);
      await tester.runAsync(
          () => h.library.setFigureTags(h.figures['Mia']!.id, ['Castle']));
      await h.pump(tester, size, const FiguresTab(), locale: locale);
      expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing);
      // No story door here: the tab still offers "Pick".
      expect(find.byKey(const ValueKey('figuresPickForStory')), findsNothing);
      expect(find.byKey(const ValueKey('figuresPick')), findsOneWidget);

      await tapFigure(tester, 'Mia', long: true);
      expect(find.byKey(const ValueKey('figuresPickBar')), findsOneWidget);
      expect(find.byKey(ValueKey('figurePicked-${h.figures['Mia']!.id.value}')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('figureSheet')), findsNothing);
      expect(find.byKey(const ValueKey('figuresMakeStory')), findsNothing,
          reason: 'no story door, no story action');
      await tapFigure(tester, 'Fox');
      expect(actionLabel(tester, 'figuresPickDelete'),
          locale == 'en' ? 'Delete (2)' : 'Löschen (2)');

      // "All" picks every figure shown (a background can't be picked), "None" none.
      await h.tapKey(tester, 'pickBarAll');
      expect(actionLabel(tester, 'figuresPickDelete'), contains('(4)'));
      await h.tapKey(tester, 'pickBarNone');
      expect(actionEnabled(tester, 'figuresPickTag'), isFalse);
      expect(actionEnabled(tester, 'figuresPickDelete'), isFalse);

      // Tags for two: a suggested one and a typed one; what they had stays.
      await tapFigure(tester, 'Mia');
      await tapFigure(tester, 'Ball');
      await h.tapKey(tester, 'figuresPickTag');
      expect(find.byKey(const ValueKey('tagsToAddDialog')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('tagsToAddField')), 'Knights');
      await tester.pump();
      await h.tapKey(tester, 'tagsToAddOk');
      expect(await tagsOf(tester, 'Mia'), ['Castle', 'Knights']);
      expect(await tagsOf(tester, 'Ball'), ['Knights']);
      expect(await tagsOf(tester, 'Fox'), isEmpty);
      expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing,
          reason: 'done: picking ends');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('figures: starting and ending pick mode keeps the list in place',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(844, 390), const FiguresTab(),
        locale: 'en');
    final position = tester
        .state<ScrollableState>(h.scrollableOf('libraryFigures'))
        .position;
    position.jumpTo(position.maxScrollExtent);
    await h.settle(tester);
    final at = position.pixels;
    expect(at, greaterThan(100));
    final shown = find
        .byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('figure-'))
        .hitTestable();
    await tester.longPress(shown.last);
    await h.settle(tester);
    expect(find.byKey(const ValueKey('figuresPickBar')), findsOneWidget);
    expect(
        tester
            .state<ScrollableState>(h.scrollableOf('libraryFigures'))
            .position
            .pixels,
        at,
        reason: 'the list did not jump to its start');
    await h.tapKey(tester, 'pickBarDone');
    expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing);
    expect(
        tester
            .state<ScrollableState>(h.scrollableOf('libraryFigures'))
            .position
            .pixels,
        greaterThan(0));
  });

  testWidgets(
      'figures: a figure that already carries the most tags keeps them, and '
      'the tab says that not every tag was added', (tester) async {
    await h.fillForViews(tester);
    final full = [for (var i = 10; i < 30; i++) 'tag $i'];
    await tester
        .runAsync(() => h.library.setFigureTags(h.figures['Mia']!.id, full));
    await h.pump(tester, const Size(390, 844), const FiguresTab(),
        locale: 'en');
    await h.tapKey(tester, 'figuresPick');
    await tapFigure(tester, 'Mia');
    await tapFigure(tester, 'Fox');
    await h.tapKey(tester, 'figuresPickTag');
    await tester.enterText(
        find.byKey(const ValueKey('tagsToAddField')), 'Knights');
    await tester.pump();
    await h.tapKey(tester, 'tagsToAddOk');
    expect(await tagsOf(tester, 'Fox'), ['Knights']);
    expect(await tagsOf(tester, 'Mia'), full);
    expect(
        find.text('One of them already carries 20 tags: not every tag was '
            'added to it.'),
        findsOneWidget);
  });

  testWidgets(
      'figures: deleting several asks the parent once and names every user '
      'once', (tester) async {
    await h.fillForViews(tester);
    // The pictures' backgrounds are painted again after a delete and show in the tab: a
    // picture that can be read.
    h.remover.painted = libraryRealJpeg;
    final usage = FakeUsage({
      figure('Fox'): [story('a', 'Dragon trip'), stageSet('m', 'Meadow')],
      figure('Mia'): [story('a', 'Dragon trip')],
    });
    await h.pump(tester, const Size(390, 844), const FiguresTab(),
        locale: 'en', figureUsage: usage);
    await h.tapKey(tester, 'figuresPick');
    await tapFigure(tester, 'Fox');
    await tapFigure(tester, 'Mia');
    await h.tapKey(tester, 'figuresPickDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    expect(find.text('Delete these 2 figures?'), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
            .data,
        'Used in “Dragon trip” and “Meadow”.');
    // A wrong answer deletes nothing.
    await h.answerGate(tester, right: false);
    expect(await tester.runAsync(() => h.library.figure(h.figures['Fox']!.id)),
        isNotNull);
    await h.answerGate(tester);
    for (final name in ['Fox', 'Mia']) {
      // One after another, each with real I/O in the test's zone: pumping lets it go on.
      final watch = Stopwatch()..start();
      while (watch.elapsed < const Duration(seconds: 10) &&
          await tester.runAsync(() => h.library.figure(h.figures[name]!.id)) !=
              null) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(await tester.runAsync(() => h.library.figure(h.figures[name]!.id)),
          isNull,
          reason: name);
    }
    await h.settle(tester);
    expect(await tester.runAsync(() => h.library.figure(h.figures['Ball']!.id)),
        isNotNull);
    expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing);
  });

  testWidgets('figures: nothing is deleted while their users are unknown',
      (tester) async {
    await h.fillForViews(tester);
    await h.pump(tester, const Size(390, 844), const FiguresTab(),
        locale: 'en', figureUsage: const UnwiredResourceUsage());
    await h.tapKey(tester, 'figuresPick');
    await tapFigure(tester, 'Fox');
    await h.tapKey(tester, 'figuresPickDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsNothing);
    expect(find.textContaining("Couldn't check where this is used"),
        findsOneWidget);
    expect(await tester.runAsync(() => h.library.figure(h.figures['Fox']!.id)),
        isNotNull);
  });

  for (final (size, label) in librarySizes) {
    testWidgets(
        'pictures: a long press picks; deleting several asks once and names '
        'the users of the pictures and their figures once ($label)',
        (tester) async {
      await h.fillForViews(tester);
      final usage = FakeUsage({
        ResourceRef(ResourceKind.drawing, h.sheet.id.value): [
          story('a', 'Dragon trip')
        ],
        figure('Fox'): [story('a', 'Dragon trip'), stageSet('m', 'Meadow')],
        figure('Mia'): [stageSet('m', 'Meadow')],
      });
      await h.pump(tester, size, const ImagesTab(),
          locale: 'en', figureUsage: usage);
      await tester
          .longPress(find.byKey(ValueKey('openDrawing-${h.sheet.id.value}')));
      await h.settle(tester);
      expect(find.byKey(const ValueKey('imagesPickBar')), findsOneWidget);
      expect(find.byKey(const ValueKey('imagesMakeStageSet')), findsNothing,
          reason: 'no stage set door, no stage set action');
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      await h.tapKey(tester, 'imagesPickDelete');
      expect(find.text('Delete these 2 pictures with their figures?'),
          findsOneWidget);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
              .data,
          'Used in “Dragon trip” and “Meadow”.');
      await h.answerGate(tester);
      await picturesDeleted(tester);
      expect(await tester.runAsync(h.library.drawings), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'pictures: the last picture deleted while the tab is grouped: the scan '
      'tile is back', (tester) async {
    await h.fillForViews(tester);
    await h.pump(tester, const Size(390, 844), const ImagesTab(),
        locale: 'en', figureUsage: FakeUsage({}));
    await groupBy(tester, 'day', settle: h.settle);
    expect(find.byKey(const ValueKey('imagesScan')), findsNothing);
    await h.tapKey(tester, 'imagesSelectSeveral');
    await h.tapKey(tester, 'pickBarAll');
    await h.tapKey(tester, 'imagesPickDelete');
    await h.answerGate(tester);
    await picturesDeleted(tester);
    expect(await tester.runAsync(h.library.drawings), isEmpty);
    await h.settle(tester);
    // The grouping is kept for the app run; the empty tab still offers the scan.
    expect(find.byKey(const ValueKey('imagesScan')), findsOneWidget);
    expect(find.byKey(const ValueKey('libraryNoImages')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pictures: nothing is deleted while their users are unknown',
      (tester) async {
    await h.fillForViews(tester);
    await h.pump(tester, const Size(1024, 1366), const ImagesTab(),
        locale: 'en', figureUsage: const UnwiredResourceUsage());
    await h.tapKey(tester, 'imagesSelectSeveral');
    await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
    await h.tapKey(tester, 'imagesPickDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsNothing);
    expect(await tester.runAsync(h.library.drawings), hasLength(2));
  });
}
