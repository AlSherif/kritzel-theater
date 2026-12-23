// SPDX-License-Identifier: AGPL-3.0-or-later

// The cut-out model's masks recorded on the host (plan cut-out-fix, Decision 9): `flutter test`
// can't run `flutter_onnxruntime`, so a [FigureModel] serves the masks `scripts/cut_out_sam.py
// --findings` wrote for each finding of the default answers (one PNG per photo and finding, at
// the working size). The device runs the real model (integration_test/cut_out_model_test.dart).

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';

import '../../support/test_photos.dart' show photosDir;

/// The recorded masks the eval asserts: the chosen model's (committed).
final String modelMasksDir = '$photosDir/model-masks';

/// Serves the masks recorded in [dir] for [photo]: the box of a finding of [findings] gets the
/// mask `<dir>/<photo>/<finding>.png` (null when there is none).
final class RecordedFigureModel implements FigureModel {
  RecordedFigureModel(this.dir, this.photo, this.findings);

  final String dir;
  final String photo;
  final List<FigureFinding> findings;
  final asked = <List<NormRect>>[];

  @override
  Future<bool> available() async => Directory('$dir/$photo').existsSync();

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) async {
    asked.add(boxes);
    return [
      for (final box in boxes)
        () {
          final index = findings.indexWhere((f) => f.box == box);
          final file = File('$dir/$photo/$index.png');
          if (index < 0 || !file.existsSync()) return null;
          final mask = readMaskSync(file.readAsBytesSync());
          if (mask.width != image.width || mask.height != image.height) {
            throw StateError(
                '$photo/$index: a recorded mask of the wrong size');
          }
          return mask.isEmpty ? null : mask;
        }(),
    ];
  }
}

/// The recorded model's manifest (`manifest.json` in [dir]): the model files' SHA-256 by name.
Map<String, String> recordedModelFiles(String dir) {
  final json = jsonDecode(File('$dir/manifest.json').readAsStringSync())
      as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value)
        in (json['files'] as Map<String, dynamic>).entries)
      key: (value as Map<String, dynamic>)['sha256'] as String,
  };
}

/// The label of the committed recorded masks ([modelMasksDir]) in the eval's tables.
const chosenModel = 'EfficientSAM-S, recorded';

/// Where the host runner writes masks per finding (`scripts/cut_out_sam.py --findings`, local).
const hostModelMasksDir = 'build/eval/cut-out/sam-findings';

/// The recorded masks to measure the model path with: the committed ones ([chosenModel]) and
/// each host run in [hostModelMasksDir] (label `host <name>`), as (label, folder).
List<(String, String)> modelMaskDirs() => [
      if (Directory(modelMasksDir).existsSync()) (chosenModel, modelMasksDir),
      if (Directory(hostModelMasksDir).existsSync())
        for (final d
            in (Directory(hostModelMasksDir)
                .listSync()
                .whereType<Directory>()
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path))))
          (
            'host ${d.uri.pathSegments.where((s) => s.isNotEmpty).last}',
            d.path
          ),
    ];
