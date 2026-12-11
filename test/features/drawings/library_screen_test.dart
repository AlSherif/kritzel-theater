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
import 'package:kritzel_theater/features/drawings/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/domain/saved_backdrop.dart';
import 'package:kritzel_theater/features/drawings/presentation/backdrop_composer_screen.dart';
import 'package:kritzel_theater/features/drawings/presentation/drawings_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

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

/// Renders every flat image as the same small "JPEG".
class _FakeRenderer implements BackdropRenderer {
  int calls = 0;

  @override
  Future<Uint8List> render(FlatBase base, List<FlatItem> items) async {
    calls++;
    return _jpeg;
  }
}

/// Paints nothing out; remembers what it was asked to remove.
class _FakeRemover implements ActorRemover {
  List<ActorCutout> last = const [];

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    last = actors;
    return drawingJpeg;
  }
}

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
  late _FakeRenderer renderer;
  late _FakeRemover remover;

  setUp(() {
    renderer = _FakeRenderer();
    remover = _FakeRemover();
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

  FigureDraft draft(SuggestedRole role, String name, int height,
          {int x = 10}) =>
      FigureDraft(
        spritePng: _png,
        maskPng: _png,
        box: PixelBox(x: x, y: 10, width: 40, height: height),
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
          draft(SuggestedRole.scenery, 'Tree', 180, x: 80),
          draft(SuggestedRole.scenery, 'House', 100, x: 160),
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
    // The editor's preview spinner turns until its painting (real I/O) is done.
    final painting = find.byKey(const ValueKey('composerPainting'));
    for (var i = 0;
        i < 10 || (i < 200 && painting.evaluate().isNotEmpty);
        i++) {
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
      overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        backdropRendererProvider.overrideWithValue(renderer),
        actorRemoverProvider.overrideWithValue(remover),
      ],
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

  /// Taps the editor's save and waits (real I/O: saving, rendering the flat image) until the
  /// editor has closed.
  Future<void> save(WidgetTester tester) async {
    final finder = find.byKey(const ValueKey('composerSave'));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    for (var i = 0; i < 200 && finder.evaluate().isNotEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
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
      // (Below the view chooser on a low screen: scroll to it.)
      await tester.scrollUntilVisible(find.byIcon(Icons.toys), 100,
          scrollable: find.descendant(
              of: find.byKey(const ValueKey('libraryFigures')),
              matching: find.byType(Scrollable)));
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
      await tapKey(tester, 'newBackdropPaper');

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
      await save(tester);

      var layouts = await tester.runAsync(library.backdrops);
      expect(layouts!.single.name, 'Night');
      final first = layouts.single;
      expect(
          first.base,
          const PaperBase(
              GradientLayoutFill(topArgb: 0xFF0E1A3A, bottomArgb: 0xFF2E3F72)));
      // Saving rendered its flat image.
      expect(first.flat, isNotNull);
      expect(renderer.calls, 1);
      // Arranged tallest first (tree, house); the tree was moved to the front.
      expect([for (final i in first.items) i.figure],
          [figures['House']!.id, figures['Tree']!.id]);
      expect(first.items.last.facing, StageFacing.left);
      expect(first.items.last.scale, greaterThan(first.items.first.scale));
      expect(first.items.first.y, 0.8);

      // Second backdrop: the tree again plus the sun from the other drawing.
      await tapKey(tester, 'composeBackdrop');
      await tapKey(tester, 'newBackdropPaper');
      await tapKey(tester, 'composerFilter-${sheet.id.value}');
      expect(
          find.byKey(ValueKey('composerElement-${figures['Tree']!.id.value}')),
          findsNothing);
      await tapKey(tester, 'composerElement-${figures['Sun']!.id.value}');
      await tapKey(tester, 'composerFilter-all');
      await tapKey(tester, 'composerElement-${figures['Tree']!.id.value}');
      await tapKey(tester, 'composerBack');
      await tapKey(tester, 'fill-sand');
      await save(tester);
      layouts = await tester.runAsync(library.backdrops);
      expect(layouts, hasLength(2));
      expect({for (final i in layouts!.first.items) i.figure},
          {figures['Sun']!.id, figures['Tree']!.id});
      expect(layouts.first.items.first.figure, figures['Tree']!.id);
      expect(
          find.byKey(ValueKey('backdrop-${first.id.value}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the composer filters every figure by role chips and places a '
        'suggested actor ($label)', (tester) async {
      await fill(tester);
      await pump(tester, size);
      await tapKey(tester, 'libraryTab-backdrops');
      await tapKey(tester, 'composeBackdrop');
      await tapKey(tester, 'newBackdropPaper');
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
      await save(tester);

      final layout = (await tester.runAsync(library.backdrops))!.single;
      expect([for (final i in layout.items) i.figure],
          [figures['Mia']!.id, figures['Ball']!.id]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'plates are listed first in their drawing with a badge; the automatic '
        'one has no delete ($label)', (tester) async {
      await fill(tester);
      late Figure automatic, chosen;
      // A decodable JPEG: the tile shows the plate's sprite.
      final black = cv.Mat.zeros(2, 3, cv.MatType.CV_8UC3);
      final plateJpeg = Uint8List.fromList(cv.imencode('.jpg', black).$2);
      black.dispose();
      await tester.runAsync(() async {
        automatic = await library.storePlate(
            room.id, plateJpeg, const AllCutOutsRemoved());
        chosen = await library.storePlate(
            room.id, plateJpeg, ChosenRemoved([figures['Mia']!.id]));
      });
      await pump(tester, size);
      await tapKey(tester, 'libraryTab-figures');
      for (final plate in [automatic, chosen]) {
        await tester.scrollUntilVisible(
            find.byKey(ValueKey('plateBadge-${plate.id.value}')), 100,
            scrollable: find.descendant(
                of: find.byKey(const ValueKey('libraryFigures')),
                matching: find.byType(Scrollable)));
        expect(find.byKey(ValueKey('plateBadge-${plate.id.value}')),
            findsOneWidget);
      }
      expect(find.text('Background'), findsWidgets);
      expect(find.byKey(ValueKey('deleteFigure-${automatic.id.value}')),
          findsNothing);
      expect(find.byKey(ValueKey('deleteFigure-${chosen.id.value}')),
          findsOneWidget);
      // First within their drawing: before Mia, the drawing's first cut-out.
      final order = [
        for (final e in find
            .byWidgetPredicate((w) =>
                w is Card &&
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('figure-'))
            .evaluate())
          ((e.widget.key! as ValueKey<String>).value)
      ];
      if (order.contains('figure-${figures['Mia']!.id.value}')) {
        expect(order.indexOf('figure-${automatic.id.value}'),
            lessThan(order.indexOf('figure-${figures['Mia']!.id.value}')));
      }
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
      // The room's automatic plate follows (the two remaining cut-outs painted out).
      Iterable<Figure> plates = const [];
      final watch = Stopwatch()..start();
      while (plates.isEmpty && watch.elapsed < const Duration(seconds: 10)) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        // The refresh runs in the test's zone: pumping lets it go on.
        await tester.pump();
        plates = (await tester.runAsync(
                () => library.figures(drawing: room.id, withPlates: true)))!
            .where((f) => f.isAutomaticPlate);
      }
      expect(plates, hasLength(1));
      expect([for (final a in remover.last) a.box.x], [80, 160]);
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

  testWidgets(
      'a saved backdrop is renamed, duplicated and edited, and deleted '
      'behind the gate', (tester) async {
    await fill(tester);
    final layout = (await tester.runAsync(() => library.saveBackdrop(
        name: 'Garden',
        base: const PaperBase(SolidLayoutFill(0xFFFFFFFF)),
        items: [LayoutItem(figure: figures['Tree']!.id, x: 0.5, y: 0.8)])))!;
    await pump(tester, const Size(390, 844));
    await tapKey(tester, 'libraryTab-backdrops');
    await tapKey(tester, 'backdrop-${layout.id.value}');
    await tapKey(tester, 'backdropRename');
    await tester.enterText(
        find.byKey(const ValueKey('layoutNameField')), 'Park');
    await tapKey(tester, 'layoutNameOk');
    expect((await tester.runAsync(() => library.backdrop(layout.id)))!.name,
        'Park');
    // Duplicate and edit: a new backdrop from the copied recipe, plus the sun.
    await tapKey(tester, 'backdrop-${layout.id.value}');
    await tapKey(tester, 'backdropDuplicate');
    await tapKey(tester, 'composerFilter-${sheet.id.value}');
    await tapKey(tester, 'composerElement-${figures['Sun']!.id.value}');
    await save(tester);
    final all = (await tester.runAsync(library.backdrops))!;
    expect(all, hasLength(2));
    final copy = all.firstWhere((b) => b.id != layout.id);
    expect([for (final i in copy.items) i.figure],
        [figures['Tree']!.id, figures['Sun']!.id]);
    expect(copy.items.first.id, isNot(layout.items.single.id));
    expect((await tester.runAsync(() => library.backdrop(layout.id)))!.items,
        hasLength(1),
        reason: 'the original is unchanged');
    // Edit: the same backdrop, its item keeps its id.
    await tapKey(tester, 'backdrop-${layout.id.value}');
    await tapKey(tester, 'backdropEdit');
    await tapKey(tester, 'composerArrange');
    await tapKey(tester, 'fill-sky');
    await save(tester);
    final edited = (await tester.runAsync(() => library.backdrop(layout.id)))!;
    expect(edited.items.single.id, layout.items.single.id,
        reason: 'arranging keeps item ids');
    expect((edited.base as PaperBase).fill, isA<GradientLayoutFill>());
    expect(await tester.runAsync(library.backdrops), hasLength(2));

    await tapKey(tester, 'backdrop-${layout.id.value}');
    await tapKey(tester, 'backdropDelete');
    await tapKey(tester, 'parentGateCancel');
    expect(await tester.runAsync(library.backdrops), hasLength(2));
    await tapKey(tester, 'backdrop-${layout.id.value}');
    await tapKey(tester, 'backdropDelete');
    await holdGate(tester, const Duration(milliseconds: 2200));
    expect(await tester.runAsync(() => library.backdrop(layout.id)), isNull);
  });

  for (final (size, label) in _sizes) {
    testWidgets(
        'a backdrop from a drawing keeps or paints out each figure '
        '($label)', (tester) async {
      await fill(tester);
      await pump(tester, size);
      await tapKey(tester, 'libraryTab-backdrops');
      await tapKey(tester, 'composeBackdrop');
      await tapKey(tester, 'newBackdropFromDrawing');
      await tapKey(tester, 'newBackdropDrawing-${room.id.value}');
      expect(find.byKey(const ValueKey('composerBaseHint')), findsOneWidget);
      expect(find.byKey(const ValueKey('fill-grass')), findsNothing);
      // Default: the actor Mia is painted out, the scenery stays.
      final mia = figures['Mia']!, tree = figures['Tree']!;
      expect(remover.last.map((c) => c.box), [mia.box]);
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
      await tapKey(tester, 'baseFigure-${mia.id.value}');
      await tapKey(tester, 'baseFigure-${tree.id.value}');
      await tester.pump(basePreviewDebounce);
      await settle(tester);
      expect((kept(mia), kept(tree)), (true, false));
      expect(remover.last.map((c) => c.box), [tree.box]);
      // Plus a figure from the other drawing.
      await tapKey(tester, 'composerFilter-${sheet.id.value}');
      await tapKey(tester, 'composerElement-${figures['Sun']!.id.value}');
      await save(tester);

      final saved = (await tester.runAsync(library.backdrops))!.single;
      final base = saved.base as DrawingBase;
      expect(base.drawing, room.id);
      expect(base.choices, {
        mia.id: BaseFigureChoice.keep,
        tree.id: BaseFigureChoice.remove,
      });
      expect([for (final i in saved.items) i.figure], [figures['Sun']!.id]);
      expect(saved.flat, isNotNull);
      expect(
          find.byKey(ValueKey('backdrop-${saved.id.value}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('"Backdrop without actors" opens the editor on the drawing',
      (tester) async {
    await fill(tester);
    await pump(tester, const Size(390, 844));
    await tapKey(tester, 'openDrawing-${room.id.value}');
    await tapKey(tester, 'drawingRemoveActors');
    expect(find.byKey(const ValueKey('composerBaseHint')), findsOneWidget);
    expect(find.byKey(ValueKey('baseFigure-${figures['Mia']!.id.value}')),
        findsOneWidget);
    expect(remover.last.map((c) => c.box), [figures['Mia']!.box]);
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
