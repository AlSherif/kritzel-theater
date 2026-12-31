// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';
import 'fixtures/test_photos.dart';
import 'fixtures/photo_truth.dart';
import 'support/item_pages.dart';
import 'support/quiet_hints.dart';
import 'support/look_finders.dart';
import 'support/start_app.dart';

/// The figure review on a real device with the real OpenCV (segmentation, GrabCut, sprites):
/// (a) a synthetic sheet with a touching pair is scanned; the review shows the split, the two
/// parts are merged back, named and turned, saved straight away (no role questions: each figure
/// keeps its pre-sorted default role, plan default-roles), and "My drawings" opens the saved
/// figures again. (b) The made-up dog photo: scanned (turned upright), the dog is cut off
/// the rug scribble it merged with, named, saved. (c) An erase keeps the erased part as a new
/// figure, which is merged back; leaving with unsaved changes asks, and "Discard" saves nothing.
/// Screenshots `review-tools-<locale>` and `review-<locale>` (name and orientation); seed taps
/// separating the boy and the cat on the made-up kitchen photo with `seed-taps-<locale>`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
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

  Future<DriftDrawingLibrary> startApp(
      WidgetTester tester, Locale locale, List<Uint8List> photos) async {
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final root = await Directory.systemTemp.createTemp('review_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    // Android can only capture the Flutter surface after converting it to an image; once per
    // test (a no-op on iOS).
    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      photoSourceProvider
          .overrideWithValue(_Source([for (final p in photos) _Photo(p)])),
    ]);
    await tester.pumpAndSettle();
    return library;
  }

  ReviewController controllerOf(WidgetTester tester) => tester
      .state<FigureReviewScreenState>(find.byType(FigureReviewScreen))
      .controller;

  /// The screen position of working pixel ([x], [y]).
  Offset at(WidgetTester tester, double x, double y) {
    final image = controllerOf(tester).image!;
    final rect = tester.getRect(find.byKey(const ValueKey('reviewCanvas')));
    return Offset(rect.left + (x + 0.5) / image.width * rect.width,
        rect.top + (y + 0.5) / image.height * rect.height);
  }

  /// A pixel well inside [figure] (its 5 × 5 neighbourhood is set), nearest to its centre.
  (double, double) inside(ReviewFigure figure) {
    final mask = figure.mask, box = mask.bounds!;
    final cx = box.x + box.width / 2, cy = box.y + box.height / 2;
    (double, double)? best;
    var bestDistance = double.infinity;
    for (var y = box.y; y < box.y + box.height; y++) {
      for (var x = box.x; x < box.x + box.width; x++) {
        var solid = true;
        for (var dy = -2; dy <= 2 && solid; dy++) {
          for (var dx = -2; dx <= 2 && solid; dx++) {
            solid = mask.isSet(x + dx, y + dy);
          }
        }
        if (!solid) continue;
        final d = (x - cx) * (x - cx) + (y - cy) * (y - cy);
        if (d < bestDistance) {
          bestDistance = d;
          best = (x.toDouble(), y.toDouble());
        }
      }
    }
    return best!;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Hides the on-screen keyboard and waits until its inset has stayed at zero for a while.
  ///
  /// `pumpAndSettle` doesn't wait for the platform's keyboard animation, so a tap
  /// right after typing can land on a layout that is still moving (seen on the
  /// Android tablet emulator: the facing tap missed). A slow emulator may also show the
  /// keyboard only after it was asked to hide it (IME `onShown` after `onRequestHide`), so
  /// a zero inset right after unfocusing proves nothing: it must stay zero for 600 ms.
  Future<void> hideKeyboard(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    var hiddenFor = 0;
    for (var i = 0; i < 100 && hiddenFor < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      hiddenFor = tester.view.viewInsets.bottom > 0 ? 0 : hiddenFor + 1;
    }
    await tester.pumpAndSettle();
  }

  /// Selects only [figure] with the select tool (a tap on empty paper first clears).
  Future<void> selectOnly(WidgetTester tester, ReviewFigure figure) async {
    await tapKey(tester, 'tool-select');
    controllerOf(tester).session!.selectOnly(null);
    final (x, y) = inside(figure);
    await tester.tapAt(at(tester, x, y));
    await tester.pumpAndSettle();
    expect(controllerOf(tester).session!.selected, {figure.key});
  }

  /// Opens the selected figure's name and orientation (a bottom sheet from the figure row on
  /// phones in portrait; elsewhere always shown).
  Future<bool> openFigure(WidgetTester tester) async {
    if (find.byKey(const ValueKey('figureRowOpen')).evaluate().isEmpty) {
      return false;
    }
    await tapKey(tester, 'figureRowOpen');
    return true;
  }

  Future<void> closeFigure(WidgetTester tester, bool opened) async {
    if (!opened) return;
    await tester.tapAt(const Offset(20, 120)); // the sheet's barrier
    await tester.pumpAndSettle();
  }

  /// Taps "Save": it saves at once, never asking about roles (plan default-roles).
  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('reviewSave')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Dialog), findsNothing, reason: 'no role check');
    await settle(tester);
  }

  Future<void> scanIntoReview(WidgetTester tester, {int turns = 0}) async {
    await tester.tap(find.byKey(const ValueKey('scanDrawing')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    for (var i = 0; i < turns; i++) {
      await tester.tap(find.byKey(const ValueKey('scanRotate')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('scanSave')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('scanReviewFigures')));
    await settle(tester);
    expect(find.byType(FigureReviewScreen), findsOneWidget);
    expect(controllerOf(tester).phase, ReviewPhase.editing);
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'touching pair: split shown, merged, named, saved and reopened '
        '(${locale.languageCode})', (tester) async {
      final photo = (await tester.runAsync(() async {
        final sheet =
            (await touchingSheets(count: 1, width: 1000, height: 714)).first;
        return (await syntheticPhoto(sheet: sheet.png)).jpeg;
      }))!;
      final library = await startApp(tester, locale, [photo]);
      await scanIntoReview(tester);

      var session = controllerOf(tester).session!;
      expect(session.figures, hasLength(3));
      final parts = session.figures.where((f) => f.fromSplit).toList();
      expect(parts, hasLength(2));
      for (final part in parts) {
        expect(find.byKey(ValueKey('splitBadge-${part.key}')), findsOneWidget);
      }

      // Merge the two parts back into one figure.
      await selectOnly(tester, parts[0]);
      final (x, y) = inside(parts[1]);
      await tester.tapAt(at(tester, x, y));
      await tester.pumpAndSettle();
      expect(controllerOf(tester).session!.selected, hasLength(2));
      await takeScreenshot(tester, 'review-tools-${locale.languageCode}');
      await tapKey(tester, 'reviewMerge');
      session = controllerOf(tester).session!;
      expect(session.figures, hasLength(2));
      final pair = session.selectedFigure!;

      // The pair is named "Pair" and looks left: name and facing are in the panel (a sheet on
      // phones in portrait). The review shows no role tiles.
      expect(find.byKey(const ValueKey('defaultRole-actor')), findsNothing);
      expect(find.byKey(const ValueKey('role-actor')), findsNothing);
      final opened = await openFigure(tester);
      await tester.enterText(find.byKey(const ValueKey('figureName')), 'Pair');
      await tester.pumpAndSettle();
      await hideKeyboard(tester);
      expect(controllerOf(tester).session!.figure(pair.key)!.name, 'Pair');
      // The flip must show before saving: a tap during a late keyboard move misses (tablet
      // emulator), so tap again while the panel doesn't show it yet.
      for (var i = 0;
          i < 3 &&
              controllerOf(tester).session!.selectedFigure!.orientation !=
                  FigureOrientation.sideLeft;
          i++) {
        await tapKey(tester, 'facing-left');
      }
      expect(controllerOf(tester).session!.selectedFigure!.orientation,
          FigureOrientation.sideLeft);
      await takeScreenshot(tester, 'review-${locale.languageCode}');
      await closeFigure(tester, opened);

      // Save goes straight to saving; each figure keeps its silent pre-sort.
      final presorted = {
        for (final f in controllerOf(tester).session!.figures)
          f.name: (f.defaultRole, f.makesSounds),
      };
      await tapSave(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      final drawing = (await library.drawings()).single;
      final saved = await library.figures(drawing: drawing.id);
      expect(saved, hasLength(2));
      final named = saved.singleWhere((f) => f.name == 'Pair');
      expect(named.orientation, FigureOrientation.sideLeft);
      expect((named.defaultRole, named.makesSounds), presorted['Pair']);
      expect(
          {for (final f in saved) (f.defaultRole, f.makesSounds)}
              .containsAll(presorted.values),
          isTrue);
      for (final figure in saved) {
        final sprite = (await library.spriteBytes(figure.id))!;
        expect(sprite.sublist(1, 4), 'PNG'.codeUnits);
        expect(await library.maskBytes(figure.id), isNotNull);
      }

      // The library's Images tab opens the drawing with its saved figures (no new
      // segmentation).
      // The scan ended on "What next?" (plan item-pages-and-links): done, back to the start.
      expect(find.byKey(const ValueKey('scanWhatNext')), findsOneWidget);
      await backToLibrary(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('library')));
      await tester.tap(find.byKey(const ValueKey('library')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('libraryTab-images')));
      await settle(tester);
      await tester.tap(find.byKey(ValueKey('openDrawing-${drawing.id.value}')));
      await settle(tester);
      // The picture's page: "Edit cut-outs" is under "more".
      await openMoreFor(tester, 'drawingReview');
      await tester.tap(find.byKey(const ValueKey('drawingReview')));
      await settle(tester);
      final reopened = controllerOf(tester).session!.figures;
      expect(reopened, hasLength(2));
      expect(reopened.map((f) => f.savedId).toSet(),
          saved.map((f) => f.id).toSet());
      expect(reopened.singleWhere((f) => f.name == 'Pair').defaultRole,
          named.defaultRole);
    });
  }

  testWidgets(
      'an erased part becomes a figure, is merged back; leaving asks first',
      (tester) async {
    final photo = (await tester.runAsync(() async {
      final sheet =
          (await touchingSheets(count: 1, width: 1000, height: 714)).first;
      return (await syntheticPhoto(sheet: sheet.png)).jpeg;
    }))!;
    final library = await startApp(tester, const Locale('en'), [photo]);
    await scanIntoReview(tester);

    var session = controllerOf(tester).session!;
    final count = session.figures.length;
    final target = session.figures.first; // the largest
    final area = target.area;
    await selectOnly(tester, target);

    // Erase with the big brush from the figure's middle out past its right edge.
    await tapKey(tester, 'tool-brushErase');
    await tapKey(tester, 'brush-large');
    final (x, y) = inside(target);
    final box = target.mask.bounds!;
    final right = math.min(
        controllerOf(tester).image!.width - 1.0, box.x + box.width + 10.0);
    final gesture = await tester.startGesture(at(tester, x, y));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(at(tester, x + (right - x) * i / 10, y));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    final controller = controllerOf(tester);
    session = controller.session!;
    expect(controller.note, ReviewNote.keptParts);
    final kept = controller.keptParts;
    expect(kept, greaterThanOrEqualTo(1));
    expect(find.byKey(const ValueKey('reviewHint')), findsOneWidget);
    expect(session.figures, hasLength(count + kept));
    expect(session.selected, {target.key});
    final part = session.figures.firstWhere(
        (f) => f.key != target.key && f.mask.overlap(target.mask) == f.area);
    expect(part.savedId, isNull, reason: 'a new figure');

    // Merge the part back into the figure.
    await tapKey(tester, 'tool-select');
    final (px, py) = inside(part);
    await tester.tapAt(at(tester, px, py));
    await tester.pumpAndSettle();
    expect(controllerOf(tester).session!.selected, {target.key, part.key});
    await tapKey(tester, 'reviewMerge');
    session = controllerOf(tester).session!;
    expect(session.figures, hasLength(count + kept - 1));
    final merged = session.figure(target.key)!;
    expect(merged.mask.isSet(px.toInt(), py.toInt()), isTrue);
    expect(merged.area, greaterThan(area * 0.9));

    // Leaving with unsaved changes asks; "Discard" closes and saves nothing.
    expect(controllerOf(tester).isDirty, isTrue);
    await goBack(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reviewLeaveDialog')), findsOneWidget);
    await tapKey(tester, 'reviewLeaveDiscard');
    await settle(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
    final drawing = (await library.drawings()).single;
    expect(await library.figures(drawing: drawing.id), isEmpty);
  });

  for (final locale in const [Locale('en'), Locale('de')]) {
    // On the device copy of the kitchen photo (1000 px) the boy and the cat share one figure, so
    // the two taps prove the separation on the device
    // (`opencv_figure_cutter_test.dart` checks the same on the host).
    testWidgets(
        'kitchen photo: tap the boy and the cat, separate them '
        '(${locale.languageCode})', (tester) async {
      await startApp(tester, locale, [testPhotos['boy-in-the-kitchen']!]);
      await scanIntoReview(tester);
      final controller = controllerOf(tester);
      final image = controller.image!;
      final truth =
          photoTruth.singleWhere((t) => t.name == 'boy-in-the-kitchen');
      (int, int) seedOf(String actor) {
        final seed = truth.actors.singleWhere((a) => a.name == actor).seed;
        return (
          (seed.x * image.width).floor(),
          (seed.y * image.height).floor()
        );
      }

      final left = seedOf('boy'), right = seedOf('cat');
      ReviewFigure? under((int, int) p) =>
          controllerOf(tester).session!.figureAt(p.$1, p.$2);
      expect(under(left), isNotNull);
      expect(under(right)?.key, under(left)!.key,
          reason: 'the boy and the cat start in one figure');
      final before = controllerOf(tester).session!.figures.length;

      await tapKey(tester, 'tool-tapFigures');
      for (final (x, y) in [left, right]) {
        await tester.tapAt(at(tester, x.toDouble(), y.toDouble()));
        await tester.pumpAndSettle();
      }
      expect(controllerOf(tester).seeds, hasLength(2));
      expect(find.byKey(const ValueKey('seed-1')), findsOneWidget);
      await takeScreenshot(tester, 'seed-taps-${locale.languageCode}');

      await tapKey(tester, 'reviewSeparate');
      await settle(tester);
      // Each ends in its own figure, which holds no other actor's seed; the hint says so.
      expect(controllerOf(tester).note, ReviewNote.separated);
      expect(controllerOf(tester).separatedParts, greaterThanOrEqualTo(2));
      expect(under(left)!.key, isNot(under(right)!.key));
      for (final (actor, other) in [(left, right), (right, left)]) {
        final mask = under(actor)!.mask;
        expect(mask.isSet(other.$1, other.$2), isFalse);
        for (final a in truth.actors) {
          if (a.name == 'boy' || a.name == 'cat') continue;
          final (x, y) = seedOf(a.name);
          expect(mask.isSet(x, y), isFalse, reason: a.name);
        }
      }
      final after = controllerOf(tester).session!.figures.length;
      expect(after, greaterThan(before));
      binding.reportData = {
        ...?binding.reportData,
        'summary': [
          'seed taps kitchen (${locale.languageCode}): boy and cat separated, '
              '$before → $after figures',
        ],
      };
    });
  }

  testWidgets('dog photo: cut the dog off the rug, name it, save',
      (tester) async {
    final library = await startApp(
        tester, const Locale('en'), [testPhotos['dog-on-a-rug-sideways']!]);
    // The dog's up is the photo's left side: three quarter turns.
    await scanIntoReview(tester, turns: 3);
    final controller = controllerOf(tester);
    final image = controller.image!;
    final w = image.width, h = image.height;
    // Positions as shares of the upright drawing (from the host run at the same size): the
    // dog's seed, and a line under its paws through the rug scribble its figure holds (the
    // host run divides the figure with this line from 0.725 to 0.75 of the height).
    final body = ((0.494 * w).floor(), (0.496 * h).floor());
    ReviewFigure? dog() =>
        controllerOf(tester).session!.figureAt(body.$1, body.$2);
    expect(dog(), isNotNull);
    final groundLevel = 0.76 * h;
    final merged = dog()!.mask.bounds!;
    if (merged.y + merged.height > groundLevel) {
      await tapKey(tester, 'tool-cut');
      final line = [
        for (final x in const [0.15, 0.3, 0.45, 0.6, 0.75, 0.85])
          at(tester, x * w, 0.74 * h),
      ];
      final gesture = await tester.startGesture(line.first);
      for (final point in line.skip(1)) {
        await gesture.moveTo(point);
        await tester.pump();
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controllerOf(tester).note, isNull);
    }
    final dogBox = dog()!.mask.bounds!;
    expect(dogBox.y + dogBox.height, lessThanOrEqualTo(groundLevel));

    await selectOnly(tester, dog()!);
    final opened = await openFigure(tester);
    await tester.enterText(find.byKey(const ValueKey('figureName')), 'Dog');
    await tester.pumpAndSettle();
    await hideKeyboard(tester);
    await closeFigure(tester, opened);
    final dogRole = dog()!.defaultRole;

    // Every piece keeps its pre-sorted default role; saving asks nothing.
    await tapSave(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
    final drawing = (await library.drawings()).single;
    final saved = await library.figures(drawing: drawing.id);
    final savedDog = saved.singleWhere((f) => f.name == 'Dog');
    expect(savedDog.defaultRole, dogRole);
    expect(savedDog.box.y + savedDog.box.height,
        lessThanOrEqualTo(0.77 * drawing.heightPx));
    binding.reportData = {
      ...?binding.reportData,
      'summary': [
        'review dog: ${saved.length} figures saved, dog box ${savedDog.box} '
            'in ${drawing.widthPx} × ${drawing.heightPx}',
      ],
    };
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
