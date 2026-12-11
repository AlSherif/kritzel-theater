// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/presentation/backdrop_composer_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  for (final (size, label) in librarySizes) {
    testWidgets('the tab shows "New backdrop" and the whole drawings ($label)',
        (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const BackdropsTab());
      expect(find.byKey(const ValueKey('composeBackdrop')), findsOneWidget);
      expect(find.byKey(ValueKey('wholeDrawing-${h.room.id.value}')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the composer arranges, moves, scales, flips and orders; two layouts '
        'from different subsets ($label)', (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const BackdropsTab());
      await h.tapKey(tester, 'composeBackdrop');
      await h.tapKey(tester, 'newBackdropPaper');

      // First backdrop: tree and house from the room, arranged.
      await h.tapKey(tester, 'composerElement-${h.figures['Tree']!.id.value}');
      await h.tapKey(tester, 'composerElement-${h.figures['House']!.id.value}');
      expect(
          find.byKey(
              ValueKey('composerElement-${h.figures['Ball']!.id.value}')),
          findsNothing,
          reason: 'props only with the "Things" chip');
      await h.tapKey(tester, 'composerArrange');
      await h.tapKey(tester, 'fill-night');

      final item = find.byKey(const ValueKey('composerItem-0'));
      final stage = tester.getRect(find.byKey(const ValueKey('composerStage')));
      final before = tester.getRect(item);
      // Drag to move.
      final drag = await tester.startGesture(before.center);
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(Offset(stage.width * 0.02, 0));
        await tester.pump();
      }
      await drag.up();
      await h.settle(tester);
      // (The gesture's touch slop isn't moved.)
      expect(tester.getRect(item).center.dx,
          greaterThan(before.center.dx + stage.width * 0.05));
      // Pinch to scale.
      final moved = tester.getRect(item);
      final a = await tester.startGesture(moved.center - const Offset(0, 10));
      final b = await tester.startGesture(moved.center + const Offset(0, 10));
      await tester.pump();
      for (var i = 0; i < 5; i++) {
        await a.moveBy(const Offset(0, -6));
        await b.moveBy(const Offset(0, 6));
        await tester.pump();
      }
      await a.up();
      await b.up();
      await h.settle(tester);
      expect(tester.getRect(item).height, greaterThan(moved.height * 1.1));
      // Tap to flip, then send it to the front.
      await tester.tap(item);
      await h.settle(tester);
      await h.tapKey(tester, 'composerFront');
      await tester.enterText(
          find.byKey(const ValueKey('composerName')), 'Night');
      await h.save(tester);

      var layouts = await tester.runAsync(h.library.backdrops);
      expect(layouts!.single.name, 'Night');
      final first = layouts.single;
      expect(
          first.base,
          const PaperBase(
              GradientLayoutFill(topArgb: 0xFF0E1A3A, bottomArgb: 0xFF2E3F72)));
      // Saving rendered its flat image.
      expect(first.flat, isNotNull);
      expect(h.renderer.calls, 1);
      // Arranged tallest first (tree, house); the tree was moved to the front.
      expect([for (final i in first.items) i.figure],
          [h.figures['House']!.id, h.figures['Tree']!.id]);
      expect(first.items.last.facing, StageFacing.left);
      expect(first.items.last.scale, greaterThan(first.items.first.scale));
      expect(first.items.first.y, 0.8);

      // Second backdrop: the tree again plus the sun from the other drawing.
      await h.tapKey(tester, 'composeBackdrop');
      await h.tapKey(tester, 'newBackdropPaper');
      await h.tapKey(tester, 'composerFilter-${h.sheet.id.value}');
      expect(
          find.byKey(
              ValueKey('composerElement-${h.figures['Tree']!.id.value}')),
          findsNothing);
      await h.tapKey(tester, 'composerElement-${h.figures['Sun']!.id.value}');
      await h.tapKey(tester, 'composerFilter-all');
      await h.tapKey(tester, 'composerElement-${h.figures['Tree']!.id.value}');
      await h.tapKey(tester, 'composerBack');
      await h.tapKey(tester, 'fill-sand');
      await h.save(tester);
      layouts = await tester.runAsync(h.library.backdrops);
      expect(layouts, hasLength(2));
      expect({for (final i in layouts!.first.items) i.figure},
          {h.figures['Sun']!.id, h.figures['Tree']!.id});
      expect(layouts.first.items.first.figure, h.figures['Tree']!.id);
      expect(
          find.byKey(ValueKey('backdrop-${first.id.value}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the composer filters every figure by role chips and places a '
        'suggested actor ($label)', (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const BackdropsTab());
      await h.tapKey(tester, 'composeBackdrop');
      await h.tapKey(tester, 'newBackdropPaper');
      String element(String name) =>
          'composerElement-${h.figures[name]!.id.value}';
      bool chip(String role) => tester
          .widget<FilterChip>(find.byKey(ValueKey('composerRole-$role')))
          .selected;

      // Background elements by default.
      expect(
          (chip('scenery'), chip('prop'), chip('actor')), (true, false, false));
      expect(find.byKey(ValueKey(element('Tree'))), findsOneWidget);
      expect(find.byKey(ValueKey(element('Mia'))), findsNothing);
      expect(find.byKey(ValueKey(element('Ball'))), findsNothing);

      await h.tapKey(tester, 'composerRole-actor');
      await h.tapKey(tester, 'composerRole-scenery');
      expect(find.byKey(ValueKey(element('Tree'))), findsNothing);
      await h.tapKey(tester, element('Mia'));
      await h.tapKey(tester, 'composerRole-prop');
      await h.tapKey(tester, element('Ball'));
      await h.tapKey(tester, 'composerRole-actor');
      await h.tapKey(tester, 'composerRole-prop');
      expect(find.byKey(const ValueKey('composerNoElements')), findsOneWidget);
      // Placed items stay on the stage whatever the chips show.
      expect(find.byKey(const ValueKey('composerItem-1')), findsOneWidget);
      expect(
          tester
              .getSize(find.byKey(const ValueKey('composerRole-actor')))
              .height,
          greaterThanOrEqualTo(32));
      await h.save(tester);

      final layout = (await tester.runAsync(h.library.backdrops))!.single;
      expect([for (final i in layout.items) i.figure],
          [h.figures['Mia']!.id, h.figures['Ball']!.id]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'backdrops get tags in their action sheet and group by drawing '
        'and by tag ($label, German)', (tester) async {
      await h.fillForViews(tester);
      final (garden, roomBackdrop) = (await tester.runAsync(() async => (
            await h.library.saveBackdrop(
                name: 'Garten',
                base: const PaperBase(SolidLayoutFill(0xFFFFFFFF)),
                items: [
                  LayoutItem(figure: h.figures['Tree']!.id, x: 0.5, y: 0.8)
                ]),
            await h.library.saveBackdrop(
                name: 'Zimmer', base: DrawingBase(h.room.id), items: const []),
          )))!;
      await h.pump(tester, size, const BackdropsTab(), locale: 'de');
      expect(find.text('Nach Tag'), findsOneWidget);

      // Tags in the action sheet; no parent gate.
      await h.tapKey(tester, 'backdrop-${garden.id.value}');
      expect(find.byKey(const ValueKey('backdropTags')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('tagAddField')), 'Sommer');
      await h.tapKey(tester, 'tagAddButton');
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(find.text('Schon benutzt'), findsNothing);
      await h.closeSheet(tester);
      final stored =
          (await tester.runAsync(() => h.library.backdrop(garden.id)))!;
      expect(stored.tags, ['Sommer']);
      expect(stored.updatedAt, garden.updatedAt, reason: 'not the recipe');

      // By drawing: a drawing's whole-drawing tile and the backdrops on it; paper last.
      await h.scrollToTop(tester, 'libraryBackdrops');
      await h.tapKey(tester, 'libraryView-backdrops-drawing');
      await h.expectIn(
          tester,
          'libraryBackdrops',
          'backdropSection-${h.sheet.id.value}',
          'wholeDrawing-${h.sheet.id.value}');
      await h.expectIn(
          tester,
          'libraryBackdrops',
          'backdropSection-${h.room.id.value}',
          'wholeDrawing-${h.room.id.value}');
      await h.expectIn(
          tester,
          'libraryBackdrops',
          'backdropSection-${h.room.id.value}',
          'backdrop-${roomBackdrop.id.value}');
      await h.expectIn(tester, 'libraryBackdrops', 'backdropSection-paper',
          'backdrop-${garden.id.value}');
      expect(find.text('Leeres Papier'), findsOneWidget);

      // By tag: saved backdrops only.
      await h.scrollToTop(tester, 'libraryBackdrops');
      await h.tapKey(tester, 'libraryView-backdrops-tag');
      await h.expectIn(tester, 'libraryBackdrops', 'backdropSection-tag-Sommer',
          'backdrop-${garden.id.value}');
      await h.expectIn(tester, 'libraryBackdrops', 'backdropSection-noTag',
          'backdrop-${roomBackdrop.id.value}');
      expect(find.text('Ohne Tag'), findsOneWidget);
      expect(find.byKey(ValueKey('wholeDrawing-${h.room.id.value}')),
          findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'a figure drawn from above turns in the composer and is touched over its '
      'turned bounds', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Drawn pointing up, 100 × 300: wanted right, so turned 90° clockwise and 300 wide.
    final boat = Figure(
      id: const FigureId('boat'),
      drawing: const DrawingId('d'),
      role: SuggestedRole.prop,
      orientation: FigureOrientation.top(90),
      box: PixelBox(x: 0, y: 0, width: 100, height: 300),
      createdAt: DateTime.utc(2026),
    );
    final taps = <int>[];
    await tester.pumpWidget(ProviderScope(
      overrides: [drawingLibraryProvider.overrideWithValue(h.library)],
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 1600,
          height: 900,
          child: LayoutStage(
            fill: const SolidLayoutFill(0xFFFFFFFF),
            items: [
              LayoutItem(figure: boat.id, x: 0.5, y: 0.8, scale: 300 / 315),
            ],
            figures: {boat.id: boat},
            onItemTap: taps.add,
          ),
        ),
      ),
    ));
    await tester.pump();
    final item = find.byKey(const ValueKey('composerItem-0'));
    // 300 tall at this scale, 100 wide: the turned bounds are 300 × 100 around the centre,
    // which stays 150 above the foot point (720).
    expect(tester.getSize(item),
        within(distance: 0.5, from: const Size(300, 100)));
    expect(tester.getCenter(item),
        within(distance: 0.5, from: const Offset(800, 570)));
    final turned = tester.widget<Transform>(
        find.descendant(of: item, matching: find.byType(Transform)).first);
    expect(turned.transform.getRotation().entry(0, 1), closeTo(-1, 1e-9));
    // A tap on a visible end of the turned figure selects it.
    await tester.tapAt(const Offset(800 + 140, 570));
    expect(taps, [0]);
  });

  testWidgets(
      'a saved backdrop is renamed, duplicated and edited, and deleted '
      'behind the gate', (tester) async {
    await h.fill(tester);
    final layout = (await tester.runAsync(() => h.library.saveBackdrop(
        name: 'Garden',
        base: const PaperBase(SolidLayoutFill(0xFFFFFFFF)),
        items: [LayoutItem(figure: h.figures['Tree']!.id, x: 0.5, y: 0.8)])))!;
    await h.pump(tester, const Size(390, 844), const BackdropsTab());
    await h.tapKey(tester, 'backdrop-${layout.id.value}');
    await h.tapKey(tester, 'backdropRename');
    await tester.enterText(
        find.byKey(const ValueKey('layoutNameField')), 'Park');
    await h.tapKey(tester, 'layoutNameOk');
    expect((await tester.runAsync(() => h.library.backdrop(layout.id)))!.name,
        'Park');
    // Duplicate and edit: a new backdrop from the copied recipe, plus the sun.
    await h.tapKey(tester, 'backdrop-${layout.id.value}');
    await h.tapKey(tester, 'backdropDuplicate');
    await h.tapKey(tester, 'composerFilter-${h.sheet.id.value}');
    await h.tapKey(tester, 'composerElement-${h.figures['Sun']!.id.value}');
    await h.save(tester);
    final all = (await tester.runAsync(h.library.backdrops))!;
    expect(all, hasLength(2));
    final copy = all.firstWhere((b) => b.id != layout.id);
    expect([for (final i in copy.items) i.figure],
        [h.figures['Tree']!.id, h.figures['Sun']!.id]);
    expect(copy.items.first.id, isNot(layout.items.single.id));
    expect((await tester.runAsync(() => h.library.backdrop(layout.id)))!.items,
        hasLength(1),
        reason: 'the original is unchanged');
    // Edit: the same backdrop, its item keeps its id.
    await h.tapKey(tester, 'backdrop-${layout.id.value}');
    await h.tapKey(tester, 'backdropEdit');
    await h.tapKey(tester, 'composerArrange');
    await h.tapKey(tester, 'fill-sky');
    await h.save(tester);
    final edited =
        (await tester.runAsync(() => h.library.backdrop(layout.id)))!;
    expect(edited.items.single.id, layout.items.single.id,
        reason: 'arranging keeps item ids');
    expect((edited.base as PaperBase).fill, isA<GradientLayoutFill>());
    expect(await tester.runAsync(h.library.backdrops), hasLength(2));

    await h.tapKey(tester, 'backdrop-${layout.id.value}');
    await h.tapKey(tester, 'backdropDelete');
    await h.tapKey(tester, 'parentGateCancel');
    expect(await tester.runAsync(h.library.backdrops), hasLength(2));
    await h.tapKey(tester, 'backdrop-${layout.id.value}');
    await h.tapKey(tester, 'backdropDelete');
    await h.holdGate(tester, const Duration(milliseconds: 2200));
    expect(await tester.runAsync(() => h.library.backdrop(layout.id)), isNull);
  });

  for (final (size, label) in librarySizes) {
    testWidgets(
        'a backdrop from a drawing keeps or paints out each figure '
        '($label)', (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const BackdropsTab());
      await h.tapKey(tester, 'composeBackdrop');
      await h.tapKey(tester, 'newBackdropFromDrawing');
      await h.tapKey(tester, 'newBackdropDrawing-${h.room.id.value}');
      expect(find.byKey(const ValueKey('composerBaseHint')), findsOneWidget);
      expect(find.byKey(const ValueKey('fill-grass')), findsNothing);
      // Default: the actor Mia is painted out, the scenery stays.
      final mia = h.figures['Mia']!, tree = h.figures['Tree']!;
      expect(h.remover.last.map((c) => c.box), [mia.box]);
      bool? kept(Figure f) => tester
          .widget<Semantics>(find
              .descendant(
                  of: find.byKey(ValueKey('baseFigure-${f.id.value}')),
                  matching: find.byType(Semantics))
              .first)
          .properties
          .selected;
      expect((kept(mia), kept(tree)), (false, true));
      // Tap toggles: Mia stays, the tree goes; the preview is painted again after a pause.
      await h.tapKey(tester, 'baseFigure-${mia.id.value}');
      await h.tapKey(tester, 'baseFigure-${tree.id.value}');
      await tester.pump(basePreviewDebounce);
      await h.settle(tester);
      expect((kept(mia), kept(tree)), (true, false));
      expect(h.remover.last.map((c) => c.box), [tree.box]);
      // Plus a figure from the other drawing.
      await h.tapKey(tester, 'composerFilter-${h.sheet.id.value}');
      await h.tapKey(tester, 'composerElement-${h.figures['Sun']!.id.value}');
      await h.save(tester);

      final saved = (await tester.runAsync(h.library.backdrops))!.single;
      final base = saved.base as DrawingBase;
      expect(base.drawing, h.room.id);
      expect(base.choices, {
        mia.id: BaseFigureChoice.keep,
        tree.id: BaseFigureChoice.remove,
      });
      expect([for (final i in saved.items) i.figure], [h.figures['Sun']!.id]);
      expect(saved.flat, isNotNull);
      expect(
          find.byKey(ValueKey('backdrop-${saved.id.value}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('empty states: no backdrop, no saved backdrop to group by tag',
      (tester) async {
    await h.pump(tester, const Size(390, 844), const BackdropsTab(),
        locale: 'en');
    expect(find.byKey(const ValueKey('libraryNoBackdrops')), findsOneWidget);
    await tester.runAsync(
        () async => h.room = await h.library.addDrawing(libraryTestJpeg));
    await h.settle(tester);
    await h.tapKey(tester, 'libraryView-backdrops-tag');
    expect(
        find.byKey(const ValueKey('libraryNoSavedBackdrops')), findsOneWidget);
    await h.tapKey(tester, 'libraryView-backdrops-drawing');
    expect(find.byKey(ValueKey('backdropSection-${h.room.id.value}')),
        findsOneWidget);
  });

  testWidgets('a whole drawing tries itself on stage', (tester) async {
    StageBackdrop? tried;
    await h.fill(tester);
    await h.pump(tester, const Size(1366, 1024),
        BackdropsTab(onTryOnStage: (_, backdrop) => tried = backdrop));
    await h.tapKey(tester, 'wholeDrawing-${h.room.id.value}');
    expect(tried, DrawingStageBackdrop(h.room.id));
  });
}
