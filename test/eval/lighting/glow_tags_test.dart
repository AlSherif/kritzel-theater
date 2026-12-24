// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/figure_assessment_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory;

import '../../support/test_photos.dart';
import 'glow_tags.dart';
import 'light_tags.dart';

/// The app's light and glow words (plan glow-tags, Decision 7), offline: the scoring on a
/// hand-made answer, and the recorded answers of the paid run (`glow_tags_eval_test.dart`)
/// scored, printed as the table of `docs/evaluations/lighting.md`, "Light and glow tags in the
/// app". Runs in CI (no key, no network).
void main() {
  Map<String, Object?> figure(String what, List<double> box,
          {String role = 'fixed',
          List<String> light = const [],
          List<String> glow = const []}) =>
      {
        'what': what,
        'box': box,
        'role': role,
        'tags': {'light': light, 'glow': glow},
      };

  test('scores an app answer: kinds, sky bodies, optional marks', () {
    final truth = loadLights()['boy-in-the-kitchen']!;
    final score = scoreAppAnswer({
      'figures': [
        figure('Deckenlampe', [0.4, 0.0, 0.55, 0.17],
            light: ['lamp'], glow: ['warm']),
        figure('Kuchen mit Kerze', [0.29, 0.56, 0.39, 0.66],
            light: ['Lamp'], glow: ['warm']),
        figure('Fenster', [0.08, 0.14, 0.33, 0.31],
            light: ['window'], glow: ['optional', 'warm']),
        figure('Stern', [0.8, 0.0, 0.85, 0.05],
            role: 'movable', light: ['star'], glow: ['silver']),
        figure('Junge', [0.381, 0.439, 0.75, 0.888], role: 'actor'),
      ],
    }, truth);
    expect(score.lights.hits, 1);
    expect(score.lights.wrongKind, 1, reason: 'a lamp for the candle');
    expect(score.lights.optional, 1);
    expect(score.lights.falseAlarms, 1, reason: 'the star');
    expect((score.optionalMarked, score.optionalAsOptional), (1, 1));
    expect((score.skyBodies, score.skyBodiesFixed), (1, 0));
    expect(score.glows, contains('window: optional+warm'));
  });

  test('a drawn sun found as a fixed figure', () {
    final truth = loadLights()['pony-under-a-rainbow']!;
    final score = scoreAppAnswer({
      'figures': [
        figure('Sonne', [0.69, 0.01, 0.99, 0.22],
            light: ['sun'], glow: ['golden']),
        figure('Regenbogen', [0.02, 0.5, 0.87, 0.81],
            light: ['rainbow'], glow: ['changing']),
      ],
    }, truth);
    expect(score.lights.hits, 1);
    expect((score.suns, score.sunsFixed), (1, 1));
    expect(score.rainbows, 1);
    // The rainbow over the pony is an optional entry of lights.json.
    expect(score.lights.optional, 1);
    expect(score.lights.falseAlarms, 0);
    expect((score.optionalMarked, score.optionalAsOptional), (1, 0));
  });

  test('the assessed figures name test photos and boxes in 0..1', () {
    final photos = {for (final t in loadTruth()) t.name};
    for (final f in assessedFigures) {
      expect(photos, contains(f.photo), reason: f.id);
      if (f.light != null) {
        expect(TagCategory.lightsource.fixedWords, contains(f.light),
            reason: f.id);
      }
    }
  });

  // The recorded paid runs were made on the real drawings and left the repository (plan
  // replace-real-drawings): on the committed set this prints an empty table, and the
  // scoring is checked by the hand-made cases above. A new run records into lightRawDir.
  test('the recorded answers, scored (the report\'s table)', () {
    final truth = loadLights();
    final out = StringBuffer();
    var cost = 0.0;
    for (final run in appRuns) {
      final total = AppLightScore(LightScore());
      var answers = 0, failed = 0;
      for (final MapEntry(key: photo, value: lights) in truth.entries) {
        final recorded = recordedAppAnswer(run, photo);
        if (recorded == null) continue;
        answers++;
        cost += recorded.cost;
        final raw = recorded.raw;
        if (raw == null) {
          failed++;
          continue;
        }
        // Every recorded answer reads with the app's parser.
        parseScan(raw, model: appModel.id, language: 'de');
        final score = scoreAppAnswer(raw, lights);
        total.add(score);
        out.writeln('$run $photo: ${score.lights.notes.join('; ')}; '
            'glow ${score.glows.join(', ')}');
      }
      if (answers == 0) continue;
      final l = total.lights;
      out.writeln('| $run | $answers ($failed failed) | ${l.hits} of '
          '${l.expected} | ${l.wrongKind} | ${l.misses} | ${l.falseAlarms} | '
          '${total.suns} (${total.sunsFixed} fixed) | ${total.skyBodies} '
          '(${total.skyBodiesFixed} fixed) | ${total.optionalMarked} '
          '(${total.optionalAsOptional} optional) | ${total.rainbows} / '
          '${total.magic} |');
    }
    for (final f in assessedFigures) {
      final recorded = recordedAssessment(f.id);
      if (recorded == null) continue;
      cost += recorded.cost;
      final raw = recorded.raw;
      if (raw == null) {
        out.writeln('| ${f.id} | failed |');
        continue;
      }
      parseFigureAssessment(raw, model: appModel.id, language: 'de');
      final words = assessedWords(raw);
      out.writeln('| ${f.id} | expected ${f.light ?? 'none'}'
          '${f.optional ? ' (optional)' : ''} | light '
          '${words.light.join('+')} | glow ${words.glow.join('+')} | '
          '${raw['what']} |');
    }
    out.writeln('Cost of the recorded answers: \$${cost.toStringAsFixed(4)}');
    // ignore: avoid_print
    print(out);
  });
}
