// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/resources/resources.dart'
    show SkyKind, SkyTags;

// How often the AI scan names a drawn cloud with the kind word `cloud` (plan drawn-clouds,
// Decision 5; 0 USD, no request): over kept scan answers, count the drawings with a drawn
// cloud (an expected item or actor whose name says "cloud") and those whose answer names one
// with `SkyTags`' reading; per cloud, whether an answer cloud lies on it (IoU ≥ [matchIoU]).
//
// Three sets: the made-up set's expected answers with its committed scan answers
// (`test/fixtures/drawings/photos`), the sample pack (its drawings' stored scan, matched to their
// made-up photos), and, when present, the real set's expected answers with the scan answers kept
// on this machine per model (`samples/real-set`, `samples/eval-records/ai-scan/<model>/`, never
// committed). Only counts are committed (`docs/evaluations/ai-scan.md`, "Drawn clouds").

/// From this overlap on an answer cloud lies on an expected cloud.
const matchIoU = 0.25;

/// The counts of one set: drawings with a drawn cloud and those whose answer names one;
/// expected clouds and those an answer cloud lies on; answer clouds on no expected cloud.
typedef CloudCounts = ({
  int drawings,
  int named,
  int clouds,
  int matched,
  int extra,
});

/// The share of the drawings with a drawn cloud whose answer names one (1 for none).
double namedShare(CloudCounts c) => c.drawings == 0 ? 1 : c.named / c.drawings;

/// The drawn clouds of an `expected.json` (version 2): photo → their boxes [x0, y0, x1, y1].
Map<String, List<List<double>>> expectedClouds(File expected) {
  final json = jsonDecode(expected.readAsStringSync()) as Map<String, Object?>;
  final photos = json['photos']! as Map<String, Object?>;
  return {
    for (final MapEntry(key: photo, value: v) in photos.entries)
      photo: [
        for (final entry in [
          ...((v! as Map<String, Object?>)['items'] as List? ?? const []),
          ...(v as Map<String, Object?>)['actors'] as List? ?? const [],
        ].cast<Map<String, Object?>>())
          if ((entry['name'] as String? ?? '')
                  .toLowerCase()
                  .contains('cloud') &&
              entry['box'] is List)
            _box(entry['box']),
      ],
  };
}

/// The boxes of the figures [figures] (a scan answer's `figures`) whose kind words name a
/// cloud.
List<List<double>> answerClouds(List<Object?> figures) => [
      for (final f in figures.cast<Map<String, Object?>>())
        if (SkyTags.fromKindWords([
                  for (final w
                      in ((f['tags'] as Map?)?['kind'] as List?) ?? const [])
                    if (w is String) w
                ]) ==
                SkyKind.cloud &&
            f['box'] is List)
          _box(f['box']),
    ];

/// The figures of a kept scan answer file (`raw.figures`); null when it has none (a failed
/// call).
List<Object?>? answerFigures(File file) {
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  final raw = json['raw'];
  return raw is Map<String, Object?> ? raw['figures'] as List? : null;
}

/// Counts [answers] (photo → its answer's cloud boxes; a photo without an answer is left out)
/// against [expected].
CloudCounts countClouds(Map<String, List<List<double>>> expected,
    Map<String, List<List<double>>> answers) {
  var drawings = 0, named = 0, clouds = 0, matched = 0, extra = 0;
  for (final MapEntry(key: photo, value: found) in answers.entries) {
    final drawn = expected[photo] ?? const [];
    if (drawn.isNotEmpty) {
      drawings++;
      if (found.isNotEmpty) named++;
    }
    clouds += drawn.length;
    final used = <int>{};
    for (final box in drawn) {
      for (final (i, a) in found.indexed) {
        if (used.contains(i) || iou(box, a) < matchIoU) continue;
        used.add(i);
        matched++;
        break;
      }
    }
    extra += found.length - used.length;
  }
  return (
    drawings: drawings,
    named: named,
    clouds: clouds,
    matched: matched,
    extra: extra
  );
}

/// The answers in [dir] (`<photo>.json`) for the photos of [expected].
Map<String, List<List<double>>> answersIn(
        Directory dir, Map<String, List<List<double>>> expected) =>
    {
      for (final photo in expected.keys)
        if (File('${dir.path}/$photo.json') case final f when f.existsSync())
          if (answerFigures(f) case final figures?)
            photo: answerClouds(figures),
    };

/// The sample pack's drawings (`<samples>/drawings/<id>.json`, their stored scan) by the
/// made-up photo each was made from ([photoOf]: photo → sample id).
Map<String, List<List<double>>> samplePackAnswers(
        String samplesDir, Map<String, String> photoOf) =>
    {
      for (final MapEntry(key: photo, value: id) in photoOf.entries)
        if (File('$samplesDir/drawings/$id.json') case final f
            when f.existsSync())
          photo: answerClouds(((((jsonDecode(f.readAsStringSync())
                      as Map<String, Object?>)['analysis']! as Map)['result']!
                  as Map)['figures'] as List?) ??
              const []),
    };

/// Intersection over union of two boxes [x0, y0, x1, y1].
double iou(List<double> a, List<double> b) {
  final w = math.min(a[2], b[2]) - math.max(a[0], b[0]);
  final h = math.min(a[3], b[3]) - math.max(a[1], b[1]);
  if (w <= 0 || h <= 0) return 0;
  final inter = w * h;
  final union =
      (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter;
  return union <= 0 ? 0 : inter / union;
}

List<double> _box(Object? list) =>
    [for (final v in list! as List) (v as num).toDouble()];

/// Every set's counts (the real set per model, when [realSetDir] and [recordsDir] exist),
/// written as JSON to [outDir] (counts only).
Map<String, CloudCounts> writeCloudInventory({
  required String madeUpDir,
  required String samplesDir,
  required Map<String, String> samplePhotos,
  String? realSetDir,
  String? recordsDir,
  required String outDir,
}) {
  final madeUp = expectedClouds(File('$madeUpDir/expected.json'));
  final sets = <String, CloudCounts>{
    'made-up set (committed answers)': countClouds(
        madeUp, answersIn(Directory('$madeUpDir/scan-answers'), madeUp)),
    'sample pack':
        countClouds(madeUp, samplePackAnswers(samplesDir, samplePhotos)),
  };
  if (realSetDir != null &&
      recordsDir != null &&
      File('$realSetDir/expected.json').existsSync() &&
      Directory(recordsDir).existsSync()) {
    final real = expectedClouds(File('$realSetDir/expected.json'));
    final models = Directory(recordsDir)
        .listSync()
        .whereType<Directory>()
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final model in models) {
      final answers = answersIn(model, real);
      if (answers.isEmpty) continue;
      sets['real set: ${model.uri.pathSegments.where((s) => s.isNotEmpty).last}'] =
          countClouds(real, answers);
    }
  }
  Directory(outDir).createSync(recursive: true);
  File('$outDir/counts.json')
      .writeAsStringSync('${const JsonEncoder.withIndent('  ').convert({
        for (final MapEntry(:key, :value) in sets.entries)
          key: {
            'drawings with a drawn cloud': value.drawings,
            'answer names one': value.named,
            'drawn clouds': value.clouds,
            'answer cloud on it': value.matched,
            'answer clouds on none': value.extra,
          },
      })}\n');
  return sets;
}
