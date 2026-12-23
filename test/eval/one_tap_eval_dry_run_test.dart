// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/test_photos.dart';
import 'ai_scan_eval.dart' show RecordingClient;
import 'one_tap_eval.dart';

/// The one-tap live check's dry run (plan one-tap-story, T6): the whole harness on two test
/// photos against a fake OpenRouter (the recorded scan answer; a story that names the
/// prompt's figure; then the budget skips the second photo), checking the hint, the privacy field, the
/// whole-figure check and the report. Runs in every `flutter test`; nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

/// The default model's recorded scan answer for [photo], as the model wrote it.
String _recordedScan(String photo) {
  final record =
      jsonDecode(File('$scanAnswersDir/$photo.json').readAsStringSync())
          as Map<String, Object?>;
  final raw = record['raw'];
  return raw is String ? raw : jsonEncode(raw);
}

Map<String, Object?> _story(String name) {
  Map<String, Object?> step(String who, String line) => {
        'action': 'say',
        'who': who,
        'text': line,
        'x': 0,
        'y': 0,
        'side': 'none',
        'seconds': 0,
        'amount': 0,
        'parts': [],
      };
  return {
    'title': '$name im Garten',
    'mood': 'cheerful',
    'look': 'crayon',
    'outline': [
      {'scene': 1, 'id': '', 'place': 'p1', 'summary': '$name spielt.'},
    ],
    'cast': [
      {'role': 'hero', 'name': name, 'figure': 'f1', 'voice': 'normal'},
    ],
    'scenes': [
      {
        'scene': 1,
        'id': '',
        'place': 'p1',
        'transition': 'fade',
        'journey': false,
        'start': [
          {
            'role': 'hero',
            'figure': 'f1',
            'x': 0.5,
            'y': 0.85,
            'size': 1,
            'looks': 'right',
          },
        ],
        'steps': [
          step('narrator', 'Es war einmal $name.'),
          step('hero', 'Hallo!'),
        ],
        'stageWish': '',
      },
    ],
  };
}

void main() {
  test('the one-tap chain\'s harness against a fake OpenRouter', () async {
    final truth = loadTruth();
    final photos = [
      for (final name in [
        'dog-on-a-rug-sideways',
        'painted-elephant-with-balloons'
      ])
        truth.firstWhere((p) => p.name == name),
    ];
    final scanTexts = <String>[];
    var stories = 0;
    final fake = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer $_fakeKey');
      final body = jsonDecode(request.body) as Map<String, Object?>;
      expect((body['provider']! as Map)['data_collection'], 'deny');
      final schema =
          ((body['response_format']! as Map)['json_schema']! as Map)['name'];
      final String content;
      if (schema == 'drawing_analysis') {
        scanTexts.add(request.body);
        content = _recordedScan(scanTexts.length == 1
            ? 'dog-on-a-rug-sideways'
            : 'painted-elephant-with-balloons');
      } else {
        stories++;
        content = jsonEncode(_story(stories == 1 ? 'Bello' : 'Emil'));
      }
      return _json({
        'model': body['model'],
        'choices': [
          {
            'finish_reason': 'stop',
            'message': {'content': content},
          }
        ],
        'usage': {
          'prompt_tokens': 1000,
          'completion_tokens': 200,
          'cost': 0.003,
        },
      });
    });
    final out = Directory.systemTemp.createTempSync('one_tap_dry_run');
    addTearDown(() => out.delete(recursive: true));
    final config = OneTapEvalConfig(
      apiKey: _fakeKey,
      photos: photos,
      // The first photo's scan and story fit; the second photo's don't.
      budgetUsd: 0.02,
      reportPath: '${out.path}/one-tap.md',
      rawDir: '${out.path}/raw',
    );
    final runs = await runOneTapEvaluation(config,
        http: () => RecordingClient(fake, _fakeKey));

    expect(runs, hasLength(2));
    // The prompt went to the scan as the family's words.
    expect(scanTexts.first, contains('Der Hund hei'));
    final dog = runs.first;
    expect(dog.scan, isNotNull);
    expect(dog.actors.keys, ['dog']);
    expect(dog.story?.title, 'Bello im Garten');
    expect(dog.storyNamed, isTrue);
    expect(dog.costUsd, closeTo(0.006, 1e-9));
    final elephant = runs.last;
    expect(elephant.scanFailure, 'skipped: budget');
    expect(elephant.storyFailure, 'skipped: budget');
    expect(scanTexts, hasLength(1));
    final report = File(config.reportPath).readAsStringSync();
    expect(
        report, contains('| dog-on-a-rug-sideways | Der Hund heißt Bello. |'));
    expect(report, contains('Stories: 1 of 2'));
    expect(report, isNot(contains(_fakeKey)));
    expect(
        File('${out.path}/raw/dog-on-a-rug-sideways.story.json').existsSync(),
        isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
