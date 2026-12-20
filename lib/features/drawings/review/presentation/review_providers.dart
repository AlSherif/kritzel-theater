// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/library.dart';
import '../data/imaging/opencv_figure_cutter.dart';
import '../data/imaging/opencv_segmenter.dart';
import '../data/model/efficient_sam_figure_model.dart';
import '../domain/figure_proposals_use_case.dart';
import '../domain/review_ports.dart';
import '../domain/segmenter.dart';

/// Finds the figure candidates in a saved drawing (OpenCV on the device, off the UI isolate).
final segmenterProvider = Provider<Segmenter>((ref) => const OpenCvSegmenter());

/// The review's image work: working image, "refine edge" (GrabCut), sprites and masks for the
/// library (OpenCV on the device, off the UI isolate). Tests override it with a fake.
final figureCutterProvider =
    Provider<FigureCutter>((ref) => const OpenCvFigureCutter());

/// The cut assist's on-device model (plan cut-out-fix, ADR-0025): EfficientSAM-S when it is in
/// the build, else never available. Widget tests override it with [noFigureModel].
final figureModelProvider =
    Provider<FigureModel>((ref) => EfficientSamFigureModel());

/// Finding, proposing and saving a drawing's figures as a use case (with the cut assist's
/// model and the background plate refresh).
final figureProposalsProvider = Provider<FigureProposals>((ref) =>
    FigureProposals(
        library: ref.watch(drawingLibraryProvider),
        segmenter: ref.watch(segmenterProvider),
        cutter: ref.watch(figureCutterProvider),
        model: ref.watch(figureModelProvider),
        plates: ref.watch(backgroundPlatesProvider)));
