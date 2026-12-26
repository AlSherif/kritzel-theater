// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart' show AiText;
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'ai_scan_eval.dart' show RecordingClient;
import 'package:kritzel_theater/features/stories/writing/presentation/writing_providers.dart'
    show fixedTagLabelsIn;

import 'story_eval.dart';
import 'story_inputs.dart' hide ModifierKind, StoryModifier;
import 'story_modifiers.dart';
import '../features/stories/playwright/craft_deck_fixture.dart';
import 'story_modifiers_signals.dart';
import 'story_spike_records.dart' show DraftStory, readStory;

/// The writer's dry run (plan script-author, review B8; the story spike's before it): builds
/// every input and the app's request of every prompt, checks them against the gateway's limits
/// and the privacy of the input text, and runs the runner end to end on a fake OpenRouter (a
/// story, its repair and a change round through `OpenRouterScriptAuthor`). Runs in every
/// `flutter test`; nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object body) => http.Response(jsonEncode(body), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

/// A step of the spike's answer shape (the signals read the spike's records).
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

/// A step of the writer's format.
Map<String, Object?> _writerStep(String action,
        {String who = 'narrator',
        String text = '',
        double x = 0,
        double y = 0,
        String side = 'none',
        double amount = 0}) =>
    {
      'action': action,
      'who': who,
      'text': text,
      'x': x,
      'y': y,
      'side': side,
      'seconds': 0,
      'amount': amount,
      'parts': const [],
    };

const _girl = 'boy-in-the-kitchen/0';
const _box = 'boy-in-the-kitchen/2';

/// A story of the writer's format over the kitchen: the child (alias [girl]) and the cake ([box])
/// on the place [place]; [broken]: the box moves before it entered.
Map<String, Object?> _story(
    {required String girl,
    required String box,
    required String place,
    bool broken = false,
    String? changedLast}) {
  Map<String, Object?> scene(int n, {String id = ''}) => {
        'scene': n,
        'id': id,
        'place': place,
        'transition': n == 1 ? 'fade' : 'cut',
        // Scene 2 is staged in the writer's format 2 (plan writer-looks): a sunset look and
        // the optional window lit by a glow step.
        if (n == 2) 'look': 'clear sunset',
        'journey': false,
        'start': [
          {
            'role': 'lina',
            'figure': girl,
            'x': 0.5,
            'y': 0.85,
            'size': 1,
            'looks': 'right'
          },
        ],
        'steps': [
          // Format 3 (plan effects-round-2): changes of light by their ids.
          _writerStep('effect',
              who: 'stage',
              text: n == 3
                  ? 'transition:day-to-night'
                  : 'transition:night-to-day'),
          _writerStep('say',
              text: n == 3 && changedLast != null
                  ? changedLast
                  : 'Lina hat eine Kiste.'),
          _writerStep('say', who: 'lina', text: 'Oh, eine Kiste!'),
          if (broken && n == 1)
            _writerStep('move', who: 'kiste', x: 0.6, y: 0.8),
          _writerStep('enter', who: 'kiste', x: 0.7, y: 0.85, side: 'right'),
          _writerStep('bounce', who: 'lina', amount: 2),
          _writerStep('effect', who: 'stage', text: 'magic:sparkle'),
          if (n == 2) _writerStep('glow', who: 'window 1', text: 'warm'),
        ],
        'stageWish': n == 2 ? 'Die Kiste soll leuchten.' : '',
      };
  return {
    'title': 'Die Kiste',
    'mood': 'cheerful',
    'look': 'crayon',
    'outline': [
      for (var n = 1; n <= 3; n++)
        {
          'scene': n,
          'id': changedLast == null ? '' : 'scene_$n',
          'place': place,
          'summary': 'Szene $n.'
        },
    ],
    'cast': [
      {'role': 'lina', 'name': 'Lina', 'figure': girl, 'voice': 'high'},
      {'role': 'kiste', 'name': 'Kiste', 'figure': box, 'voice': 'deep'},
    ],
    'scenes': changedLast == null
        ? [scene(1), scene(2), scene(3)]
        : [scene(3, id: 'scene_3')],
  };
}

/// A fake OpenRouter: the model list and, for the writer, the answers in order: a story that
/// breaks a rule, its repair, the change round's answer (only the last scene).
MockClient _fakeOpenRouter(
    {required String girl,
    required String box,
    required String place,
    void Function(String messages)? sent}) {
  var stories = 0;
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
    expect(schema, 'story');
    final text = jsonEncode(body['messages']);
    sent?.call(text);
    final content = text.contains('Change requests')
        ? _story(
            girl: girl, box: box, place: place, changedLast: 'Alle tanzen.')
        : _story(girl: girl, box: box, place: place, broken: stories++ == 0);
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
  if (storyInputsSkip case final reason?) {
    test('the story evals\' dry runs', () {}, skip: reason);
    return;
  }
  late List<StoryInput> inputs;

  setUpAll(() {
    inputs = buildInputs(loadInputPhotos());
  });

  StoryRequest ready(WriterPrompt prompt) =>
      switch (requestOf(inputsById(inputs)[prompt.input]!, prompt)) {
        StoryRequestReady(:final request) => request,
        StoryRequestTooMuch(:final characters) =>
          throw StateError('${prompt.id}: $characters characters'),
      };

  test(
      'the eleven inputs: one stage set per photo, a path, the library, photos',
      () {
    expect(inputs, hasLength(11));
    expect(inputs.where((i) => i.kind == InputKind.stageSet), hasLength(8));
    final path = inputsById(inputs)['way-three-screens']!;
    expect(path.places.map((p) => p.way), [null, 'right', 'right']);
    final room = inputsById(inputs)['boy-in-the-kitchen']!;
    expect(room.figure(_girl)!.name, 'das fröhliche Kind');
    expect(room.figure(_box)!.takenOut, isTrue);
    // A painted figure can be cast (a role change, question 8).
    expect(room.figure('boy-in-the-kitchen/6')!.takenOut, isFalse);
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

  test('every prompt\'s request keeps to the gateway limits and sends no ids',
      () {
    final prompts = [
      for (final p in storyPrompts) WriterPrompt.of(p),
      for (final p in modifierPrompts(ModifierRun.values.toSet()))
        WriterPrompt.of(p),
      ...modifierCheckPrompts(WriterPrompt.of(storyPrompts.first), [
        for (final m in shippedCraftDeck.tones) 'tone:${m.id}',
        for (final m in shippedCraftDeck.genres) 'genre:${m.id}',
        for (final m in shippedCraftDeck.ideas) 'seed:${m.id}',
      ]),
    ];
    var longest = 0;
    final tooMuch = <String>[];
    for (final prompt in prompts) {
      final input = inputsById(inputs)[prompt.input]!;
      final StoryRequest request;
      switch (requestOf(input, prompt)) {
        case StoryRequestReady(request: final r):
          request = r;
        case StoryRequestTooMuch():
          tooMuch.add(prompt.id);
          continue;
      }
      final text = request.inputText;
      if (prompt.text.isNotEmpty) expect(text, contains(prompt.text));
      // Opaque ids only: no library or photo id leaves the device.
      expect(text, isNot(contains('plate:')), reason: prompt.id);
      for (final f in input.figures) {
        expect(text, isNot(contains(f.id)), reason: '${prompt.id}: ${f.id}');
        expect(request.aliasOf(FigureRef(f.id)), isNotNull,
            reason: '${prompt.id}: ${f.id}');
      }
      // The app's list (Decision 16) is sent; a spike candidate it dropped is left out.
      for (final (kind, id, got) in [
        (CardKinds.tone, prompt.tone, request.tone),
        (CardKinds.genre, prompt.genre, request.genre),
        (CardKinds.idea, prompt.seed, request.seed),
      ]) {
        expect(got, shippedCraftDeck.card(kind, id),
            reason: '${prompt.id}: $id');
        if (got != null) {
          expect(text, contains(got.text), reason: prompt.id);
        }
      }
      final write = writeRequestOf(request);
      final size = write.instructions.length +
          write.parts.fold<int>(0, (n, p) => n + (p as AiText).text.length);
      if (size > longest) longest = size;
      expect(() => checkRequestLimits(write), returnsNormally,
          reason: prompt.id);
    }
    // The whole library is more than one request may hold: the family picks fewer (Decision 3).
    expect(tooMuch.every((id) => id.startsWith('library-')), isTrue,
        reason: '$tooMuch');
    // ignore: avoid_print
    print(
        'Longest request text: $longest characters (limit $maxTextCharacters); '
        'too much material: ${tooMuch.length} of ${prompts.length}');
  });

  test('the runner on a fake OpenRouter: a repair and a change round',
      () async {
    final out = Directory.systemTemp.createTempSync('writer-eval-dry');
    addTearDown(() => out.deleteSync(recursive: true));
    final prompt =
        WriterPrompt.of(storyPrompts.firstWhere((p) => p.id == 'kitchen-cake'));
    final request = ready(prompt);
    final girl = request.aliasOf(const FigureRef(_girl))!;
    final box = request.aliasOf(const FigureRef(_box))!;
    final place = request.places.single.alias;
    final jobs = await runStoryEvaluation(
      StoryEvalConfig(
        apiKey: _fakeKey,
        models: ['test/paid@low'],
        prompts: [prompt],
        flows: [Flow.write, Flow.change],
        out: out.path,
      ),
      inputs: inputs,
      http: () => RecordingClient(
          _fakeOpenRouter(girl: girl, box: box, place: place), _fakeKey),
    );
    final byFlow = {for (final j in jobs) j.flow: j};
    final written = byFlow[Flow.write]!;
    expect(written.calls.map((c) => c.kind), ['story', 'repair']);
    expect(written.valid, isTrue);
    expect(written.story!.script.style, StoryStyle.crayon);
    final change = byFlow[Flow.change]!;
    expect(change.calls.map((c) => c.kind), ['change']);
    expect(change.requested, 2, reason: 'the first and the last scene');
    expect(change.unchangedKept, 1, reason: 'scene 2 was not asked to change');
    expect(
        change.story!.script.scenes.last.timeline
            .whereType<SayStep>()
            .first
            .text,
        'Alle tanzen.');
    for (final job in jobs) {
      expect(job.costUsd, greaterThan(0));
      final story =
          decodeStory(jsonDecode(File(job.scriptPath!).readAsStringSync()));
      final script = (story.content as ScriptedStory).script;
      expect(validateScript(script), isA<ValidScript>());
      expect(script.scenes.first.backdrop, isA<ScreenBackdrop>());
      expect(endsMissing(script), isEmpty);
    }
    final staging = written.toJson()['staging']! as Map<String, Object?>;
    expect(staging['scenesWithLook'], 1);
    expect(staging['times'], ['day', 'sunset']);
    expect(staging['glowOnOptionalLights'], 1);
    expect(staging['unknownLookIdsAfter'], 0);
    expect(written.toJson()['unknownLookIdsBefore'], 0);
    final results =
        jsonDecode(File('${out.path}/results.json').readAsStringSync())
            as Map<String, Object?>;
    expect(results, hasLength(2));
    for (final file in out.listSync(recursive: true).whereType<File>()) {
      expect(file.readAsStringSync(), isNot(contains(_fakeKey)),
          reason: file.path);
    }
  });

  test(
      'the library types (plan story-types-b-c): every request within the '
      'limits, candidates offered as optional, text only', () {
    final byId = inputsById(inputs);
    final prompts = libraryPrompts();
    expect(prompts, hasLength(8));
    for (final prompt in prompts) {
      final input = byId[prompt.input]!;
      final build =
          libraryRequestOf(input, prompt, inputs, tagLabels: fixedTagLabelsIn);
      expect(build, isA<StoryRequestReady>(), reason: prompt.id);
      final request = (build as StoryRequestReady).request;
      expect(request.hasOptional, isTrue, reason: prompt.id);
      // Loose candidates at most 24; a stage set brings the figures on its screens whole.
      final onSets = {
        for (final p in request.places)
          for (final f in p.screen.figures) f.figure
      };
      final loose = request.figures
          .where((f) => f.optional && !onSets.contains(f.ref))
          .length;
      expect(loose, inInclusiveRange(1, maxCandidateFigures),
          reason: prompt.id);
      expect({
        for (final p in request.places)
          if (p.optional) p.stageSet.id
      }, hasLength(lessThanOrEqualTo(maxCandidateStageSets)));
      final text = request.inputText;
      expect(text, contains('Optional figures from the family\'s library'));
      expect(text, isNot(contains('plate:')), reason: prompt.id);
      for (final f in request.figures) {
        expect(text, isNot(contains(f.ref.id)), reason: prompt.id);
      }
      switch (libraryWayOf(prompt)!) {
        case LibraryWay.b:
          // The way's own stage set stays the heart of the story.
          expect(request.places.where((p) => !p.optional), isNotEmpty);
          expect(request.places.first.optional, isFalse);
        case LibraryWay.c:
          expect(request.places.every((p) => p.optional), isTrue);
          expect(request.figures.every((f) => f.optional), isTrue);
      }
      final write = writeRequestOf(request);
      expect(() => checkRequestLimits(write), returnsNormally,
          reason: prompt.id);
    }
    // The German prompt about a knight and a dog finds them on the device.
    final knight = (libraryRequestOf(byId['library-prompt-only']!,
            prompts.firstWhere((p) => p.id == 'library-c-de'), inputs,
            tagLabels: fixedTagLabelsIn) as StoryRequestReady)
        .request;
    // ignore: avoid_print
    print('library-c-de offers: ${[
      for (final f in knight.figures) f.facts?.name
    ].join(', ')}');
  });

  test('the live check counts missing end steps', () {
    Scene scene(String id, List<TimelineStep> steps) =>
        Scene(id: id, timeline: steps);
    const lina = RoleSpeaker(RoleId('lina'));
    final script = StoryScript(cast: const [], scenes: [
      scene('a', [
        StageEffectStep(EffectIds.weatherRain),
        const SayStep(lina, 'Der Regen hört auf!'),
        const StageEffectEnd(effect: EffectIds.weatherRain),
      ]),
      scene('b', [
        StageEffectStep(EffectIds.weatherRain),
        const SayStep(Narrator(), 'The rain stops.'),
      ]),
      scene('c', [
        const SayStep(Narrator(), 'Nothing happens.'),
      ]),
      // The rain of an earlier scene is not playing here: no end needed.
      scene('d', [
        StageEffectStep(EffectIds.nightToDay),
        const SayStep(Narrator(), 'Der Regen hört auf.'),
      ]),
      // A new day doesn't stop the rain.
      scene('e', [
        StageEffectStep(EffectIds.weatherRain),
        const SayStep(Narrator(), 'Der Regen hört auf.'),
        StageEffectStep(EffectIds.nightToDay),
      ]),
    ]);
    expect(endsMissing(script), [2, 5]);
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
            toneIds: {'calm'},
            inputIds: {'boy-in-the-kitchen'}).map((p) => p.id),
        ['boy-in-the-kitchen__tone-calm']);
    final languages = [
      for (final p in modifierPrompts({ModifierRun.base})) p.language
    ];
    expect(languages.where((l) => l == 'de'), hasLength(5));
    for (final p in modifierPrompts({ModifierRun.seeds, ModifierRun.blank})) {
      expect(p.text, isEmpty, reason: p.id);
    }
  });

  test(
      'round 2 (plan modifiers-round-2): the candidates match the app\'s '
      'list, every swap finds its line, the runner sends the candidate',
      () async {
    final appTones = {for (final m in shippedCraftDeck.tones) m.id};
    final appSeeds = {for (final m in shippedCraftDeck.ideas) m.id};
    expect({for (final m in round2Tones) m.id}, appTones);
    expect(appSeeds, containsAll({for (final m in round2Seeds) m.id}));
    expect(newSeeds.length, inInclusiveRange(1, 6));
    for (final m in [...round2Tones, ...round2Seeds, ...newSeeds]) {
      expect(m.id, matches(RegExp(r'^[a-z][A-Za-z]*$')));
      expect([m.en, m.de, m.instruction], everyElement(isNotEmpty));
    }
    // The app's list holds the chosen texts (T3): round 2's tones (`serious` and `dreamy`
    // tightened), round 2's ideas but four, and four of the new ideas.
    final appTone = {for (final m in shippedCraftDeck.tones) m.id: m};
    final appSeed = {for (final m in shippedCraftDeck.ideas) m.id: m};
    final tightened = {for (final t in round2Tightened) t.id: t};
    for (final t in round2Tones) {
      expect(appTone[t.id]!.text, (tightened[t.id] ?? t).instruction,
          reason: t.id);
    }
    const kept = {'race', 'rescue', 'somethingEscapes', 'unexpectedVisitor'};
    final round1 = {for (final s in round1Seeds) s.id: s};
    for (final s in round2Seeds) {
      expect(appSeed[s.id]!.text,
          (kept.contains(s.id) ? round1[s.id]! : s).instruction,
          reason: s.id);
    }
    const joined = {
      'misunderstoodMonster',
      'raceAgainstTime',
      'upsideDownDay',
      'bigShow'
    };
    for (final s in newSeeds) {
      final inApp = appSeed[s.id];
      if (!joined.contains(s.id)) {
        expect(inApp, isNull, reason: s.id);
        continue;
      }
      expect([
        inApp!.label('en'),
        inApp.label('de'),
        inApp.text
      ], [
        s.en,
        s.de,
        s.instruction
      ], reason: s.id);
    }
    expect(shippedCraftDeck.ideas, hasLength(21 + joined.length));
    expect({for (final m in round1Tones) m.id}, appTones);
    expect({for (final m in round1Seeds) m.id},
        {for (final s in round2Seeds) s.id});

    final all = round2Prompts(Round2Run.values.toSet());
    expect({for (final p in all) p.id}, hasLength(all.length));
    int count(Round2Run run, [Set<String> rounds = const {'r1', 'r2'}]) =>
        round2Prompts({run}, rounds: rounds).length;
    expect(count(Round2Run.base), round2ToneBases.length);
    expect(count(Round2Run.blank), round2SeedBases.length);
    expect(count(Round2Run.tones), 2 * 8 * round2ToneBases.length);
    expect(count(Round2Run.tones, {'r2'}), 8 * round2ToneBases.length);
    expect(count(Round2Run.seeds), 2 * 21, reason: 'each idea on one input');
    expect({
      for (final p in round2Prompts({Round2Run.seeds})) p.input,
    }, hasLength(2), reason: 'the ideas take the inputs in turn');
    expect(count(Round2Run.newSeeds), newSeeds.length);
    expect(count(Round2Run.combos), 2 * round2Combos.length);
    expect(count(Round2Run.tightened), 2 * round2ToneBases.length);
    expect(round2RunsFrom({'KRITZEL_STORY_ROUND2': 'all'}),
        Round2Run.values.toSet());
    expect(round2RunsFrom({'KRITZEL_STORY_ROUND2': 'tones,seeds'}),
        {Round2Run.tones, Round2Run.seeds});
    for (final p in all) {
      final request = ready(p);
      final write = writeRequestOf(request);
      // The swap finds the app's line (strict) and the sent text holds the candidate only.
      final swapped = rewriteRequest(write, p.rewrites, strict: true);
      final text = (swapped.parts.single as AiText).text;
      for (final r in p.rewrites) {
        expect(text, contains(r.to), reason: p.id);
        if (r.from != r.to) expect(text, isNot(contains(r.from)), reason: p.id);
      }
      expect(() => checkRequestLimits(swapped), returnsNormally, reason: p.id);
      expect(p.text.isEmpty, p.id.contains('__seed-') || p.id.contains('blank'),
          reason: p.id);
    }
    // A swap that finds nothing stops the job before it is sent.
    final plain = round2Prompts({Round2Run.base}).first;
    expect(
        () => rewriteRequest(writeRequestOf(ready(plain)),
            [(from: 'not in the request', to: 'x')],
            strict: true),
        throwsStateError);

    // The runner sends the candidate's line in place of the app's.
    final prompt =
        round2Prompts({Round2Run.newSeeds}, seedIds: {newSeeds.first.id})
            .firstWhere((p) => p.input == 'boy-in-the-kitchen');
    final request = ready(prompt);
    final out = Directory.systemTemp.createTempSync('writer-eval-round2');
    addTearDown(() => out.deleteSync(recursive: true));
    final sent = <String>[];
    final jobs = await runStoryEvaluation(
      StoryEvalConfig(
        apiKey: _fakeKey,
        models: ['test/paid@low'],
        prompts: [prompt],
        flows: [Flow.write],
        out: out.path,
      ),
      inputs: inputs,
      http: () => RecordingClient(
          _fakeOpenRouter(
              girl: request.aliasOf(const FigureRef(_girl))!,
              box: request.aliasOf(const FigureRef(_box))!,
              place: request.places.single.alias,
              sent: sent.add),
          _fakeKey),
    );
    expect(jobs.single.calls.map((c) => c.kind), ['story', 'repair']);
    expect(sent, hasLength(2));
    final line = jsonEncode(wishLine(
        newSeeds.first.kind, newSeeds.first.en, newSeeds.first.instruction));
    for (final body in sent) {
      expect(body, contains(line.substring(1, line.length - 1)));
      expect(body, isNot(contains('A wish comes true')));
    }
    final results =
        jsonDecode(File('${out.path}/results.json').readAsStringSync()) as Map;
    expect((results.values.single as Map)['variant'],
        'seed:${newSeeds.first.id}@new');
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
