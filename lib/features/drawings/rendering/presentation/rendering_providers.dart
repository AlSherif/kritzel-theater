// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/imaging/opencv_backdrop_renderer.dart';
import '../domain/flat_images.dart';
import '../../library/library.dart';

/// Paints flattened backdrop images (tests override it with a fake).
final backdropRendererProvider =
    Provider<BackdropRenderer>((ref) => const OpenCvBackdropRenderer());

/// Flat images from library figures, for the stage sets of `stories` (ADR-0015).
final flatImagesProvider = Provider<FlatImages>((ref) => FlatImages(
    ref.watch(drawingLibraryProvider), ref.watch(backdropRendererProvider)));
