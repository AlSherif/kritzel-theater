// SPDX-License-Identifier: AGPL-3.0-or-later

// Light-source tags, measured only (plan lighting-spike, Decision 2): a variant of the AI scan's
// request that also asks per figure whether it is a light source, of which kind, and whether it
// is drawn shining. The app's request is untouched; the variant lives here, in the evaluation,
// and its answers are recorded under `docs/evaluations/lighting/raw/`. Scored against
// `lights.json` of the photo set.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';

import '../../support/test_photos.dart' show NormBox, photosDir, recordsDir;

/// Where the answers are recorded: `<run>/<model>/<photo>.json`.
final lightRawDir = recordsDir('docs/evaluations/lighting/raw');

/// The light-source kinds the variant offers (the spike's list), and `none`.
const lightKinds = [
  'sun',
  'moon',
  'star',
  'lamp',
  'candle',
  'fire',
  'window',
  'other_light',
];

/// The extra lines of the variant's instructions, after the box.
const lightInstructions = '''
- light: whether it is a light source, and which: "sun", "moon", "star", "lamp" (any lamp, lantern or torch), "candle", "fire" (a campfire, a fireplace, a flame), "window" (a window, which can glow at night), "other_light" (anything else that gives light: a glowing screen, a magic wand's light, a lighthouse); "none" for everything else (most figures). Every drawn sun, moon, star, lamp, candle or fire is a figure of its own, even a small one.
- shining: true if it is drawn giving light (rays, glow lines, a lit bulb or flame, colour around it), otherwise false.''';

/// The scan request with the light fields (same image, slot, limits and schema plus `light` and
/// `shining` per figure).
AiRequest lightRequest(Uint8List jpeg, String language) {
  final base = scanRequest(jpeg, language);
  final instructions = scanInstructions(language);
  const anchor = 'Not pixels, not 0 to 1000, not y first.\n';
  if (!instructions.contains(anchor)) {
    throw StateError('the scan instructions changed; adapt the light variant');
  }
  return AiRequest(
    slot: base.slot,
    instructions:
        instructions.replaceFirst(anchor, '$anchor$lightInstructions\n'),
    parts: base.parts,
    schemaName: base.schemaName,
    jsonSchema: lightSchema(),
    maxOutputTokens: base.maxOutputTokens,
    fieldLimits: base.fieldLimits,
  );
}

/// [scanSchema] with `light` (a choice of [lightKinds] or `none`) and `shining` in each figure.
Map<String, Object?> lightSchema() {
  final schema =
      jsonDecode(jsonEncode(scanSchema)) as Map<String, dynamic>; // deep copy
  final figure = ((schema['properties'] as Map)['figures'] as Map)['items']
      as Map<String, dynamic>;
  (figure['properties'] as Map<String, dynamic>)
    ..['light'] = PortableSchema.choice([...lightKinds, 'none'])
    ..['shining'] = PortableSchema.boolean;
  (figure['required'] as List).addAll(['light', 'shining']);
  return schema;
}

/// One figure of an answer that the answer marks as a light source.
typedef MarkedLight = ({
  int index,
  String what,
  String kind,
  bool shining,
  NormBox? box,
});

/// The figures of [raw] (a light answer) marked as light sources, in answer order. A box that
/// is not four numbers in 0..1 with x0 < x1 and y0 < y1 is null (such a mark matches nothing).
List<MarkedLight> parseLights(Map<String, Object?> raw) {
  final figures = raw['figures'];
  if (figures is! List) return const [];
  return [
    for (final (i, f) in figures.indexed)
      if (f is Map && f['light'] is String && f['light'] != 'none')
        (
          index: i,
          what: '${f['what'] ?? ''}',
          kind: f['light'] as String,
          shining: f['shining'] == true,
          box: _box(f['box']),
        ),
  ];
}

NormBox? _box(Object? v) {
  if (v is! List || v.length != 4 || v.any((n) => n is! num)) return null;
  final [x0, y0, x1, y1] = [for (final n in v) (n as num).toDouble()];
  if ([x0, y0, x1, y1].any((n) => n < 0 || n > 1) || x0 >= x1 || y0 >= y1) {
    return null;
  }
  return (x0: x0, y0: y0, x1: x1, y1: y1);
}

/// One expected light source (or an optional one: [kind] null).
typedef TruthLight = ({String name, String? kind, bool? shining, NormBox box});

/// The light sources of one photo.
typedef PhotoLights = ({List<TruthLight> lights, List<TruthLight> optional});

/// `lights.json` by photo name.
Map<String, PhotoLights> loadLights([String? source]) {
  final json =
      jsonDecode(source ?? File('$photosDir/lights.json').readAsStringSync())
          as Map<String, dynamic>;
  if (json['version'] != 1) {
    throw FormatException('lights.json version ${json['version']}');
  }
  TruthLight light(Map<String, dynamic> l) {
    final b = [for (final n in l['box'] as List) (n as num).toDouble()];
    return (
      name: l['name'] as String,
      kind: l['kind'] as String?,
      shining: l['shining'] as bool?,
      box: (x0: b[0], y0: b[1], x1: b[2], y1: b[3]),
    );
  }

  return {
    for (final MapEntry(:key, :value)
        in (json['photos'] as Map<String, dynamic>).entries)
      key: (
        lights: [
          for (final l in (value as Map<String, dynamic>)['lights'] as List)
            light(l as Map<String, dynamic>),
        ],
        optional: [
          for (final l in value['optional'] as List)
            light(l as Map<String, dynamic>),
        ],
      ),
  };
}

double _iou(NormBox a, NormBox b) {
  final w = math.min(a.x1, b.x1) - math.max(a.x0, b.x0);
  final h = math.min(a.y1, b.y1) - math.max(a.y0, b.y0);
  if (w <= 0 || h <= 0) return 0;
  final inter = w * h;
  final union =
      (a.x1 - a.x0) * (a.y1 - a.y0) + (b.x1 - b.x0) * (b.y1 - b.y0) - inter;
  return inter / union;
}

/// Whether a marked box [mark] is on the truth box [truth]: its centre lies inside the truth box
/// grown by 2 % of the sheet (a sun's box may hold its rays or only its disc), or they overlap
/// with an IoU of at least 0.3.
bool onTruth(NormBox mark, NormBox truth) {
  final cx = (mark.x0 + mark.x1) / 2, cy = (mark.y0 + mark.y1) / 2;
  const grow = 0.02;
  final inside = cx >= truth.x0 - grow &&
      cx <= truth.x1 + grow &&
      cy >= truth.y0 - grow &&
      cy <= truth.y1 + grow;
  return inside || _iou(mark, truth) >= 0.3;
}

/// How one answer did on one photo.
final class LightScore {
  /// Expected light sources marked with the right kind.
  int hits = 0;

  /// Expected light sources marked as a light of another kind.
  int wrongKind = 0;

  /// Expected light sources not marked (or not listed at all).
  int misses = 0;

  /// Marks on no expected and no optional light source.
  int falseAlarms = 0;

  /// Marks on an optional light source (judgement calls; not counted either way).
  int optional = 0;

  /// Hits whose `shining` agrees with the truth.
  int shiningRight = 0;

  /// What was marked, for the report: `kind (what)` per mark, with its outcome.
  final List<String> notes = [];

  int get expected => hits + wrongKind + misses;
  int get marks => hits + wrongKind + falseAlarms;

  void add(LightScore other) {
    hits += other.hits;
    wrongKind += other.wrongKind;
    misses += other.misses;
    falseAlarms += other.falseAlarms;
    optional += other.optional;
    shiningRight += other.shiningRight;
    notes.addAll(other.notes);
  }
}

/// Scores [marks] against [truth]: each expected light source takes the first unused mark on it
/// with the right kind, else the first unused mark on it of another kind; the remaining marks are
/// optional when they lie on an optional entry, else false alarms.
LightScore scoreLights(List<MarkedLight> marks, PhotoLights truth) {
  final score = LightScore();
  final used = <int>{};
  for (final t in truth.lights) {
    MarkedLight? pick(bool rightKind) {
      for (final m in marks) {
        if (used.contains(m.index) || m.box == null) continue;
        if (!onTruth(m.box!, t.box)) continue;
        if ((m.kind == t.kind) == rightKind) return m;
      }
      return null;
    }

    if (pick(true) case final m?) {
      used.add(m.index);
      score.hits++;
      if (m.shining == t.shining) score.shiningRight++;
      score.notes.add('hit: ${m.kind} (${m.what})');
    } else if (pick(false) case final m?) {
      used.add(m.index);
      score.wrongKind++;
      score.notes.add('wrong kind: ${m.kind} for ${t.kind} (${m.what})');
    } else {
      score.misses++;
      score.notes.add('missed: ${t.name}');
    }
  }
  for (final m in marks) {
    if (used.contains(m.index)) continue;
    final box = m.box;
    if (box != null && truth.optional.any((o) => onTruth(box, o.box))) {
      score.optional++;
      score.notes.add('optional: ${m.kind} (${m.what})');
    } else {
      score.falseAlarms++;
      score.notes.add('false alarm: ${m.kind} (${m.what})');
    }
  }
  return score;
}

/// The models the light tags are measured with (folder name, model id, effort, label): the
/// app's default vision model and Haiku, as in `assets/ai_access/models.json`.
const lightModels = [
  (
    dir: 'meta-muse-ember-1.1-minimal',
    id: 'meta/muse-ember-1.1',
    effort: 'minimal',
    label: 'Muse Ember 1.1 (default)',
  ),
  (
    dir: 'anthropic-claude-haiku-5.5-medium',
    id: 'anthropic/claude-haiku-5.5',
    effort: 'medium',
    label: 'Haiku 5.5',
  ),
];

/// The recorded answer of [run] (`run-1`, `run-2`), [model] (its folder name) and [photo], or
/// null: its marks, or null marks when the answer failed.
({List<MarkedLight>? marks, double cost})? recordedLights(
    String run, String model, String photo) {
  final file = File('$lightRawDir/$run/$model/$photo.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final raw = json['raw'];
  return (
    marks: raw is Map<String, dynamic> ? parseLights(raw) : null,
    cost: (json['costUsd'] as num?)?.toDouble() ?? 0,
  );
}
