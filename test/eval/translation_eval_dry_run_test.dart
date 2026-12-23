// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'ai_scan_eval.dart' show RecordingClient;
import 'translation_eval.dart';

/// The translation live check's dry run (plan versions-and-translation, T6): the harness on
/// three sample stories and one role-name story against a fake OpenRouter (every text marked
/// with the target language, role names and figure names mapped by a small dictionary), then
/// the budget skips the second role-name story. Checks the privacy field, the counts and the report. Runs in
/// every `flutter test`; nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

const _words = {
  'der blaue Elefant': 'Blue Elephant',
  'Blue Elephant': 'der blaue Elefant',
  'Igel': 'Hedgehog'
};

http.Response _json(Object body) => http.Response(jsonEncode(body), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, Object?> _translated(Map<String, Object?> input) {
  final to = input['to']! as String;
  String translate(String text) => _words[text] ?? '$text ($to)';
  return {
    'title': translate((input['title']! as Map)['text']! as String),
    'texts': [
      for (final t in (input['texts']! as List).cast<Map<String, Object?>>())
        {'id': t['id'], 'text': translate(t['text']! as String)},
    ],
  };
}

/// A story that casts the first figure the request offers under the name the dictionary gives
/// its German name.
Map<String, Object?> _story(String text) {
  final figure = RegExp(r'- (f\d+): "([^"]+)"').firstMatch(text)!;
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
    'title': 'Friends',
    'mood': 'cheerful',
    'look': 'crayon',
    'outline': [
      {'scene': 1, 'id': '', 'place': 'p1', 'summary': 'They play.'},
    ],
    'cast': [
      {
        'role': 'hero',
        'name': _words[figure.group(2)] ?? figure.group(2),
        'figure': figure.group(1),
        'voice': 'normal'
      },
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
            'figure': figure.group(1),
            'x': 0.5,
            'y': 0.85,
            'size': 1,
            'looks': 'right',
          },
        ],
        'steps': [
          step('narrator', 'Once upon a time.'),
          step('hero', 'Hello!'),
        ],
        'stageWish': '',
      },
    ],
  };
}

void main() {
  test('the translation check\'s harness against a fake OpenRouter', () async {
    var translations = 0, stories = 0;
    final fake = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer $_fakeKey');
      final body = jsonDecode(request.body) as Map<String, Object?>;
      expect((body['provider']! as Map)['data_collection'], 'deny');
      final schema =
          ((body['response_format']! as Map)['json_schema']! as Map)['name'];
      String textOf(Object? content) => content is List
          ? [
              for (final part in content.cast<Map>())
                if (part['type'] == 'text') part['text'],
            ].join()
          : '$content';
      final text = [
        for (final m in (body['messages']! as List).cast<Map>())
          if (m['role'] == 'user') textOf(m['content']),
      ].join();
      final Object content;
      if (schema == 'translation') {
        translations++;
        content = _translated(jsonDecode(text) as Map<String, Object?>);
      } else {
        stories++;
        content = _story(text);
      }
      return _json({
        'model': body['model'],
        'choices': [
          {
            'finish_reason': 'stop',
            'message': {'content': jsonEncode(content)},
          }
        ],
        'usage': {
          'prompt_tokens': 1000,
          'completion_tokens': 200,
          'cost': 0.004,
        },
      });
    });
    final out = Directory.systemTemp.createTempSync('translation_dry_run');
    addTearDown(() => out.delete(recursive: true));
    final config = TranslationEvalConfig(
      apiKey: _fakeKey,
      samples: const [
        'sample-story-elephant-de',
        'sample-story-elephant-en',
        'sample-story-dog-de',
      ],
      // Three translations (0.004 each) and one story fit, the second story doesn't.
      budgetUsd: 0.024,
      reportPath: '${out.path}/translation.md',
      rawDir: '${out.path}/raw',
    );
    final runs = await runTranslationEvaluation(config,
        http: () => RecordingClient(fake, _fakeKey));

    expect(translations, 3);
    expect(stories, 1);
    final [elephantDe, elephantEn, dogDe] = runs.translations;
    expect((elephantDe.to, elephantDe.valid, elephantDe.failure),
        ('en', true, null));
    expect(elephantDe.names.first, ('der blaue Elefant', 'Blue Elephant'));
    expect(elephantDe.namesChanged, elephantDe.names.length);
    expect((elephantEn.to, elephantEn.valid), ('de', true));
    expect(elephantEn.costUsd, closeTo(0.004, 1e-9));
    expect((dogDe.to, dogDe.valid), ('en', true));
    final [hedgehog, fox] = runs.roleNames;
    expect(hedgehog.cast['Igel'], 'Hedgehog');
    expect(hedgehog.translatedOf(roleNameCases['hedgehog-and-owl']!), 1);
    expect(fox.failure, 'skipped: budget');
    final report = File(config.reportPath).readAsStringSync();
    expect(report, contains('| sample-story-elephant-de | en | '));
    expect(report, contains('der blaue Elefant → Blue Elephant'));
    expect(report, contains('| hedgehog-and-owl | Igel → Hedgehog; '));
    expect(report, contains('Translations valid: 3 of 3'));
    expect(report, isNot(contains(_fakeKey)));
    expect(
        File('${out.path}/raw/sample-story-elephant-de.en.json').existsSync(),
        isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
