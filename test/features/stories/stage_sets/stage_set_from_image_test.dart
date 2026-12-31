// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_figures.dart'
    show BalanceTuning;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_plates.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart'
    show takenOutFigures;
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart'
    show StageSetLibrary;
import 'package:material_ui/material_ui.dart';

import '../../../support/whole_title.dart';
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();
  // Plates are shown on the editor's stage: paint them as real JPEGs.
  setUp(() => h.remover.painted = libraryRealJpeg);

  /// Opens [page] from a start page (so it can be left), at [size].
  Future<void> open(WidgetTester tester, Size size, Widget page,
      {String? locale}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openPage'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => page)),
                child: const Text('open'))),
        locale: locale);
    await h.tapKey(tester, 'openPage');
  }

  /// Runs "make a stage set" on [images] from a start page, at [size].
  Future<void> run(WidgetTester tester, Size size, List<DrawingId> images,
      {String? locale}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openPage'),
                onPressed: () => makeStageSetFromImages(context, images),
                child: const Text('open'))),
        locale: locale);
    await h.tapKey(tester, 'openPage');
  }

  Future<List<Figure>> platesOf(WidgetTester tester, DrawingId drawing) async {
    final figures = (await tester.runAsync(
        () => h.library.figures(drawing: drawing, withPlates: true)))!;
    return [
      for (final f in figures)
        if (f.isPlate) f
    ];
  }

  Future<List<StageSet>> stageSets(WidgetTester tester) async =>
      (await tester.runAsync(() => h.stageSets.stageSets()))!;

  /// Taps the figure [name] in the picture, near its lower edge: the fixture's Sun lies
  /// around the Ball, whose lower edge runs through the Sun's middle.
  Future<void> toggle(WidgetTester tester, String name) async {
    final target = find
        .byKey(ValueKey('chooserFigure-${h.figures[name]!.id.value}'))
        .first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester
        .tapAt(tester.getRect(target).bottomCenter - const Offset(0, 6));
    await h.settle(tester);
  }

  /// Leaves the top page with the app bar's back button, discarding unsaved changes if asked.
  Future<void> leave(WidgetTester tester) async {
    await tester.tap(backMark());
    await h.settle(tester);
    final discard = find.byKey(const ValueKey('stageSetLeaveDiscard'));
    if (discard.evaluate().isNotEmpty) {
      await tester.tap(discard);
      await h.settle(tester);
    }
    // The editor tidies up its plates after it is gone (real I/O).
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'two parts taken out: a plate without them, the parts at their places '
        'with their default roles; leaving unsaved deletes the plate ($label)',
        (tester) async {
      await h.fill(tester);
      await run(tester, size, [h.room.id]);
      expect(find.byKey(const ValueKey('figureChooser')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('hint-stageSetFromImage')), findsOneWidget);
      // Nothing is taken out at first, and that is a choice too: the whole image as background.
      expect(actionEnabled(tester, 'fromImageNext'), isTrue);
      await toggle(tester, 'Mia');
      await toggle(tester, 'Tree');
      // The preview paints just those out.
      expect({for (final c in h.remover.last) c.box},
          {h.figures['Mia']!.box, h.figures['Tree']!.box});
      expect(find.byKey(const ValueKey('fromImagePreview')), findsOneWidget);
      await h.tapKey(tester, 'fromImageNext');

      final [plate] = await platesOf(tester, h.room.id);
      expect(plate.plate,
          ChosenRemoved({h.figures['Mia']!.id, h.figures['Tree']!.id}));
      expect(find.byType(StageSetEditorScreen), findsOneWidget);
      expect(saying('New stage set'), findsOneWidget);
      final screen = _screenOf(tester);
      expect((screen.base as PlateScreenBase).plate.id, plate.id.value);
      // The larger Tree behind Mia; the fixed Tree became movable.
      final [tree, mia] = screen.figures;
      expect((tree.figure.id, tree.role, tree.makesSounds, tree.name),
          (h.figures['Tree']!.id.value, StageRole.movable, false, 'Tree'));
      expect((mia.figure.id, mia.role, mia.makesSounds, mia.name),
          (h.figures['Mia']!.id.value, StageRole.actor, true, 'Mia'));
      // Where it was drawn; the only actor stands at the largest balanced height (plan
      // figure-balancing: drawn at 0.6 of the stage).
      final place = originalPlace(h.room, h.figures['Mia']!);
      expect((mia.x, mia.y), (place.x, place.y));
      expect(place.scale * StageFrame.figureHeightShare, closeTo(0.6, 1e-9));
      expect(mia.scale * StageFrame.figureHeightShare,
          closeTo(BalanceTuning.maxHeight, 1e-9));
      expect(find.byKey(const ValueKey('stageSetChangeWhatStays')),
          findsOneWidget);

      await leave(tester);
      expect(find.byType(StageSetEditorScreen), findsNothing);
      expect(await platesOf(tester, h.room.id), isEmpty,
          reason: 'the unsaved plate is deleted');
      expect(await stageSets(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('saving keeps the plate; "Change what stays" swaps it ($label)',
        (tester) async {
      await h.fill(tester);
      await run(tester, size, [h.room.id]);
      await toggle(tester, 'Mia');
      await h.tapKey(tester, 'fromImageNext');
      final [first] = await platesOf(tester, h.room.id);

      // Change what stays before saving: Mia stays taken out, the House comes out too.
      await h.tapKey(tester, 'stageSetChangeWhatStays');
      expect(find.byType(StageSetFromImageScreen), findsOneWidget);
      expect(actionEnabled(tester, 'fromImageNext'), isTrue,
          reason: 'Mia is preselected');
      await toggle(tester, 'House');
      await h.tapKey(tester, 'fromImageNext');
      expect(find.byType(StageSetFromImageScreen), findsNothing);
      final [second] = await platesOf(tester, h.room.id);
      expect(second.id, isNot(first.id),
          reason: 'the replaced unsaved plate is deleted at once');
      expect(second.plate,
          ChosenRemoved({h.figures['Mia']!.id, h.figures['House']!.id}));
      var screen = _screenOf(tester);
      expect((screen.base as PlateScreenBase).plate.id, second.id.value);
      expect([for (final f in screen.figures) f.name], ['Mia', 'House'],
          reason: 'Mia is not added twice; the House comes in movable');
      expect(screen.figures.last.role, StageRole.movable);

      await tester.enterText(
          find.byKey(const ValueKey('stageSetTitle')), 'My room');
      await h.save(tester);
      final [set] = await stageSets(tester);
      expect(set.title, 'My room');
      expect((set.screens.single.base as PlateScreenBase).plate.id,
          second.id.value);
      expect([
        for (final p in await platesOf(tester, h.room.id)) p.id
      ], [
        second.id
      ], reason: 'a saved stage set keeps its plate');

      // The flow ended on the stage set's page (plan item-pages-and-links).
      expect(find.byKey(const ValueKey('stageSetPage')), findsOneWidget);
      await h.closeSheet(tester);
      // Editing the saved stage set: the stored set still uses the old plate until saved.
      await open(tester, size, StageSetEditorScreen(stageSet: set));
      await h.tapKey(tester, 'stageSetChangeWhatStays');
      await toggle(tester, 'House');
      await h.tapKey(tester, 'fromImageNext');
      final plates = await platesOf(tester, h.room.id);
      expect(plates, hasLength(2), reason: 'the stored set uses the old one');
      final third = plates.firstWhere((p) => p.id != second.id);
      screen = _screenOf(tester);
      expect((screen.base as PlateScreenBase).plate.id, third.id.value);
      expect(third.plate, ChosenRemoved({h.figures['Mia']!.id}));
      expect([for (final f in screen.figures) f.name], ['Mia'],
          reason: 'the House went back into the background');
      await h.save(tester);
      expect(
          [for (final p in await platesOf(tester, h.room.id)) p.id], [third.id],
          reason: 'after saving the old plate is unused and deleted');
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets('the title and the image count are shown whole ($label)',
        (tester) async {
      await h.fill(tester);
      await run(tester, size, [h.sheet.id, h.room.id], locale: 'de');
      expect(saying('Bild 1 von 2'), findsOneWidget);
      expectWholeHeading(tester, 'Kulisse aus einem Bild');
    });
  }

  testWidgets(
      'the two-line title row and the screen fit at text scale 2.0 on a phone',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await h.fill(tester);
    await run(tester, const Size(390, 844), [h.sheet.id, h.room.id],
        locale: 'de');
    final err = tester.takeException();
    expect(err, isNull, reason: 'no overflow');
    // The image count stands under the heading, whole on the screen.
    final count = tester.getRect(saying('Bild 1 von 2'));
    expect(count.left >= 0 && count.right <= 390, isTrue, reason: '$count');
    expectWholeHeading(tester, 'Kulisse aus einem Bild');
  });

  testWidgets('every part taken out reuses the automatic plate, never deleted',
      (tester) async {
    await h.fill(tester);
    final auto = (await tester.runAsync(
        () => BackgroundPlates(h.library, h.remover).refresh(h.room.id)))!;
    await run(tester, const Size(390, 844), [h.room.id], locale: 'de');
    expect(saying('Kulisse aus einem Bild'), findsOneWidget);
    await h.tapKey(tester, 'fromImageTakeAll');
    await h.tapKey(tester, 'fromImageNext');
    final screen = _screenOf(tester);
    expect((screen.base as PlateScreenBase).plate.id, auto.id.value);
    expect(screen.figures, hasLength(3));
    await leave(tester);
    expect(
        [for (final p in await platesOf(tester, h.room.id)) p.id], [auto.id]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a plate from the library that the editor did not make stays until a '
      'save', (tester) async {
    await h.fill(tester);
    final kept = (await tester.runAsync(() =>
        BackgroundPlates(h.library, h.remover)
            .makePlate(h.room.id, {h.figures['Tree']!.id})))!;
    await open(tester, const Size(1366, 1024), const StageSetEditorScreen());
    await h.tapKey(tester, 'stageSetBase-${kept.id.value}');
    await h.tapKey(tester, 'stageSetChangeWhatStays');
    await toggle(tester, 'Mia');
    await h.tapKey(tester, 'fromImageNext');
    var plates = await platesOf(tester, h.room.id);
    expect(plates, hasLength(2), reason: 'the picked plate is not deleted');
    expect(
        [for (final f in _screenOf(tester).figures) f.name], ['Tree', 'Mia']);
    await leave(tester);
    plates = await platesOf(tester, h.room.id);
    expect([for (final p in plates) p.id], [kept.id],
        reason: 'only the plate made in the editor is deleted');
  });

  testWidgets(
      '"Keep all" puts every part back; then the whole image becomes the '
      'background with nobody placed', (tester) async {
    await h.fill(tester);
    await run(tester, const Size(1366, 1024), [h.room.id]);
    await h.tapKey(tester, 'fromImageTakeAll');
    await h.tapKey(tester, 'fromImageKeepAll');
    expect(
        tester
            .widget<DrawingFigureChooser>(find.byType(DrawingFigureChooser))
            .marked,
        isEmpty);
    await h.tapKey(tester, 'fromImageNext');
    expect(find.byType(StageSetEditorScreen), findsOneWidget);
    final [plate] = await platesOf(tester, h.room.id);
    expect(plate.plate, ChosenRemoved(const []));
    expect(find.byKey(const ValueKey('stageSetLive-0')), findsNothing);
    // The fixture images are not real images: drop their decoding errors.
    tester.takeException();
  });

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'a picture without cut-outs offers "Find the figures"; back with the '
        "AI's draft preselected ($label, $locale)", (tester) async {
      await h.fill(tester);
      final blank =
          (await tester.runAsync(() => h.library.addDrawing(libraryTestJpeg)))!;
      await h.pump(
          tester,
          size,
          Builder(
              builder: (context) => TextButton(
                  key: const ValueKey('openPage'),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              StageSetFromImageScreen(drawing: blank.id))),
                  child: const Text('open'))),
          locale: locale,
          extra: [
            aiAccountConnectedProvider.overrideWith((ref) async => false)
          ]);
      await h.tapKey(tester, 'openPage');
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(saying(l10n.fromImageNoParts), findsOneWidget);
      final button = find.byKey(const ValueKey('fromImageFindFigures'));
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      await h.tapKey(tester, 'fromImageFindFigures');
      // The same "Find figures" as at the end of a scan; without an account no switch.
      expect(find.byKey(const ValueKey('findFiguresStep')), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-scan.done')), findsOneWidget);
      expect(saying(l10n.findFiguresTitle), findsWidgets);
      expect(find.byKey(const ValueKey('scanReviewFigures')), findsOneWidget);
      expect(find.byKey(const ValueKey('findFiguresWithAi')), findsNothing);
      // Meanwhile the scan and the review found and cut a cat and a tree.
      await tester.runAsync(() async {
        await h.library.applyAnalysis(
            blank.id,
            DrawingAnalysis(
                formatVersion: 2,
                model: 'test/model',
                language: 'en',
                drawing: DrawingFindings(title: 'Garden'),
                figures: const []));
        await h.library.saveFigures(blank.id, [
          h.draft(DefaultRole.actor, 'Cat'),
          h.draft(DefaultRole.fixed, 'Tree', x: 80),
        ]);
      });
      await tester.tap(backMark());
      await h.settle(tester);
      final chooser = tester
          .widget<DrawingFigureChooser>(find.byType(DrawingFigureChooser));
      expect(chooser.figures.map((f) => f.name), ['Cat', 'Tree']);
      expect(chooser.marked, {chooser.figures.first.id},
          reason: 'the actor is taken out, the scenery stays painted');
      expect(find.byKey(const ValueKey('fromImageAiChose')), findsOneWidget);
      expect(find.byKey(const ValueKey('fromImageFindFigures')), findsNothing);
      // The fixture images are not real images: drop their decoding errors.
      tester.takeException();
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'two images make one stage set: a scene each, joined to the right '
        '($label)', (tester) async {
      await h.fill(tester);
      await run(tester, size, [h.sheet.id, h.room.id]);
      expect(saying('Picture 1 of 2'), findsOneWidget);
      await toggle(tester, 'Ball');
      await h.tapKey(tester, 'fromImageNext');
      expect(find.byType(StageSetEditorScreen), findsNothing);
      expect(saying('Picture 2 of 2'), findsOneWidget);
      await toggle(tester, 'Mia');
      await h.tapKey(tester, 'fromImageNext');
      expect(find.byType(StageSetEditorScreen), findsOneWidget);
      final [sheetPlate] = await platesOf(tester, h.sheet.id);
      final [roomPlate] = await platesOf(tester, h.room.id);
      final editor = tester.state(find.byType(StageSetEditorScreen));
      final screens = (editor.widget as StageSetEditorScreen).stageSet!.screens;
      expect([for (final s in screens) (s.base as PlateScreenBase).plate.id],
          [sheetPlate.id.value, roomPlate.id.value]);
      expect([for (final s in screens) s.way?.toward],
          [null, ScreenDirection.right]);
      expect([for (final s in screens) s.figures.single.name], ['Ball', 'Mia']);
      // Left unsaved: both plates made for it go.
      await leave(tester);
      expect(await platesOf(tester, h.sheet.id), isEmpty);
      expect(await platesOf(tester, h.room.id), isEmpty);
      // The fixture images are not real images: drop their decoding errors.
      tester.takeException();
    });
  }

  testWidgets(
      'back on the second image returns to the first with its choice; back '
      'there cancels the run and its plates', (tester) async {
    await h.fill(tester);
    await run(tester, const Size(390, 844), [h.sheet.id, h.room.id]);
    await toggle(tester, 'Ball');
    await h.tapKey(tester, 'fromImageNext');
    expect(saying('Picture 2 of 2'), findsOneWidget);
    final [first] = await platesOf(tester, h.sheet.id);
    await tester.tap(backMark());
    await h.settle(tester);
    expect(saying('Picture 1 of 2'), findsOneWidget);
    expect(
        tester
            .widget<DrawingFigureChooser>(find.byType(DrawingFigureChooser))
            .marked,
        {h.figures['Ball']!.id});
    // Choosing again (the Sun instead of the Ball) replaces the first plate.
    await toggle(tester, 'Ball');
    await toggle(tester, 'Sun');
    await h.tapKey(tester, 'fromImageNext');
    expect(saying('Picture 2 of 2'), findsOneWidget);
    // The first plate is deleted once the new one is chosen (real I/O, after the screen
    // has moved on).
    var plates = await platesOf(tester, h.sheet.id);
    for (var i = 0; i < 150 && plates.any((p) => p.id == first.id); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      plates = await platesOf(tester, h.sheet.id);
    }
    final [replaced] = plates;
    expect(replaced.id, isNot(first.id));
    // Back twice: the run is cancelled and its plate goes.
    await tester.tap(backMark());
    await h.settle(tester);
    await tester.tap(backMark());
    await h.settle(tester);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    expect(find.byType(StageSetFromImageScreen), findsNothing);
    expect(find.byType(StageSetEditorScreen), findsNothing);
    expect(replaced.plate, ChosenRemoved({h.figures['Sun']!.id}));
    expect(await platesOf(tester, h.sheet.id), isEmpty);
    expect(await stageSets(tester), isEmpty);
  });

  test('the tidier deletes only unused plates made on request', () async {
    final store = _FakePlates({'chosen', 'used', 'shown'});
    final sets = _FakeShows({'used'});
    await PlateTidier(sets, store)
        .deleteUnused(['chosen', 'used', 'shown', 'auto'], alsoUsed: {'shown'});
    expect(store.deleted, ['chosen']);
  });

  test('taken-out parts keep their default roles; fixed ones become movable',
      () {
    final drawing = Drawing(
      id: const DrawingId('d'),
      widthPx: 300,
      heightPx: 200,
      createdAt: DateTime.utc(2026),
    );
    Figure figure(String id, DefaultRole role, {bool? sounds, int h = 50}) =>
        Figure(
          id: FigureId(id),
          drawing: drawing.id,
          defaultRole: role,
          makesSounds: sounds,
          name: id,
          box: PixelBox(x: 10, y: 10, width: 20, height: h),
          createdAt: DateTime.utc(2026),
        );
    final cutOuts = [
      figure('rock', DefaultRole.fixed, sounds: true, h: 20),
      figure('cat', DefaultRole.actor, sounds: false, h: 60),
      figure('ball', DefaultRole.movable, h: 30),
    ];
    final parts = takenOutFigures(
        drawing, cutOuts, {const FigureId('rock'), const FigureId('cat')});
    expect([
      for (final p in parts) (p.name, p.role, p.makesSounds)
    ], [
      ('cat', StageRole.actor, false),
      ('rock', StageRole.movable, true),
    ]);
    expect(
        parts.every((p) =>
            p.scale >= StageSetLimits.minLiveScale &&
            p.scale <= StageSetLimits.maxLiveScale),
        isTrue);
    expect(parts.first.facing, Facing.right);
  });
}

/// The stage set editor's screen as it is now, read from its canvas.
StageScreen _screenOf(WidgetTester tester) => tester
    .widget<StageSetCanvas>(find.descendant(
        of: find.byKey(const ValueKey('stageSetCanvas')),
        matching: find.byType(StageSetCanvas)))
    .screen;

class _FakePlates implements PlateStore {
  _FakePlates(this.chosen);

  final Set<String> chosen;
  final deleted = <String>[];

  @override
  Future<bool> isChosenPlate(String figureId) async =>
      chosen.contains(figureId);

  @override
  Future<void> deletePlate(String figureId) async => deleted.add(figureId);
}

class _FakeShows implements StageSetLibrary {
  _FakeShows(this.shown);

  final Set<String> shown;

  @override
  Future<bool> showsFigure(String figureId) async => shown.contains(figureId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
