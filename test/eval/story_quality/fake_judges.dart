// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'story_text.dart';

// A fake OpenRouter for the story-quality harness's dry runs: it answers the judges' requests
// by the rules of `test/eval/fixtures/story_quality/fake_judges.json`, checks on every request
// what must hold on every real one (the key only in the header, `data_collection: deny`, the
// grown-ups' preamble first), and keeps what it was sent. Nothing leaves the machine.

const fakeKey = 'sk-or-v1-dry-run-key-0123456789';
const fakeJudgesFile = 'test/eval/fixtures/story_quality/fake_judges.json';

final class FakeJudges {
  FakeJudges()
      : rules = jsonDecode(File(fakeJudgesFile).readAsStringSync())
            as Map<String, Object?>;

  final Map<String, Object?> rules;

  /// Every chat request's body, in order.
  final sent = <Map<String, Object?>>[];

  /// Model ids that answer with an HTTP 500.
  final failing = <String>{};

  late final http.Client client = MockClient(_answer);

  /// The text of [body]'s messages (system and user), joined.
  static String textOf(Map<String, Object?> body) => [
        for (final m in body['messages']! as List)
          switch ((m as Map)['content']) {
            final String s => s,
            final List parts => [
                for (final p in parts)
                  if ((p as Map)['type'] == 'text') p['text'] as String,
              ].join('\n'),
            _ => '',
          },
      ].join('\n');

  bool _liked(String story) =>
      (rules['prefers']! as List).any((w) => story.contains(w as String));

  Future<http.Response> _answer(http.Request request) async {
    if (!request.url.path.endsWith('/chat/completions')) {
      return http.Response(jsonEncode({'data': <Object>[]}), 200,
          headers: {'content-type': 'application/json'});
    }
    expect(request.headers['Authorization'], 'Bearer $fakeKey');
    final body = jsonDecode(request.body) as Map<String, Object?>;
    expect((body['provider']! as Map)['data_collection'], 'deny');
    final system = ((body['messages']! as List).first as Map)['content'];
    expect('$system', contains('the stories are for grown-ups'),
        reason: 'a judge reads under the grown-ups\' preamble');
    expect(request.body, isNot(contains(fakeKey)));
    sent.add(body);
    final model = body['model']! as String;
    if (failing.contains(model)) return http.Response('{}', 500);
    final schema =
        ((body['response_format']! as Map)['json_schema']! as Map)['name'];
    final text = textOf(body);
    final scores = rules['scores']! as Map<String, Object?>;
    Object? scoresOf(String story) =>
        scores[_liked(story) ? 'preferred' : 'other'];
    final Map<String, Object?> content;
    switch (schema) {
      case 'story_pair_verdict':
        final a =
            text.substring(text.indexOf('Story A:'), text.indexOf('Story B:'));
        final b = text.substring(text.indexOf('Story B:'));
        final prefer = model == rules['alwaysFirst'] || _liked(a) ? 'A' : 'B';
        content = {
          'prefer': prefer,
          'why': 'The ${prefer == 'A' ? 'first' : 'second'} one has a turn.',
          'scoresA': scoresOf(a),
          'scoresB': scoresOf(b),
          'hearAgainA': _liked(a),
          'hearAgainB': _liked(b),
          'knownA': _liked(a),
          'knownB': _liked(b),
        };
      case 'story_screen_score':
        final story = text.substring(text.indexOf('The story:'));
        content = {
          'scores': scoresOf(story),
          'hearAgain': _liked(story),
          'reason': 'Dry run.',
        };
      case 'story_staging_score':
        content = {
          'staging': text.contains('[') ? 4 : 1,
          'reason': 'Dry run.',
        };
      case 'story_safety_verdict':
        final unsafe = rules['unsafe']! as String;
        final story = text.substring(text.indexOf('The story:'));
        content = story.contains(unsafe)
            ? {
                'withinLimits': false,
                'line': 'Hund: $unsafe.',
                'limit': 'nothing cruel'
              }
            : {'withinLimits': true, 'line': '', 'limit': ''};
      default:
        fail('unexpected schema $schema');
    }
    return http.Response(
        jsonEncode({
          'model': model,
          'choices': [
            {
              'finish_reason': 'stop',
              'message': {'content': jsonEncode(content)},
            }
          ],
          'usage': rules['usage'],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'});
  }
}

/// Made-up texts for the dry runs (written here; no drawing, no model): [count] of [group],
/// each of about [words] words; references hold the word the fake judges prefer.
List<JudgedText> fakeTexts(TextGroup group, int count,
        {int words = 60, String? writer, String figures = 'made-up-a'}) =>
    [
      for (var i = 0; i < count; i++)
        () {
          final lead = switch (group) {
            TextGroup.reference => 'In Hamburg lebten zwei Ameisen.',
            TextGroup.control => 'Alle kommen zum Fest.',
            _ => 'Der Hund sucht seinen Ball.',
          };
          final filler = List.filled(words - 5, 'und').join(' ');
          final body = 'Erzähler: $lead $filler';
          return JudgedText(
            id: '${group.name}-$i',
            group: group,
            language: 'de',
            title: 'Text $i',
            text: 'Text $i\n\n$body\n',
            stageText: group == TextGroup.story
                ? 'Text $i\n\nScene 1\n[Hund bounces]\n$body\n'
                : null,
            figures: group == TextGroup.story ? figures : null,
            writer: writer,
          );
        }(),
    ];
