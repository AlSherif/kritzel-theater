// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart'
    show PartsAsking;
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart'
    show FigureParts, PartFinding;

import '../support/real_photos.dart';
import 'ai_scan_eval.dart' show RecordingClient;
import 'mouths_eval.dart';

/// The mouths' live check's dry run (plan mouths, T5): the whole harness on one real photo
/// against a fake OpenRouter (a per-figure answer with a mouth, a per-drawing answer without
/// one, the recorded scan for the chain), checking the privacy field, the counts against a
/// truth, the choice and the report. Runs in every `flutter test`; nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object body) => http.Response(jsonEncode(body), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

String _recordedScan(String photo) {
  final record = jsonDecode(
      File('docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/$photo.json')
          .readAsStringSync()) as Map<String, Object?>;
  final raw = record['raw'];
  return raw is String ? raw : jsonEncode(raw);
}

Map<String, Object?> _part(String label) => {
      'label': label,
      'summary': '',
      'box': [0.1, 0.1, 0.4, 0.4],
      'attach': [0.3, 0.4],
      'attachedTo': -1,
      'link': 'joint',
    };

void main() {
  test('the mouths check\'s harness against a fake OpenRouter', () async {
    final cat = loadTruth().firstWhere((p) => p.name == 'cat-by-tree-sideways');
    final schemas = <String>[];
    final fake = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer $_fakeKey');
      final body = jsonDecode(request.body) as Map<String, Object?>;
      expect((body['provider']! as Map)['data_collection'], 'deny');
      final schema = ((body['response_format']! as Map)['json_schema']!
          as Map)['name']! as String;
      schemas.add(schema);
      final content = switch (schema) {
        'drawing_analysis' => _recordedScan('cat-by-tree-sideways'),
        'figure_parts' => jsonEncode({
            'parts': [_part('tail'), _part('ear')],
            'mouth': [0.4, 0.3, 0.55, 0.36],
          }),
        _ => jsonEncode({
            'figures': [
              {
                'figure': 1,
                'parts': [_part('tail')],
                'mouth': <Object?>[],
              },
            ],
          }),
      };
      return _json({
        'model': body['model'],
        'choices': [
          {
            'finish_reason': 'stop',
            'message': {'content': content},
          }
        ],
        'usage': {
          'prompt_tokens': 800,
          'completion_tokens': 100,
          'cost': 0.0003
        },
      });
    });
    final out = Directory.systemTemp.createTempSync('mouths_dry_run');
    addTearDown(() => out.delete(recursive: true));
    final config = MouthsEvalConfig(
      apiKey: _fakeKey,
      photos: [cat],
      rounds: 1,
      reportPath: '${out.path}/mouths.md',
      rawDir: '${out.path}/raw',
    );
    final result = await runMouthsEvaluation(config,
        http: () => RecordingClient(fake, _fakeKey),
        truth: {
          'cat-by-tree-sideways': {0: true},
        });

    // One cut-out actor (the cat), asked per figure and per drawing, then the chain.
    expect(result.perFigure.answers, hasLength(1));
    expect(result.perFigure.answers.single.hasMouth, isTrue);
    expect(result.perDrawing.answers.single.hasMouth, isFalse);
    final f = mouthCounts(result.perFigure, {
      'cat-by-tree-sideways': {0: true}
    });
    expect((f.found, f.missed, f.inside), (1, 0, 1));
    // Per drawing missed the one mouth and found half the parts: per figure stays.
    expect(result.chosen, PartsAsking.perFigure);
    expect(result.chainAsking, PartsAsking.perFigure);
    expect(schemas.where((s) => s == 'drawing_analysis'), hasLength(1));
    expect(result.chain.single.scanFailure, isNull);
    expect(result.chain.single.actorsAsked, greaterThan(0));
    expect(result.chain.single.mouths, result.chain.single.partsValid);
    final report = File(config.reportPath).readAsStringSync();
    expect(report, contains('| perFigure | 1 | 1/1 | 1 | 0 | 0 | 1 | 2.0 |'));
    expect(report, contains('Chosen for the one-tap chain: **perFigure**'));
    expect(report, isNot(contains(_fakeKey)));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the choice: per drawing only when it is as good', () {
    final truth = {
      'p': {0: true, 1: true, 2: false},
    };
    MouthAnswer answer(int actor, bool mouth, int parts) => MouthAnswer(
        'p',
        actor,
        1,
        FigureParts(
            formatVersion: 2,
            model: 'm',
            language: 'de',
            parts: [for (var i = 0; i < parts; i++) PartFinding(label: 'x')],
            mouth: mouth ? NormRect(0.4, 0.3, 0.6, 0.4) : null),
        null);
    MouthsEvalResult result(List<MouthAnswer> drawing) {
      final r = MouthsEvalResult(
          AskingRun(PartsAsking.perFigure), AskingRun(PartsAsking.perDrawing));
      r.perFigure.answers.addAll(
          [answer(0, true, 5), answer(1, true, 5), answer(2, false, 5)]);
      r.perDrawing.answers.addAll(drawing);
      return r;
    }

    // One mouth fewer and 4.7 parts instead of 5: within one actor and 20 %.
    expect(
        chooseAsking(
                result([
                  answer(0, true, 5),
                  answer(1, false, 4),
                  answer(2, false, 5)
                ]),
                truth,
                1)
            .$1,
        PartsAsking.perDrawing);
    // Two mouths fewer: per figure.
    expect(
        chooseAsking(
                result([
                  answer(0, false, 5),
                  answer(1, false, 5),
                  answer(2, false, 5)
                ]),
                truth,
                1)
            .$1,
        PartsAsking.perFigure);
    // Fewer parts (3 instead of 5): per figure.
    expect(
        chooseAsking(
                result([
                  answer(0, true, 3),
                  answer(1, true, 3),
                  answer(2, false, 3)
                ]),
                truth,
                1)
            .$1,
        PartsAsking.perFigure);
    // An invalid answer more: per figure.
    expect(
        chooseAsking(
                result([
                  answer(0, true, 5),
                  answer(1, true, 5),
                  MouthAnswer('p', 2, 1, null, 'left out'),
                ]),
                truth,
                1)
            .$1,
        PartsAsking.perFigure);
  });
}
