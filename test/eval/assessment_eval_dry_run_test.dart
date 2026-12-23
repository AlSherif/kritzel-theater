// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/test_photos.dart';
import 'ai_scan_eval.dart' show RecordingClient;
import 'assessment_eval.dart';

/// The "Ask the AI again" live check's dry run (plan ask-the-ai-again, T4): the whole harness
/// on one test photo against a fake OpenRouter that answers with the name it was sent (or a
/// new one), checking the privacy field, the schema, the counts and the report. Runs in every
/// `flutter test`; nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

void main() {
  test('the assessment check\'s harness against a fake OpenRouter', () async {
    final dog =
        loadTruth().firstWhere((p) => p.name == 'dog-on-a-rug-sideways');
    final texts = <String>[];
    final fake = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer $_fakeKey');
      final body = jsonDecode(request.body) as Map<String, Object?>;
      expect((body['provider']! as Map)['data_collection'], 'deny');
      expect(((body['response_format']! as Map)['json_schema']! as Map)['name'],
          'figure_assessment');
      final text = [
        for (final m in body['messages']! as List)
          if ((m as Map)['content'] case final List parts)
            for (final p in parts)
              if ((p as Map)['type'] == 'text') p['text'] as String
      ].join('\n');
      texts.add(text);
      // The family's name comes back; the scan's is changed once.
      final sent = RegExp(r'"([^"]+)"').firstMatch(text)?.group(1);
      final content = jsonEncode({
        'name': text.contains('dog') && texts.length == 1 ? 'Bello' : sent,
        'role': 'actor',
        'makesSounds': true,
        'orientation': 'front',
        'sizeClass': 'medium',
        'what': 'dog',
        'summary': 'A dog.',
        'tags': {
          'kind': ['animal', 'dog']
        },
        'glow': 'none',
      });
      return http.Response(
          jsonEncode({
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
              'cost': 0.0004
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final out = Directory.systemTemp.createTempSync('assessment_dry_run');
    addTearDown(() => out.delete(recursive: true));
    final config = AssessmentEvalConfig(
      apiKey: _fakeKey,
      photos: [dog],
      reportPath: '${out.path}/assessment.md',
      rawDir: '${out.path}/raw',
    );
    final result = await runAssessmentEvaluation(config,
        http: () => RecordingClient(fake, _fakeKey));

    final after = result.passes[AssessmentPass.afterScan]!;
    final family = result.passes[AssessmentPass.familyNames]!;
    final only = result.passes[AssessmentPass.familyNamesOnly]!;
    // One cut-out actor (the dog), asked once per pass.
    expect(after.answers, hasLength(1));
    expect(family.answers, hasLength(1));
    expect(family.answers.single.nameSent, 'dog');
    expect(texts[1], contains('"dog"'));
    expect(only.answers.single.whatSent, isNull);
    expect(assessmentCounts(only).whatRepeated, 0);
    final f = assessmentCounts(family);
    expect((f.valid, f.named, f.kept, f.actors, f.extras), (1, 1, 1, 1, 1));
    expect(result.spentUsd, closeTo(0.0012, 1e-9));
    final report = File(config.reportPath).readAsStringSync();
    expect(
        report, contains('| familyNames | 1 | 1/1 | 1 | 1/1 | 1/1 | 0 | 1 |'));
    expect(report, isNot(contains(_fakeKey)));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
