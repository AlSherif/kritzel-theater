// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/look_app.dart';
import '../../../support/real_io.dart';

// The review's speed case (plan design-scan, T3 and Decision 5): what one frame of a brush
// stroke costs on the UI thread (build, layout and recording the canvas' paint), with six big
// figures on a 1024 × 768 working image at a tablet's size. Not a gate: host times vary, so
// it runs only when asked for and prints its numbers:
//
//   KRITZEL_REVIEW_BENCH=1 flutter test test/features/drawings/review/review_canvas_speed_test.dart
//
// The plan measures it before and after the look's canvas work; the numbers are in the plan's
// execution notes.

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

const _drawingW = 2048, _drawingH = 1536, _workW = 1024, _workH = 768;

/// An ellipse that fills its box.
Candidate _blob(int x, int y, int w, int h) {
  final pixels = Uint8List(w * h);
  for (var j = 0; j < h; j++) {
    for (var i = 0; i < w; i++) {
      final dx = (i - w / 2) / (w / 2), dy = (j - h / 2) / (h / 2);
      if (dx * dx + dy * dy <= 1) pixels[j * w + i] = 255;
    }
  }
  return Candidate(
      box: PixelBox(x: x, y: y, width: w, height: h), mask: Mask(w, h, pixels));
}

class _Segmenter implements Segmenter {
  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) async => [
        for (var row = 0; row < 2; row++)
          for (var col = 0; col < 3; col++)
            _blob(60 + col * 660, 40 + row * 740, 600, 700),
      ];
}

class _Cutter implements FigureCutter {
  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) async =>
      ReviewImage(width: _workW, height: _workH, bytes: drawing);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not part of the speed case');
}

void main() {
  final asked = Platform.environment['KRITZEL_REVIEW_BENCH'] != null;

  testWidgets('a brush stroke over six figures: UI-thread time per frame',
      (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final root = Directory.systemTemp.createTempSync('review_speed');
    addTearDown(() => root.deleteSync(recursive: true));
    final library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async =>
          (width: _drawingW, height: _drawingH, thumbnail: _png),
    );
    final drawing = (await tester.runAsync(() => library.addDrawing(_jpeg)))!;
    tester.view.physicalSize = const Size(1024, 1366);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        drawingLibraryProvider.overrideWithValue(library),
        segmenterProvider.overrideWithValue(_Segmenter()),
        figureCutterProvider.overrideWithValue(_Cutter()),
        figureModelProvider.overrideWithValue(noFigureModel),
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FigureReviewScreen(drawings: [drawing]),
      )),
    ));
    await settleRealIo(tester,
        busy: find.byType(CircularProgressIndicator, skipOffstage: false));
    // the scissors moment and anything else that moves has ended
    await tester.pump(const Duration(seconds: 2));

    final canvas = find.byKey(const ValueKey('reviewCanvas'));
    final rect = tester.getRect(canvas);
    // select the first figure, then paint on it
    await tester.tapAt(rect.topLeft + Offset(rect.width / 6, rect.height / 4));
    await tester.pump();
    final brush = find.byKey(const ValueKey('tool-brushAdd'));
    await tester.ensureVisible(brush);
    await tester.pumpAndSettle();
    await tester.tap(brush);
    await tester.pumpAndSettle();

    const frames = 240, rounds = 7;
    final perFrame = <double>[];
    for (var round = 0; round < rounds; round++) {
      final gesture = await tester.startGesture(
          rect.topLeft + Offset(rect.width * 0.1, rect.height * 0.2));
      await tester.pump();
      final watch = Stopwatch()..start();
      for (var i = 1; i <= frames; i++) {
        await gesture.moveTo(rect.topLeft +
            Offset(rect.width * (0.1 + 0.2 * i / frames),
                rect.height * (0.2 + 0.1 * (i % 20) / 20)));
        await tester.pump(const Duration(milliseconds: 16));
      }
      watch.stop();
      perFrame.add(watch.elapsedMicroseconds / frames / 1000);
      await gesture.cancel();
      await tester.pump();
    }
    perFrame.sort();
    // ignore: avoid_print
    print('[review-bench] {"frames": $frames, "rounds": $rounds, '
        '"msPerFrameMedian": ${perFrame[rounds ~/ 2].toStringAsFixed(3)}, '
        '"msPerFrameBest": ${perFrame.first.toStringAsFixed(3)}, '
        '"msPerFrameWorst": ${perFrame.last.toStringAsFixed(3)}}');
  }, skip: !asked);
}
