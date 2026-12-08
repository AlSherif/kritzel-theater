// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'paper_corners.dart';

/// Where scanned photos come from: the system camera or the gallery. Implemented in `data/`
/// with `image_picker`; tests use a fake.
abstract interface class PhotoSource {
  /// Takes one photo with the system camera; null if the family cancels.
  Future<PickedPhoto?> takePhoto();

  /// Picks up to [limit] photos from the gallery; empty if the family cancels.
  Future<List<PickedPhoto>> pickPhotos({int limit = maxPhotosPerSession});
}

/// Most photos one scan session takes from the gallery.
const maxPhotosPerSession = 10;

/// A photo handed over by a [PhotoSource]. It may be a temporary file: read it, then [discard]
/// it once its crop is saved or skipped (the uncropped photo is never kept).
abstract interface class PickedPhoto {
  Future<Uint8List> readBytes();

  /// Deletes the temporary copy, if there is one. Safe to call more than once.
  Future<void> discard();
}

/// Finds the paper sheet in a photo and straightens it. Implemented in `data/` with OpenCV, off
/// the UI isolate.
abstract interface class PaperScanner {
  /// Decodes [photo] and looks for the sheet; throws an [ArgumentError] if it is not a readable
  /// image.
  Future<PaperDetection> findPaper(Uint8List photo);

  /// Warps the sheet inside [corners] to a rectangle (long side at most [maxLongSide]), evens
  /// out its lighting and returns it as JPEG without metadata.
  Future<Uint8List> straighten(Uint8List photo, PaperCorners corners,
      {int maxLongSide = 2048});
}
