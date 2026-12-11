// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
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
import 'package:kritzel_theater/features/drawings/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/domain/review.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/presentation/review_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/synthetic_photo.dart';
import 'fixtures/real_photos.dart';
import 'fixtures/real_truth.dart';

/// The figure review on a real device with the real OpenCV (segmentation, GrabCut, sprites):
/// (a) a synthetic sheet with a touching pair is scanned; the review shows the split, the two
/// parts are merged back, roles are set and saved, and "My drawings" opens the saved figures
/// again. (b) The owner's real cat photo: scanned (turned upright), the cat is cut off the
/// ground scribble it merged with, marked as actor, the ground as background element, saved.
/// (c) An erase keeps the erased part as a new figure, which is merged back; leaving with
/// unsaved changes asks, and "Discard" saves nothing. Screenshots `review-tools-<locale>`,
/// `review-roles-<locale>` and `role-check-<locale>` (the overview before saving while a role is
/// only guessed); seed taps separating the two red birds on the real animals photo with
/// `seed-taps-<locale>`.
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
    await tester.pumpWidget(ProviderScope(
      overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        photoSourceProvider
            .overrideWithValue(_Source([for (final p in photos) _Photo(p)])),
      ],
      child: const KritzelTheaterApp(),
    ));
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

  /// Hides the on-screen keyboard and waits until its inset animation is over.
  ///
  /// `pumpAndSettle` doesn't wait for the platform's keyboard animation, so a tap
  /// right after typing can land on a layout that is still moving (seen on the
  /// Android tablet emulator: the facing tap missed).
  Future<void> hideKeyboard(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    for (var i = 0; i < 30 && tester.view.viewInsets.bottom > 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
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

  /// Opens the roles (a bottom sheet on phones in portrait; elsewhere always shown).
  Future<bool> openRoles(WidgetTester tester) async {
    if (find.byKey(const ValueKey('reviewRoles')).evaluate().isEmpty) {
      return false;
    }
    await tapKey(tester, 'reviewRoles');
    return true;
  }

  Future<void> closeRoles(WidgetTester tester, bool opened) async {
    if (!opened) return;
    await tester.tapAt(const Offset(20, 120)); // the sheet's barrier
    await tester.pumpAndSettle();
  }

  /// Taps "Save" and waits until "Check the roles" shows (some role is only guessed) or the
  /// save is under way; bounded by real time, not by a round count.
  Future<bool> tapSave(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('reviewSave')));
    final waited = Stopwatch()..start();
    while (waited.elapsed < const Duration(seconds: 5)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byKey(const ValueKey('roleCheck')).evaluate().isNotEmpty) {
        await tester.pumpAndSettle();
        return true;
      }
      if (controllerOf(tester).phase != ReviewPhase.editing) break;
    }
    return false;
  }

  Future<void> scanIntoReview(WidgetTester tester, {bool turn = false}) async {
    await tester.tap(find.byKey(const ValueKey('scanDrawing')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    if (turn) {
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
        'touching pair: split shown, merged, roles set, saved and reopened '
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

      // Roles: the pair is one actor named "Pair" looking left. The role tiles are always in
      // view; name and facing are in the panel (a sheet on phones in portrait).
      await tapKey(tester, 'role-actor');
      final opened = await openRoles(tester);
      await tester.enterText(find.byKey(const ValueKey('figureName')), 'Pair');
      await tester.pumpAndSettle();
      await hideKeyboard(tester);
      await tapKey(tester, 'facing-left');
      expect(controllerOf(tester).session!.selectedFigure!.orientation,
          FigureOrientation.sideLeft);
      await takeScreenshot(tester, 'review-roles-${locale.languageCode}');
      await closeRoles(tester, opened);

      // The single figure's role is only guessed: saving shows "Check the roles", where it
      // becomes a prop.
      final single = controllerOf(tester)
          .session!
          .figures
          .firstWhere((f) => f.key != pair.key);
      expect(single.roleGuessed, isTrue);
      expect(await tapSave(tester), isTrue);
      expect(find.byKey(ValueKey('roleCheckGuessed-${single.key}')),
          findsOneWidget);
      expect(
          find.byKey(ValueKey('roleCheckGuessed-${pair.key}')), findsNothing);
      await takeScreenshot(tester, 'role-check-${locale.languageCode}');
      await tapKey(tester, 'roleCheck-${single.key}-prop');
      expect(controllerOf(tester).session!.figure(single.key)!.role,
          SuggestedRole.prop);
      await tester.tap(find.byKey(const ValueKey('roleCheckAllFine')));
      await settle(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      final drawing = (await library.drawings()).single;
      final saved = await library.figures(drawing: drawing.id);
      expect(saved, hasLength(2));
      final actor = saved.singleWhere((f) => f.role == SuggestedRole.actor);
      expect(actor.name, 'Pair');
      expect(actor.orientation, FigureOrientation.sideLeft);
      expect(actor.speaks, isTrue);
      expect(saved.where((f) => f.role == SuggestedRole.prop), hasLength(1));
      for (final figure in saved) {
        final sprite = (await library.spriteBytes(figure.id))!;
        expect(sprite.sublist(1, 4), 'PNG'.codeUnits);
        expect(await library.maskBytes(figure.id), isNotNull);
      }

      // The library's Images tab opens the drawing with its saved figures (no new
      // segmentation).
      await tester.ensureVisible(find.byKey(const ValueKey('library')));
      await tester.tap(find.byKey(const ValueKey('library')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('libraryTab-images')));
      await settle(tester);
      await tester.tap(find.byKey(ValueKey('openDrawing-${drawing.id.value}')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('drawingReview')));
      await settle(tester);
      final reopened = controllerOf(tester).session!.figures;
      expect(reopened, hasLength(2));
      expect(reopened.map((f) => f.savedId).toSet(),
          saved.map((f) => f.id).toSet());
      expect(reopened.singleWhere((f) => f.name == 'Pair').role,
          SuggestedRole.actor);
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
    expect(part.roleGuessed, isTrue);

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
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reviewLeaveDialog')), findsOneWidget);
    await tapKey(tester, 'reviewLeaveDiscard');
    await settle(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
    final drawing = (await library.drawings()).single;
    expect(await library.figures(drawing: drawing.id), isEmpty);
  });

  for (final locale in const [Locale('en'), Locale('de')]) {
    // The device copy of the photo (1000 px) segments a little differently from the original:
    // the frog and the owl already come out as separate figures there (the frog's seed even
    // lies in a gap of its outline), while the two red birds share one figure with their
    // house. So the birds prove the taps on the device (`opencv_figure_cutter_test.dart`
    // checks the same on the host).
    testWidgets(
        'real animals photo: tap the two red birds, separate them '
        '(${locale.languageCode})', (tester) async {
      await startApp(tester, locale, [realPhotos['animals-in-enclosures']!]);
      await scanIntoReview(tester);
      final controller = controllerOf(tester);
      final image = controller.image!;
      final truth =
          realTruth.singleWhere((t) => t.name == 'animals-in-enclosures');
      (int, int) seedOf(String actor) {
        final seed = truth.actors.singleWhere((a) => a.name == actor).seed;
        return (
          (seed.x * image.width).floor(),
          (seed.y * image.height).floor()
        );
      }

      final left = seedOf('red bird left'), right = seedOf('red bird right');
      ReviewFigure? under((int, int) p) =>
          controllerOf(tester).session!.figureAt(p.$1, p.$2);
      expect(under(left), isNotNull);
      expect(under(right)?.key, under(left)!.key,
          reason: 'the two birds start in one figure');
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
      // Each bird ends in its own figure, which holds no other actor's seed.
      expect(controllerOf(tester).note, isNull);
      expect(under(left)!.key, isNot(under(right)!.key));
      for (final (bird, other) in [(left, right), (right, left)]) {
        final mask = under(bird)!.mask;
        expect(mask.isSet(other.$1, other.$2), isFalse);
        for (final a in truth.actors) {
          if (a.name.startsWith('red bird')) continue;
          final (x, y) = seedOf(a.name);
          expect(mask.isSet(x, y), isFalse, reason: a.name);
        }
      }
      final after = controllerOf(tester).session!.figures.length;
      expect(after, greaterThan(before));
      binding.reportData = {
        ...?binding.reportData,
        'summary': [
          'seed taps animals (${locale.languageCode}): red birds separated, '
              '$before → $after figures',
        ],
      };
    });
  }

  testWidgets('real cat photo: cut the cat off the ground, set roles, save',
      (tester) async {
    final library = await startApp(
        tester, const Locale('en'), [realPhotos['cat-by-tree-sideways']!]);
    await scanIntoReview(tester, turn: true);
    final controller = controllerOf(tester);
    final image = controller.image!;
    final w = image.width, h = image.height;
    // Positions as shares of the upright drawing (from the host run at the same size): the
    // cat's face, and the line under its feet and tail that runs through the ground scribble.
    final face = ((980 / 1400 * w).floor(), (400 / 1067 * h).floor());
    ReviewFigure? cat() =>
        controllerOf(tester).session!.figureAt(face.$1, face.$2);
    expect(cat(), isNotNull);
    final groundLevel = 0.66 * h;
    final merged = cat()!.mask.bounds!;
    if (merged.y + merged.height > groundLevel) {
      await tapKey(tester, 'tool-cut');
      final line = [
        for (final (x, y) in const [
          (880.0, 640.0),
          (940.0, 668.0),
          (1040.0, 668.0),
          (1120.0, 640.0),
          (1180.0, 600.0),
        ])
          at(tester, x / 1400 * w, y / 1067 * h),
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
    final catBox = cat()!.mask.bounds!;
    expect(catBox.y + catBox.height, lessThanOrEqualTo(groundLevel));

    await selectOnly(tester, cat()!);
    await tapKey(tester, 'role-actor');
    final opened = await openRoles(tester);
    await tester.enterText(find.byKey(const ValueKey('figureName')), 'Cat');
    await tester.pumpAndSettle();
    await hideKeyboard(tester);
    await closeRoles(tester, opened);

    // The largest piece below the cat is the ground: a background element.
    final ground = controllerOf(tester)
        .session!
        .figures
        .firstWhere((f) => f.key != cat()!.key && f.mask.bounds!.y > catBox.y);
    await selectOnly(tester, ground);
    await tapKey(tester, 'role-scenery');

    // Other pieces keep their guessed roles: accept them in "Check the roles".
    if (await tapSave(tester)) {
      await tester.tap(find.byKey(const ValueKey('roleCheckAllFine')));
    }
    await settle(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
    final drawing = (await library.drawings()).single;
    final saved = await library.figures(drawing: drawing.id);
    final savedCat = saved.singleWhere((f) => f.name == 'Cat');
    expect(savedCat.role, SuggestedRole.actor);
    expect(savedCat.box.y + savedCat.box.height,
        lessThanOrEqualTo(0.67 * drawing.heightPx));
    expect(saved.where((f) => f.role == SuggestedRole.scenery), isNotEmpty);
    binding.reportData = {
      ...?binding.reportData,
      'summary': [
        'review cat: ${saved.length} figures saved, cat box ${savedCat.box} '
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
