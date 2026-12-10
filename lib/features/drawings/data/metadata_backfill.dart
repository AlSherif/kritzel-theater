// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import '../domain/figure.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import 'drift_drawing_library.dart';
import 'opencv_metadata.dart';

/// Measures, in the background, the drawings and figures that have no measurement of the
/// current rules ([measuredVersion]; ADR-0014): one drawing at a time (one decode for the
/// drawing and its figures), off the UI isolate. Idempotent and safe to interrupt: each drawing's
/// results are stored on their own, only where still missing, and a stopped or failed run leaves
/// the rest for the next start. A drawing that can't be measured is skipped in this run.
class MetadataBackfill {
  MetadataBackfill(this._library,
      {StoredMeasurer measure = measureStoredInBackground})
      : _measure = measure;

  final DriftDrawingLibrary _library;
  final StoredMeasurer _measure;
  bool _stopped = false;
  Future<int>? _running;

  /// Runs one pass (a second call while it runs returns the same pass); completes with the
  /// number of drawings whose measurements were stored. Never throws.
  Future<int> run() => _running ??= _run().whenComplete(() => _running = null);

  /// Stops after the drawing being measured.
  void stop() => _stopped = true;

  Future<int> _run() async {
    var done = 0;
    final List<PendingMeasuring> pending;
    try {
      pending = await _library.pendingMeasuring();
    } on Object {
      return done; // The library was closed.
    }
    for (final item in pending) {
      if (_stopped) break;
      try {
        if (await _measureOne(item)) done++;
      } on Object {
        // Unreadable files or a closed library: skipped, tried again on the next start.
      }
    }
    return done;
  }

  Future<bool> _measureOne(PendingMeasuring item) async {
    final jpeg = await _library.drawingBytes(item.drawing);
    if (jpeg == null) return false;
    final figures = <Figure>[];
    final sprites = <(PixelBox, Uint8List)>[];
    for (final figure in item.figures) {
      final png = await _library.spriteBytes(figure.id);
      if (png == null) continue;
      figures.add(figure);
      sprites.add((figure.box, png));
    }
    if (!item.measureDrawing && sprites.isEmpty) return false;
    final result = await _measure(
        (jpeg: jpeg, drawing: item.measureDrawing, sprites: sprites));
    await _library.storeMeasurements(
      item.drawing,
      measured: result.drawing,
      figures: <FigureId, MeasuredLook>{
        for (var i = 0; i < figures.length; i++)
          if (result.figures[i] case final look?) figures[i].id: look,
      },
    );
    return true;
  }
}
