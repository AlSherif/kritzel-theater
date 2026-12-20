// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles;

import '../domain/background_plates.dart';
import '../domain/ids.dart';
import '../domain/sample_drawings.dart';
import 'drift_drawing_library.dart';
import 'sample_drawing_codec.dart';

/// [SampleDrawings] on the drift library: reads each sample drawing from the pack
/// ([readSampleDrawing]), installs it ([DriftDrawingLibrary.installSample]) and, unless the
/// pack brings it, paints its automatic plate at once ([BackgroundPlates.refresh]; a failure
/// leaves it to the plate backfill at the next start).
final class PackSampleDrawings implements SampleDrawings {
  PackSampleDrawings(this._library, this._plates);

  final DriftDrawingLibrary _library;
  final BackgroundPlates _plates;

  @override
  Future<Set<String>> install(SampleFiles files, Iterable<String> ids) async {
    final there = <String>{};
    for (final id in ids) {
      try {
        if (await _library.drawing(DrawingId(id)) != null) {
          there.add(id);
          continue;
        }
        final sample = await readSampleDrawing(files, id);
        await _library.installSample(sample);
        there.add(id);
        if (sample.plates
            .any((p) => p.removed.length == sample.cutOuts.length)) {
          continue;
        }
      } on Object {
        // Left out: tried again at the next start (no details logged).
        continue;
      }
      try {
        await _plates.refresh(DrawingId(id));
      } on Object {
        // The plate backfill paints it at the next start.
      }
    }
    return there;
  }
}
