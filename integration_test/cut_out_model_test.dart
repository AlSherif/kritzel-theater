// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/review/data/model/efficient_sam_figure_model.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/scanning/data/imaging/opencv_paper.dart';

import '../test/eval/cut_out/cut_out_paths.dart' show findingFor;
import '../test/support/test_photos.dart';
import 'fixtures/test_photos.dart';
import 'fixtures/photo_scan_answers.dart';
import 'fixtures/photo_truth.dart';

/// The cut assist with the on-device model (plan cut-out-fix, ADR-0025) on a real device: the
/// six made-up test photos (the 1000 px copies) are scanned as the app does, the default AI
/// model's recorded answers stand in for the AI (nothing leaves the device), and the review
/// loads each drawing with the real OpenCV adapters and the bundled EfficientSAM-S. Asserted:
/// the model cut every actor's finding (and every other finding with a box, except a
/// background finding a background element already covers, as the cut assist leaves those out),
/// at least 11 of the 18 actors pass the whole-figure
/// check (`test/support/test_photos.dart`; 11 measured on an Android emulator on the made-up set,
/// plan replace-real-drawings: the floor is the measured count, as in the host evals; the
/// smaller copies differ from the full-size photos the eval measures, so the device's count is
/// reported), and the painted elephant's figure holds none of the
/// balloons. Times per photo and the peak memory go into the job summary.
///
/// The model has [_deviceModelTimeout] per drawing here, not the app's
/// `CutAssistRules.modelTimeout` (30 s): CI's emulators stall for seconds now and then, and when
/// the 30 s ran out the cut assist cut those figures with their boxes instead, so the test judged
/// the fallback's cuts as the model's (`whole >= 11` failed with figures' tops cut off, or the
/// model had cut nothing). It judges the model's cuts; how long the model takes is reported, not
/// checked (fix flaky-device-tests).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  testWidgets(
      'the six device photos: the model cuts every finding, whole figures, the '
      'elephant without the balloons', (tester) async {
    final model = _SpyModel(EfficientSamFigureModel());
    final available = (await tester.runAsync(model.available))!;
    expect(available, isTrue,
        reason: 'the build carries the cut-out model '
            '(python3 scripts/fetch_assets.py)');
    var whole = 0, actors = 0;
    final failures = <String>[];
    for (final truth in photoTruth) {
      model.lastCall = 'not called';
      final (figures, boxes, cuts, elapsed) = (await tester.runAsync(() async {
        final root = await Directory.systemTemp.createTemp('cut_out_model');
        final library = DriftDrawingLibrary(
            DrawingsDatabase(NativeDatabase.memory()),
            DrawingFiles(() async => root));
        try {
          const scanner = OpenCvPaper();
          final photo = testPhotos[truth.name]!;
          var corners = (await scanner.findPaper(photo)).corners;
          for (var i = 0; i < truth.quarterTurns; i++) {
            corners = corners.rotatedCounterClockwise();
          }
          final drawing = await library
              .addDrawing(await scanner.straighten(photo, corners));
          final answer = photoScanAnswers[truth.name]!;
          final analysis = parseScan(
              jsonDecode(answer.raw) as Map<String, dynamic>,
              model: answer.model,
              language: 'de');
          await library.applyAnalysis(drawing.id, analysis);
          final controller = ReviewController(
              drawing: drawing,
              library: library,
              segmenter: const OpenCvSegmenter(),
              cutter: const OpenCvFigureCutter(),
              model: model,
              modelTimeout: _deviceModelTimeout);
          model.boxes.clear();
          final watch = Stopwatch()..start();
          await controller.load();
          final elapsed = watch.elapsed;
          expect(controller.phase, ReviewPhase.editing, reason: truth.name);
          final figures = controller.session!.figures;
          controller.dispose();
          return (
            figures,
            analysis.figures,
            [...model.boxes],
            elapsed,
          );
        } finally {
          await library.close();
          await root.delete(recursive: true);
        }
      }))!;
      final withBox = boxes.where((f) => f.box != null).length;
      expect(cuts, isNotEmpty,
          reason: '${truth.name}: the model ran (its call: ${model.lastCall}, '
              'review loaded in ${elapsed.inMilliseconds} ms)');
      var passed = 0;
      for (final actor in truth.actors) {
        final j = findingFor(actor, boxes);
        if (j != null) {
          expect(cuts, contains(boxes[j].box),
              reason: '${truth.name}/${actor.name}: the model cut its finding');
        }
        final mask = j == null
            ? null
            : figures.where((f) => f.ai?.finding == j).firstOrNull?.mask;
        final check = checkWholeFigure(actor, truth.actors, mask);
        actors++;
        if (check.pass) {
          whole++;
          passed++;
        } else {
          failures.add('${truth.name}/${actor.name}: ${check.reason}');
        }
        if (truth.name == 'painted-elephant-with-balloons' &&
            actor.name == 'elephant') {
          final balloons = [
            for (final item in truth.items)
              if (item.name.contains('balloon') &&
                  mask != null &&
                  holdsNear(mask, item.seed))
                item.name
          ];
          expect(balloons, isEmpty,
              reason: 'the elephant keeps none of the balloons');
        }
      }
      report('cut-out model ${truth.name}: $passed/${truth.actors.length} '
          'whole, ${cuts.length} of $withBox boxes cut by the model, review loaded in '
          '${elapsed.inMilliseconds} ms');
    }
    report('cut-out model: $whole/$actors actors whole'
        '${failures.isEmpty ? '' : ' (${failures.join('; ')})'}; peak memory '
        '${(ProcessInfo.maxRss / (1 << 20)).round()} MB');
    expect(whole, greaterThanOrEqualTo(11), reason: failures.join('; '));
  }, timeout: const Timeout(Duration(minutes: 15)));
}

/// How long the model has per drawing in this test: the normal run takes a few seconds per
/// photo; this leaves room for an emulator's stalls and stays well inside the runner's 600 s per
/// file, so a model that never answers still fails here, with its call in the reason.
const _deviceModelTimeout = Duration(seconds: 150);

/// The real model, keeping the boxes it cut (only of runs whose masks the cut assist took).
final class _SpyModel implements FigureModel {
  _SpyModel(this._model);

  final FigureModel _model;
  final boxes = <NormRect>[];

  /// The last call: how long it took and how it ended (`ok`, or the error's type: the cut assist
  /// swallows it and cuts the boxes without the model, e.g. after its time limit). No drawing
  /// details.
  String lastCall = 'not called';

  @override
  Future<bool> available() => _model.available();

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) async {
    final watch = Stopwatch()..start();
    lastCall = 'still running (the cut assist waits '
        '${_deviceModelTimeout.inSeconds} s at most)';
    try {
      final masks = await _model.cutBoxes(image, boxes, cancelled: cancelled);
      // A run that ends after the cut assist's time limit (told to stop, it may still finish)
      // came too late: the boxes were cut without it, so its boxes don't count as the model's.
      if (!(cancelled?.call() ?? false)) {
        lastCall =
            'ok, ${boxes.length} boxes in ${watch.elapsedMilliseconds} ms';
        this.boxes.addAll(boxes);
      }
      return masks;
    } catch (error) {
      lastCall = '${error.runtimeType} after ${watch.elapsedMilliseconds} ms';
      rethrow;
    } finally {
      // Ends after the cut assist's time limit too, when the model stops (cancelled).
      if (cancelled?.call() ?? false) {
        lastCall = 'stopped after ${watch.elapsedMilliseconds} ms '
            '(the cut assist\'s time limit)';
      }
    }
  }
}
