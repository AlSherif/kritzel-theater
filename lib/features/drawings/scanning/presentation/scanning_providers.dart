// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/imaging/opencv_paper.dart';
import '../data/picker_photo_source.dart';
import '../domain/scan_ports.dart';

/// Where the scan flow gets its photos: the system camera and photo picker. Tests override it
/// with a fake source.
final photoSourceProvider = Provider<PhotoSource>((ref) => PickerPhotoSource());

/// Finds and straightens the paper in a photo (OpenCV, off the UI isolate).
final paperScannerProvider =
    Provider<PaperScanner>((ref) => const OpenCvPaper());
