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
import 'package:kritzel_theater/features/stories/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/presentation/stories_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/real_photos.dart';

/// A stage set from an image on a real device with the real OpenCV (ADR-0015): the owner's
/// real photo `girl-in-her-room.jpg` is scanned and its figures saved (the largest, the girl,
/// named "Mia"); in the Images tab "Make a stage set" opens the chooser, the girl and one more
/// part are taken out (screenshot `stage-set-from-image-<locale>`), "Next" paints the
/// background plate without them and opens the editor with both parts at their places, none
/// fixed (screenshot `stage-set-from-image-editor-<locale>`); a title and a setting are given,
/// the stage set is saved and tried on stage. In English, a second image then joins the room in
/// the Images tab's selection mode (screenshot `images-several-en`): two images make one stage
/// set with a scene each.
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
    final finder = find.byKey(ValueKey(key)).first;
    await waitFor(tester, find.byKey(ValueKey(key)));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  String fieldText(WidgetTester tester, String key) =>
      tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

  /// Types [text] into the field [key] until it holds it, bounded by real time (#54).
  Future<void> enterField(WidgetTester tester, String key, String text,
      {Duration limit = const Duration(seconds: 20)}) async {
    final finder = find.byKey(ValueKey(key));
    final clock = Stopwatch()..start();
    do {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.enterText(finder, text);
      await tester.pumpAndSettle();
      if (fieldText(tester, key) == text) return;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    } while (clock.elapsed < limit);
    fail('$key never held "$text"');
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
      await tester.pumpWidget(ProviderScope(
        overrides: [
          drawingLibraryProvider.overrideWithValue(library),
          stageSetLibraryProvider.overrideWithValue(stageSets),
          photoSourceProvider.overrideWithValue(
              _Source([_Photo(realPhotos['girl-in-her-room']!)])),
        ],
        child: const KritzelTheaterApp(),
      ));
      await tester.pumpAndSettle();

      // Scan and save the found figures; the largest is the girl.
      await tapKey(tester, 'scanDrawing');
      await tapKey(tester, 'scanPickPhotos');
      await tapKey(tester, 'scanSave');
      await tapKey(tester, 'scanReviewFigures');
      final controller = controllerOf(tester);
      expect(controller.phase, ReviewPhase.editing);
      final byArea = [...controller.session!.figures]
        ..sort((a, b) => b.mask.area.compareTo(a.mask.area));
      expect(byArea.length, greaterThanOrEqualTo(3));
      controller.setName(byArea.first.key, 'Mia');
      await tester.pumpAndSettle();
      await tapKey(tester, 'reviewSave');
      expect(find.byType(FigureReviewScreen), findsNothing);
      final drawing = (await library.drawings()).single;
      final cutOuts = await library.figures(drawing: drawing.id);
      final mia = cutOuts.singleWhere((f) => f.name == 'Mia');
      final other = ([...cutOuts]..sort((a, b) => (b.box.width * b.box.height)
              .compareTo(a.box.width * a.box.height)))
          .firstWhere((f) => f.id != mia.id);

      // Images tab → Make a stage set: take the girl and one more part out.
      while (!shows(find.byKey(const ValueKey('library')))) {
        await tester.pageBack();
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
      await tapFigure(tester, mia.id);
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
      expect(plates.single.plate, ChosenRemoved({mia.id, other.id}));
      await takeScreenshot(tester, 'stage-set-from-image-editor-$lang');

      await enterField(tester, 'stageSetTitle', 'Mia');
      await enterField(tester, 'stageSetSetting', 'In her room');
      await tapKey(tester, 'stageSetSave');
      final clock = Stopwatch()..start();
      while (shows(find.byType(StageSetEditorScreen)) &&
          clock.elapsed < const Duration(minutes: 2)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
      final [set] = await stageSets.stageSets();
      expect((set.title, set.setting), ('Mia', 'In her room'));
      final screen = set.screens.single;
      expect((screen.base as PlateScreenBase).plate.id, plates.single.id.value);
      expect({for (final f in screen.figures) f.figure.id},
          {mia.id.value, other.id.value});
      expect(screen.figures.every((f) => f.role != StageRole.fixed), isTrue,
          reason: 'taken-out parts stay live');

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
        // Several images → one stage set (plan add-scene-dialog): the room with the girl taken
        // out, then a second image (no cut-outs) as it is; one scene each, joined to the right.
        final second =
            await library.addDrawing(realPhotos['cat-by-tree-sideways']!);
        while (!shows(find.byKey(const ValueKey('libraryTab-images')))) {
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        await tapKey(tester, 'libraryTab-images');
        await tapKey(tester, 'imagesSelectSeveral');
        await tapKey(tester, 'openDrawing-${drawing.id.value}');
        await tapKey(tester, 'openDrawing-${second.id.value}');
        await takeScreenshot(tester, 'images-several-$lang');
        await tapKey(tester, 'imagesMakeStageSet');
        await waitFor(tester, find.byKey(const ValueKey('figureChooser')));
        expect(find.text('Image 1 of 2'), findsOneWidget);
        await tapFigure(tester, mia.id);
        await tapKey(tester, 'fromImageNext');
        await waitFor(tester, find.text('Image 2 of 2'),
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
            [mia.id.value]);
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
