// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/theater/theater.dart'
    show TryOnStageScreen;
import 'package:material_ui/material_ui.dart';

import 'fixtures/test_photos.dart';
import 'support/item_pages.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/start_app.dart';

/// A stage set from an image on a real device with the real OpenCV (ADR-0015): a made-up
/// test photo `boy-in-the-kitchen.jpg` is scanned and its figures saved (the largest, the boy,
/// named "Ben"); in the Images tab "Make a stage set" opens the chooser, the boy and one more
/// part are taken out (screenshot `stage-set-from-image-<locale>`), "Next" paints the
/// background plate without them and opens the editor with both parts at their places, none
/// fixed (screenshot `stage-set-from-image-editor-<locale>`); a title and a setting are given,
/// the stage set is saved and tried on stage. In English, a second image then joins the kitchen in
/// the Images tab's selection mode (screenshot `images-several-en`): two images make one stage
/// set with a scene each.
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
    // A page's rarer actions are under "more"; a tile of the library is below the pages.
    await reach(tester, key);
    // The library tabs stay alive offscreen: the first match is the one on screen.
    final finder = find.byKey(ValueKey(key)).first;
    await waitFor(tester, find.byKey(ValueKey(key)));
    await bringIntoReach(tester, finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Taps figure [id] in the chooser at a spot no smaller figure's target covers.
  Future<void> tapFigure(WidgetTester tester, FigureId id) async {
    Rect rectOf(Element e) {
      final box = e.renderObject! as RenderBox;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    final target = rectOf(
        find.byKey(ValueKey('chooserFigure-${id.value}')).evaluate().single);
    final area = target.width * target.height;
    final others = [
      for (final e in find
          .byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('chooserFigure-') &&
              w.key != ValueKey('chooserFigure-${id.value}'))
          .evaluate())
        if (rectOf(e) case final r when r.width * r.height <= area) r
    ];
    Offset? spot;
    for (var i = 1; spot == null && i < 10; i++) {
      for (var j = 1; spot == null && j < 10; j++) {
        final p = Offset(target.left + target.width * j / 10,
            target.top + target.height * i / 10);
        if (!others.any((r) => r.contains(p))) spot = p;
      }
    }
    expect(spot, isNotNull, reason: 'a free spot on figure ${id.value}');
    await tester.tapAt(spot!);
    await settle(tester);
  }

  ReviewController controllerOf(WidgetTester tester) => tester
      .state<FigureReviewScreenState>(find.byType(FigureReviewScreen))
      .controller;

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets('a stage set from an image (${locale.languageCode})',
        (tester) async {
      final lang = locale.languageCode;
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final root = await Directory.systemTemp.createTemp('from_image_test');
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
        photoSourceProvider.overrideWithValue(
            _Source([_Photo(testPhotos['boy-in-the-kitchen']!)])),
      ]);
      await tester.pumpAndSettle();

      // Scan and save the found figures; the largest is the boy.
      await tapKey(tester, 'scanDrawing');
      await tapKey(tester, 'scanPickPhotos');
      await tapKey(tester, 'scanSave');
      await tapKey(tester, 'scanReviewFigures');
      final controller = controllerOf(tester);
      expect(controller.phase, ReviewPhase.editing);
      final byArea = [...controller.session!.figures]
        ..sort((a, b) => b.mask.area.compareTo(a.mask.area));
      expect(byArea.length, greaterThanOrEqualTo(3));
      controller.setName(byArea.first.key, 'Ben');
      await tester.pumpAndSettle();
      await tapKey(tester, 'reviewSave');
      expect(find.byType(FigureReviewScreen), findsNothing);
      final drawing = (await library.drawings()).single;
      final cutOuts = await library.figures(drawing: drawing.id);
      final ben = cutOuts.singleWhere((f) => f.name == 'Ben');
      final other = ([...cutOuts]..sort((a, b) => (b.box.width * b.box.height)
              .compareTo(a.box.width * a.box.height)))
          .firstWhere((f) => f.id != ben.id);

      // Images tab → Make a stage set: take the boy and one more part out.
      while (!shows(find.byKey(const ValueKey('library')))) {
        // The system back: it also leaves a thing's page and the scan's "What next?".
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      // The review's "saved" note stays a few seconds. On a phone in landscape (the English
      // run's show leaves the simulator turned) it covers the lower half of the library
      // button, where the tap lands: wait until it has gone, as a person would.
      final savedNote = find.byKey(const ValueKey('reviewSaved'));
      final noteClock = Stopwatch()..start();
      while (
          shows(savedNote) && noteClock.elapsed < const Duration(seconds: 20)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
      expect(savedNote, findsNothing, reason: 'the saved note goes away');
      await tapKey(tester, 'library');
      await tapKey(tester, 'libraryTab-images');
      await tapKey(tester, 'openDrawing-${drawing.id.value}');
      await tapKey(tester, 'drawingMakeStageSet');
      expect(find.byType(StageSetFromImageScreen), findsOneWidget);
      await waitFor(tester, find.byKey(const ValueKey('figureChooser')));
      await tapFigure(tester, ben.id);
      await tapFigure(tester, other.id);
      await waitFor(tester, find.byKey(const ValueKey('fromImagePreview')));
      await takeScreenshot(tester, 'stage-set-from-image-$lang');

      await tapKey(tester, 'fromImageNext');
      await waitFor(tester, find.byType(StageSetEditorScreen),
          limit: const Duration(minutes: 2));
      expect(find.byType(StageSetEditorScreen), findsOneWidget);
      final plates = [
        for (final f
            in await library.figures(drawing: drawing.id, withPlates: true))
          if (f.plate is ChosenRemoved) f
      ];
      expect(plates, hasLength(1));
      expect(plates.single.plate, ChosenRemoved({ben.id, other.id}));
      await takeScreenshot(tester, 'stage-set-from-image-editor-$lang');

      await typeInto(
          tester, find.byKey(const ValueKey('stageSetTitle')), 'Ben');
      await typeInto(tester, find.byKey(const ValueKey('stageSetSetting')),
          'In the kitchen');
      await tapKey(tester, 'stageSetSave');
      final clock = Stopwatch()..start();
      while (shows(find.byType(StageSetEditorScreen)) &&
          clock.elapsed < const Duration(minutes: 2)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
      // The flow ends on the stage set's page, on top of the picture's page it began on
      // (plan item-pages-and-links, U28).
      await waitFor(tester, find.byKey(const ValueKey('stageSetPage')));
      final [set] = await stageSets.stageSets();
      expect((set.title, set.setting), ('Ben', 'In the kitchen'));
      final screen = set.screens.single;
      expect((screen.base as PlateScreenBase).plate.id, plates.single.id.value);
      expect({for (final f in screen.figures) f.figure.id},
          {ben.id.value, other.id.value});
      expect(screen.figures.every((f) => f.role != StageRole.fixed), isTrue,
          reason: 'taken-out parts stay live');
      // Balanced as made (plan figure-balancing): every actor between 0.12 and 0.46 of the
      // stage height (0.12 only when the row or the cast's area was full).
      for (final f in screen.figures.where((f) => f.role == StageRole.actor)) {
        expect(f.scale * StageFrame.figureHeightShare,
            inInclusiveRange(0.12 - 1e-9, 0.46 + 1e-9),
            reason: f.figure.id);
      }

      // Try it on stage.
      await tapKey(tester, 'libraryTab-stageSets');
      await tapKey(tester, 'stageSet-${set.id.value}');
      await tapKey(tester, 'stageSetTry');
      expect(find.byType(TryOnStageScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tryPlay')));
      final played = Stopwatch()..start();
      while (!shows(find.byKey(const ValueKey('replay')))) {
        if (played.elapsed > const Duration(minutes: 2)) fail('show not ended');
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.tap(find.byKey(const ValueKey('close')));
      await tester.pumpAndSettle();
      var several = '';
      if (lang == 'en') {
        // Several images → one stage set (plan add-scene-dialog): the kitchen with the boy taken
        // out, then a second image (no cut-outs) as it is; one scene each, joined to the right.
        final second =
            await library.addDrawing(testPhotos['dog-on-a-rug-sideways']!);
        while (!shows(find.byKey(const ValueKey('libraryTab-images')))) {
          // The system back: it also leaves a thing's page and the scan's "What next?".
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        await tapKey(tester, 'libraryTab-images');
        await tapKey(tester, 'imagesSelectSeveral');
        await tapKey(tester, 'openDrawing-${drawing.id.value}');
        await tapKey(tester, 'openDrawing-${second.id.value}');
        await takeScreenshot(tester, 'images-several-$lang');
        await tapKey(tester, 'imagesMakeStageSet');
        await waitFor(tester, find.byKey(const ValueKey('figureChooser')));
        expect(find.text('Picture 1 of 2'), findsOneWidget);
        await tapFigure(tester, ben.id);
        await tapKey(tester, 'fromImageNext');
        await waitFor(tester, find.text('Picture 2 of 2'),
            limit: const Duration(minutes: 2));
        await waitFor(tester, find.byKey(const ValueKey('figureChooser')));
        await tapKey(tester, 'fromImageNext');
        await waitFor(tester, find.byType(StageSetEditorScreen),
            limit: const Duration(minutes: 2));
        await tapKey(tester, 'stageSetSave');
        final saving = Stopwatch()..start();
        while (shows(find.byType(StageSetEditorScreen)) &&
            saving.elapsed < const Duration(minutes: 2)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
        final made =
            (await stageSets.stageSets()).singleWhere((s) => s.id != set.id);
        expect([for (final s in made.screens) s.way?.toward],
            [null, ScreenDirection.right]);
        expect([for (final f in made.screens[0].figures) f.figure.id],
            [ben.id.value]);
        expect(made.screens[1].figures, isEmpty);
        final secondPlate =
            (await library.figures(drawing: second.id, withPlates: true))
                .singleWhere((f) => f.isPlate);
        expect((made.screens[1].base as PlateScreenBase).plate.id,
            secondPlate.id.value);
        several = '; two images made one stage set with 2 scenes';
      }
      binding.reportData = {
        ...?binding.reportData,
        'summary': [
          'stage set from an image ($lang): ${cutOuts.length} cut-outs, '
              '2 taken out, plate ${plates.single.id.value.substring(0, 6)}'
              '$several',
        ],
      };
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
