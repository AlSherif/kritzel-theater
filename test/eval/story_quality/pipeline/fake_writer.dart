// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../fake_judges.dart';
import 'play_text.dart';

// A fake OpenRouter for round 1's dry run (plan round-1-variants, T1): the creative steps'
// plain-text answers, the app's writer's JSON answers (one call, with or without a plan field,
// or the stager of a play) and, through [FakeJudges], the judges'. No model wrote them. It
// checks what every request must carry: the key in the header only, `data_collection: deny`,
// and the audience's preamble first.

final class FakeOpenRouter {
  FakeOpenRouter({this.judges}) {
    client = MockClient(_answer);
  }

  /// The fake judges the judges' requests go to.
  final FakeJudges? judges;
  late final http.Client client;

  /// The plain-text requests (their step) and the writer's requests (`story`, `stage`,
  /// `planField`), in order.
  final sent = <({String kind, String model, String system, String user})>[];

  /// A line the fake stager changes when a play holds it, and a word a play gets that the
  /// app's word check blocks for young children (in the story with [flaggedIn] in its
  /// request).
  String changedLine = 'Das ist das Ende.';
  String? flaggedIn;
  String flaggedWord = 'Scheiße';

  /// What a fake playwright writes: the judges of [FakeJudges] like a story with ants.
  static const liked = 'Ameisen';

  static const usage = {
    'prompt_tokens': 2000,
    'completion_tokens': 900,
    'cost': 0.001,
  };

  static const plan = 'PREMISES: one, two, three.\nOBVIOUS: one.\n'
      'CHOICE: three.\nWANT: a ball.\nOBSTACLE: a wall.\nTURN: the wall is a '
      'door.\nCOST: the ball.\nLAST IMAGE: an open door.\nRUNNING ELEMENT: the '
      'ball.\nVOICES: short.\nBEATS: 1. THEREFORE 2. BUT 3.\nTITLE: Die Tür';

  String _play(String user, {bool edited = false}) {
    final name = RegExp(r'^- ([^:\n]+): [^;\n]*; can speak;', multiLine: true)
            .firstMatch(user)?[1] ??
        'Narrator';
    final own = [
      for (final m in RegExp(r'^- ([^:\n]+): (.+)$', multiLine: true)
          .allMatches(user.contains('The family wrote these lines')
              ? user.substring(user.indexOf('The family wrote these lines'))
              : ''))
        '${m[1]}: ${m[2]}',
    ];
    return [
      'TITLE: Die Tür in der Wand',
      'Narrator: In Hamburg lebten zwei $liked und ein Ball.',
      '[$name comes in from the left]',
      '$name: Ich will den Ball, und zwar sofort!',
      ...own.take(3),
      '---',
      '[the light turns cold]',
      'Narrator: Die Wand sagt nichts. Wände sind so.',
      if (flaggedIn != null && user.contains(flaggedIn!))
        '$name: $flaggedWord, die Wand ist eine Tür!',
      '$name: ${edited ? 'Dann eben durch die Tür.' : 'Dann gehe ich eben durch die Tür.'}',
      'Narrator: $changedLine',
    ].join('\n');
  }

  Map<String, Object?> _story(String user,
      {required bool withPlan, bool long = false}) {
    final figure =
        RegExp(r'^- (f\d+): [^\n]*; speaks;', multiLine: true).firstMatch(user);
    final id = figure?[1] ?? 'f1';
    Play? play;
    if (user.contains('Stage this play.')) {
      // The play ends with its last line; the family's wish goes on after it.
      final from = user.indexOf('TITLE:');
      final last = 'Narrator: $changedLine';
      play = readPlay(
          user.substring(from, user.indexOf(last, from) + last.length));
    }
    final lines = [
      for (var n = 0; n < (long ? 8 : 1); n++) ..._lines(play, user),
    ];
    return _answerOf(play, lines, id, withPlan: withPlan);
  }

  List<PlayLine> _lines(Play? play, String user) =>
      play?.lines ??
      [
        (
          speaker: 'Narrator',
          text: 'Alle kommen zum Fest und bringen Kuchen mit.'
        ),
        (speaker: 'x', text: 'Hurra, wir feiern heute alle zusammen!'),
        (speaker: 'x', text: 'Der Kuchen ist groß und rund und süß.'),
        // The family's own lines, word for word.
        for (final m in RegExp(r'^- ([^:\n]+): (.+)$', multiLine: true)
            .allMatches(user.contains('The family wrote these lines')
                ? user.substring(user.indexOf('The family wrote these lines'),
                    user.indexOf('Write every text'))
                : ''))
          (speaker: m[1]!, text: m[2]!),
        (speaker: 'Narrator', text: 'Und alle sind froh und tanzen im Kreis.'),
      ];

  Map<String, Object?> _answerOf(Play? play, List<PlayLine> lines, String id,
      {required bool withPlan}) {
    Map<String, Object?> step(String action, String who, String text,
            {double x = 0, double y = 0}) =>
        {
          'action': action,
          'who': who,
          'text': text,
          'to': '',
          'x': x,
          'y': y,
          'side': 'none',
          'seconds': 0,
          'amount': 0,
          'strength': 'normal',
          'parts': <Object>[],
        };
    return {
      if (withPlan) 'plan': 'WANT: a ball. BEATS: 1. BUT 2. THEREFORE 3.',
      'title': play?.title ?? 'Das Fest',
      'mood': 'cheerful',
      'look': 'crayon',
      'moodLook': 'cheerful',
      'season': 'none',
      'opening': 'paperDissolve normal day soft',
      'closing': 'fade slow night soft',
      'outline': [
        {'id': '', 'scene': 1, 'place': 'p1', 'summary': 'Alles geschieht.'},
      ],
      'cast': [
        {'role': 'eins', 'name': 'Eins', 'figure': id, 'voice': 'normal'},
      ],
      'scenes': [
        {
          'id': '',
          'scene': 1,
          'place': 'p1',
          'journey': false,
          'look': play == null ? 'neutral day' : 'rainy evening',
          'transition': 'paperDissolve normal day soft',
          'stageWish': '',
          'particles': <Object>[],
          'washes': <Object>[],
          'start': [
            {
              'role': 'eins',
              'figure': id,
              'looks': 'right',
              'size': 1,
              'x': 0.4,
              'y': 0.8
            },
          ],
          'steps': [
            for (final line in lines) ...[
              step(
                  'say',
                  line.speaker == 'Narrator' || line.speaker == 'narrator'
                      ? 'narrator'
                      : 'eins',
                  // The fake stager changes one known line.
                  play != null && line.text == changedLine
                      ? 'Das war das Ende.'
                      : line.text),
              if (play != null) step('bounce', 'eins', '')..['amount'] = 1,
            ],
          ],
        },
      ],
    };
  }

  Future<http.Response> _answer(http.Request request) async {
    if (!request.url.path.endsWith('/chat/completions')) {
      return http.Response(jsonEncode({'data': <Object>[]}), 200,
          headers: {'content-type': 'application/json'});
    }
    final body = jsonDecode(request.body) as Map<String, Object?>;
    final format = body['response_format'];
    final schema = format is Map ? (format['json_schema'] as Map?) : null;
    if (schema != null && schema['name'] != 'story') {
      return judges!.client
          .post(request.url, headers: request.headers, body: request.body);
    }
    expect(request.headers['Authorization'], 'Bearer $fakeKey');
    expect(request.body, isNot(contains(fakeKey)));
    expect((body['provider']! as Map)['data_collection'], 'deny');
    final messages = body['messages']! as List;
    final system = '${(messages.first as Map)['content']}';
    final user = FakeJudges.textOf({
      'messages': [messages.last]
    });
    expect(
        system, startsWith('You are part of a drawing and puppet theater app'),
        reason: 'the audience\'s preamble comes first');
    final model = body['model']! as String;
    final String content;
    final String kind;
    if (schema != null) {
      final properties =
          ((schema['schema']! as Map)['properties']! as Map).keys.toList();
      final withPlan = properties.contains('plan');
      if (withPlan) expect(properties.first, 'plan');
      kind = withPlan
          ? 'planField'
          : user.contains('Stage this play.')
              ? 'stage'
              : 'story';
      content = jsonEncode(_story(user,
          withPlan: withPlan, long: system.contains('two to three minutes')));
    } else if (system.contains('First plan the story, then write it.')) {
      kind = 'planAndPlay';
      content = '$plan\n\n$playMarker\n${_play(user)}';
    } else if (system.contains('Read the play below')) {
      kind = 'edit';
      final draft =
          user.substring(user.indexOf('TITLE:')).replaceAll('"""', '');
      content = 'FINDINGS\n- none\n\n$playMarker\n'
          '${draft.replaceAll('Dann gehe ich eben durch die Tür.', 'Dann eben durch die Tür.')}';
    } else if (system.contains('Write the story as a play')) {
      kind = 'play';
      expect(user, contains('The plan:'));
      content = _play(user);
    } else {
      kind = 'plan';
      expect(system, contains('Plan the story.'));
      content = plan;
    }
    sent.add((kind: kind, model: model, system: system, user: user));
    return http.Response(
        jsonEncode({
          'model': model,
          'choices': [
            {
              'finish_reason': 'stop',
              'message': {'content': content},
            }
          ],
          'usage': usage,
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'});
  }
}
