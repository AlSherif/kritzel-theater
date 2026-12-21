// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';
import 'fixtures/real_photos.dart';
import 'support/quiet_hints.dart';

/// A wide stage set on a real device with the real OpenCV (plan wide-stage-sets): the owner's
/// real photo `girl-in-her-room.jpg` and a synthetic sheet are scanned, so each drawing gets its
/// automatic background plate (ADR-0015). In the editor a stage set gets three screens: the
/// room's plate with the room's largest figure (an actor), to the right the whole sheet, added
/// through the "Add scene" dialog from its image, with the same figure, then down the room's plate, reached over the sheet's plate as
/// a repeating tile for two screens (a way down, format v2) (screenshot `wide-stage-set-editor-<locale>`). Saved, it
/// shows "3 screens" in the Stage sets tab and plays through: the stage pans (screenshot
/// `wide-stage-set-pan-<locale>`) and travels; the played script has the figure as one role in
/// the first two scenes.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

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

  /// Pumps until [finder] shows; fails when it hasn't after [limit] of real time.
  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration limit = const Duration(seconds: 20)}) async {
    final clock = Stopwatch()..start();
    while (!shows(finder) && clock.elapsed < limit) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    if (!shows(finder)) fail('$finder did not show within $limit');
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    // The library tabs stay alive offscreen: the first match is the one on screen.
    await waitFor(tester, find.byKey(ValueKey(key)));
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  ReviewController controllerOf(WidgetTester tester) => tester
      .state<FigureReviewScreenState>(find.byType(FigureReviewScreen))
      .controller;

  /// Taps base [figure] in the editor's base list. The list is lazy and keeps its scroll
  /// offset (choosing a base scrolls it there), so it goes back to its start, where the plates
  /// are, first.
  Future<void> tapBase(WidgetTester tester, Figure figure) async {
    await waitFor(tester, find.byKey(const ValueKey('stageSetPlates')));
    final list = find.descendant(
        of: find.byKey(const ValueKey('stageSetPlates')),
        matching: find.byType(Scrollable));
    tester.state<ScrollableState>(list).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tapKey(tester, 'stageSetBase-${figure.id.value}');
  }

  /// The automatic plate of [drawing], waited for (the fill runs in the background) for up to
  /// three minutes of real time.
  Future<Figure> automaticPlate(
      WidgetTester tester, DrawingLibrary library, DrawingId drawing) async {
    final waited = Stopwatch()..start();
    while (waited.elapsed < const Duration(minutes: 3)) {
      for (final f
          in await library.figures(drawing: drawing, withPlates: true)) {
        if (f.isAutomaticPlate) return f;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await tester.pump();
    }
    fail('no background plate after ${waited.elapsed}');
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets('a wide stage set, played through (${locale.languageCode})',
        (tester) async {
      final lang = locale.languageCode;
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final sheetPhoto = (await tester.runAsync(() async {
        final sheet = (await separateSheets(width: 1000, height: 714)).first;
        return (await syntheticPhoto(sheet: sheet.png)).jpeg;
      }))!;
      final root = await Directory.systemTemp.createTemp('wide_sets_test');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);
      final storiesDb = StoriesDatabase(NativeDatabase.memory());
      final stageSets = DriftStageSetLibrary(
          storiesDb, () async => Directory('${root.path}/stories'));
      addTearDown(stageSets.close);
      // The stories' answer to "where is this used" (appOverrides) asks this one.
      final stories = DriftStoryLibrary(storiesDb, closeDatabase: false);
      addTearDown(stories.close);
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          drawingLibraryProvider.overrideWithValue(library),
          stageSetLibraryProvider.overrideWithValue(stageSets),
          storyLibraryProvider.overrideWithValue(stories),
          ...appOverrides(),
          photoSourceProvider.overrideWithValue(_Source([
            _Photo(realPhotos['girl-in-her-room']!),
            _Photo(sheetPhoto),
          ])),
        ],
        child: const KritzelTheaterApp(),
      ));
      await tester.pumpAndSettle();

      // Scan both photos and save their figures as found.
      await tapKey(tester, 'scanDrawing');
      await tapKey(tester, 'scanPickPhotos');
      await tapKey(tester, 'scanSave');
      await tapKey(tester, 'scanSave');
      await tapKey(tester, 'scanReviewFigures');
      // The room is reviewed first, then the sheet.
      final room = controllerOf(tester).drawing;
      await tapKey(tester, 'reviewSave');
      final sheet = controllerOf(tester).drawing;
      expect(sheet.id, isNot(room.id));
      await tapKey(tester, 'reviewSave');
      expect(find.byType(FigureReviewScreen), findsNothing);
      // The room's largest cut-out plays the traveller; an actor by default here.
      final cutOuts = await library.figures(drawing: room.id);
      final traveller = ([...cutOuts]..sort((a, b) =>
              (b.box.width * b.box.height)
                  .compareTo(a.box.width * a.box.height)))
          .first;
      await library.updateFigure(traveller.id,
          name: 'Mia', defaultRole: DefaultRole.actor);
      final roomPlate = await automaticPlate(tester, library, room.id);
      final sheetPlate = await automaticPlate(tester, library, sheet.id);

      // Back to the start screen, into the library's Stage sets tab.
      while (!shows(find.byKey(const ValueKey('library')))) {
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tapKey(tester, 'library');
      await tapKey(tester, 'libraryTab-stageSets');
      await tapKey(tester, 'newStageSet');

      // Screen 1: the room's plate with Mia.
      await tapBase(tester, roomPlate);
      await tapKey(tester, 'stageSetAdd-${traveller.id.value}');
      // Screen 2, to the right, from the sheet's image through the "Add scene" dialog (nothing
      // taken out: the whole sheet), Mia again.
      await tapKey(tester, 'stageSetAddScreen');
      await tapKey(tester, 'addSceneRight');
      await tapKey(tester, 'addSceneImage');
      await tapKey(tester, 'addSceneImage-${sheet.id.value}');
      await waitFor(tester, find.byKey(const ValueKey('figureChooser')));
      await tapKey(tester, 'fromImageNext');
      await waitFor(tester, find.byKey(const ValueKey('stageSetScreen-1')),
          limit: const Duration(minutes: 2));
      await tapKey(tester, 'stageSetAdd-${traveller.id.value}');
      // Screen 3, down over the sheet's plate repeating for two screens (a way down, format v2).
      await tapKey(tester, 'stageSetAddScreen');
      await tapKey(tester, 'addScene-down');
      await tapKey(tester, 'addSceneSame');
      await tapBase(tester, roomPlate);
      await tapKey(tester, 'stageSetWay-2');
      await tapKey(tester, 'wayTile');
      await tapKey(tester, 'wayTileFigure-${sheetPlate.id.value}');
      await tapKey(tester, 'wayScreensMore');
      await tapKey(tester, 'wayDone');
      await tapKey(tester, 'stageSetScreen-1');
      await tester.pumpAndSettle();
      await binding.takeScreenshot('wide-stage-set-editor-$lang');

      await tapKey(tester, 'stageSetSave');
      final saving = Stopwatch()..start();
      while (!shows(find.byKey(const ValueKey('newStageSet'))) &&
          saving.elapsed < const Duration(minutes: 2)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
      await settle(tester);
      final [set] = await stageSets.stageSets();
      expect(set.screens, hasLength(3));
      expect([for (final s in set.screens) s.way?.toward],
          [null, ScreenDirection.right, ScreenDirection.down]);
      // Scene 2 stands on a plate of the sheet, made in the "Add scene" dialog.
      final sheetPlates = {
        for (final f
            in await library.figures(drawing: sheet.id, withPlates: true))
          if (f.isPlate) f.id.value
      };
      expect(sheetPlates,
          contains((set.screens[1].base as PlateScreenBase).plate.id));
      final way = set.screens[2].way!;
      expect(
          (way.loop.single as PlateScreenBase).plate.id, sheetPlate.id.value);
      expect(way.loopScreens, 2);
      expect(find.byKey(const ValueKey('stageSetScreenCount')), findsWidgets);

      // Play through from the tab.
      await tapKey(tester, 'stageSet-${set.id.value}');
      // The theater's game ticks on, so no settling once it opens: tap and pump.
      final play = find.byKey(const ValueKey('stageSetPlayThrough'));
      await waitFor(tester, play);
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pump();
      final clock = Stopwatch()..start();
      while (!shows(find.byType(TheaterScreen))) {
        if (clock.elapsed > const Duration(minutes: 2)) fail('no theater');
        await tester.pump(const Duration(milliseconds: 100));
      }
      final script = tester
          .widget<TheaterScreen>(find.byType(TheaterScreen))
          .script
          .script;
      expect(script.scenes, hasLength(3));
      final mia = script.cast
          .singleWhere((m) => m.figure == FigureRef(traveller.id.value))
          .id;
      expect([for (final p in script.scenes[0].onStage) p.role], [mia]);
      // Mia stands at her stage set size from the start (a placement scale, format v2).
      expect(script.scenes[0].onStage.single.scale,
          closeTo(set.screens[0].figures.single.scale, 1e-9));
      expect(script.scenes[0].timeline.whereType<ScaleStep>(), isEmpty);
      expect([for (final p in script.scenes[1].onStage) p.role], [mia],
          reason: 'the same figure glides across the pan');
      expect(script.scenes[1].transition, isA<Pan>());
      expect(script.scenes[2].travel!.screens, 2);
      expect(script.scenes[2].travel!.toward, StageDirection.down);

      TheaterProbe? probe;
      while (probe == null) {
        if (clock.elapsed > const Duration(minutes: 2)) fail('no stage');
        await tester.pump(const Duration(milliseconds: 100));
        probe =
            TheaterScreen.probeOf(tester.element(find.byType(TheaterScreen)));
      }
      // Halfway through the first pan: the screenshot.
      var paused = false;
      probe
          .pauseWhen((p) =>
              p.activity == StageActivity.pan && p.activityProgress >= 0.5)
          .then((_) => paused = true);
      while (!paused) {
        if (clock.elapsed > const Duration(minutes: 3)) fail('no pan');
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(probe.sceneIndex, 1);
      await tester.pump();
      await binding.takeScreenshot('wide-stage-set-pan-$lang');
      // Then the travel into the third screen.
      paused = false;
      probe
          .pauseWhen((p) => p.activity == StageActivity.travel)
          .then((_) => paused = true);
      probe.resume();
      while (!paused) {
        if (clock.elapsed > const Duration(minutes: 4)) fail('no travel');
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(probe.sceneIndex, 2);
      probe.resume();
      while (!shows(find.byKey(const ValueKey('replay')))) {
        if (clock.elapsed > const Duration(minutes: 5)) fail('show not ended');
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.tap(find.byKey(const ValueKey('close')));
      await tester.pumpAndSettle();
      binding.reportData = {
        ...?binding.reportData,
        'summary': [
          'wide stage set ($lang): 3 screens, a pan and a travel played',
        ],
      };
      expect(tester.takeException(), isNull);
    });
  }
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
