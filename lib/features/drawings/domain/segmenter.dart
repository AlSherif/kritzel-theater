// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'mask.dart';

/// Finds the figures in a cropped drawing. Implemented in `data/` with OpenCV, on the device
/// and off the UI isolate: masks always come from on-device CV, never from an LLM.
abstract interface class Segmenter {
  /// The figure candidates in [drawingJpeg] (a saved, straightened drawing), largest first, at
  /// most [maxCandidates]; empty for an empty sheet. Throws an [ArgumentError] if the bytes are
  /// not a readable image.
  Future<List<Candidate>> segment(Uint8List drawingJpeg);
}

/// Most candidates one drawing gives.
const maxCandidates = 24;
