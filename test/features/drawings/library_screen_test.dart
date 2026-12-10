// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/presentation/backdrop_composer_screen.dart';
import 'package:material_ui/material_ui.dart';

/// A 1×1 transparent PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0x7A, 0x5E, 0xAB, 0x3F, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

final _jpeg =
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(16, 0)]);

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DriftDrawingLibrary library;
  late Drawing room, sheet;
  late Map<String, Figure> figures;

  setUp(() {
    root = Directory.systemTemp.createTempSync('library_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async => (width: 300, height: 200, thumbnailPng: _png),
    );
  });

  tearDown(() async {
    await library.close();
    root.deleteSync(recursive: true);
  });

  FigureDraft draft(SuggestedRole role, String name, int height) => FigureDraft(
        spritePng: _png,
        maskPng: _png,
        box: PixelBox(x: 10, y: 10, width: 40, height: height),
        role: role,
        name: name,
      );

  Future<void> fill(WidgetTester tester) async {
    await tester.runAsync(() async {
      room = await library.addDrawing(_jpeg);
      sheet = await library.addDrawing(_jpeg);
      final saved = [
        ...await library.saveFigures(room.id, [
          draft(SuggestedRole.actor, 'Mia', 120),
          draft(SuggestedRole.scenery, 'Tree', 180),
          draft(SuggestedRole.scenery, 'House', 100),
        ]),
        ...await library.saveFigures(sheet.id, [
          draft(SuggestedRole.scenery, 'Sun', 60),
          draft(SuggestedRole.prop, 'Ball', 30),
        ]),
      ];
      figures = {for (final f in saved) f.name!: f};
    });
  }

  /// Lets real I/O (database, files) finish, then settles the UI.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, Size size,
      {StageBackdrop? Function()? tried}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [drawingLibraryProvider.overrideWithValue(library)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LibraryScreen(),
      ),
    ));
    await settle(tester);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Holds the parent gate's button for [duration].
  Future<void> holdGate(WidgetTester tester, Duration duration) async {
    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('parentGateHold'))));
    for (var t = Duration.zero;
        t < duration;
        t += const Duration(milliseconds: 100)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await settle(tester);
  }

  for (final (size, label) in _sizes) {
    testWidgets('the tabs show drawings, figures and backdrops ($label)',
        (tester) async {
      await fill(tester);
      await pump(tester, size);
      expect(
          find.byKey(ValueKey('openDrawing-${room.id.value}')), findsOneWidget);
      await tapKey(tester, 'libraryTab-figures');
      expect(find.text('Mia'), findsOneWidget);
      expect(find.byIcon(Icons.emoji_people), findsWidgets);
      expect(find.byIcon(Icons.toys), findsOneWidget);
      await tapKey(tester, 'libraryTab-backdrops');
      expect(find.byKey(const ValueKey('composeBackdrop')), findsOneWidget);
      expect(find.byKey(ValueKey('wholeDrawing-${room.id.value}')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the composer arranges, moves, scales, flips and orders; two layouts '
        'from different subsets ($label)', (tester) async {
      await fill(tester);
      await pump(tester, size);
      await tapKey(tester, 'libraryTab-backdrops');
      await tapKey(tester, 'composeBackdrop');

      // First backdrop: tree and house from the room, arranged.
      await tapKey(tester, 'composerElement-${figures['Tree']!.id.value}');
      await tapKey(tester, 'composerElement-${figures['House']!.id.value}');
      expect(
          find.byKey(ValueKey('composerElement-${figures['Ball']!.id.value}')),
          findsNothing,
          reason: 'props only with the "Things" chip');
      await tapKey(tester, 'composerArrange');
      await tapKey(tester, 'fill-night');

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
      await settle(tester);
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
      await settle(tester);
      expect(tester.getRect(item).height, greaterThan(moved.height * 1.1));
      // Tap to flip, then send it to the front.
      await tester.tap(item);
      await settle(tester);
      await tapKey(tester, 'composerFront');
      await tester.enterText(
          find.byKey(const ValueKey('composerName')), 'Night');
      await tapKey(tester, 'composerSave');

      var layouts = await tester.runAsync(library.layouts);
      expect(layouts!.single.name, 'Night');
      final first = layouts.single;
      expect(
          first.fill,
          const GradientLayoutFill(
              topArgb: 0xFF0E1A3A, bottomArgb: 0xFF2E3F72));
      // Arranged tallest first (tree, house); the tree was moved to the front.
      expect([for (final i in first.items) i.figure],
          [figures['House']!.id, figures['Tree']!.id]);
      expect(first.items.last.facing, StageFacing.left);
      expect(first.items.last.scale, greaterThan(first.items.first.scale));
      expect(first.items.first.y, 0.8);

      // Second backdrop: the tree again plus the sun from the other drawing.
      await tapKey(tester, 'composeBackdrop');
      await tapKey(tester, 'composerFilter-${sheet.id.value}');
      expect(
          find.byKey(ValueKey('composerElement-${figures['Tree']!.id.value}')),
          findsNothing);
      await tapKey(tester, 'composerElement-${figures['Sun']!.id.value}');
      await tapKey(tester, 'composerFilter-all');
      await tapKey(tester, 'composerElement-${figures['Tree']!.id.value}');
      await tapKey(tester, 'composerBack');
      await tapKey(tester, 'fill-sand');
      await tapKey(tester, 'composerSave');
      layouts = await tester.runAsync(library.layouts);
      expect(layouts, hasLength(2));
      expect({for (final i in layouts!.first.items) i.figure},
          {figures['Sun']!.id, figures['Tree']!.id});
      expect(layouts.first.items.first.figure, figures['Tree']!.id);
      expect(find.byKey(ValueKey('layout-${first.id.value}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the composer filters every figure by role chips and places a '
        'suggested actor ($label)', (tester) async {
      await fill(tester);
      await pump(tester, size);
      await tapKey(tester, 'libraryTab-backdrops');
      await tapKey(tester, 'composeBackdrop');
      String element(String name) =>
          'composerElement-${figures[name]!.id.value}';
      bool chip(String role) => tester
          .widget<FilterChip>(find.byKey(ValueKey('composerRole-$role')))
          .selected;

      // Background elements by default.
      expect(
          (chip('scenery'), chip('prop'), chip('actor')), (true, false, false));
      expect(find.byKey(ValueKey(element('Tree'))), findsOneWidget);
      expect(find.byKey(ValueKey(element('Mia'))), findsNothing);
      expect(find.byKey(ValueKey(element('Ball'))), findsNothing);

      await tapKey(tester, 'composerRole-actor');
      await tapKey(tester, 'composerRole-scenery');
      expect(find.byKey(ValueKey(element('Tree'))), findsNothing);
      await tapKey(tester, element('Mia'));
      await tapKey(tester, 'composerRole-prop');
      await tapKey(tester, element('Ball'));
      await tapKey(tester, 'composerRole-actor');
      await tapKey(tester, 'composerRole-prop');
      expect(find.byKey(const ValueKey('composerNoElements')), findsOneWidget);
      // Placed items stay on the stage whatever the chips show.
      expect(find.byKey(const ValueKey('composerItem-1')), findsOneWidget);
      expect(
          tester
              .getSize(find.byKey(const ValueKey('composerRole-actor')))
              .height,
          greaterThanOrEqualTo(32));
      await tapKey(tester, 'composerSave');

      final layout = (await tester.runAsync(library.layouts))!.single;
      expect([for (final i in layout.items) i.figure],
          [figures['Mia']!.id, figures['Ball']!.id]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('deleting a figure is behind the parent gate ($label)',
        (tester) async {
      await fill(tester);
      await pump(tester, size);
      await tapKey(tester, 'libraryTab-figures');
      final mia = figures['Mia']!.id;
      await tapKey(tester, 'deleteFigure-${mia.value}');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      // Too short: nothing happens.
      await holdGate(tester, const Duration(milliseconds: 1500));
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      expect(await tester.runAsync(() => library.figure(mia)), isNotNull);
      await holdGate(tester, const Duration(milliseconds: 2200));
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(await tester.runAsync(() => library.figure(mia)), isNull);
      await settle(tester);
      expect(find.text('Mia'), findsNothing);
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
      overrides: [drawingLibraryProvider.overrideWithValue(library)],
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

  testWidgets('a layout is renamed, duplicated and deleted behind the gate',
      (tester) async {
    await fill(tester);
    final layout = (await tester.runAsync(() => library.saveLayout(
        name: 'Garden',
        fill: const SolidLayoutFill(0xFFFFFFFF),
        items: [LayoutItem(figure: figures['Tree']!.id, x: 0.5, y: 0.8)])))!;
    await pump(tester, const Size(390, 844));
    await tapKey(tester, 'libraryTab-backdrops');
    await tapKey(tester, 'layout-${layout.id.value}');
    await tapKey(tester, 'layoutRename');
    await tester.enterText(
        find.byKey(const ValueKey('layoutNameField')), 'Park');
    await tapKey(tester, 'layoutNameOk');
    expect(
        (await tester.runAsync(() => library.layout(layout.id)))!.name, 'Park');
    await tapKey(tester, 'layout-${layout.id.value}');
    await tapKey(tester, 'layoutDuplicate');
    expect(await tester.runAsync(library.layouts), hasLength(2));
    await tapKey(tester, 'layout-${layout.id.value}');
    await tapKey(tester, 'layoutDelete');
    await tapKey(tester, 'parentGateCancel');
    expect(await tester.runAsync(library.layouts), hasLength(2));
    await tapKey(tester, 'layout-${layout.id.value}');
    await tapKey(tester, 'layoutDelete');
    await holdGate(tester, const Duration(milliseconds: 2200));
    expect(await tester.runAsync(() => library.layout(layout.id)), isNull);
  });

  testWidgets('deleting a drawing is behind the parent gate (German)',
      (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('de')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await fill(tester);
    await pump(tester, const Size(1366, 1024));
    await tapKey(tester, 'openDrawing-${room.id.value}');
    await tapKey(tester, 'drawingDelete');
    expect(find.text('Für Erwachsene'), findsOneWidget);
    await holdGate(tester, const Duration(milliseconds: 2200));
    expect(await tester.runAsync(() => library.drawing(room.id)), isNull);
  });
}
