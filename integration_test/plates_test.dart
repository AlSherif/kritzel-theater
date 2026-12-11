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
import 'package:material_ui/material_ui.dart';

import 'fixtures/real_photos.dart';

/// Background plates and "Cut more from this image" on a real device with the real OpenCV: the
/// owner's real cat photo is scanned and its figures saved; the drawing's automatic background
/// plate (the cut-outs painted out, the holes filled from their surroundings) appears in the
/// Figures tab with its badge (screenshot `plate-figures-<locale>`); a "Cut more" round shows
/// the saved figures as references, copies one in as a new figure and adds it, keeping the
/// others (screenshot `cut-more-<locale>`).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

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
          find
              .byType(CircularProgressIndicator, skipOffstage: false)
              .evaluate()
              .isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  ReviewController controllerOf(WidgetTester tester) => tester
      .state<FigureReviewScreenState>(find.byType(FigureReviewScreen))
      .controller;

  /// Taps "Save" (or "Add figures") and accepts "Check the roles" if it comes up; bounded by
  /// real time.
  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('reviewSave')));
    final waited = Stopwatch()..start();
    while (waited.elapsed < const Duration(seconds: 5)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byKey(const ValueKey('roleCheck')).evaluate().isNotEmpty) {
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('roleCheckAllFine')));
        break;
      }
      if (controllerOf(tester).phase != ReviewPhase.editing) break;
    }
    await settle(tester);
  }

  /// The drawing's automatic plate, waited for (the fill runs in the background) for up to
  /// three minutes of real time.
  Future<Figure> automaticPlate(
      WidgetTester tester, DrawingLibrary library) async {
    final waited = Stopwatch()..start();
    while (waited.elapsed < const Duration(minutes: 3)) {
      final plates = (await library.figures(withPlates: true))
          .where((f) => f.isAutomaticPlate);
      if (plates.isNotEmpty) return plates.single;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await tester.pump();
    }
    fail('no background plate after ${waited.elapsed}');
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'plate in the Figures tab, then cut more (${locale.languageCode})',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final root = await Directory.systemTemp.createTemp('plates_test');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);
      await binding.convertFlutterSurfaceToImage();
      Widget app() => ProviderScope(
            overrides: [
              drawingLibraryProvider.overrideWithValue(library),
              photoSourceProvider.overrideWithValue(
                  _Source([_Photo(realPhotos['cat-by-tree-sideways']!)])),
            ],
            child: const KritzelTheaterApp(),
          );
      await tester.pumpWidget(KeyedSubtree(key: UniqueKey(), child: app()));
      await tester.pumpAndSettle();

      // Scan (turned upright) and save the found figures.
      await tapKey(tester, 'scanDrawing');
      await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
      await settle(tester);
      await tapKey(tester, 'scanRotate');
      await tester.tap(find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('scanReviewFigures')));
      await settle(tester);
      expect(controllerOf(tester).phase, ReviewPhase.editing);
      await save(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      final drawing = (await library.drawings()).single;
      final saved = await library.figures(drawing: drawing.id);
      expect(saved, isNotEmpty);
      final plate = await automaticPlate(tester, library);
      expect(plate.drawing, drawing.id);

      // The Figures tab lists the plate with its badge (a fresh app: back to the start).
      await tester.pumpWidget(KeyedSubtree(key: UniqueKey(), child: app()));
      await tester.pumpAndSettle();
      await tapKey(tester, 'myDrawings');
      await tapKey(tester, 'libraryTab-figures');
      await settle(tester);
      expect(
          find.byKey(ValueKey('plateBadge-${plate.id.value}')), findsOneWidget);
      expect(
          find.byKey(ValueKey('deleteFigure-${plate.id.value}')), findsNothing);
      await takeScreenshot(tester, 'plate-figures-${locale.languageCode}');

      // "Cut more": references, copy in, add.
      await tapKey(tester, 'libraryTab-drawings');
      await tapKey(tester, 'openDrawing-${drawing.id.value}');
      await tapKey(tester, 'drawingCutMore');
      await settle(tester);
      final controller = controllerOf(tester);
      expect(controller.mode, ReviewMode.more);
      expect(controller.references, hasLength(saved.length));
      await tapKey(tester, 'tool-copyIn');
      final reference = controller.references.first;
      final box = reference.mask.bounds!;
      // A pixel of the reference near its box centre.
      (int, int)? hit;
      for (var r = 0; hit == null && r < box.width + box.height; r++) {
        for (var dy = -r; hit == null && dy <= r; dy++) {
          for (var dx = -r; hit == null && dx <= r; dx++) {
            final x = box.x + box.width ~/ 2 + dx,
                y = box.y + box.height ~/ 2 + dy;
            if (controller.referenceAt(x, y) == reference) hit = (x, y);
          }
        }
      }
      final image = controller.image!;
      final rect = tester.getRect(find.byKey(const ValueKey('reviewCanvas')));
      final before = controller.session!.figures.length;
      await tester.tapAt(Offset(
          rect.left + (hit!.$1 + 0.5) / image.width * rect.width,
          rect.top + (hit.$2 + 0.5) / image.height * rect.height));
      await tester.pumpAndSettle();
      expect(controller.session!.figures, hasLength(before + 1));
      await takeScreenshot(tester, 'cut-more-${locale.languageCode}');
      await save(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      final after = await library.figures(drawing: drawing.id);
      expect(after.length,
          inInclusiveRange(saved.length + 1, saved.length + before + 1));
      expect(after.take(saved.length).map((f) => f.id), saved.map((f) => f.id));
      binding.reportData = {
        ...?binding.reportData,
        'summary': [
          'plates (${locale.languageCode}): ${saved.length} figures, plate '
              '${plate.id.value.substring(0, 6)}, cut more added '
              '${after.length - saved.length}',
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
