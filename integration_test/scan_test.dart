// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/synthetic_photo.dart';
import 'fixtures/test_photos.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/look_finders.dart';
import 'support/tapping.dart';

/// The scan flow on a real device with the real OpenCV: a fake photo source hands over a
/// synthetic photo and the made-up elephant photo; both are cropped (the first twice, after going back
/// to it: one drawing per photo) and appear in "My drawings". Leaving asks while drawings have
/// no figures cut; the review goes back to the previous picture (plan exploration-fixes).
/// Screenshots `scan-corners-<locale>` and `scan-library-<locale>`.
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
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets('scans two photos and shows them in ${locale.languageCode}',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);

      final root = await Directory.systemTemp.createTemp('scan_test');
      addTearDown(() => root.delete(recursive: true));
      final library = DriftDrawingLibrary(
          DrawingsDatabase(NativeDatabase.memory()),
          DrawingFiles(() async => root));
      addTearDown(library.close);
      final synthetic = await syntheticPhoto();
      final photos = [
        _Photo(synthetic.jpeg),
        _Photo(testPhotos['painted-elephant-with-balloons']!),
      ];

      // Android can only capture the Flutter surface after converting it to an image; once per
      // test (a no-op on iOS).
      await binding.convertFlutterSurfaceToImage();
      await pumpKritzelApp(tester, overrides: [
        drawingLibraryProvider.overrideWithValue(library),
        photoSourceProvider.overrideWithValue(_Source(photos)),
      ]);
      await tester.pumpAndSettle();

      await tapWhenFree(tester, find.byKey(const ValueKey('scanDrawing')));
      await tester.pumpAndSettle();
      await tapWhenFree(tester, find.byKey(const ValueKey('scanPickPhotos')));
      await settle(tester);
      expect(saying(l10n.scanStep(1, 2)), findsOneWidget);
      await takeScreenshot(tester, 'scan-corners-${locale.languageCode}');

      await tapWhenFree(tester, find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      expect(saying(l10n.scanStep(2, 2)), findsOneWidget);
      // Back goes to the first photo (plan ai-review-fixes); saving it again replaces its
      // drawing.
      expect(photos.any((photo) => photo.discarded), isFalse);
      await goBack(tester);
      await settle(tester);
      expect(saying(l10n.scanStep(1, 2)), findsOneWidget);
      await tapWhenFree(tester, find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      expect(saying(l10n.scanStep(2, 2)), findsOneWidget);
      await tapWhenFree(tester, find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      expect(find.text(l10n.scanSaved(2)), findsOneWidget);
      expect(photos.every((photo) => photo.discarded), isTrue);

      final saved = await library.drawings();
      expect(saved, hasLength(2));
      for (final drawing in saved) {
        final jpeg = (await library.drawingBytes(drawing.id))!;
        expect(jpeg.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
        expect(drawing.widthPx, lessThanOrEqualTo(2048));
        expect(drawing.heightPx, lessThanOrEqualTo(2048));
      }

      // Back with drawings saved asks first; "Continue" stays (plan exploration-fixes, U20).
      await goBack(tester);
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('leaveUnreviewedDialog')), findsOneWidget);
      expect(saying(l10n.leaveUnreviewedTitle), findsWidgets);
      await tapWhenFree(
          tester, find.byKey(const ValueKey('leaveUnreviewedContinue')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.scanSaved(2)), findsOneWidget);

      // The review: on to picture 2, back to picture 1 (U17), back again asks, "Stop" leaves.
      await tapWhenFree(
          tester, find.byKey(const ValueKey('scanReviewFigures')));
      await settle(tester);
      expect(saying(l10n.reviewStep(1, 2)), findsOneWidget);
      await tapWhenFree(tester, find.byKey(const ValueKey('reviewSave')));
      await settle(tester);
      expect(saying(l10n.reviewStep(2, 2)), findsOneWidget);
      await goBack(tester);
      await settle(tester);
      expect(saying(l10n.reviewStep(1, 2)), findsOneWidget);
      await goBack(tester);
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('leaveUnreviewedDialog')), findsOneWidget);
      await tapWhenFree(
          tester, find.byKey(const ValueKey('leaveUnreviewedStop')));
      await settle(tester);
      expect(find.byKey(const ValueKey('library')), findsOneWidget);
      await tapWhenFree(tester, find.byKey(const ValueKey('library')));
      await settle(tester);
      await tapWhenFree(
          tester, find.byKey(const ValueKey('libraryTab-images')));
      await settle(tester);
      expect(find.byKey(const ValueKey('libraryImages')), findsOneWidget);
      for (final drawing in saved) {
        expect(find.byKey(ValueKey('drawing-${drawing.id.value}')),
            findsOneWidget);
      }
      await takeScreenshot(tester, 'scan-library-${locale.languageCode}');
    });
  }
}

class _Photo implements PickedPhoto {
  _Photo(this.bytes);

  final Uint8List bytes;
  bool discarded = false;

  @override
  Future<Uint8List> readBytes() async => bytes;

  @override
  Future<void> discard() async => discarded = true;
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
