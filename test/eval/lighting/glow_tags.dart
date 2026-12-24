// SPDX-License-Identifier: AGPL-3.0-or-later

// The light and glow tags of the app's own scan request (plan glow-tags, Decision 7): the
// lighting spike's scoring (`light_tags.dart`) moved onto the app's answers (format 3: `light`
// and `glow` words in each figure's tags), plus what the plan adds: the sky bodies as figures of
// their own with the role `fixed`, rainbow and magic marks, and `optional` on the windows and
// the TV. Answers are recorded under `docs/evaluations/lighting/raw/app-run-<n>/` and
// `app-assess/` (no key, no image).

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory;

import '../../support/test_photos.dart' show NormBox;
import 'light_tags.dart';

/// The app's default vision model (`assets/ai_access/models.json`), as the scan sends it.
const appModel = (
  dir: 'meta-muse-ember-1.1-minimal',
  id: 'meta/muse-ember-1.1',
  effort: 'minimal',
  label: 'Muse Ember 1.1 (default)',
);

/// The scan runs and the assessment run, as folders under [lightRawDir].
const appRuns = ['app-run-1', 'app-run-2'];
const appAssessRun = 'app-assess';

/// The figures "Ask the AI again" is measured on (Decision 7): a sun, a lamp, a window and one
/// without light, by photo and box (the box of `lights.json`, or the actor's of
/// `expected.json`), with the words expected back (`light` null: none).
const assessedFigures = [
  (
    id: 'knights-sun',
    photo: 'knights-and-dragon-sideways',
    box: (x0: 0.828, y0: 0.0, x1: 1.0, y1: 0.243),
    light: 'sun',
    optional: false,
  ),
  (
    id: 'kitchen-ceiling-lamp',
    photo: 'boy-in-the-kitchen',
    box: (x0: 0.394, y0: 0.0, x1: 0.551, y1: 0.174),
    light: 'lamp',
    optional: false,
  ),
  (
    id: 'kitchen-window',
    photo: 'boy-in-the-kitchen',
    box: (x0: 0.072, y0: 0.133, x1: 0.331, y1: 0.319),
    light: 'window',
    optional: true,
  ),
  (
    id: 'dog',
    photo: 'dog-on-a-rug-sideways',
    box: null,
    light: null,
    optional: false,
  ),
];

/// The light marks of an app answer ([raw], a scan answer of format 3): the figures with a
/// light word, its first word as the kind (a word outside the list as written). `shining` is
/// not asked by the app (the spike found it not worth asking): always false.
List<MarkedLight> appLights(Map<String, Object?> raw) {
  final figures = raw['figures'];
  if (figures is! List) return const [];
  return [
    for (final (i, f) in figures.indexed)
      if (f is Map)
        if (_words(f, 'light') case [final kind, ...])
          (
            index: i,
            what: '${f['what'] ?? ''}',
            kind: TagCategory.lightsource.fixedWordOf(kind) ?? kind,
            shining: false,
            box: boxOf(f['box']),
          ),
  ];
}

/// The words of [category] in figure [f]'s tags.
List<String> _words(Map f, String category) {
  final tags = f['tags'];
  if (tags is! Map) return const [];
  final words = tags[category];
  return words is List ? [for (final w in words) '$w'] : const [];
}

/// A figure's box as an answer writes it (four numbers in 0..1, x0 < x1, y0 < y1), or null.
NormBox? boxOf(Object? v) {
  if (v is! List || v.length != 4 || v.any((n) => n is! num)) return null;
  final [x0, y0, x1, y1] = [for (final n in v) (n as num).toDouble()];
  if ([x0, y0, x1, y1].any((n) => n < 0 || n > 1) || x0 >= x1 || y0 >= y1) {
    return null;
  }
  return (x0: x0, y0: y0, x1: x1, y1: y1);
}

/// What one app answer on one photo did beyond the spike's score.
final class AppLightScore {
  AppLightScore(this.lights);

  /// The spike's score (hits, wrong kinds, misses, false alarms, optional marks).
  final LightScore lights;

  /// Expected suns found as a figure of their own, and of those with the role `fixed`.
  int suns = 0;
  int sunsFixed = 0;

  /// Every sun, moon or star mark, and those with the role `fixed`.
  int skyBodies = 0;
  int skyBodiesFixed = 0;

  /// Optional light sources (`lights.json`, `optional`) the answer marks, and of those with
  /// `glow: optional`.
  int optionalMarked = 0;
  int optionalAsOptional = 0;

  /// Rainbow and magic marks (none expected on the six photos: reported only).
  int rainbows = 0;
  int magic = 0;

  /// The glow words per mark, for the report.
  final List<String> glows = [];

  void add(AppLightScore other) {
    lights.add(other.lights);
    suns += other.suns;
    sunsFixed += other.sunsFixed;
    skyBodies += other.skyBodies;
    skyBodiesFixed += other.skyBodiesFixed;
    optionalMarked += other.optionalMarked;
    optionalAsOptional += other.optionalAsOptional;
    rainbows += other.rainbows;
    magic += other.magic;
    glows.addAll(other.glows);
  }
}

/// Scores the app answer [raw] against [truth] ([scoreLights] on its light marks) and counts the
/// sky bodies, the optional marks and the rainbow and magic marks.
AppLightScore scoreAppAnswer(Map<String, Object?> raw, PhotoLights truth) {
  final marks = appLights(raw);
  final score = AppLightScore(scoreLights(marks, truth));
  final figures = raw['figures']! as List;
  String? role(MarkedLight m) => (figures[m.index] as Map)['role'] as String?;
  List<String> glow(MarkedLight m) => _words(figures[m.index] as Map, 'glow');
  for (final m in marks) {
    score.glows.add('${m.kind}: ${glow(m).join('+')}');
    if (const {'sun', 'moon', 'star'}.contains(m.kind)) {
      score.skyBodies++;
      if (role(m) == 'fixed') score.skyBodiesFixed++;
    }
    if (m.kind == 'rainbow') score.rainbows++;
    if (m.kind == 'magic') score.magic++;
  }
  for (final t in truth.lights.where((t) => t.kind == 'sun')) {
    final hit = marks.where(
        (m) => m.kind == 'sun' && m.box != null && onTruth(m.box!, t.box));
    if (hit.isEmpty) continue;
    score.suns++;
    if (hit.any((m) => role(m) == 'fixed')) score.sunsFixed++;
  }
  for (final o in truth.optional) {
    final on =
        marks.where((m) => m.box != null && onTruth(m.box!, o.box)).toList();
    if (on.isEmpty) continue;
    score.optionalMarked++;
    if (on.any((m) => glow(m).contains('optional'))) {
      score.optionalAsOptional++;
    }
  }
  return score;
}

/// The recorded scan answer of [run] and [photo]: its JSON (null when it failed) and its cost,
/// or null when there is none.
({Map<String, Object?>? raw, double cost})? recordedAppAnswer(
    String run, String photo) {
  final file = File('$lightRawDir/$run/${appModel.dir}/$photo.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final raw = json['raw'];
  return (
    raw: raw is Map<String, dynamic> ? raw : null,
    cost: (json['costUsd'] as num?)?.toDouble() ?? 0,
  );
}

/// The recorded assessment answer of figure [id], or null.
({Map<String, Object?>? raw, double cost})? recordedAssessment(String id) {
  final file = File('$lightRawDir/$appAssessRun/${appModel.dir}/$id.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final raw = json['raw'];
  return (
    raw: raw is Map<String, dynamic> ? raw : null,
    cost: (json['costUsd'] as num?)?.toDouble() ?? 0,
  );
}

/// The light and glow words of an assessment answer ([raw]: one figure's fields).
({List<String> light, List<String> glow}) assessedWords(
        Map<String, Object?> raw) =>
    (light: _words(raw, 'light'), glow: _words(raw, 'glow'));
