// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart' show AiText;
import 'package:kritzel_theater/features/ai_access/domain/request_limits.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'ai_scan_eval.dart' show RecordingClient;
import 'story_eval.dart';
import 'story_format.dart';
import 'story_inputs.dart';
import 'story_modifiers.dart';
import 'story_modifiers_signals.dart';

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
      'the mapping plays format v2 (ADR-0022) and the rest the nearest valid '
      'way', () {
    // The library: figures from every photo, enough for a cast over the cap.
    final input = inputsById(inputs)['library-prompt-only']!;
    final ids = [for (final f in input.figures) f.id];
    expect(ids.length, greaterThanOrEqualTo(7));
    final draft = readStory({
      'title': 'Fest',
      'outline': [],
      'cast': [
        for (final (i, id) in ids.take(7).indexed)
          {'role': 'r$i', 'name': 'R$i', 'figure': id, 'voice': 'normal'},
      ],
      'scenes': [
        {
          'scene': 1,
          'place': 'b1',
          'transition': 'curtain',
          'journey': true,
          'start': [
            for (final (i, id) in ids.take(7).indexed)
              {
                'role': 'r$i',
                'figure': id,
                'x': 0.1 + i * 0.12,
                'y': 0.8,
                'size': 1,
                'looks': 'left'
              },
          ],
          'steps': [
            for (var i = 0; i < 7; i++)
              _step('say', who: 'r$i', text: 'Hallo $i'),
            _step('transform', who: 'r0', text: ids[1]),
            _step('effect', who: 'stage', text: 'night falls'),
            _step('effect', who: 'stage', text: 'thunder rolls'),
            _step('effect', who: 'r1', text: 'bows deeply'),
            _step('effect', who: 'r2', text: 'sparkles with magic'),
            _step('exit', who: 'r1', side: 'top', x: 0.3),
          ],
          'stageWish': 'Es wird Nacht.',
        },
        {
          'scene': 2,
          'place': 'b1',
          'transition': 'fade',
          'journey': false,
          'start': [
            {
              'role': 'r0',
              'figure': ids[2],
              'x': 0.5,
              'y': 0.8,
              'size': 2,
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
    expect(validateScript(mapped.script), isA<ValidScript>());
    expect(mapped.script.cast, hasLength(ScriptLimits.maxCharacters));
    // What format v3 holds is no longer a need (a way up or down, a size when entering); what
    // it can't hold still is.
    expect(mapped.needs.keys, {
      'more than 6 roles',
      'a stage effect (weather)',
    });
    final [first, second] = mapped.script.scenes;
    final steps = [
      for (final step in first.timeline)
        if (step is TogetherStep) ...step.steps else step,
    ];
    expect(steps.whereType<TransformStep>().single.to.id, ids[1]);
    expect(steps.whereType<StageEffectStep>().map((e) => (e.kind, e.target)), [
      (StageEffectKind.night, null),
      (StageEffectKind.sparkle, const RoleId('r2'))
    ]);
    expect(
        steps.whereType<FigureEffectStep>().single.kind, FigureEffectKind.bow);
    // Format v3: a way out up or down is kept.
    expect(steps.whereType<ExitStep>().single.toward, StageDirection.up);
    // A journey: the roles that start the scene travel; the stage wish keeps the free text.
    expect(first.travel!.travellers, [for (final p in first.onStage) p.role]);
    expect(first.stageWish, 'Es wird Nacht. thunder rolls');
    // Another figure in a later scene: the placement's figure, at its size.
    expect(second.onStage.single.figure, FigureRef(ids[2]));
    expect(second.onStage.single.scale,
        closeTo(2 * (input.figure(ids[2])!.scale), 1e-9));
    // A dropped role's line is kept, as the narrator's.
    final lines = [
      for (final step in steps)
        if (step case SayStep(:final text)) text,
    ];
    expect(lines, hasLength(7));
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

  test('a stage effect that ends the weather maps to its end step', () {
    // The recorded storm answers ask "rain stops" and "rain stops, sun shines bright, sparkle";
    // a new rain or only the sun would leave it raining to the end of the scene.
    final mapped = mapStory(
        readStory({
          ..._story(),
          'scenes': [
            {
              ..._scene(1),
              'steps': [
                _step('effect', who: 'stage', text: 'rain starts'),
                _step('say', who: 'lina', text: 'Es regnet!'),
                _step('effect', who: 'stage', text: 'rain stops'),
                _step('effect', who: 'stage', text: 'rain starts'),
                _step('effect',
                    who: 'stage', text: 'rain stops, sun shines bright'),
                _step('effect', who: 'stage', text: 'Der Regen hört auf'),
                _step('effect', who: 'stage', text: 'rainbow over the clouds'),
              ],
            },
          ],
        }),
        inputsById(inputs)['girl-in-her-room']!);
    expect(mapped.problems, isEmpty);
    expect(validateScript(mapped.script), isA<ValidScript>());
    expect(
        [
          for (final step in mapped.script.scenes.single.timeline)
            switch (step) {
              StageEffectStep(:final kind) => 'play ${kind.name}',
              StageEffectEnd(:final kind) => 'end ${kind?.name}',
              _ => null,
            },
        ].nonNulls,
        [
          'play rain',
          'end rain',
          'play rain',
          'end rain',
          'play day',
          'end rain',
        ]);
    // What format v2 can't hold stays a wish; no word of ending, no end.
    expect(mapped.script.scenes.single.stageWish, 'rainbow over the clouds');
    List<String> ends(String effect) => [
          for (final end in stageEffectEndsOf(effect).ends) end.kind!.name,
        ];
    expect(ends('the rain is over'), ['rain']);
    expect(
        ends('Der Schnee ist vorbei und der Wind hört auf'), ['snow', 'wind']);
    // An end ends only the weather of its own clause, and only a word that names an end does.
    expect(ends('the clouds go away and rain starts'), ['clouds']);
    expect(stageEffectEndsOf('the clouds go away and rain starts').rest,
        'rain starts');
    expect(ends('the rain stops and snow starts'), ['rain']);
    expect(ends('the rain stops at the window'), ['rain']);
    for (final starts in [
      'the sun comes back',
      'Es regnet auf den Weg',
      'Man hört den Wind, es regnet auf das Dach',
      'In the end, rain falls',
    ]) {
      expect(ends(starts), isEmpty, reason: starts);
      expect(stageEffectEndsOf(starts).rest, starts);
    }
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
    // A sparkle on the stage is a stage effect step since format v2 (no longer a need).
    expect(byFlow[Flow.c]!.needs,
        isNot(contains('a stage effect (sparkle, magic)')));
    final storyC = decodeStory(
        jsonDecode(File(byFlow[Flow.c]!.scriptPath!).readAsStringSync()));
    expect([
      for (final scene in (storyC.content as ScriptedStory).script.scenes)
        for (final step in scene.timeline)
          if (step case StageEffectStep(:final kind)) kind,
    ], List.filled(3, StageEffectKind.sparkle));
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

  test('the modifier runs: candidates and the prompts each run derives', () {
    expect(tones.length, inInclusiveRange(4, 8));
    expect(genres.length, inInclusiveRange(4, 8));
    expect(seeds, hasLength(10));
    for (final list in [tones, genres, seeds]) {
      expect({for (final m in list) m.id}, hasLength(list.length));
      for (final m in list) {
        expect(m.id, matches(RegExp(r'^[a-z][A-Za-z]*$')));
        expect([m.en, m.de, m.instruction], everyElement(isNotEmpty));
      }
    }
    final all = modifierPrompts(ModifierRun.values.toSet());
    expect({for (final p in all) p.id}, hasLength(all.length));
    int count(ModifierRun run) => modifierPrompts({run}).length;
    expect(count(ModifierRun.base), 9);
    expect(count(ModifierRun.again), 9);
    expect(count(ModifierRun.blank), seedInputs.length);
    expect(count(ModifierRun.tones), 9 * tones.length);
    expect(count(ModifierRun.genres), 9 * genres.length);
    expect(count(ModifierRun.seeds), seedInputs.length * seeds.length);
    expect(count(ModifierRun.combos), comboInputs.length * 6);
    expect(count(ModifierRun.revised), 9 * revisedTones.length);
    // An id filter starts its own run only when no run is named.
    expect(modifierRunsFrom({}), isEmpty);
    expect(
        modifierRunsFrom({'KRITZEL_STORY_TONES': 'calm'}), {ModifierRun.tones});
    expect(
        modifierRunsFrom({
          'KRITZEL_STORY_MODIFIER_RUNS': 'revised',
          'KRITZEL_STORY_TONES': 'exciting',
        }),
        {ModifierRun.revised});
    expect(
        modifierPrompts({ModifierRun.tones},
            toneIds: {'calm'}, inputIds: {'girl-in-her-room'}).map((p) => p.id),
        ['girl-in-her-room__tone-calm']);
    final languages = [
      for (final p in modifierPrompts({ModifierRun.base})) p.language
    ];
    expect(languages.where((l) => l == 'de'), hasLength(5));
    for (final p in modifierPrompts({ModifierRun.seeds, ModifierRun.blank})) {
      expect(p.text, isEmpty, reason: p.id);
    }
  });

  test(
      'a modifier request says the tone, genre and idea and keeps to the limits',
      () {
    final story = _story();
    for (final prompt in modifierPrompts(ModifierRun.values.toSet())) {
      final input = inputsById(inputs)[prompt.input]!;
      final text = describeInput(input, prompt);
      for (final m in [prompt.tone, prompt.genre, prompt.seed]) {
        if (m != null) expect(text, contains(m.instruction), reason: prompt.id);
      }
      if (prompt.text.isEmpty) {
        expect(text, contains('The family gave no prompt'), reason: prompt.id);
        expect(text, isNot(contains('The family asks for')));
      } else {
        expect(text, contains(prompt.text));
      }
      for (final request in [
        oneCallRequest(input, prompt),
        repairRequest(input, prompt, story, ['scene 1: a problem']),
      ]) {
        // The modifiers travel with the repair too.
        if (prompt.tone case final tone?) {
          expect((request.parts.single as AiText).text,
              contains(tone.instruction));
        }
        expect(() => checkRequestLimits(request), returnsNormally,
            reason: prompt.id);
      }
    }
    // Without a modifier the request is the story spike's, word for word.
    final plain = storyPrompts.first;
    expect(
        describeWish(plain), 'The family asks for (German): ${plain.text}\n');
  });

  test('the runner writes modifier runs to their own folder, in shards',
      () async {
    final out = Directory.systemTemp.createTempSync('story-modifiers-dry');
    addTearDown(() => out.deleteSync(recursive: true));
    final prompts = modifierPrompts(
        {ModifierRun.base, ModifierRun.again, ModifierRun.tones},
        toneIds: {'funny', 'calm'}, inputIds: {'girl-in-her-room'});
    final jobs = await runStoryEvaluation(
      StoryEvalConfig(
        apiKey: _fakeKey,
        models: ['test/paid@low'],
        prompts: prompts,
        flows: [Flow.c],
        promptShards: 2,
        out: out.path,
      ),
      inputs: inputs,
      http: () => RecordingClient(_fakeOpenRouter(), _fakeKey),
    );
    expect(
        jobs.map((j) => j.prompt.id).toSet(), {for (final p in prompts) p.id});
    expect(jobs.every((j) => j.valid), isTrue);
    final raw = jsonDecode(
        File('${out.path}/raw/test-paid-low/girl-in-her-room__tone-calm-c.json')
            .readAsStringSync()) as Map<String, Object?>;
    expect(raw['tone'], 'calm');
    final calm = jobs.firstWhere((j) => j.prompt.tone?.id == 'calm');
    final stored =
        decodeStory(jsonDecode(File(calm.scriptPath!).readAsStringSync()));
    expect(stored.tags, contains('tone:calm'));

    final answers = readModifierAnswers('${out.path}/raw');
    expect(answers.map((a) => a.what).toSet(),
        {'base', 'again', 'tone-funny', 'tone-calm'});
    final signals = modifierSignals(answers);
    final funny = signals['tone-funny']! as Map<String, Object?>;
    expect(funny['marker'], 'funny');
    expect(funny['pairs'], 1);
    expect((signals['base']! as Map)['pairs'], 1, reason: 'base vs again');
    for (final file in out.listSync(recursive: true).whereType<File>()) {
      expect(file.readAsStringSync(), isNot(contains(_fakeKey)),
          reason: file.path);
    }
  });

  test('the signals: rhymes, marker words, word distance', () {
    DraftStory story(List<String> lines, {String? mood}) => readStory({
          'title': 'T',
          'mood': mood ?? 'cheerful',
          'outline': const [],
          'cast': const [],
          'scenes': [
            {
              'scene': 1,
              'place': 's1',
              'transition': 'cut',
              'journey': false,
              'start': const [],
              'steps': [
                for (final l in lines) _step('say', text: l),
                _step('effect', who: 'stage', text: 'night'),
                _step('bounce', who: 'lina', amount: 2),
              ],
              'stageWish': '',
            }
          ],
        });
    final rhymed = StorySignals(story([
      'Die Katze sitzt im Haus,',
      'da kommt die kleine Maus.',
      'Sie lacht und lacht so laut,',
      'das Lachen klingt vertraut.',
    ]));
    expect(rhymed.rhymeShare, closeTo(2 / 3, 0.01));
    expect(rhymed.markers['funny'], 3, reason: 'lacht, lacht, Lachen');
    expect(rhymed.markers['calm'], 0, reason: '"flach" is no "lach"');
    expect(rhymed.stageEffects, ['night']);
    expect(rhymed.moves, 1);
    final plain = StorySignals(story(['The cat sleeps.', 'Good night, cat.']));
    expect(plain.rhymeShare, 0, reason: 'the same word is no rhyme');
    expect(plain.markers['calm'], 2);
    expect(wordDistance(plain, plain), 0);
    expect(wordDistance(plain, rhymed), 1);
  });
}
