// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai_scan/ai_scan.dart';
import '../../library/library.dart';
import '../../review/review.dart';
import '../data/find_figures_preferences.dart';
import '../data/imaging/opencv_paper.dart';
import '../data/picker_photo_source.dart';
import '../domain/find_figures_use_case.dart';
import '../domain/scan_ports.dart';
import '../domain/straighten_photo_use_case.dart';

/// Where the scan flow gets its photos: the system camera and photo picker. Tests override it
/// with a fake source.
final photoSourceProvider = Provider<PhotoSource>((ref) => PickerPhotoSource());

/// Finds and straightens the paper in a photo (OpenCV, off the UI isolate).
final paperScannerProvider =
    Provider<PaperScanner>((ref) => const OpenCvPaper());

/// The scan's straightening step as a use case (finds, straightens and stores a photo's paper).
final straightenPhotoProvider = Provider<StraightenPhoto>((ref) =>
    StraightenPhoto(
        scanner: ref.watch(paperScannerProvider),
        library: ref.watch(drawingLibraryProvider)));

/// "Find the figures in a photo" as one chain (plan one-tap-story): straightened, AI scan,
/// proposals with the cut assist and the model, saved, then the actors' parts and mouths (plan
/// mouths). Exported for the one-tap story.
final findFiguresProvider = Provider<FindFigures>((ref) => FindFiguresChain(
    straightenPhoto: ref.watch(straightenPhotoProvider),
    analyzeDrawing: ref.watch(analyzeDrawingProvider),
    proposals: ref.watch(figureProposalsProvider),
    findParts: ref.watch(findPartsProvider)));

/// The family's last choice for "Find figures" with the AI (on by default).
final findFiguresPreferencesProvider =
    Provider<FindFiguresPreferences>((ref) => FindFiguresPreferences());
