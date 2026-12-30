// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';
import 'fixtures/test_photos.dart';
import 'support/item_pages.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/start_app.dart';

/// The whole M2 loop on a real device with the real OpenCV, in English: the made-up test
/// photo `boy-in-the-kitchen.jpg` and a synthetic sheet (fox, owl, tree) are scanned; in the
/// review the kitchen's largest figure is named "Ben" and the sheet's figures "Fox", "Owl" and
/// "Tree" (no role questions); then default roles are set as in the figure sheet: Ben, the fox
/// and the owl act, the rest is fixed. A stage set is composed on the kitchen's background plate
/// (ADR-0015) with the fox (an actor by its default role), a kitchen element made movable and the
/// sheet's tree, fixed and making sounds, with a title and a setting; it is duplicated and the
/// owl added to the copy. The kitchen's drawing opens "try on stage"; on paper the tree is cast and
/// wiggles (ADR-0011) and the owl, drawn from above (ADR-0012), turns round; the stage set is
/// tried on stage: the tree says its line with the speaker cue and has no motion step.
/// Screenshots `stage-set-editor-en`, `try-on-stage-en`, `top-view-turn-en`,
/// `stage-set-stage-en`. Every saved cut is measured (ADR-0014).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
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

  /// Pumps until [finder] shows; after [limit] of real time it fails, unless [orFail] is false.
  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration limit = const Duration(seconds: 10),
      bool orFail = true}) async {
    final clock = Stopwatch()..start();
    while (!shows(finder) && clock.elapsed < limit) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    if (orFail && !shows(finder)) fail('$finder did not show within $limit');
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    // A page's rarer actions are under "more"; a tile of the library is below the pages.
    await reach(tester, key);
    final finder = find.byKey(ValueKey(key));
    // A tile whose list is still loading (the try-on-stage screen's backdrops on a slow
    // device; nightly iOS phone run 48589895585) appears a little later.
    await waitFor(tester, finder, orFail: false);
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

  String fieldText(WidgetTester tester, String key) =>
      tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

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

  testWidgets('scan, cut out, compose a stage set, try on stage (en)',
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
    final stageSets = DriftStageSetLibrary(
        StoriesDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      photoSourceProvider.overrideWithValue(_Source([
        _Photo(testPhotos['boy-in-the-kitchen']!),
        _Photo(sheetPhoto),
      ])),
    ]);
    await tester.pumpAndSettle();

    // Scan both photos, then review the figures of each drawing.
    await tapKey(tester, 'scanDrawing');
    await tapKey(tester, 'scanPickPhotos');
    await tapKey(tester, 'scanSave');
    await tapKey(tester, 'scanSave');
    await tapKey(tester, 'scanReviewFigures');
    expect(find.byType(FigureReviewScreen), findsOneWidget);

    // The kitchen: the largest figure is Ben. Roles are not set in the review (plan
    // default-roles): the family sets default roles in the figure sheet, done below through
    // the library.
    var controller = controllerOf(tester);
    expect(controller.phase, ReviewPhase.editing);
    final room = controller.drawing;
    final byArea = [...controller.session!.figures]
      ..sort((a, b) => b.mask.area.compareTo(a.mask.area));
    expect(byArea.length, greaterThanOrEqualTo(4));
    controller.setName(byArea.first.key, 'Ben');
    await tester.pumpAndSettle();
    await tapKey(tester, 'reviewSave');

    // The sheet: fox, owl and tree (by position: the tree is the rightmost).
    controller = controllerOf(tester);
    final sheet = controller.drawing;
    expect(sheet.id, isNot(room.id));
    final byX = [...controller.session!.figures]
      ..sort((a, b) => a.mask.bounds!.x.compareTo(b.mask.bounds!.x));
    expect(byX, hasLength(3));
    controller.setName(byX[0].key, 'Fox');
    controller.setName(byX[1].key, 'Owl');
    // The owl is drawn from above, pointing up (ADR-0012): on stage it turns to point where
    // it moves.
    controller.setOrientation(byX[1].key, FigureOrientation.top(90));
    controller.setName(byX[2].key, 'Tree');
    await tester.pumpAndSettle();
    await tapKey(tester, 'reviewSave');
    expect(find.byType(FigureReviewScreen), findsNothing);

    // Default roles as the family sets them in the figure sheet: Ben, the fox and the owl act,
    // the kitchen's other figures and the tree are fixed.
    for (final f in [
      ...await library.figures(drawing: room.id),
      ...await library.figures(drawing: sheet.id),
    ]) {
      await library.updateFigure(f.id,
          defaultRole: const {'Ben', 'Fox', 'Owl'}.contains(f.name)
              ? DefaultRole.actor
              : DefaultRole.fixed);
    }
    final roomScenery = [
      for (final f in await library.figures(drawing: room.id))
        if (f.defaultRole == DefaultRole.fixed) f
    ];
    final sheetFigures = await library.figures(drawing: sheet.id);
    final tree = sheetFigures.singleWhere((f) => f.name == 'Tree');
    expect((tree.defaultRole, tree.makesSounds), (DefaultRole.fixed, false));
    final fox = sheetFigures.firstWhere((f) => f.name == 'Fox');
    final owl = sheetFigures.firstWhere((f) => f.name == 'Owl');
    expect((fox.defaultRole, fox.makesSounds), (DefaultRole.actor, true));
    expect(owl.orientation, FigureOrientation.top(90));
    expect(roomScenery.length, greaterThanOrEqualTo(3));
    // Each cut was measured on the device while it was saved (ADR-0014).
    for (final figure in [fox, owl, tree, ...roomScenery]) {
      final look = (await library.figureMetadata(figure.id))?.measured;
      expect(look, isNotNull, reason: '${figure.name} measured');
      expect(look!.heightShare, greaterThan(0));
      // The sheet's crayon figures have colours; a photo's pale scenery may have none.
      if (figure.drawing == sheet.id) {
        expect(look.colours, isNotEmpty, reason: '${figure.name} colours');
      }
    }

    // Back to the start screen, into the library.
    while (!shows(find.byKey(const ValueKey('library')))) {
      // The system back: it also leaves a thing's page and the scan's "What next?".
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    await tapKey(tester, 'library');

    // The kitchen's automatic background plate (ADR-0015): the review's save started painting it
    // in the background. Not polled for a fixed time: a debug build on a CI emulator paints the
    // real photo for most of a minute, and longer on a slow runner (PRs #136, #137: still none
    // after 60 s). Joining the painting that runs (the plates share one run per drawing) waits
    // exactly as long as it takes, and shows its error if it fails.
    Future<Figure?> automaticPlate() async {
      for (final f
          in await library.figures(drawing: room.id, withPlates: true)) {
        if (f.plate is AllCutOutsRemoved) return f;
      }
      return null;
    }

    var plate = await automaticPlate();
    if (plate == null) {
      final painting = Stopwatch()..start();
      await ProviderScope.containerOf(
              tester.element(find.byType(KritzelTheaterApp)))
          .read(backgroundPlatesProvider)
          .refresh(room.id);
      debugPrint('the room\'s plate was painted ${painting.elapsed} later');
      plate = await automaticPlate();
    }
    expect(plate, isNotNull, reason: 'the room has its automatic plate');

    // A stage set on the kitchen's plate: the fox acts, a kitchen element is movable, the sheet's
    // tree is fixed and makes sounds (it speaks but never moves).
    await tapKey(tester, 'libraryTab-stageSets');
    await tapKey(tester, 'newStageSet');
    await tapKey(tester, 'stageSetBase-${plate!.id.value}');
    await tapKey(tester, 'stageSetAdd-${fox.id.value}');
    expect(
        tester
            .widget<ChoiceTile>(find.byKey(const ValueKey('stageRole-actor')))
            .selected,
        isTrue,
        reason: 'the fox starts with its default role');
    await tapKey(tester, 'stageSetAdd-${roomScenery[0].id.value}');
    await tapKey(tester, 'stageRole-movable');
    await tapKey(tester, 'stageSetAdd-${tree.id.value}');
    expect(
        tester
            .widget<ChoiceTile>(find.byKey(const ValueKey('stageRole-fixed')))
            .selected,
        isTrue);
    await tapKey(tester, 'stageSetMakesSounds');
    await typeInto(
        tester, find.byKey(const ValueKey('stageSetFigureName')), 'Old tree');
    await typeInto(
        tester, find.byKey(const ValueKey('stageSetTitle')), 'Garden');
    await typeInto(tester, find.byKey(const ValueKey('stageSetSetting')),
        'Behind the house');
    for (final (key, text) in [
      ('stageSetFigureName', 'Old tree'),
      ('stageSetTitle', 'Garden'),
      ('stageSetSetting', 'Behind the house'),
    ]) {
      expect(fieldText(tester, key), text, reason: '$key holds its text');
    }
    await takeScreenshot(tester, 'stage-set-editor-en');
    await tapKey(tester, 'stageSetSave');
    // Saved: back on the stage set's page, where the copy was started; the tab is below.
    await waitFor(tester, find.byKey(const ValueKey('stageSetPage')),
        limit: const Duration(seconds: 30));
    await backToLibrary(tester);
    await waitFor(tester, find.byKey(const ValueKey('newStageSet')),
        limit: const Duration(seconds: 30));
    await settle(tester);
    final garden = (await stageSets.stageSets()).single;
    expect((garden.title, garden.setting), ('Garden', 'Behind the house'));
    final screen = garden.screens.single;
    expect((screen.base as PlateScreenBase).plate, FigureRef(plate.id.value));
    expect([for (final f in screen.figures) f.role],
        [StageRole.actor, StageRole.movable, StageRole.fixed]);
    final oldTree = screen.figures.last;
    expect((oldTree.makesSounds, oldTree.name), (true, 'Old tree'));

    // Duplicate and edit: the owl joins the copy; the original stays.
    await tapKey(tester, 'stageSet-${garden.id.value}');
    await tapKey(tester, 'stageSetDuplicate');
    await tapKey(tester, 'stageSetAdd-${owl.id.value}');
    await tapKey(tester, 'stageSetSave');
    // Saved: back on the stage set's page, where the copy was started; the tab is below.
    await waitFor(tester, find.byKey(const ValueKey('stageSetPage')),
        limit: const Duration(seconds: 30));
    await backToLibrary(tester);
    await waitFor(tester, find.byKey(const ValueKey('newStageSet')),
        limit: const Duration(seconds: 30));
    await settle(tester);
    final sets = await stageSets.stageSets();
    expect(sets, hasLength(2));
    final copy = sets.singleWhere((s) => s.id != garden.id);
    expect(copy.screens.single.figures, hasLength(4));
    expect((await stageSets.stageSet(garden.id))!.screens.single.figures,
        hasLength(3));

    // Try on stage from the kitchen's drawing ("Open as scene" is gone, plan default-roles).
    await tapKey(tester, 'libraryTab-images');
    await tapKey(tester, 'openDrawing-${room.id.value}');
    expect(find.byKey(const ValueKey('drawingOpenAsScene')), findsNothing);
    await tapKey(tester, 'drawingTryOnStage');
    expect(find.byType(TryOnStageScreen), findsOneWidget);

    // On paper the tree is cast and wiggles (any figure can be cast, ADR-0011); the owl, drawn
    // from above (ADR-0012), turns round as it exits.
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

    await tapKey(tester, 'tryBackdrop-paper');
    await tapKey(tester, 'tryFigure-${fox.id.value}');
    await tapKey(tester, 'tryFigure-${owl.id.value}');
    await tapKey(tester, 'tryFigure-${tree.id.value}');
    await takeScreenshot(tester, 'try-on-stage-en');
    await playToEnd(tester, whileRunning: topViewTurn, check: (script) {
      final treeRole = script.cast
          .singleWhere((m) => m.figure == FigureRef(tree.id.value))
          .id;
      final steps = [
        for (final step in script.scenes.single.timeline)
          if (step is TogetherStep) ...step.steps else step
      ];
      expect(
          steps.whereType<WiggleStep>().map((s) => s.role), contains(treeRole),
          reason: 'the silent tree wiggles');
    });

    // The stage set on stage: its flat image, its live figures in place; the old tree (fixed,
    // makes sounds) says its line with the speaker cue and never moves.
    while (!shows(find.byKey(const ValueKey('library')))) {
      // The system back: it also leaves a thing's page and the scan's "What next?".
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stageSets');
    await tapKey(tester, 'stageSet-${garden.id.value}');
    await tapKey(tester, 'stageSetTry');
    expect(find.byType(TryOnStageScreen), findsOneWidget);
    RoleId? treeRole;
    Future<void> treeSpeaks(TheaterProbe probe) async {
      var paused = false;
      // Read at freeze time: the tree's line is on (a slow tablet may be late).
      probe
          .pauseWhen((p) => treeRole != null && p.speakerCue?.role == treeRole)
          .then((_) => paused = true);
      final clock = Stopwatch()..start();
      while (!paused) {
        if (clock.elapsed > const Duration(minutes: 2)) {
          fail('the tree never spoke');
        }
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump();
      await binding.takeScreenshot('stage-set-stage-en');
      probe.resume();
    }

    await playToEnd(tester, check: (script) {
      final scene = script.scenes.single;
      expect(scene.backdrop, isA<ImageBackdrop>(),
          reason: 'a stage set plays its flat image');
      expect([for (final c in script.cast) c.name],
          ['Fox', 'Old tree', isA<String>()]);
      treeRole = script.cast[1].id;
      expect(scene.onStage.map((p) => p.role), contains(treeRole));
      final steps = [
        for (final step in scene.timeline)
          if (step is TogetherStep) ...step.steps else step
      ];
      bool moves(TimelineStep s) => switch (s) {
            MoveStep(:final role) ||
            BounceStep(:final role) ||
            ExitStep(:final role) ||
            EnterStep(:final role) ||
            WiggleStep(:final role) =>
              role == treeRole,
            _ => false,
          };
      expect(steps.where(moves), isEmpty, reason: 'a fixed figure never moves');
      expect(
          steps.whereType<SayStep>().where((s) =>
              s.speaker is RoleSpeaker &&
              (s.speaker as RoleSpeaker).role == treeRole),
          hasLength(1),
          reason: 'it says its line');
    }, whileRunning: treeSpeaks);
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
