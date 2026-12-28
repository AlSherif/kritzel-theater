// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiModelSlot;
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show WordLists, parseWordList;

import 'story_inputs.dart' show storyInputsSkip;
import 'story_quality/matrix.dart';
import 'story_quality/pipeline_check.dart';

// The pipeline check's dry run (plan writer-pipeline, T4 and T7): the app's `WriteStory` with
// the app's playwright, stager and gateway on a fake OpenRouter that answers the playwright
// with a plan and a play as text and the stager with a script that names the play's lines by
// number. No network, no key, made-up drawings only.

const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object? body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
        headers: {'content-type': 'application/json'});

Map<String, Object?> _step(String action,
        {String who = 'narrator', String text = ''}) =>
    {
      'action': action,
      'who': who,
      'text': text,
      'x': 0,
      'y': 0,
      'side': 'none',
      'seconds': 0,
      'amount': 0,
      'parts': const [],
    };

/// The stager's answer to the request [text]: the play's lines by number, each said by the
/// role of the figure the request names before it; [without] leaves that line out.
Map<String, Object?> _staged(String text, {int? without}) {
  final place = RegExp(r'- (p\d+)\b').firstMatch(text)?.group(1) ?? 'p1';
  final block = text.substring(text.indexOf('The play (its spoken lines'));
  final cast = <String, ({String role, String figure})>{};
  final scenes = <List<Map<String, Object?>>>[[]];
  for (final line in const LineSplitter().convert(block)) {
    if (line.trim() == '---') {
      scenes.add([]);
      continue;
    }
    final m = RegExp(r'^L(\d+) ([^:]+): ').firstMatch(line);
    if (m == null) continue;
    final n = int.parse(m[1]!);
    final speaker = m[2]!;
    var who = 'narrator';
    if (speaker != 'Narrator') {
      final figure = RegExp('- (f\\d+): "${RegExp.escape(speaker)}"')
          .firstMatch(text)
          ?.group(1);
      expect(figure, isNotNull, reason: 'the request names $speaker');
      who = cast
          .putIfAbsent(
              speaker, () => (role: 'role${cast.length + 1}', figure: figure!))
          .role;
    }
    if (n != without) scenes.last.add(_step('say', who: who, text: 'L$n'));
  }
  return {
    'title': 'The Case of the Creeping Coal',
    'mood': 'cheerful',
    'look': 'crayon',
    'outline': [
      for (var n = 1; n <= scenes.length; n++)
        {'scene': n, 'id': '', 'place': place, 'summary': 'Scene $n.'},
    ],
    'cast': [
      for (final MapEntry(:key, :value) in cast.entries)
        {
          'role': value.role,
          'name': key,
          'figure': value.figure,
          'voice': 'high',
        },
    ],
    'scenes': [
      for (final (i, steps) in scenes.indexed)
        {
          'scene': i + 1,
          'id': '',
          'place': place,
          'transition': i == 0 ? 'fade' : 'cut',
          'journey': false,
          'start': [
            for (final (k, c) in cast.values.indexed)
              {
                'role': c.role,
                'figure': c.figure,
                'x': 0.2 + 0.2 * k,
                'y': 0.85,
                'size': 1,
                'looks': 'right',
              },
          ],
          'steps': steps,
          'stageWish': '',
        },
    ],
  };
}

void main() {
  if (storyInputsSkip case final reason?) {
    test('the pipeline check\'s dry run', () {}, skip: reason);
    return;
  }
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('the check\'s 16 stories: four for each audience, four at full length',
      () {
    final jobs = pipelineCheckJobs(Matrix.load());
    expect(jobs, hasLength(16));
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      expect(jobs.where((j) => j.audience == audience), hasLength(4));
    }
    expect(jobs.where((j) => j.full), hasLength(4));
    expect(jobs.where((j) => j.full && j.audience == 'little'), isEmpty);
    expect({for (final j in jobs) j.id}, hasLength(16));
    expect({for (final j in jobs) j.language}, {'de', 'en'});
    expect(jobs.where((j) => j.ownLines.isNotEmpty), hasLength(1));
    // "sarcastic" is a tone of the app since plan new-cards: dealt as its card (the live
    // check of plan writer-pipeline typed it, as a family would).
    final sarcastic = jobs.singleWhere((j) => j.cell.contains('sarcastic'));
    expect(sarcastic.tone, 'sarcastic');
  });

  test(
      'WriteStory on a fake OpenRouter: the play as text, the staging by line '
      'numbers, one repair, the numbers', () async {
    final out = Directory.systemTemp.createTempSync('pipeline-dry');
    addTearDown(() => out.deleteSync(recursive: true));
    final models = ShippedModels.load();
    final play = File('test/features/stories/playwright/fixtures/'
            'plan-and-play.en.txt')
        .readAsStringSync();
    final asked = <String>[];
    var stagings = 0;
    http.Client client() => MockClient((request) async {
          if (request.url.path.endsWith('/models')) {
            return _json({
              'data': [
                for (final slot in [AiModelSlot.writer, AiModelSlot.story])
                  {
                    'id': models.of(slot),
                    'name': models.of(slot),
                    'architecture': {
                      'input_modalities': ['text']
                    },
                    'supported_parameters': [
                      'response_format',
                      'structured_outputs'
                    ],
                    'pricing': {'prompt': '0.000001', 'completion': '0.000001'},
                  },
              ]
            });
          }
          expect(request.headers['Authorization'], 'Bearer $_fakeKey');
          final body = jsonDecode(request.body) as Map<String, Object?>;
          expect((body['provider']! as Map)['data_collection'], 'deny');
          final messages = body['messages']! as List;
          final text = [
            for (final m in messages)
              switch ((m as Map)['content']) {
                final String s => s,
                final List parts =>
                  [for (final p in parts) (p as Map)['text'] ?? ''].join('\n'),
                _ => '',
              },
          ].join('\n');
          final String content;
          if (body['model'] == models.of(AiModelSlot.writer) &&
              body['response_format'] == null) {
            asked.add('play');
            // Under the little ones' preamble, in their own length.
            expect(text, contains('three-year-old'));
            content = play;
          } else {
            expect(body['model'], models.of(AiModelSlot.story));
            asked.add('stage');
            expect(text, contains('L1 Narrator: Midnight on the moss.'));
            // The first staging leaves a line out: the gateway asks once more.
            content =
                jsonEncode(_staged(text, without: stagings++ == 0 ? 3 : null));
          }
          return _json({
            'model': body['model'],
            'provider': 'Fake',
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {'content': content},
              }
            ],
            'usage': {
              'prompt_tokens': 1000,
              'completion_tokens': 500,
              'cost': 0.001
            },
          });
        });
    final matrix = Matrix.load();
    const job = CheckJob(
        id: 'little-dry',
        cell: 'tone-funny',
        input: 'night-camp-with-moon',
        language: 'en',
        audience: 'little',
        tone: 'funny');
    final results = await runPipelineCheck(
      apiKey: _fakeKey,
      jobs: const [job],
      inputs: setMInputs(matrix.setMDefault),
      http: client,
      models: models,
      capUsd: 0.05,
      words: WordLists(lists: [parseWordList('en', 'zonk\n')]),
      out: out.path,
      lanes: 1,
    );
    final result = results.single;
    expect(result.failure, isNull);
    expect(result.valid, isTrue);
    // The fixture's play is longer than the little ones' (45 to 60 seconds): the playwright
    // asks once more and keeps what comes.
    expect(asked, ['play', 'play', 'stage', 'stage']);
    expect(result.steps, ['dealt', 'planned', 'played', 'staged']);
    expect(result.sends.map((s) => (s.slot, s.repair)), [
      ('writer', false),
      ('writer', true),
      ('story', false),
      ('story', true),
    ]);
    expect(result.wordsKept, isTrue);
    expect(result.wrongReferences, isFalse);
    expect(result.storedAudience, 'little');
    expect(result.scenes, 2);
    expect(result.lines, 16);
    expect(result.costUsd, closeTo(0.004, 1e-9));
    final report =
        jsonDecode(File('${out.path}/report.json').readAsStringSync())
            as Map<String, Object?>;
    expect(report['all'], containsPair('valid', 1));
    expect(report['all'], containsPair('stageRepairs', 1));
    expect(report['all'], containsPair('playRepairs', 1));
    expect(report['all'], containsPair('wordsChanged', 0));
    expect(report['storedUnderItsAudience'], 1);
    // The report holds numbers, no word of the story; no file holds the key.
    expect(jsonEncode(report), isNot(contains('Midnight')));
    for (final file in out.listSync(recursive: true).whereType<File>()) {
      expect(file.readAsStringSync(), isNot(contains(_fakeKey)),
          reason: file.path);
    }
  });

  test('a send the cap no longer covers is not made', () async {
    final out = Directory.systemTemp.createTempSync('pipeline-dry');
    addTearDown(() => out.deleteSync(recursive: true));
    final models = ShippedModels.load();
    var chats = 0;
    http.Client client() => MockClient((request) async {
          if (request.url.path.endsWith('/models')) {
            return _json({
              'data': [
                for (final slot in [AiModelSlot.writer, AiModelSlot.story])
                  {
                    'id': models.of(slot),
                    'name': models.of(slot),
                    'architecture': {
                      'input_modalities': ['text']
                    },
                    'supported_parameters': ['response_format'],
                    'pricing': {'prompt': '0.001', 'completion': '0.001'},
                  },
              ]
            });
          }
          chats++;
          return http.Response('{}', 500);
        });
    final matrix = Matrix.load();
    final results = await runPipelineCheck(
      apiKey: _fakeKey,
      jobs: pipelineCheckJobs(matrix).take(3).toList(),
      inputs: setMInputs(matrix.setMDefault),
      http: client,
      models: models,
      capUsd: 0.05,
      out: out.path,
      lanes: 1,
    );
    expect(chats, 0);
    expect(results.map((r) => r.failure), everyElement('skipped: budget'));
    final report =
        jsonDecode(File('${out.path}/report.json').readAsStringSync())
            as Map<String, Object?>;
    expect(report['skipped'], 3);
  });
}
