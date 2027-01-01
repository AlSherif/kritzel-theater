// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart'
    show DescriptionSource, DrawingDescription;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart'
    show startingRole;
import 'package:kritzel_theater/features/stories/stage_sets/presentation/background_figures.dart'
    show FigureTile;
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import '../../../support/whole_title.dart';
import '../../../support/real_io.dart';
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();

  /// Opens [editor] from a page (saving pops it), at [size].
  Future<void> open(WidgetTester tester, Size size, StageSetEditorScreen editor,
      {String? locale}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openEditor'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => editor)),
                child: const Text('open'))),
        locale: locale);
    await h.tapKey(tester, 'openEditor');
  }

  Future<StageSet> onlySet(WidgetTester tester) async =>
      (await tester.runAsync(() => h.stageSets.stageSets()))!.single;

  for (final (size, label) in librarySizes) {
    testWidgets(
        'places figures with their default roles, edits them and saves '
        '($label)', (tester) async {
      await h.fill(tester);
      await open(tester, size, const StageSetEditorScreen());
      expect(find.byKey(const ValueKey('hint-stageSetEditor')), findsOneWidget);
      // Mia (actor, makes sounds), Ball (movable), Tree (fixed).
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Tree']!.id.value}');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Ball']!.id.value}');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');
      expect(find.byKey(const ValueKey('stageSetLive-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('stageSetLive-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('stageSetLive-0')), findsNothing);
      // The selected (last placed) figure: Mia, an actor that makes sounds.
      expect(
          tester
              .widget<SwitchListTile>(
                  find.byKey(const ValueKey('stageSetMakesSounds')))
              .value,
          isTrue);
      await h.tapKey(tester, 'stageRole-fixed');
      expect(
          tester
              .widget<SwitchListTile>(
                  find.byKey(const ValueKey('stageSetMakesSounds')))
              .value,
          isFalse,
          reason: 'fixed switches makes sounds off');
      await h.tapKey(tester, 'stageSetMakesSounds');
      await tester.enterText(
          find.byKey(const ValueKey('stageSetFigureName')), 'Queen');
      await tester.enterText(
          find.byKey(const ValueKey('stageSetFigureDescription')), 'Rules');
      await tester.enterText(
          find.byKey(const ValueKey('stageSetTitle')), 'Castle');
      await tester.enterText(
          find.byKey(const ValueKey('stageSetSetting')), 'A windy hill');
      await h.save(tester);

      final set = await onlySet(tester);
      expect((set.title, set.setting), ('Castle', 'A windy hill'));
      final [tree, ball, mia] = set.screens.single.figures;
      expect((tree.role, tree.makesSounds, tree.name),
          (StageRole.fixed, false, 'Tree'));
      expect((ball.role, ball.makesSounds), (StageRole.movable, false));
      expect((mia.role, mia.makesSounds, mia.name, mia.description),
          (StageRole.fixed, true, 'Queen', 'Rules'));
      expect(h.renderer.calls, 1, reason: 'the flat image is painted');
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets('back asks before unsaved changes are lost ($label)',
        (tester) async {
      await h.fill(tester);
      await open(tester, size, const StageSetEditorScreen());
      // Unchanged: back leaves at once.
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('openEditor')), findsOneWidget);

      await h.tapKey(tester, 'openEditor');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Ball']!.id.value}');
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stageSetLeaveDialog')), findsOneWidget);
      // Stay: the figure is still placed.
      await h.tapKey(tester, 'stageSetLeaveCancel');
      expect(find.byKey(const ValueKey('stageSetLive-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('stageSetLeaveDialog')), findsNothing);
      // Save from the question: stored, and the editor is gone.
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stageSetLeaveSave')));
      // Real I/O (saving, painting the flat image) until the editor is gone.
      final editor = find.byKey(const ValueKey('stageSetSave'));
      await pumpUntilRealIo(tester, () => editor.evaluate().isEmpty,
          what: 'the stage set editor to close after saving');
      await h.settle(tester);
      expect(find.byKey(const ValueKey('openEditor')), findsOneWidget);
      expect((await onlySet(tester)).screens.single.figures, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets('the title is shown whole ($label)', (tester) async {
      await h.fill(tester);
      await open(tester, size, const StageSetEditorScreen(), locale: 'de');
      await h.settle(tester);
      expectWholeHeading(tester, 'Neue Kulisse');
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'the panel: a new figure\'s settings, then adding figures, the '
        'background and the title; named drawing chips ($label)',
        (tester) async {
      await h.fill(tester);
      final empty = (await tester.runAsync(() async {
        await h.library.setDrawingDescription(
            h.room.id,
            DrawingDescription(
                title: "Mia's room", source: DescriptionSource.ai),
            byFamily: false);
        return h.library.addDrawing(libraryTestJpeg);
      }))!;
      await open(tester, size, const StageSetEditorScreen());
      await h.settle(tester);
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      // An empty scene starts with adding figures (U11).
      expect(top('stageSetFilter-all'), lessThan(top('stageSetPaper-paper')));
      expect(top('stageSetPaper-paper'), lessThan(top('stageSetTitle')));
      // A drawing chip names it by its title, else its date, with a readable thumbnail; a
      // drawing without figures has none (exploration U27).
      Finder chip(Drawing d) =>
          find.byKey(ValueKey('stageSetFilter-${d.id.value}'));
      expect(find.descendant(of: chip(h.room), matching: saying("Mia's room")),
          findsOneWidget);
      expect(
          find.descendant(
              of: chip(h.sheet), matching: find.textContaining('Picture from')),
          findsOneWidget);
      expect(chip(empty), findsNothing);
      final thumbnail = tester.getSize(find.descendant(
          of: chip(h.sheet), matching: find.byType(DrawingThumbnail)));
      expect(thumbnail.shortestSide, greaterThanOrEqualTo(48));

      final figurePanel = find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>)
              .value
              .startsWith('stageSetFigurePanel-'));
      final panel = find.byKey(const ValueKey('stageSetPanel'));
      for (final name in ['Mia', 'Ball']) {
        await h.tapKey(tester, 'stageSetAdd-${h.figures[name]!.id.value}');
        await h.settle(tester);
        // The new figure's settings are above adding figures, and in view.
        expect(figurePanel, findsOneWidget);
        expect(tester.getTopLeft(figurePanel).dy,
            lessThan(top('stageSetFilter-all')));
        final shown = tester.getRect(panel);
        final settings = tester.getRect(figurePanel);
        expect(settings.top, greaterThanOrEqualTo(shown.top - 1),
            reason: '$name: $settings in $shown');
        expect(settings.top, lessThan(shown.bottom));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'a long drawing title fits its chip in a narrow panel (phone landscape '
      'with the side insets of a phone with a notch)', (tester) async {
    await h.fill(tester);
    await tester.runAsync(() => h.library.setDrawingDescription(
        h.room.id,
        DrawingDescription(
            title: 'Mia in her room with the ball and the lamp',
            source: DescriptionSource.ai),
        byFamily: false));
    tester.view.padding = const FakeViewPadding(left: 62, right: 62);
    addTearDown(tester.view.resetPadding);
    await open(tester, const Size(874, 402), const StageSetEditorScreen());
    await h.settle(tester);
    final chip = find.byKey(ValueKey('stageSetFilter-${h.room.id.value}'));
    await tester.ensureVisible(chip);
    await h.settle(tester);
    expect(tester.takeException(), isNull);
    expect(
        find.descendant(
            of: chip, matching: find.textContaining('Mia in her room')),
        findsOneWidget);
  });

  testWidgets('the editor fits at text scale 2.0 on a phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await h.fill(tester);
    await open(tester, const Size(390, 844), const StageSetEditorScreen(),
        locale: 'de');
    await h.settle(tester);
    expect(tester.takeException(), isNull);
    expectWholeHeading(tester, 'Neue Kulisse');
  });

  // On a phone in portrait the open keyboard leaves less height than width: turning to the wide
  // layout then would rebuild the field being typed into, take its focus and close the keyboard
  // again (an iPhone 18 Pro's sizes, as measured on the simulator). While typing only the panel
  // shows, so the field has room above the keyboard on a small phone and at text scale 2.0.
  for (final (size, padding, keyboard, scale, label) in [
    (const Size(402, 874), 62.0, 328.0, 1.0, 'iPhone 18 Pro'),
    (const Size(402, 874), 62.0, 328.0, 2.0, 'iPhone 18 Pro, text scale 2.0'),
    (const Size(375, 667), 20.0, 260.0, 1.0, 'iPhone SE'),
  ]) {
    testWidgets('the keyboard keeps a phone in its portrait layout ($label)',
        (tester) async {
      tester.view.padding = FakeViewPadding(top: padding);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await h.fill(tester);
      await open(tester, size, const StageSetEditorScreen());
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Tree']!.id.value}');
      for (final key in [
        'stageSetFigureName',
        'stageSetTitle',
        'stageSetSetting'
      ]) {
        final field = find.byKey(ValueKey(key));
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.showKeyboard(field);
        final element = field.evaluate().single;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(field.evaluate().single, same(element), reason: key);
        expect(
            tester
                .state<EditableTextState>(find.descendant(
                    of: field, matching: find.byType(EditableText)))
                .widget
                .focusNode
                .hasFocus,
            isTrue,
            reason: key);
        expect(find.byKey(const ValueKey('stageSetCanvas')), findsNothing,
            reason: 'only the panel shows while typing');
        expect(
            tester.getSize(find.byKey(const ValueKey('stageSetPanel'))).height,
            greaterThan(150),
            reason: key);
        expect(tester.takeException(), isNull, reason: key);
        FocusManager.instance.primaryFocus?.unfocus();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('stageSetCanvas')), findsOneWidget);
      }
    });
  }

  // A phone held sideways keeps so little height above the keyboard that the path under the
  // canvas overflowed (the copy's name on an iPhone 18 Pro, `stories_test`); a tablet has room.
  for (final (size, keyboard, hidden, label) in [
    (const Size(874, 402), 215.0, true, 'iPhone 18 Pro'),
    (const Size(667, 375), 200.0, true, 'iPhone SE'),
    (const Size(1376, 1032), 420.0, false, 'iPad Pro'),
  ]) {
    testWidgets('the keyboard leaves the wide layout its room ($label)',
        (tester) async {
      addTearDown(tester.view.resetViewInsets);
      await h.fill(tester);
      await open(tester, size, const StageSetEditorScreen());
      final field = find.byKey(const ValueKey('stageSetTitle'));
      final path = find.byKey(const ValueKey('stageSetPath'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.showKeyboard(field);
      final element = field.evaluate().single;
      // The keyboard slides in: every height on its way.
      for (final part in [0.1, 0.5, 1.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard * part);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'keyboard at $part');
      }
      await tester.pumpAndSettle();
      expect(field.evaluate().single, same(element));
      expect(path, hidden ? findsNothing : findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(path, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('discarding a changed title leaves without saving',
      (tester) async {
    await h.fill(tester);
    await open(tester, const Size(390, 844), const StageSetEditorScreen());
    await tester.enterText(
        find.byKey(const ValueKey('stageSetTitle')), 'Castle');
    // A frame between typing and back, as on a device.
    await tester.pump();
    await tester.tap(backMark());
    await tester.pumpAndSettle();
    await h.tapKey(tester, 'stageSetLeaveDiscard');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('openEditor')), findsOneWidget);
    expect(await tester.runAsync(() => h.stageSets.stageSets()), isEmpty);
  });

  for (final (size, label) in librarySizes) {
    testWidgets('the background list filters by default role ($label)',
        (tester) async {
      await h.fill(tester);
      await open(tester, size, const StageSetEditorScreen());
      final all = [for (final f in h.figures.values) f.id.value];
      bool shown(String id) => find
          .byKey(ValueKey('stageSetBase-$id'), skipOffstage: false)
          .evaluate()
          .isNotEmpty;
      await tester
          .ensureVisible(find.byKey(const ValueKey('stageSetBaseRole-fixed')));
      await h.tapKey(tester, 'stageSetBaseRole-fixed');
      // Room: Tree and House fixed, Mia an actor; sheet: Sun fixed, Ball movable.
      expect(
          [
            for (final id in all)
              if (shown(id)) id
          ],
          [
            for (final name in ['Tree', 'House', 'Sun'])
              h.figures[name]!.id.value
          ]..sort((a, b) => all.indexOf(a).compareTo(all.indexOf(b))));
      await h.tapKey(tester, 'stageSetBaseRole-actor');
      expect([
        for (final id in all)
          if (shown(id)) id
      ], [
        h.figures['Mia']!.id.value
      ]);
      await h.tapKey(tester, 'stageSetBaseRole-all');
      expect(all.where(shown), hasLength(all.length));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'dragging a figure leaves the choosers as they are; adding one marks it '
      '(design speed check)', (tester) async {
    await h.fill(tester);
    await open(tester, const Size(1366, 1024), const StageSetEditorScreen());
    final ball = h.figures['Ball']!.id.value,
        tree = h.figures['Tree']!.id.value;
    FigureTile tile(String key) =>
        tester.widget<FigureTile>(find.byKey(ValueKey(key)));
    await h.tapKey(tester, 'stageSetAdd-$ball');
    expect(tile('stageSetAdd-$ball').chosen, isTrue);
    final (adding, standing) =
        (tile('stageSetAdd-$tree'), tile('stageSetBase-$tree'));

    final figure = find.byKey(const ValueKey('stageSetFigure-0'));
    final before = tester.getCenter(figure);
    await tester.drag(figure, const Offset(80, 30));
    await tester.pump();
    expect(tester.getCenter(figure), isNot(before));
    expect(identical(tile('stageSetAdd-$tree'), adding), isTrue);
    expect(identical(tile('stageSetBase-$tree'), standing), isTrue);

    await h.tapKey(tester, 'stageSetAdd-$tree');
    expect(tile('stageSetAdd-$tree').chosen, isTrue);
    await h.tapKey(tester, 'stageSetBase-$tree');
    expect(tile('stageSetBase-$tree').chosen, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plate base starts fixed and silent; going live keeps the size',
      (tester) async {
    await h.fill(tester);
    await open(tester, const Size(1366, 1024), const StageSetEditorScreen());
    await h.tapKey(tester, 'stageSetBase-${h.figures['House']!.id.value}');
    await h.tapKey(tester, 'stageSetAdd-${h.figures['Sun']!.id.value}');
    await h.tapKey(tester, 'stageSetPaper-night');
    await h.save(tester);
    var set = await onlySet(tester);
    final screen = set.screens.single;
    final base = screen.base as PaperScreenBase;
    expect((base.fill as GradientFill).topArgb, 0xFF0E1A3A);
    expect(screen.figures.single.role, StageRole.fixed);

    // Grow the sun to 3, then make it an actor: it keeps its size (one range, ADR-0022).
    final big = screen.figures.single.withChanges(scale: 3.0);
    await tester.runAsync(() => h.stageSets.save(set.withChanges(screens: [
          screen.withChanges(figures: [big])
        ])));
    set = await onlySet(tester);
    await open(
        tester, const Size(1366, 1024), StageSetEditorScreen(stageSet: set));
    await tester.tap(find.byKey(const ValueKey('stageSetFigure-0')));
    await h.settle(tester);
    await h.tapKey(tester, 'stageRole-actor');
    await h.save(tester);
    expect((await onlySet(tester)).screens.single.figures.single.scale, 3.0);
  });

  // "Not a figure" in the figure panel (plan item-pages-and-links, ADR-0034).
  for (final (size, label) in librarySizes) {
    testWidgets(
        '"Not a figure" in the panel asks once, naming who uses the figure, '
        'without a parent gate, and takes it off the stage set ($label)',
        (tester) async {
      await h.fill(tester);
      final mia = h.figures['Mia']!.id;
      final usage = FakeUsage({
        ResourceRef(ResourceKind.figure, mia.value): [
          ResourceUse(const ResourceRef(ResourceKind.stageSet, 'x'), 'Meadow'),
        ],
      });
      await h.pump(
          tester,
          size,
          Builder(
              builder: (context) => TextButton(
                  key: const ValueKey('openEditor'),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const StageSetEditorScreen())),
                  child: const Text('open'))),
          figureUsage: usage);
      await h.tapKey(tester, 'openEditor');
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Ball']!.id.value}');
      await h.tapKey(tester, 'stageSetAdd-${mia.value}');
      expect(find.byKey(const ValueKey('stageSetLive-1')), findsOneWidget);

      await h.tapKey(tester, 'stageSetNotAFigure');
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('notAFigureUsedIn')))
              .data,
          'Used in “Meadow”.');
      // "No" keeps it, in the library and on the stage set.
      await h.tapKey(tester, 'notAFigureNo');
      expect(await tester.runAsync(() => h.library.figure(mia)), isNotNull);
      expect(find.byKey(const ValueKey('stageSetLive-1')), findsOneWidget);

      await h.tapKey(tester, 'stageSetNotAFigure');
      await tester.tap(find.byKey(const ValueKey('notAFigureYes')));
      await pumpUntilRealIo(tester,
          () => find.byKey(const ValueKey('stageSetLive-1')).evaluate().isEmpty,
          what: 'the figure to leave the stage set');
      await h.settle(tester);
      expect(await tester.runAsync(() => h.library.figure(mia)), isNull);
      expect(find.byKey(const ValueKey('stageSetLive-0')), findsOneWidget,
          reason: 'the ball stays');
      expect(find.byKey(const ValueKey('stageSetNotAFigure')), findsNothing,
          reason: 'nothing is selected');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the panel\'s "Not a figure" is a big touch target',
      (tester) async {
    await h.fill(tester);
    await open(tester, librarySizes.first.$1, const StageSetEditorScreen());
    await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');
    expect(find.byKey(const ValueKey('stageSetNotAFigure')), findsOneWidget);
    expect(
        tester.getSize(find.byKey(const ValueKey('stageSetNotAFigure'))).height,
        greaterThanOrEqualTo(48));
  });

  testWidgets('more than six live figures show the cast hint', (tester) async {
    await h.fill(tester);
    await open(tester, const Size(390, 844), const StageSetEditorScreen());
    for (var i = 0; i < 6; i++) {
      await h.tapKey(tester, 'stageSetAdd-${h.figures['Mia']!.id.value}');
    }
    expect(find.byKey(const ValueKey('stageSetCastHint')), findsNothing);
    await h.tapKey(tester, 'stageSetAdd-${h.figures['Ball']!.id.value}');
    expect(find.byKey(const ValueKey('stageSetCastHint')), findsOneWidget);
  });

  testWidgets('a missing figure is noted and dropped on save (German)',
      (tester) async {
    await h.fill(tester);
    final set = StageSet(
      id: const StageSetId('s'),
      screens: [
        StageScreen(
            base: const PlateScreenBase(FigureRef('gone-plate')),
            figures: [
              PlacedFigure(
                  figure: const FigureRef('gone'),
                  x: 0.5,
                  y: 0.5,
                  role: StageRole.fixed,
                  makesSounds: false),
              PlacedFigure(
                  figure: FigureRef(h.figures['Tree']!.id.value),
                  x: 0.5,
                  y: 0.5,
                  role: StageRole.fixed,
                  makesSounds: false),
            ]),
      ],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    await tester.runAsync(() => h.stageSets.save(set));
    await open(
        tester, const Size(390, 844), StageSetEditorScreen(stageSet: set),
        locale: 'de');
    expect(find.byKey(const ValueKey('stageSetMissing')), findsOneWidget);
    expect(find.byKey(const ValueKey('stageSetMissingPlate')), findsOneWidget);
    expect(saying('Kulisse bearbeiten'), findsOneWidget);
    await h.save(tester);
    expect((await onlySet(tester)).screens.single.figures.single.figure,
        FigureRef(h.figures['Tree']!.id.value));
  });

  test(
      'a placed figure starts with its default role and makes sounds, one to '
      'one; a plate fixed and silent', () {
    Figure figure(DefaultRole role, {bool? sounds, PlateRecipe? plate}) =>
        Figure(
          id: const FigureId('f'),
          drawing: const DrawingId('d'),
          defaultRole: role,
          makesSounds: sounds,
          box: PixelBox(x: 0, y: 0, width: 10, height: 10),
          createdAt: DateTime.utc(2026),
          plate: plate,
        );
    expect(startingRole(figure(DefaultRole.actor)),
        (role: StageRole.actor, makesSounds: true));
    expect(startingRole(figure(DefaultRole.actor, sounds: false)),
        (role: StageRole.actor, makesSounds: false));
    expect(startingRole(figure(DefaultRole.movable)),
        (role: StageRole.movable, makesSounds: false));
    expect(startingRole(figure(DefaultRole.fixed, sounds: true)),
        (role: StageRole.fixed, makesSounds: true));
    expect(
        startingRole(figure(DefaultRole.fixed,
            sounds: true, plate: const AllCutOutsRemoved())),
        (role: StageRole.fixed, makesSounds: false));
  });
}
