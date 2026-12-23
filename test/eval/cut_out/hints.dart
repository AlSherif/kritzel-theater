// SPDX-License-Identifier: AGPL-3.0-or-later

// New scan hints, measured only (plan cut-out-quality-spike, Decision 5): a variant of the AI
// scan's request that also asks per figure for a point on its head and one on its lowest part.
// The app's request is untouched; the variant lives here, in the evaluation, and its answers are
// recorded under `docs/evaluations/cut-out-quality/raw/` ([hintsRawDir]).

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';

import '../../support/test_photos.dart';

/// Where the hint answers are recorded, per model.
final hintsRawDir = recordsDir('docs/evaluations/cut-out-quality/raw');

/// A finding's two hint points (0..1 of the drawing).
final class ScanHints {
  ScanHints(this.head, this.lowest);

  final NormPoint head, lowest;

  List<NormPoint> get points => [head, lowest];

  /// [box] grown to hold both points (a rough box that cut the head or feet off).
  NormRect boxWith(NormRect box) => NormRect.sanitized(
        math.min(box.x0, math.min(head.x, lowest.x)),
        math.min(box.y0, math.min(head.y, lowest.y)),
        math.max(box.x1, math.max(head.x, lowest.x)),
        math.max(box.y1, math.max(head.y, lowest.y)),
      )!;
}

/// The extra lines of the variant's instructions, after the box.
const hintInstructions = '''
- head: [x, y], exactly two numbers: a point on the figure's head or face (for a thing without a head: on its top part), as fractions of the image's width and height like the box.
- lowest: [x, y], exactly two numbers: a point on the lowest part of the figure itself (its feet, paws, the hem of a dress, a wheel, its base), on the figure's own lines or colour, not on the ground under it; as fractions like the box.''';

/// The scan request with the hints (same image, slot, limits and schema plus `head` and
/// `lowest` per figure).
AiRequest hintsRequest(Uint8List jpeg, String language) {
  final base = scanRequest(jpeg, language);
  final instructions = scanInstructions(language);
  const anchor = 'Not pixels, not 0 to 1000, not y first.\n';
  if (!instructions.contains(anchor)) {
    throw StateError('the scan instructions changed; adapt the hints variant');
  }
  return AiRequest(
    slot: base.slot,
    instructions:
        instructions.replaceFirst(anchor, '$anchor$hintInstructions\n'),
    parts: base.parts,
    schemaName: base.schemaName,
    jsonSchema: hintsSchema(),
    maxOutputTokens: base.maxOutputTokens,
    fieldLimits: base.fieldLimits,
  );
}

/// [scanSchema] with `head` and `lowest` (number lists) in each figure.
Map<String, Object?> hintsSchema() {
  final schema =
      jsonDecode(jsonEncode(scanSchema)) as Map<String, dynamic>; // deep copy
  final figure = ((schema['properties'] as Map)['figures'] as Map)['items']
      as Map<String, dynamic>;
  (figure['properties'] as Map<String, dynamic>)
    ..['head'] = numberList
    ..['lowest'] = numberList;
  (figure['required'] as List).addAll(['head', 'lowest']);
  return schema;
}

/// The hints of [raw] (a hints answer) per figure index, for the figures that have both points
/// as two numbers in 0..1.
Map<int, ScanHints> parseHints(Map<String, Object?> raw) {
  NormPoint? point(Object? v) {
    if (v is! List || v.length != 2 || v.any((n) => n is! num)) return null;
    final x = (v[0] as num).toDouble(), y = (v[1] as num).toDouble();
    if (x < 0 || x > 1 || y < 0 || y > 1) return null;
    return (x: x, y: y);
  }

  final figures = raw['figures'];
  if (figures is! List) return const {};
  return {
    for (final (i, f) in figures.indexed)
      if (f is Map)
        if ((point(f['head']), point(f['lowest'])) case (final h?, final l?))
          i: ScanHints(h, l),
  };
}

/// A recorded hints answer: the scan (parsed by the app's parser) and its hints.
typedef RecordedHints = ({DrawingAnalysis scan, Map<int, ScanHints> hints});

/// The recorded hints answer of [model] (its folder name) for [photo], or null.
RecordedHints? recordedHints(String model, String photo) {
  final file = File('$hintsRawDir/$model/$photo.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final raw = json['raw'];
  if (raw is! Map<String, dynamic>) return null;
  return (
    scan: parseScan(raw,
        model: (json['answeredBy'] ?? json['model']) as String, language: 'de'),
    hints: parseHints(raw),
  );
}

/// The models the hints are measured with (folder name, label): the default. The earlier answers
/// (default and Haiku 5.5) were recorded on the real drawings and left the repository (plan
/// replace-real-drawings); a new run records into [hintsRawDir].
const hintModels = [
  (dir: 'meta-muse-ember-1.1-minimal', label: 'Muse Ember 1.1 (default)'),
];
