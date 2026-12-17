// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/library.dart';
import '../data/imaging/opencv_backdrop_renderer.dart';
import '../data/imaging/opencv_contact_sheet.dart';
import '../domain/contact_sheets.dart';
import '../domain/flat_images.dart';

/// Paints flattened backdrop images (tests override it with a fake).
final backdropRendererProvider =
    Provider<BackdropRenderer>((ref) => const OpenCvBackdropRenderer());

/// Flat images from library figures, for the stage sets of `stories` (ADR-0015).
final flatImagesProvider = Provider<FlatImages>((ref) => FlatImages(
    ref.watch(drawingLibraryProvider), ref.watch(backdropRendererProvider)));

/// The contact sheet of a stage set's painted scenes that the stage set analysis of `stories`
/// sends (review A4: OpenCV stays in `drawings`).
final contactSheetsProvider =
    Provider<ContactSheets>((ref) => const OpenCvContactSheets());
