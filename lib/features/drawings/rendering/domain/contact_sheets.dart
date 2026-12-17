// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

/// Lays painted scenes out as one picture, for the stage set analysis of `stories` (plan
/// stage-set-drafts, Decision 4; moved here from `stories`, architecture review A4: OpenCV stays
/// in `drawings`, ADR-0008). Implemented with OpenCV in `data/imaging/opencv_contact_sheet.dart`.
abstract interface class ContactSheets {
  /// The [scenes] (16:9 JPEGs, any size) scaled into a grid of [contactSheetColumns] columns on
  /// white, the long side at most [ContactSheetLimits.longSide], each numbered in its top left
  /// corner (1 first, row by row), as a JPEG of at most [ContactSheetLimits.maxBytes]. Throws an
  /// [ArgumentError] for no scenes or one that isn't a readable image.
  Future<Uint8List> compose(List<Uint8List> scenes);
}

/// The contact sheet's size and encoding.
abstract final class ContactSheetLimits {
  /// The sheet's long side at most, in pixels.
  static const longSide = 1536;

  /// JPEG quality of the sheet (lower in steps if it would be over [maxBytes]).
  static const quality = 85;

  /// The most bytes the sheet may have (the gateway's limit per image).
  static const maxBytes = 2 * 1024 * 1024;

  /// The gap between scenes, in pixels.
  static const gap = 8;
}

/// How many columns a sheet of [scenes] scenes has: 1 for one scene, 2 up to four, else 3.
int contactSheetColumns(int scenes) => scenes <= 1
    ? 1
    : scenes <= 4
        ? 2
        : 3;
