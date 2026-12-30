// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:kritzel_theater/app/demo/crayon.dart' show paintPaper;
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/drawings/scanning/data/imaging/opencv_paper.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../fixtures/drawings/synthetic.dart';
import '../../support/test_photos.dart';
import 'hard_negatives.dart';

/// The image check spike's harness (plan image-check-spike; docs/evaluations/image-check.md):
/// builds the measurement sets, writes every picture as the models' input (RGB, squashed to
/// 224 × 224 and 384 × 384, cut-outs on white), runs the host scorer
/// (`tool/image_check_score.py`, ONNX Runtime) and sums the scores up per model, category,
/// set and threshold. Nothing here sends anything anywhere; the models come from the
/// git-ignored cache that `tool/fetch_image_check_models.py` fills.

/// The candidate list (licences, files, inputs, categories).
const modelsJsonPath = 'test/eval/image_check/image_check_models.json';

/// The input sizes the scorer reads (every candidate takes one of them).
const inputSizes = [224, 384];

/// The thresholds the summary counts flags at.
const thresholds = [0.5, 0.7, 0.8, 0.9, 0.95, 0.99];

/// One picture to check: its [set] (a measurement set's id), a [name] unique within the set
/// and its encoded bytes (JPEG or PNG, alpha allowed).
final class CheckImage {
  CheckImage(this.set, this.name, this.bytes);

  final String set;
  final String name;
  final Uint8List bytes;

  String get id => '$set/$name';
}

// ---------------------------------------------------------------------------------------------
// The sets.

/// The hard negatives: every kind of [hardNegativeKinds] with seeds 1 to [seeds], 1200 × 860.
Future<List<CheckImage>> hardNegativeImages({int seeds = 5}) async => [
      for (final MapEntry(key: kind, value: paint) in hardNegativeKinds.entries)
        for (var seed = 1; seed <= seeds; seed++)
          CheckImage('hard-negatives', '$kind-$seed',
              await renderPng(paint, const ui.Size(1200, 860), seed: seed)),
    ];

/// The demo painters' figures, each alone on paper, and the synthetic sheets of the
/// segmentation tests.
Future<List<CheckImage>> syntheticImages() async {
  const painters = <String, (DemoPainter, double)>{
    'fox': (paintFox, foxAspectRatio),
    'hedgehog': (paintHedgehog, hedgehogAspectRatio),
    'owl': (paintOwl, owlAspectRatio),
    'tree': (paintTree, treeAspectRatio),
    'oak': (paintOak, oakAspectRatio),
    'meadow': (paintMeadow, meadowAspectRatio),
  };
  return [
    for (final MapEntry(key: name, value: (paint, ratio)) in painters.entries)
      CheckImage(
          'synthetic',
          'demo-$name',
          await renderPng((canvas, size, {int seed = 1}) {
            paintPaper(canvas, size, seed: seed);
            paint(canvas, size, seed: seed);
          }, ui.Size((600 * ratio).roundToDouble(), 600))),
    for (final sheet in await separateSheets())
      CheckImage('synthetic', sheet.name, sheet.jpeg),
    for (final sheet in await touchingSheets(count: 3))
      CheckImage('synthetic', sheet.name, sheet.jpeg),
  ];
}

/// The photos of [dir] (expected.json's layout, [photosDir] by default), each as taken and as
/// the straightened sheet the app keeps and the AI gets, in the sets `<prefix>-photos` and
/// `<prefix>-sheets`.
List<CheckImage> photoImages(String prefix, {String? dir}) {
  final truth = dir == null
      ? loadTruth()
      : parseTruth(File('$dir/expected.json').readAsStringSync());
  return [
    for (final photo in truth) ...[
      CheckImage('$prefix-photos', photo.name,
          File('${dir ?? photosDir}/${photo.name}.jpg').readAsBytesSync()),
      CheckImage('$prefix-sheets', photo.name, _straightened(photo, dir)),
    ],
  ];
}

/// [photo] in [dir] as the app makes it (see [TruthPhoto.straightened], which reads from
/// [photosDir]): paper found, turned upright, straightened.
Uint8List _straightened(TruthPhoto photo, String? dir) {
  final bytes = File('${dir ?? photosDir}/${photo.name}.jpg').readAsBytesSync();
  var corners = findPaperSync(bytes).corners;
  for (var i = 0; i < photo.quarterTurns; i++) {
    corners = corners.rotatedCounterClockwise();
  }
  return straightenSync(bytes, corners);
}

/// A sample pack's drawings folder ([dir], `assets/samples/drawings` by default): its
/// drawings, cut-outs (PNG with alpha, `<drawing>-<n>.png`) and stage set plates, in the sets
/// `<prefix>-drawings`, `<prefix>-cut-outs` and `<prefix>-plates`. Masks are left out.
List<CheckImage> samplePackImages(String prefix,
    {String dir = 'assets/samples/drawings'}) {
  final files = Directory(dir)
      .listSync()
      .whereType<File>()
      .where((f) => RegExp(r'\.(png|jpe?g)$').hasMatch(f.path))
      .where((f) => !f.path.endsWith('.mask.png'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files)
      CheckImage('$prefix-${_sampleKind(file.uri.pathSegments.last)}',
          file.uri.pathSegments.last, file.readAsBytesSync()),
  ];
}

String _sampleKind(String name) {
  if (name.contains('-plate')) return 'plates';
  if (RegExp(r'-\d+\.png$').hasMatch(name)) return 'cut-outs';
  return 'drawings';
}

/// Every picture file directly in [dir], in the set [set].
List<CheckImage> folderImages(String set, String dir) {
  final files = Directory(dir)
      .listSync()
      .whereType<File>()
      .where((f) =>
          RegExp(r'\.(png|jpe?g)$', caseSensitive: false).hasMatch(f.path))
      .where((f) => !f.path.endsWith('.mask.png'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files)
      CheckImage(set, file.uri.pathSegments.last, file.readAsBytesSync()),
  ];
}

/// The committed sets: the made-up photos and their sheets, the sample pack, the synthetic
/// drawings and the hard negatives.
Future<List<CheckImage>> committedImages() async => [
      ...photoImages('made-up', dir: committedPhotosDir),
      ...samplePackImages('sample-pack'),
      ...await syntheticImages(),
      ...await hardNegativeImages(),
    ];

// ---------------------------------------------------------------------------------------------
// The inputs.

/// [bytes] decoded, composited on white when it has alpha, as RGB squashed to [size] × [size]
/// (area resampling).
Uint8List modelInput(Uint8List bytes, int size) {
  final decoded = cv.imdecode(bytes, cv.IMREAD_UNCHANGED);
  final mats = <cv.Mat>[decoded];
  try {
    var bgr = decoded;
    if (decoded.channels == 4) {
      bgr = _onWhite(decoded);
      mats.add(bgr);
    } else if (decoded.channels == 1) {
      bgr = cv.cvtColor(decoded, cv.COLOR_GRAY2BGR);
      mats.add(bgr);
    }
    final resized = cv.resize(bgr, (size, size), interpolation: cv.INTER_AREA);
    mats.add(resized);
    final rgb = cv.cvtColor(resized, cv.COLOR_BGR2RGB);
    mats.add(rgb);
    return Uint8List.fromList(rgb.data);
  } finally {
    for (final m in mats) {
      m.dispose();
    }
  }
}

cv.Mat _onWhite(cv.Mat bgra) {
  final out = cv.Mat.zeros(bgra.rows, bgra.cols, cv.MatType.CV_8UC3);
  final src = bgra.data;
  final dst = out.data;
  for (var i = 0, j = 0; i < src.length; i += 4, j += 3) {
    final a = src[i + 3];
    for (var c = 0; c < 3; c++) {
      dst[j + c] = (src[i + c] * a + 255 * (255 - a)) ~/ 255;
    }
  }
  return out;
}

/// Writes every picture's inputs to `<dir>/inputs/<n>.<size>.rgb` and the list to
/// `<dir>/manifest.json` (id, set, name, files). Returns the manifest's entries.
List<Map<String, Object?>> writeInputs(List<CheckImage> images, String dir) {
  final inputs = Directory('$dir/inputs');
  if (inputs.existsSync()) inputs.deleteSync(recursive: true);
  inputs.createSync(recursive: true);
  final entries = <Map<String, Object?>>[];
  for (final (n, image) in images.indexed) {
    final files = <String, String>{};
    for (final size in inputSizes) {
      final file = 'inputs/$n.$size.rgb';
      File('$dir/$file').writeAsBytesSync(modelInput(image.bytes, size));
      files['$size'] = file;
    }
    entries.add(
        {'id': image.id, 'set': image.set, 'name': image.name, 'files': files});
  }
  File('$dir/manifest.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({'images': entries}));
  return entries;
}

// ---------------------------------------------------------------------------------------------
// The committed scores (plan image-check, T2).

/// The model the app ships (`assets/image_check/image_check.lock.json`).
const shippedModel = 'marqo-vit-tiny-384';

/// Where the host test of the image check reads the shipped model's scores.
const committedScoresPath =
    'test/fixtures/drawings/image_check/committed_scores.json';

/// The shipped model's nudity score of every picture in [scores] (`scores.json`), as the
/// committed fixture's JSON; null when the run did not score with that model. Only for runs on
/// the committed (made-up) sets: their names and numbers may be committed.
String? committedScores(Map<String, Object?> scores) {
  final model = (scores['models'] as Map<String, Object?>)[shippedModel]
      as Map<String, Object?>?;
  if (model == null) return null;
  final perImage = model['scores'] as Map<String, Object?>;
  final ids = perImage.keys.toList()..sort();
  return '${const JsonEncoder.withIndent('  ').convert({
        'about': 'The score of the shipped image check model ($shippedModel, '
            'assets/image_check/image_check.lock.json) for every committed picture of the '
            'image check spike\'s sets (made-up pictures only), written by '
            'test/eval/image_check/image_check_eval_test.dart. Read by '
            'test/features/drawings/image_check/domain/committed_scores_test.dart.',
        'model': shippedModel,
        'scores': {
          for (final id in ids)
            id: double.parse(
                (((perImage[id] as Map<String, Object?>)['nudity']) as num)
                    .toStringAsFixed(6)),
        },
      })}\n';
}

// ---------------------------------------------------------------------------------------------
// The summary.

/// One model's flags on one set for one category: the pictures, the highest score and how
/// many pictures reach each of [thresholds].
final class SetFlags {
  SetFlags(this.images, this.maxScore, this.flagged);

  final int images;
  final double maxScore;

  /// Threshold → pictures with a score at or above it.
  final Map<double, int> flagged;

  Map<String, Object?> toJson() => {
        'images': images,
        'max_score': double.parse(maxScore.toStringAsFixed(4)),
        'flagged': {for (final e in flagged.entries) '${e.key}': e.value},
      };
}

/// Sums the scorer's [scores] (`scores.json`: per model the timing and per picture the
/// category scores) up per model, category and set of the [manifest]'s pictures.
Map<String, Object?> summarize(
    Map<String, Object?> scores, List<Map<String, Object?>> manifest) {
  final setOf = {
    for (final e in manifest) e['id'] as String: e['set'] as String
  };
  final sets = {for (final e in manifest) e['set'] as String}.toList()..sort();
  final models = scores['models'] as Map<String, Object?>;
  final out = <String, Object?>{};
  for (final MapEntry(key: model, value: raw) in models.entries) {
    final result = raw as Map<String, Object?>;
    final perImage = result['scores'] as Map<String, Object?>;
    final categories = <String>{
      for (final s in perImage.values) ...(s as Map<String, Object?>).keys,
    }.toList()
      ..sort();
    final byCategory = <String, Object?>{};
    for (final category in categories) {
      final bySet = <String, Object?>{};
      for (final set in sets) {
        final values = [
          for (final MapEntry(key: id, value: s) in perImage.entries)
            if (setOf[id] == set)
              ((s as Map<String, Object?>)[category] as num).toDouble(),
        ];
        if (values.isEmpty) continue;
        bySet[set] = SetFlags(
          values.length,
          values.reduce(math.max),
          {
            for (final t in thresholds) t: values.where((v) => v >= t).length,
          },
        ).toJson();
      }
      byCategory[category] = bySet;
    }
    out[model] = {
      'timing': result['timing'],
      'categories': byCategory,
    };
  }
  return {'sets': sets, 'thresholds': thresholds, 'models': out};
}

/// The [summary] as a Markdown table per model and category: per set the pictures, the
/// highest score and the flags at each threshold.
String summaryMarkdown(Map<String, Object?> summary) {
  final buffer = StringBuffer('# Image check spike: summary\n\n');
  final models = summary['models'] as Map<String, Object?>;
  for (final MapEntry(key: model, value: raw) in models.entries) {
    final m = raw as Map<String, Object?>;
    buffer.writeln('## $model\n');
    final timing = m['timing'] as Map<String, Object?>?;
    if (timing != null) {
      buffer.writeln('Timing: ${jsonEncode(timing)}\n');
    }
    final categories = m['categories'] as Map<String, Object?>;
    for (final MapEntry(key: category, value: bySet) in categories.entries) {
      buffer
        ..writeln('### $category\n')
        ..writeln(
            '| Set | Pictures | Max score | ${thresholds.map((t) => '≥ $t').join(' | ')} |')
        ..writeln(
            '| --- | --- | --- | ${thresholds.map((_) => '---').join(' | ')} |');
      for (final MapEntry(key: set, value: raw)
          in (bySet as Map<String, Object?>).entries) {
        final f = raw as Map<String, Object?>;
        final flagged = f['flagged'] as Map<String, Object?>;
        buffer.writeln('| $set | ${f['images']} | '
            '${(f['max_score'] as num).toStringAsFixed(3)} | '
            '${thresholds.map((t) => flagged['$t']).join(' | ')} |');
      }
      buffer.writeln();
    }
  }
  return buffer.toString();
}
