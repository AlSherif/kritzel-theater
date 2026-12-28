// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart' show AiText;
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart'
    show maxTextCharacters;
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart'
    show writeRequestOf;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'ai_scan_eval.dart' show RecordingClient;
import 'effect_structure_eval.dart' show shippedEffectVocabulary;
import 'lights_eval.dart';
import 'story_eval.dart';
import 'story_inputs.dart';

/// The lights check's dry run (plan writer-lights, T2): the sixteen prompts cover what the plan
/// names and build requests that carry the new vocabulary within the limits; the models are the
/// default writer and the two cheapest measured ones; and the runner on a fake OpenRouter
/// (made-up answers from `test/eval/fixtures/lights/`) gives the counts and thresholds the
/// answers hold. No key, nothing leaves the machine.
const _fakeKey = 'sk-or-v1-dry-run-key-0123456789';

http.Response _json(Object body) => http.Response(jsonEncode(body), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  if (storyInputsSkip case final reason?) {
    test('the lights check\'s dry run', () {}, skip: reason);
    return;
  }
  late Map<String, StoryInput> inputs;
  setUpAll(() => inputs = inputsById(buildInputs(loadInputPhotos())));

  StoryRequest ready(WriterPrompt prompt) =>
      switch (requestOf(inputs[prompt.input]!, prompt)) {
        StoryRequestReady(:final request) => request,
        StoryRequestTooMuch(:final characters) =>
          throw StateError('${prompt.id}: $characters characters'),
      };

  test('sixteen prompts: the plan\'s cover, German and English', () {
    expect(lightsPrompts, hasLength(16));
    expect({for (final p in lightsPrompts) p.prompt.id}, hasLength(16));
    int count(LightWish wish) =>
        lightsPrompts.where((p) => p.wish == wish).length;
    expect(count(LightWish.none), 6);
    expect(count(LightWish.totalDarkness), 2);
    for (final wish in LightWish.values) {
      expect(count(wish), greaterThan(0), reason: wish.name);
    }
    expect(lightsPrompts.where((p) => p.prompt.language == 'de'), hasLength(8));
    expect(lightsPrompts.where((p) => p.prompt.language == 'en'), hasLength(8));
  });

  test('every request carries the new vocabulary, within the limits', () {
    for (final prompt in lightsWriterPrompts()) {
      final request = ready(prompt);
      expect(
          request.inputText.length, lessThanOrEqualTo(maxStoryInputCharacters),
          reason: prompt.id);
      final sent = writeRequestOf(request);
      final text = sent.parts.whereType<AiText>().map((p) => p.text).join();
      expect(sent.instructions.length + text.length,
          lessThanOrEqualTo(maxTextCharacters),
          reason: prompt.id);
      for (final words in [
        'goldenHour (Low golden light from the right',
        'pitchBlack (Total darkness, only when the story needs it',
        'window, torch, cool, lightning.',
        'shape wash/pool/glow/beam/side/patch;',
        'from left/right/above;',
        'pitch-black.',
      ]) {
        expect(text, contains(words), reason: '${prompt.id}: $words');
      }
      expect(sent.instructions,
          contains('Light has a source and a side; name them'));
      expect(
          sent.instructions,
          contains('dark:pitch-black only when the story needs total '
              'darkness'));
    }
  });

  test('the models: the default writer, then the two cheapest, free first', () {
    final file =
        jsonDecode(File('test/eval/story_models.json').readAsStringSync())
            as Map<String, Object?>;
    final app =
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>;
    final models = lightsModels(
        [for (final m in file['models']! as List) m as Map<String, Object?>],
        defaultModel: app['story']! as String);
    expect(models, hasLength(3));
    expect(models.first, '${app['story']}@low');
    expect(models[1], endsWith(':free@low'));
    expect(models.toSet(), hasLength(3));
  });

  test('the runner on a fake OpenRouter: the counts and the thresholds',
      () async {
    final out = Directory.systemTemp.createTempSync('lights-eval-dry');
    addTearDown(() => out.deleteSync(recursive: true));
    final fixtures = {
      for (final f in Directory('test/eval/fixtures/lights')
          .listSync()
          .whereType<File>())
        f.uri.pathSegments.last.replaceAll('.json', ''): f.readAsStringSync(),
    };
    final prompts = [
      for (final p in lightsWriterPrompts())
        if (fixtures.containsKey(p.id)) p
    ];
    expect(prompts, hasLength(3));
    // Each fixture with the aliases of its prompt's request, found by the prompt's text.
    final answers = {
      for (final p in prompts)
        p.text: () {
          final request = ready(p);
          final figures = [
            for (final f in request.figures)
              if (!f.optional) f.alias
          ];
          return fixtures[p.id]!
              .replaceAll('@place', request.places.first.alias)
              .replaceAll('@figure1', figures[0])
              .replaceAll('@figure2', figures[1]);
        }(),
    };
    final jobs = await runStoryEvaluation(
      StoryEvalConfig(
        apiKey: _fakeKey,
        models: ['test/paid@low'],
        prompts: prompts,
        flows: const [Flow.write],
        out: out.path,
      ),
      inputs: inputs.values.toList(),
      http: () => RecordingClient(MockClient((request) async {
        if (request.url.path.endsWith('/models')) {
          return _json({
            'data': [
              {
                'id': 'test/paid',
                'name': 'test/paid',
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
        final body = jsonDecode(request.body) as Map<String, Object?>;
        expect((body['provider']! as Map)['data_collection'], 'deny');
        final sent = jsonEncode(body['messages']);
        final answer = answers.entries
            .firstWhere(
                (e) => sent.contains(jsonEncode(e.key).replaceAll('"', '')))
            .value;
        return _json({
          'model': body['model'],
          'provider': 'Fake',
          'choices': [
            {
              'finish_reason': 'stop',
              'message': {'content': answer},
            }
          ],
          'usage': {
            'prompt_tokens': 1000,
            'completion_tokens': 500,
            'cost': 0.001
          },
        });
      }), _fakeKey),
    );
    expect(jobs.where((j) => j.valid), hasLength(3),
        reason:
            '${[for (final j in jobs) (j.prompt.id, j.failure, j.problems)]}');

    final score =
        scoreLights(out.path, shippedEffectVocabulary())['test/paid@low']!;
    final c = score.counts;
    expect(c['stories'], 3);
    expect(c['valid'], 3);
    expect(c['scenes'], 4);
    expect(c['time/pitchBlack'], 1);
    expect(c['time/sunrise'], 1);
    expect(c['time/goldenHour'], 1);
    expect(c['time/day'], 1);
    // sunrise, goldenHour and noon (the day); pitch black is none of the ten.
    expect(c['times of the ten used'], 3);
    expect(c['rate/day, noon or night %'], 25);
    // The candle from a role, the sun from the left, the torch from a role; the warm light
    // names neither.
    expect(c['light effects'], 4);
    expect(c['light effects with a source'], 2);
    expect(c['light effects with from'], 1);
    expect(c['light effects naming a source or from'], 3);
    expect(c['rate/source or from %'], 75);
    expect(c['shape side'], 1);
    expect(c['light/candle'], 1);
    expect(c['torch uses'], 1);
    expect(c['torch uses meant as a burning torch'], 1);
    // Pitch black: asked for once (with its candle), once where nobody asked (the warm
    // light of that scene counts as a light named with it).
    expect(c['total darkness asked'], 1);
    expect(c['stories with pitchBlack'], 2);
    expect(c['pitchBlack with a light named'], 2);
    expect(c['pitchBlack unasked'], 1);
    expect(c['stories with a rainbow'], 1);
    expect(c['rainbow with rain or sun'], 1);
    // The morning prompt asks for none.
    expect(c['rainbow unasked'], 1);
    expect(c['stories stating a scene light\'s side the stage can\'t take'], 1);
    expect(c['size steps'], 1);
    // The stage limits the size step past its height; nothing stands past it as played.
    expect(c['size steps the stage limits'], 1);
    expect(c['size steps past the stage'], isNull);
    expect(score.choices['lights-morning'], 'sunrise, goldenHour');
    expect(score.choices['lights-none-dance'], 'day, > pitchBlack');

    final met = {
      for (final t in lightsThresholds(c)) t.name: t.met,
    };
    expect(met, {
      'at least five of the ten times': false,
      'at most half of the scenes at day, noon or night': true,
      'at least 60 % of the light effects name a source or from': true,
      'pitch black only where total darkness is asked': false,
      'valid stories: all but one at most': true,
      'no figure past the stage after a size step': true,
    });
    final report = lightsReport({'test/paid@low': score});
    expect(jsonDecode(jsonEncode(report)), isA<Map<String, Object?>>());
  });
}
