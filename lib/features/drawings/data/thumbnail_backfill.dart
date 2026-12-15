// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import '../domain/ids.dart';
import 'drift_drawing_library.dart';

/// Converts, in the background, the drawings' old PNG thumbnails to JPEG (plan scan-session):
/// one drawing at a time (oldest first), made again from the stored drawing, the JPEG encoding
/// off the UI isolate. Idempotent and safe to interrupt: each thumbnail is written before its
/// PNG is deleted, and a stopped or failed run leaves the rest for the next start. A drawing
/// whose file is missing keeps its PNG.
class ThumbnailBackfill {
  ThumbnailBackfill(this._library);

  final DriftDrawingLibrary _library;
  bool _stopped = false;
  Future<int>? _running;

  /// Runs one pass (a second call while it runs returns the same pass); completes with the
  /// number of thumbnails converted. Never throws.
  Future<int> run() => _running ??= _run().whenComplete(() => _running = null);

  /// Stops after the thumbnail being converted.
  void stop() => _stopped = true;

  Future<int> _run() async {
    var done = 0;
    final List<DrawingId> pending;
    try {
      pending = await _library.legacyThumbnails();
    } on Object {
      return done; // The library was closed.
    }
    for (final id in pending) {
      if (_stopped) break;
      try {
        if (await _library.convertLegacyThumbnail(id)) done++;
      } on Object {
        // Unreadable files or a closed library: skipped, tried again on the next start.
      }
    }
    return done;
  }
}
