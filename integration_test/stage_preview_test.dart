// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/presentation/review_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';
import 'fixtures/real_photos.dart';

/// The whole M2 loop on a real device with the real OpenCV, in English: the owner's real
/// photo `girl-in-her-room.jpg` and a synthetic sheet (fox, owl, tree) are scanned; in the
/// review the room's largest figure becomes the actor "Mia" and the rest background elements,
/// the sheet's fox and owl actors and its tree a background element. A paper backdrop is
/// composed from two of the room's elements; a saved backdrop is built from the room (Mia
/// painted out by default, its smallest element painted out by a tap, the rest kept) plus the
/// sheet's tree, then duplicated with the painted-out element added back as an item
/// (ADR-0013). The room is opened as a scene with the fox added, and each saved backdrop is
/// tried on stage until the show ends: the tree isn't offered on the backdrops it is painted
/// into, and on the paper backdrop it plays along and wiggles, since any figure can be cast
/// (ADR-0011); there the owl, drawn from above (ADR-0012), turns round on stage. Screenshots
/// `composer-en`, `backdrop-editor-en`, `original-setup-en`, `try-on-stage-en`,
/// `saved-backdrop-stage-en`, `top-view-turn-en`. Every saved cut is measured (ADR-0014).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  Future<void> takeScreenshot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  /// Waits for the background work (OpenCV in an isolate, database, files) to finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 600; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      if (i >= 3 &&
          !shows(find.byType(CircularProgressIndicator, skipOffstage: false))) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  /// Pumps until [finder] shows or [limit] of real time has passed.
  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration limit = const Duration(seconds: 10)}) async {
    final clock = Stopwatch()..start();
    while (!shows(finder) && clock.elapsed < limit) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    // A tile whose list is still loading (the try-on-stage screen's backdrops on a slow
    // device; nightly iOS phone run 48589895585) appears a little later.
    await waitFor(tester, finder);
    if (finder.evaluate().isEmpty) {
      // A lazy list (the try-on-stage screen's) drops children far above the spot it was
      // scrolled to, and `ensureVisible` needs a built element: back to the top of each
      // vertical list first (nightly iOS phone run, issue #40).
      for (final list in find
          .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
          .evaluate()) {
        final position =
            ((list as StatefulElement).state as ScrollableState).position;
        position.jumpTo(position.minScrollExtent);
      }
      await tester.pumpAndSettle();
      await waitFor(tester, finder);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  ReviewController controllerOf(WidgetTester tester) => tester
      .state<FigureReviewScreenState>(find.byType(FigureReviewScreen))
      .controller;

  /// Plays the show on the theater screen to its end (never pumpAndSettle while it runs);
  /// [check] reads the played script once the theater is open, [whileRunning] gets the stage's
  /// probe once it has loaded.
  Future<void> playToEnd(WidgetTester tester,
      {void Function(StoryScript script)? check,
      Future<void> Function(TheaterProbe probe)? whileRunning}) async {
    await tester.tap(find.byKey(const ValueKey('tryPlay')));
    final clock = Stopwatch()..start();
    if (check != null) {
      while (!shows(find.byType(TheaterScreen))) {
        if (clock.elapsed > const Duration(seconds: 30)) fail('no theater');
        await tester.pump(const Duration(milliseconds: 100));
      }
      check(tester
          .widget<TheaterScreen>(find.byType(TheaterScreen))
          .script
          .script);
    }
    if (whileRunning != null) {
      TheaterProbe? probe;
      while (probe == null) {
        if (clock.elapsed > const Duration(seconds: 30)) fail('no stage');
        await tester.pump(const Duration(milliseconds: 100));
        if (shows(find.byType(TheaterScreen))) {
          probe =
              TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen)));
        }
      }
      await whileRunning(probe);
    }
    while (!shows(find.byKey(const ValueKey('replay')))) {
      if (clock.elapsed > const Duration(minutes: 2)) fail('show not ended');
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(TheaterScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pumpAndSettle();
  }

  testWidgets('scan, cut out, compose, remove actors, try on stage (en)',
      (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final sheetPhoto = (await tester.runAsync(() async {
      final sheet = (await separateSheets(width: 1000, height: 714)).first;
      return (await syntheticPhoto(sheet: sheet.png)).jpeg;
    }))!;
    final root = await Directory.systemTemp.createTemp('stage_preview_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        photoSourceProvider.overrideWithValue(_Source([
          _Photo(realPhotos['girl-in-her-room']!),
          _Photo(sheetPhoto),
        ])),
      ],
      child: const KritzelTheaterApp(),
    ));
    await tester.pumpAndSettle();

    // Scan both photos, then review the figures of each drawing.
    await tapKey(tester, 'scanDrawing');
    await tapKey(tester, 'scanPickPhotos');
    await tapKey(tester, 'scanSave');
    await tapKey(tester, 'scanSave');
    await tapKey(tester, 'scanReviewFigures');
    expect(find.byType(FigureReviewScreen), findsOneWidget);

    // The room: the largest figure is the actor, the others background elements.
    var controller = controllerOf(tester);
    expect(controller.phase, ReviewPhase.editing);
    final room = controller.drawing;
    final byArea = [...controller.session!.figures]
      ..sort((a, b) => b.mask.area.compareTo(a.mask.area));
    expect(byArea.length, greaterThanOrEqualTo(4));
    controller.setRole(byArea.first.key, SuggestedRole.actor);
    controller.setName(byArea.first.key, 'Mia');
    for (final figure in byArea.skip(1)) {
      controller.setRole(figure.key, SuggestedRole.scenery);
    }
    await tester.pumpAndSettle();
    await tapKey(tester, 'reviewSave');

    // The sheet: fox and owl act, the tree is a background element (by position: the tree
    // is the rightmost).
    controller = controllerOf(tester);
    final sheet = controller.drawing;
    expect(sheet.id, isNot(room.id));
    final byX = [...controller.session!.figures]
      ..sort((a, b) => a.mask.bounds!.x.compareTo(b.mask.bounds!.x));
    expect(byX, hasLength(3));
    controller.setRole(byX[0].key, SuggestedRole.actor);
    controller.setName(byX[0].key, 'Fox');
    controller.setRole(byX[1].key, SuggestedRole.actor);
    controller.setName(byX[1].key, 'Owl');
    // The owl is drawn from above, pointing up (ADR-0012): on stage it turns to point where
    // it moves.
    controller.setOrientation(byX[1].key, FigureOrientation.top(90));
    controller.setRole(byX[2].key, SuggestedRole.scenery);
    await tester.pumpAndSettle();
    await tapKey(tester, 'reviewSave');
    expect(find.byType(FigureReviewScreen), findsNothing);

    final roomScenery =
        await library.figures(drawing: room.id, role: SuggestedRole.scenery);
    final tree =
        (await library.figures(drawing: sheet.id, role: SuggestedRole.scenery))
            .single;
    final fox = (await library.figures(drawing: sheet.id))
        .firstWhere((f) => f.name == 'Fox');
    final owl = (await library.figures(drawing: sheet.id))
        .firstWhere((f) => f.name == 'Owl');
    expect(owl.orientation, FigureOrientation.top(90));
    expect(roomScenery.length, greaterThanOrEqualTo(3));
    // Each cut was measured on the device while it was saved (ADR-0014).
    for (final figure in [fox, owl, tree, ...roomScenery]) {
      final look = (await library.figureMetadata(figure.id))?.measured;
      expect(look, isNotNull, reason: '${figure.name} measured');
      expect(look!.heightShare, greaterThan(0));
      // The sheet's crayon figures have colours; a real photo's pale scenery may have none.
      if (figure.drawing == sheet.id) {
        expect(look.colours, isNotEmpty, reason: '${figure.name} colours');
      }
    }

    // Back to the start screen, into the library.
    while (!shows(find.byKey(const ValueKey('library')))) {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tapKey(tester, 'library');

    // A paper backdrop from two of the room's elements.
    await tapKey(tester, 'libraryTab-stageSets');
    await tapKey(tester, 'composeBackdrop');
    await tapKey(tester, 'newBackdropPaper');
    await tapKey(tester, 'composerElement-${roomScenery[0].id.value}');
    await tapKey(tester, 'composerElement-${roomScenery[1].id.value}');
    await tapKey(tester, 'composerArrange');
    await tapKey(tester, 'fill-sky');
    await takeScreenshot(tester, 'composer-en');
    await tapKey(tester, 'composerSave');
    final paper = (await library.backdrops()).single;
    expect(paper.base, isA<PaperBase>());

    // A saved backdrop from the room: Mia is painted out by default; the smallest element
    // (drawn on top, so its outline takes the tap) is painted out too; plus the sheet's tree.
    final bySize = [...roomScenery]..sort((a, b) =>
        (a.box.width * a.box.height).compareTo(b.box.width * b.box.height));
    final removed = bySize.first;
    await tapKey(tester, 'composeBackdrop');
    await tapKey(tester, 'newBackdropFromDrawing');
    await tapKey(tester, 'newBackdropDrawing-${room.id.value}');
    await tapKey(tester, 'baseFigure-${removed.id.value}');
    await tapKey(tester, 'composerFilter-${sheet.id.value}');
    await tapKey(tester, 'composerElement-${tree.id.value}');
    await settle(tester);
    await takeScreenshot(tester, 'backdrop-editor-en');
    await tapKey(tester, 'composerSave');
    final fromRoom =
        (await library.backdrops()).singleWhere((b) => b.base is DrawingBase);
    final roomBase = fromRoom.base as DrawingBase;
    expect(roomBase.drawing, room.id);
    expect(roomBase.choices, {removed.id: BaseFigureChoice.remove});
    expect([for (final i in fromRoom.items) i.figure], [tree.id]);
    expect(fromRoom.flat, isNotNull, reason: 'saving renders the flat image');

    // Duplicate and edit: the painted-out element comes back as an item.
    await tapKey(tester, 'backdrop-${fromRoom.id.value}');
    await tapKey(tester, 'backdropDuplicate');
    await tapKey(tester, 'composerFilter-${room.id.value}');
    await tapKey(tester, 'composerElement-${removed.id.value}');
    await tapKey(tester, 'composerSave');
    final backdrops = await library.backdrops();
    expect(backdrops, hasLength(3));
    final copy =
        backdrops.singleWhere((b) => b.id != fromRoom.id && b.id != paper.id);
    expect([for (final i in copy.items) i.figure], [tree.id, removed.id]);
    expect(copy.flat, isNotNull);
    expect((await library.backdrop(fromRoom.id))!.items, hasLength(1),
        reason: 'the original is unchanged');

    // The room as a scene, with the fox from the sheet.
    await tapKey(tester, 'libraryTab-images');
    await tapKey(tester, 'openDrawing-${room.id.value}');
    await tapKey(tester, 'drawingOpenAsScene');
    expect(find.byType(TryOnStageScreen), findsOneWidget);
    await tapKey(tester, 'tryFigure-${fox.id.value}');
    await takeScreenshot(tester, 'original-setup-en');
    await playToEnd(tester);

    // Each other backdrop with the fox. A figure painted into a composed backdrop isn't offered
    // as cast there; on the actor-free room the sheet's tree (a background element, silent)
    // plays along and wiggles, since any figure can be cast (ADR-0011).
    /// Freezes the stage shortly after the closing narrator line, while everyone exits and the
    /// owl turns, for the screenshot `top-view-turn-en`.
    Future<void> topViewTurn(TheaterProbe probe) async {
      var narratorLines = 0;
      var narrating = false;
      Stopwatch? exiting;
      var paused = false;
      probe.pauseWhen((p) {
        final cue = p.speakerCue;
        final isNarrator = cue != null && cue.role == null;
        if (isNarrator && !narrating) narratorLines++;
        narrating = isNarrator;
        if (narratorLines >= 2 && cue == null) {
          exiting ??= Stopwatch()..start();
        }
        // About halfway through the 250 ms turn (later on a slow device: still mid-exit).
        return exiting != null &&
            exiting!.elapsed >= const Duration(milliseconds: 120);
      }).then((_) => paused = true);
      final clock = Stopwatch()..start();
      while (!paused) {
        if (clock.elapsed > const Duration(minutes: 2)) fail('no exit');
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump();
      await binding.takeScreenshot('top-view-turn-en');
      probe.resume();
    }

    final treeTile = find.byKey(ValueKey('tryFigure-${tree.id.value}'));
    for (final backdrop in [paper, fromRoom, copy]) {
      await tapKey(tester, 'tryBackdrop-saved-${backdrop.id.value}');
      await tapKey(tester, 'tryFigure-${fox.id.value}');
      // On the paper backdrop the tree is cast, and the owl (drawn from above) joins: it
      // enters from the right and exits to the right, turning round at the start of its exit.
      final castTree = backdrop == paper;
      final withOwl = backdrop == paper;
      if (withOwl) await tapKey(tester, 'tryFigure-${owl.id.value}');
      if (!castTree) {
        expect(treeTile, findsNothing, reason: 'the tree is in this backdrop');
      }
      if (castTree) {
        await tapKey(tester, 'tryFigure-${tree.id.value}');
        expect(
            tester
                .widget<Semantics>(find
                    .descendant(of: treeTile, matching: find.byType(Semantics))
                    .first)
                .properties
                .selected,
            isTrue,
            reason: 'a background element is cast');
        await takeScreenshot(tester, 'try-on-stage-en');
      }
      Future<void> savedStage(TheaterProbe probe) async {
        // The stage plays the flat image as an image backdrop.
        await tester.pump(const Duration(milliseconds: 500));
        await binding.takeScreenshot('saved-backdrop-stage-en');
      }

      await playToEnd(tester,
          whileRunning: withOwl
              ? topViewTurn
              : backdrop == fromRoom
                  ? savedStage
                  : null, check: (script) {
        final played = script.scenes.single.backdrop;
        expect(played, isA<ImageBackdrop>());
        expect(
            (played as ImageBackdrop).drawing, DrawingRef(backdrop.flat!.value),
            reason: 'a saved backdrop plays its flat image');
        if (castTree) {
          final treeRole = script.cast
              .singleWhere((m) => m.figure == FigureRef(tree.id.value))
              .id;
          final steps = [
            for (final step in script.scenes.single.timeline)
              if (step is TogetherStep) ...step.steps else step
          ];
          expect(steps.whereType<WiggleStep>().map((s) => s.role),
              contains(treeRole),
              reason: 'the silent tree wiggles');
        }
      });
    }
    expect(tester.takeException(), isNull);
  });
}

class _Photo implements PickedPhoto {
  _Photo(this.bytes);

  final Uint8List bytes;

  @override
  Future<Uint8List> readBytes() async => bytes;

  @override
  Future<void> discard() async {}
}

class _Source implements PhotoSource {
  _Source(this.photos);

  final List<_Photo> photos;

  @override
  Future<PickedPhoto?> takePhoto() async => photos.first;

  @override
  Future<List<PickedPhoto>> pickPhotos(
          {int limit = maxPhotosPerSession}) async =>
      photos;
}
