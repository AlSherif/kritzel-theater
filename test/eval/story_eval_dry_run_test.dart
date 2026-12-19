// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart' show AiText;
import 'package:kritzel_theater/features/ai_access/domain/request_limits.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/library/domain/story.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'ai_scan_eval.dart' show RecordingClient;
import 'story_eval.dart';
import 'story_format.dart';
import 'story_inputs.dart';

/// The story spike's dry run (plan story-generation-spike, T1/T2): builds every input and request
/// of the evaluation, checks them against the gateway's limits, and runs the runner end to end on
/// a fake OpenRouter (all flows, a repair and a change round). Runs in every `flutter test`;
/// nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object body) => http.Response(jsonEncode(body), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, Object?> _step(String action,
        {String who = 'narrator',
        String text = '',
        double x = 0,
        double y = 0,
        String side = 'none',
        double amount = 0,
        bool withPrevious = false}) =>
    {
      'action': action,
      'who': who,
      'text': text,
      'x': x,
      'y': y,
      'side': side,
      'seconds': 0,
      'amount': amount,
      'withPrevious': withPrevious,
    };

const _girl = 'girl-in-her-room/0';
const _box = 'girl-in-her-room/8';

Map<String, Object?> _scene(int n, {bool broken = false}) => {
      'scene': n,
      'place': 's1',
      'transition': n == 1 ? 'curtain' : 'fade',
      'journey': false,
      'start': [
        {
          'role': 'lina',
          'figure': _girl,
          'x': 0.5,
          'y': 0.85,
          'size': 1,
          'looks': 'right'
        },
      ],
      'steps': [
        _step('say', text: n == 1 ? 'Lina hat eine Kiste.' : 'Was ist drin?'),
        _step('say', who: 'lina', text: 'Oh, eine Kiste!'),
        if (broken) _step('move', who: 'kiste', x: 0.6, y: 0.8),
        _step('enter', who: 'kiste', x: 0.7, y: 0.85, side: 'right'),
        _step('bounce', who: 'lina', amount: 2),
        _step('wiggle', who: 'kiste', withPrevious: true),
        _step('effect', who: 'stage', text: 'sparkle'),
      ],
      'stageWish': n == 2 ? 'Die Kiste soll leuchten.' : '',
    };

Map<String, Object?> _cast() => {
      'cast': [
        {'role': 'lina', 'name': 'Lina', 'figure': _girl, 'voice': 'high'},
        {'role': 'kiste', 'name': 'Kiste', 'figure': _box, 'voice': 'deep'},
      ],
    };

Map<String, Object?> _story({bool broken = false, String? changed}) => {
      'title': 'Die Kiste',
      'outline': [
        {'scene': 1, 'place': 's1', 'summary': 'Lina findet eine Kiste.'},
        {'scene': 2, 'place': 's1', 'summary': 'Die Kiste springt.'},
        {'scene': 3, 'place': 's1', 'summary': 'Ein Lied.'},
      ],
      ..._cast(),
      'scenes': [
        _scene(1, broken: broken),
        _scene(2),
        if (changed == null)
          _scene(3)
        else
          {..._scene(3), 'stageWish': changed},
      ],
    };

/// A fake OpenRouter: the model list and, per schema, the answers in order.
MockClient _fakeOpenRouter() {
  var stories = 0, scenes = 0;
  return MockClient((request) async {
    if (request.url.path.endsWith('/models')) {
      return _json({
        'data': [
          {
            'id': 'test/paid',
            'name': 'test/paid',
            'architecture': {
              'input_modalities': ['text']
            },
            'supported_parameters': ['response_format', 'structured_outputs'],
            'pricing': {'prompt': '0.000001', 'completion': '0.000001'},
          },
        ]
      });
    }
    expect(request.headers['Authorization'], 'Bearer $_fakeKey');
    final body = jsonDecode(request.body) as Map<String, Object?>;
    expect((body['provider']! as Map)['data_collection'], 'deny');
    final schema =
        ((body['response_format']! as Map)['json_schema']! as Map)['name'];
    final content = switch (schema) {
      // Flow c (invalid: a role moves before it entered), its repair, the change round.
      'story' => switch (stories++) {
          0 => _story(broken: true),
          1 => _story(),
          _ => _story(changed: 'Alle tanzen.'),
        },
      'story_plan' => {
          'title': 'Die Kiste',
          'outline': _story()['outline'],
          ..._cast(),
        },
      'story_scenes' => {
          'scenes': [_scene(1), _scene(2)]
        },
      'story_scene' => {
          'title': 'Die Kiste',
          ..._cast(),
          'scene': _scene(++scenes),
          'isLast': scenes == 2,
        },
      _ => throw StateError('unexpected schema $schema'),
    };
    return _json({
      'model': body['model'],
      'provider': 'Fake',
      'choices': [
        {
          'finish_reason': 'stop',
          'message': {'content': jsonEncode(content)},
        }
      ],
      'usage': {'prompt_tokens': 1000, 'completion_tokens': 500, 'cost': 0.001},
    });
  });
}

void main() {
  late List<StoryInput> inputs;

  setUpAll(() {
    inputs = buildInputs(loadInputPhotos());
  });

  test('the nine inputs: one stage set per photo, a path, the library, photos',
      () {
    expect(inputs, hasLength(9));
    expect(inputs.where((i) => i.kind == InputKind.stageSet), hasLength(6));
    final path = inputsById(inputs)['path-three-screens']!;
    expect(path.places.map((p) => p.way), [null, 'right', 'right']);
    final room = inputsById(inputs)['girl-in-her-room']!;
    expect(room.figure(_girl)!.name, 'das Mädchen');
    expect(room.figure(_box)!.takenOut, isTrue);
    // A painted figure can be cast (a role change, question 8).
    expect(room.figure('girl-in-her-room/6')!.takenOut, isFalse);
    for (final input in inputs) {
      for (final f in input.figures) {
        expect(f.x, inInclusiveRange(0, 1));
        expect(f.y, inInclusiveRange(0, 1));
      }
    }
    for (final prompt in storyPrompts) {
      expect(inputsById(inputs), contains(prompt.input), reason: prompt.id);
    }
    expect(
        {for (final p in storyPrompts) p.id}, hasLength(storyPrompts.length));
  });

  test('every request of every prompt keeps to the gateway limits', () {
    final story = _story();
    var longest = 0;
    final over = <String>[];
    for (final prompt in storyPrompts) {
      final input = inputsById(inputs)[prompt.input]!;
      final text = describeInput(input, prompt);
      for (final f in input.figures) {
        expect(text, contains(f.id), reason: '${prompt.id}: ${f.id}');
      }
      expect(text, contains(prompt.text));
      // A narrowed request (repair, change, follow-ups) still names every place and figure id.
      final narrowed =
          repairRequest(input, prompt, story, ['scene 1: a problem']);
      final narrowedText = (narrowed.parts.single as AiText).text;
      for (final f in input.figures) {
        expect(narrowedText, contains(f.id), reason: '${prompt.id}: ${f.id}');
      }
      for (final place in input.places) {
        expect(narrowedText, contains(place.id),
            reason: '${prompt.id}: ${place.id}');
      }
      for (final (kind, request) in [
        ('story', oneCallRequest(input, prompt)),
        ('plan', planRequest(input, prompt)),
        ('scenes', scenesRequest(input, prompt, story)),
        ('first scene', nextSceneRequest(input, prompt, null)),
        ('next scene', nextSceneRequest(input, prompt, story)),
        ('change', changeRequest(input, prompt, story, {1: 'x', 3: 'y'})),
        ('repair', repairRequest(input, prompt, story, ['scene 1: a problem'])),
      ]) {
        final size = request.instructions.length +
            request.parts.fold<int>(0, (n, p) => n + (p as AiText).text.length);
        if (size > longest) longest = size;
        try {
          checkRequestLimits(request); // portable schema, text size
        } on ArgumentError {
          over.add('${prompt.id}: $kind');
        }
      }
    }
    // Flow a sends the whole input with every scene (it may add roles): the library's text
    // (about 15,000 characters) and a story pass the gateway's 20,000 (a finding of the spike).
    expect(over, ['library-frog: next scene', 'library-winter: next scene']);
    // ignore: avoid_print
    print(
        'Longest request text: $longest characters (limit $maxTextCharacters)');
  });

  test(
      'the mapping plays what today\'s format can\'t hold the nearest valid way',
      () {
    final input = inputsById(inputs)['animals-in-enclosures']!;
    final ids = [for (final f in input.figures) f.id];
    final draft = readStory({
      'title': 'Fest',
      'outline': [],
      'cast': [
        for (final (i, id) in ids.take(5).indexed)
          {'role': 'r$i', 'name': 'R$i', 'figure': id, 'voice': 'normal'},
      ],
      'scenes': [
        {
          'scene': 1,
          'place': 's1',
          'transition': 'curtain',
          'journey': true,
          'start': [
            for (final (i, id) in ids.take(5).indexed)
              {
                'role': 'r$i',
                'figure': id,
                'x': 0.1 + i * 0.2,
                'y': 0.8,
                'size': 1,
                'looks': 'left'
              },
          ],
          'steps': [
            for (var i = 0; i < 5; i++)
              _step('say', who: 'r$i', text: 'Hallo $i'),
            _step('transform', who: 'r0', text: ids[1]),
            _step('effect', who: 'stage', text: 'night falls'),
            _step('exit', who: 'r1', side: 'top', x: 0.3),
          ],
          'stageWish': 'Es wird Nacht.',
        },
        {
          'scene': 2,
          'place': 's1',
          'transition': 'pan',
          'journey': false,
          'start': [
            {
              'role': 'r0',
              'figure': ids[2],
              'x': 0.5,
              'y': 0.8,
              'size': 1,
              'looks': 'right'
            },
          ],
          'steps': [_step('say', who: 'r0', text: 'Ich bin anders.')],
          'stageWish': '',
        },
      ],
    });
    final mapped = mapStory(draft, input);
    expect(mapped.problems, isEmpty);
    expect(mapped.script.cast, hasLength(ScriptLimits.maxCharacters));
    expect(
        mapped.needs.keys,
        containsAll([
          'more than 4 roles',
          'a role played by another figure in a later scene',
          'a figure change within a scene (transformation)',
          'a stage effect (light: day, night)',
          'a way in or out up or down',
          'a journey (scrolling background)',
          'a stage wish',
        ]));
    // A dropped role's line is kept, as the narrator's.
    final lines = [
      for (final step in mapped.script.scenes.first.timeline)
        if (step case SayStep(:final text)) text,
    ];
    expect(lines, hasLength(5));
    expect(lines.where((l) => l.contains(':')), hasLength(1));
    final unknown = mapStory(
        readStory({
          ..._story(),
          'scenes': [
            {..._scene(1), 'place': 'x9'}
          ]
        }),
        inputsById(inputs)['girl-in-her-room']!);
    expect(unknown.problems, contains('scene 1: unknown place "x9"'));
  });

  test('the runner on a fake OpenRouter: all flows, a repair, a change round',
      () async {
    final out = Directory.systemTemp.createTempSync('story-eval-dry');
    addTearDown(() => out.deleteSync(recursive: true));
    final prompt = storyPrompts.firstWhere((p) => p.id == 'room-box');
    final jobs = await runStoryEvaluation(
      StoryEvalConfig(
        apiKey: _fakeKey,
        models: ['test/paid@low'],
        prompts: [prompt],
        flows: [Flow.a, Flow.b, Flow.c, Flow.change],
        out: out.path,
      ),
      inputs: inputs,
      http: () => RecordingClient(_fakeOpenRouter(), _fakeKey),
    );
    final byFlow = {for (final j in jobs) j.flow: j};
    expect(byFlow[Flow.a]!.scenes, 2);
    expect(byFlow[Flow.a]!.calls, hasLength(2));
    expect(byFlow[Flow.b]!.calls.map((c) => c.kind), ['plan', 'scenes']);
    expect(byFlow[Flow.c]!.validFirst, isFalse);
    expect(byFlow[Flow.c]!.validRepaired, isTrue);
    expect(byFlow[Flow.c]!.problemsFirst.single, contains('not on stage'));
    final change = byFlow[Flow.change]!;
    expect(change.requested, 2);
    expect(change.unchangedKept, 1, reason: 'scene 2 was not asked to change');
    for (final job in jobs) {
      expect(job.valid, isTrue, reason: job.key);
      expect(job.costUsd, greaterThan(0));
      final story =
          decodeStory(jsonDecode(File(job.scriptPath!).readAsStringSync()));
      final script = (story.content as ScriptedStory).script;
      expect(validateScript(script), isA<ValidScript>());
      expect(script.scenes.first.backdrop, isA<ImageBackdrop>());
    }
    expect(byFlow[Flow.c]!.needs['a stage effect (sparkle, magic)'], 3);
    expect(byFlow[Flow.c]!.lengths['dialogue line'], everyElement(15));
    final results =
        jsonDecode(File('${out.path}/results.json').readAsStringSync())
            as Map<String, Object?>;
    expect(results, hasLength(4));
    for (final file in out.listSync(recursive: true).whereType<File>()) {
      expect(file.readAsStringSync(), isNot(contains(_fakeKey)),
          reason: file.path);
    }
  });
}
