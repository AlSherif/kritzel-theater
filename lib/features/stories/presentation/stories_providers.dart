// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/drift_stage_set_library.dart';
import '../domain/stage_set_library.dart';

/// The family's stage sets on this device (`stories.sqlite` and `<documents>/stories/`). Tests
/// override it (e.g. with a library on an in-memory database and a temporary folder).
final stageSetLibraryProvider = Provider<StageSetLibrary>((ref) {
  final library = DriftStageSetLibrary.onDevice();
  ref.onDispose(library.close);
  return library;
});
