// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/drift_drawing_library.dart';
import '../domain/drawing_library.dart';

/// The family's drawing library on this device. Tests override it (e.g. with a library on an
/// in-memory database and a temporary folder).
final drawingLibraryProvider = Provider<DrawingLibrary>((ref) {
  final library = DriftDrawingLibrary.onDevice();
  ref.onDispose(library.close);
  return library;
});
