// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import '../../library/library_model.dart';
import 'paper_corners.dart';
import 'scan_ports.dart';

/// How straightening one photo ended ([StraightenPhoto.call]).
sealed class StraightenOutcome {
  const StraightenOutcome();
}

/// The paper was found (or the corners were given), straightened and stored as [drawing].
final class Straightened extends StraightenOutcome {
  const Straightened(this.drawing);

  final Drawing drawing;
}

/// No corners were given and no paper sheet was found: [detection] holds the guessed corners
/// and the preview, so a caller can let the family drag them. Nothing was stored.
final class PaperNotFound extends StraightenOutcome {
  const PaperNotFound(this.detection);

  final PaperDetection detection;
}

/// The photo couldn't be read, decoded, straightened or stored. Nothing was stored.
final class PhotoUnreadable extends StraightenOutcome {
  const PhotoUnreadable();
}

/// The scan's first step as a use case (ADR-0002 amendment, ADR-0017 amendment "The scan's steps
/// are use cases"): a photo's paper is found ([findPaper]), straightened and stored as a drawing
/// ([store]); [call] does both for one picked photo and discards the photo. Only the cropped,
/// straightened drawing is stored; images are never logged.
///
/// `ScanSession` calls [findPaper] and [store] for its crop step (its queue, back and skip rules
/// stay in the session); the one-tap chain (plan one-tap-story) calls [call].
final class StraightenPhoto {
  const StraightenPhoto(
      {required PaperScanner scanner, required DrawingLibrary library})
      : _scanner = scanner,
        _library = library;

  final PaperScanner _scanner;
  final DrawingLibrary _library;

  /// Finds the paper sheet in [photo]. Throws when the photo isn't a readable image.
  Future<PaperDetection> findPaper(Uint8List photo) =>
      _scanner.findPaper(photo);

  /// Straightens [photo] inside [corners] and stores the drawing. Returns null, storing
  /// nothing, when [cancelled] says so once the straightening is done (the family left). Throws
  /// when the photo can't be straightened or the drawing can't be stored.
  Future<Drawing?> store(Uint8List photo, PaperCorners corners,
      {bool Function()? cancelled}) async {
    final jpeg = await _scanner.straighten(photo, corners);
    if (cancelled?.call() ?? false) return null;
    return _library.addDrawing(jpeg);
  }

  /// Reads [photo], finds its paper (or uses [corners]), straightens and stores it; the photo
  /// is discarded in every case. Without [corners] and without a found sheet it ends with
  /// [PaperNotFound]. Returns null when [cancelled] before anything was stored.
  Future<StraightenOutcome?> call(PickedPhoto photo,
      {PaperCorners? corners, bool Function()? cancelled}) async {
    try {
      return await straighten(await photo.readBytes(),
          corners: corners, cancelled: cancelled);
    } on Object {
      // No details: they could describe the family's photo.
      return const PhotoUnreadable();
    } finally {
      await photo.discard();
    }
  }

  /// As [call] for a photo already read ([photo]: its bytes), which the caller keeps (and
  /// discards): after [PaperNotFound] it can let the family drag the corners and call again
  /// with them (the one-tap story's crop step, plan one-tap-story).
  Future<StraightenOutcome?> straighten(Uint8List photo,
      {PaperCorners? corners, bool Function()? cancelled}) async {
    try {
      var use = corners;
      if (use == null) {
        final detection = await findPaper(photo);
        if (!detection.found) return PaperNotFound(detection);
        use = detection.corners;
      }
      if (cancelled?.call() ?? false) return null;
      final drawing = await store(photo, use, cancelled: cancelled);
      return drawing == null ? null : Straightened(drawing);
    } on Object {
      // No details: they could describe the family's photo.
      return const PhotoUnreadable();
    }
  }
}
