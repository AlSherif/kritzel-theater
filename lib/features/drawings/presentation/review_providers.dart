// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/imaging/opencv_figure_cutter.dart';
import '../data/imaging/opencv_segmenter.dart';
import '../domain/review_ports.dart';
import '../domain/segmenter.dart';

/// Finds the figure candidates in a saved drawing (OpenCV on the device, off the UI isolate).
final segmenterProvider = Provider<Segmenter>((ref) => const OpenCvSegmenter());

/// The review's image work: working image, "refine edge" (GrabCut), sprites and masks for the
/// library (OpenCV on the device, off the UI isolate). Tests override it with a fake.
final figureCutterProvider =
    Provider<FigureCutter>((ref) => const OpenCvFigureCutter());
