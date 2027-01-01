// SPDX-License-Identifier: AGPL-3.0-or-later

// The writer stages looks and lights (plan writer-looks, T2): a recorded answer of the LLM
// format 2 (`test/fixtures/stories/llm/write_staged.json`, written by hand for the meadow
// fixtures) maps to a valid v5 script with the story's and every scene's look and transition
// and each lighting step; an optional light glows only where a glow step names it; unknown look
// ids get one repair round and are kept after it; the change round and a translation keep the
// looks; a script goes back to the format and reads the same.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show commissionOf;
import 'package:kritzel_theater/features/stories/writing/domain/story_request.dart'
    show describeLights, lightKindWord, skyNightNote;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'look_vocabulary_fixture.dart';
import 'writing_fixtures.dart';
import '../../ai_access/support.dart' show ScriptedGateway;
import '../playwright/craft_deck_fixture.dart';

Map<String, Object?> answerOf(String name) =>
    jsonDecode(File('test/fixtures/stories/llm/$name.json').readAsStringSync())
        as Map<String, Object?>;

/// The meadow request with the shipped looks; the owl's screen (`p2`) has an optional window
/// and a second window.
StoryRequest stagedRequest({StoryBrief? brief}) =>
    switch (buildStoryRequest(brief ?? meadowBrief(),
        deck: shippedCraftDeck,
        language: 'de',
        stageSets: [meadowSet()],
        facts: meadowFacts,
        looks: shippedLookChoices,
        effects: shippedLookCatalog.writerEffects,
        lights: {
          screenRefOf(const StageSetId('set1'), const ScreenId('b')): [
            LightTags('window', glow: const ['optional']),
            LightTags('window'),
          ],
        })) {
      StoryRequestReady(:final request) => request,
      StoryRequestTooMuch() => throw StateError('too much'),
    };

/// Answers in turn; an [AiFailure] among them is thrown.
/// The real gateway with its one loop (plan provider-port, D3), answering in turn.
final class _Gateway extends ScriptedGateway {
  _Gateway(super.answers)
      : super(costUsd: 0.003, model: 'anthropic/claude-haiku-5.5');
}

String _text(AiRequest r) =>
    r.parts.whereType<AiText>().map((t) => t.text).join();

const _hoppel = RoleTarget(RoleId('hoppel'));
const _mimi = RoleTarget(RoleId('mimi'));

void main() {
  group('a scene without a time takes its picture\'s sky (owner, 2026-12-31)',
      () {
    StoryRequest requestWith(List<String> kinds, {StoryBrief? brief}) =>
        switch (buildStoryRequest(brief ?? meadowBrief(),
            deck: shippedCraftDeck,
            language: 'de',
            stageSets: [meadowSet()],
            facts: meadowFacts,
            looks: shippedLookChoices,
            effects: shippedLookCatalog.writerEffects,
            lights: {
              screenRefOf(const StageSetId('set1'), const ScreenId('a')): [
                for (final k in kinds) LightTags(k),
              ],
            })) {
          StoryRequestReady(:final request) => request,
          StoryRequestTooMuch() => throw StateError('too much'),
        };
    LookId timeOf(List<String> kinds, Object? look, {StoryBrief? brief}) {
      final answer = answerOf('write_staged');
      final scene = (answer['scenes']! as List).first as Map<String, Object?>;
      if (look == null) {
        scene.remove('look');
      } else {
        scene['look'] = look;
      }
      final (:script, mapped: _) =
          mapWrittenStory(readStory(answer), requestWith(kinds, brief: brief));
      expect(validateScript(script), isA<ValidScript>());
      return script.scenes.first.look.time;
    }

    test('the hint: a moon or stars without a sun say night', () {
      expect(skyTimeHint(const ['moon']), LookIds.night);
      expect(skyTimeHint(const ['star', 'lamp']), LookIds.night);
      expect(skyTimeHint(const ['moon', 'star']), LookIds.night);
      expect(skyTimeHint(const ['sun']), isNull, reason: 'the day anyway');
      expect(skyTimeHint(const ['sun', 'moon']), isNull, reason: 'both');
      expect(skyTimeHint(const ['lamp', 'window']), isNull);
      expect(skyTimeHint(const []), isNull);
    });

    test('a look without a time, and a scene without a look, play at night',
        () {
      expect(
          timeOf(const ['moon', 'star'], 'clear clouds.fluffy'), LookIds.night);
      expect(timeOf(const ['moon'], null), LookIds.night);
    });

    test('a story from the family\'s own lines takes it the same way', () {
      // Two of the lines the recorded answer says, and no wish.
      final own = meadowBrief(prompt: null, ownLines: const [
        'Hoppel sucht seinen Ball.',
        'Hoppel: Wo ist nur mein Ball?',
      ]);
      expect(requestWith(const ['moon'], brief: own).ownLines, hasLength(2));
      expect(timeOf(const ['moon'], null, brief: own), LookIds.night);
      expect(timeOf(const ['star'], 'clear', brief: own), LookIds.night);
      expect(timeOf(const ['moon', 'sun'], null, brief: own), LookIds.day);
      expect(timeOf(const [], null, brief: own), LookIds.day);
      expect(timeOf(const ['moon'], 'clear sunset', brief: own),
          const LookId('sunset'));
    });

    test('the writer\'s time always wins; a sun, both or none give the day',
        () {
      expect(timeOf(const ['moon', 'star'], 'sunny day clouds.fluffy'),
          LookIds.day);
      expect(timeOf(const ['moon'], 'sunny sunset'), const LookId('sunset'));
      expect(timeOf(const ['sun'], 'sunny clouds.fluffy'), LookIds.day);
      expect(timeOf(const ['sun', 'moon'], 'sunny clouds.fluffy'), LookIds.day);
      expect(timeOf(const ['lamp'], null), LookIds.day);
      // Sunshine and night exclude each other: a sunny scene is a day.
      expect(
          timeOf(const ['moon', 'star'], 'sunny clouds.fluffy'), LookIds.day);
    });

    test('a change round never turns a scene to night by itself', () {
      final request = requestWith(const ['moon']);
      final answer = answerOf('write_staged');
      final scene = (answer['scenes']! as List).first as Map<String, Object?>;
      scene['look'] = 'rainy day';
      final (:script, mapped: _) = mapWrittenStory(readStory(answer), request);
      expect(script.scenes.first.look.time, LookIds.day);
      // The change round's answer drops the time.
      final again = jsonDecode(jsonEncode(scriptAsAnswer(script, request)))
          as Map<String, Object?>;
      ((again['scenes']! as List).first as Map<String, Object?>)['look'] =
          'rainy';
      final changed = mapChangedStory(readStory(again), request, script);
      expect(changed.script.scenes.first.id, script.scenes.first.id);
      expect(changed.script.scenes.first.look.time, LookIds.day);
    });

    test('the request tells the writer, as a hint, only where it holds', () {
      expect(requestWith(const ['moon']).inputText, contains(skyNightNote));
      // The playwright reads it in plain words beside the place.
      expect(
          commissionOf(requestWith(const ['moon']), audience: 'child')
              .places
              .single,
          endsWith(' Its lights: moon. $skyNightNote'));
      expect(
          commissionOf(requestWith(const ['sun', 'moon']), audience: 'child')
              .places
              .single,
          endsWith(' Its lights: sun; moon.'));
      // A stage set's places are told together: a sun on one of them, and no note.
      final two = switch (buildStoryRequest(meadowBrief(),
          deck: shippedCraftDeck,
          language: 'de',
          stageSets: [meadowSet()],
          facts: meadowFacts,
          lights: {
            screenRefOf(const StageSetId('set1'), const ScreenId('a')): [
              LightTags('sun'),
            ],
            screenRefOf(const StageSetId('set1'), const ScreenId('b')): [
              LightTags('moon'),
            ],
          })) {
        StoryRequestReady(:final request) => request,
        StoryRequestTooMuch() => throw StateError('too much'),
      };
      expect(commissionOf(two, audience: 'child').places.single,
          isNot(contains(skyNightNote)));
      for (final kinds in [
        const ['sun'],
        const ['sun', 'moon'],
        const ['lamp'],
        const <String>[],
      ]) {
        expect(requestWith(kinds).inputText, isNot(contains(skyNightNote)),
            reason: '$kinds');
      }
    });
  });

  test('a staged answer maps to a valid v5 script with every look and light',
      () {
    final request = stagedRequest();
    final (:script, :mapped) =
        mapWrittenStory(readStory(answerOf('write_staged')), request);
    expect(validateScript(script), isA<ValidScript>());
    expect(mapped.problems, isEmpty);
    expect(mapped.hints, isEmpty);
    expect(mapped.needs, isEmpty);
    expect(unknownLookIds(script, request.looks), isEmpty);

    expect(script.look,
        const StoryLook(mood: LookId('cheerful'), season: LookId('summer')));
    expect(script.opening, const Change(kind: ChangeKind.paperDissolve));
    expect(script.closing, const Change(pace: ChangePace.slow));

    final [one, two] = script.scenes;
    expect(one.transition, const Change(colour: ChangeColour.paper));
    expect(one.look.weather, const LookId('sunny'));
    expect(one.look.time, LookIds.day);
    expect(one.look.variants, {'clouds': const LookId('clouds.fluffy')});
    expect(one.timeline.whereType<FocusStep>().single,
        const FocusStep(_hoppel, hint: FocusKind.spotlight));
    expect(
        one.timeline.whereType<GlowStep>().single,
        const GlowStep(_hoppel,
            strength: LookStrength.soft, colour: LookId('golden')));
    final joy = one.timeline.whereType<ParticlesStep>().single;
    expect(joy.kind, ParticlesKind.custom);
    expect(joy.from, _hoppel);
    expect(joy.spec!.preset, isNull);
    expect(joy.spec!.shape, ParticleShape.heart);
    expect(joy.spec!.directionDeg, 270);
    expect(joy.spec!.burst, isTrue);
    expect(joy.spec!.colours, [0xFFFF6699, 0xFFFFCC00]);
    final thunder = one.timeline.whereType<StageEffectStep>().single;
    expect(thunder.effect, EffectIds.weatherThunder);
    expect(thunder.variant, const LookId('lightning.sheet'));
    expect(one.timeline.last,
        const LightingEnd(kind: LightingKind.glow, target: _hoppel));

    expect(
        two.transition,
        const Change(
            kind: ChangeKind.iris,
            pace: ChangePace.slow,
            edge: ChangeEdge.dreamy));
    expect(two.look.time, const LookId('moonlitNight'));
    expect(two.look.nightStrength, TimeStrength.soft);
    expect(two.look.lightOn, const RoleId('mimi'));
    expect(
        two.timeline.first,
        const LightStep(LightSourceTarget(LookId('moon')), _mimi,
            colour: LookId('silver')));
    final wash = two.timeline.whereType<WashStep>().single;
    expect(wash.strength, 0.3);
    expect(wash.spec.motion, WashMotion.cycle);
    expect(wash.spec.colours, hasLength(3));
    expect(two.timeline.whereType<ParticlesStep>().single,
        const ParticlesStep(ParticlesKind.magic, from: _mimi, to: _hoppel));
    final look = two.timeline.whereType<LookStep>().single;
    expect(look.time, const LookId('sunrise'));
    expect(look.pace, ChangePace.slow);
    expect(
        two.timeline
            .whereType<StageEffectStep>()
            .map((s) => (s.effect, s.variant)),
        [(EffectIds.weatherRainbow, null)]);
    expect(two.timeline.last, const LightingEnd());
  });

  test('an optional light glows only where the answer has a glow step', () {
    final request = stagedRequest();
    expect(request.inputText, contains('window 1 (glows at night); window 2'));
    final (:script, mapped: _) =
        mapWrittenStory(readStory(answerOf('write_staged')), request);
    final glows = [
      for (final scene in script.scenes)
        for (final step in scene.timeline)
          if (step case GlowStep(target: LightSourceTarget())) step,
    ];
    expect(glows, [
      const GlowStep(LightSourceTarget(LookId('window')),
          colour: LookId('warm')),
    ]);
  });

  test('through the adapter: one send, the looks in the request', () async {
    final gateway = _Gateway([answerOf('write_staged')]);
    final story = await OpenRouterScriptAuthor(gateway).write(stagedRequest());
    expect(gateway.requests, hasLength(1));
    expect(_text(gateway.requests.single),
        contains('Looks (use only these ids):'));
    expect(gateway.requests.single.instructions, contains('Looks and lights'));
    expect(story.needs, isEmpty);
    expect(validateScript(story.script), isA<ValidScript>());
  });

  test('unknown look ids get one repair round; the repaired answer is used',
      () async {
    final gateway =
        _Gateway([answerOf('write_unknown_look'), answerOf('write_staged')]);
    final story = await OpenRouterScriptAuthor(gateway).write(stagedRequest());
    expect(story.sends, 2);
    final repair = _text(gateway.requests.last);
    expect(repair, contains('"sunnyish" is no weather'));
    expect(repair, contains('"grumpy" is no mood'));
    expect(repair, contains('"wash.rainbowSky" is no wash'));
    expect(story.script.scenes.first.look.weather, const LookId('sunny'));
    expect(story.needs, isEmpty);
  });

  test(
      'unknown look ids left after the repair are kept and counted, never '
      'dropped', () async {
    final gateway = _Gateway(
        [answerOf('write_unknown_look'), answerOf('write_unknown_look')]);
    final story = await OpenRouterScriptAuthor(gateway).write(stagedRequest());
    expect(story.sends, 2);
    expect(story.script.scenes.first.look.weather, const LookId('sunnyish'));
    expect(story.script.look.mood, const LookId('grumpy'));
    expect(story.needs['an unknown look id (kept)'], 3);
    expect(story.answer, answerOf('write_unknown_look'));
    expect(validateScript(story.script), isA<ValidScript>());
  });

  test('a target the scene doesn\'t have is a repair hint, not a block',
      () async {
    final answer = answerOf('write_staged');
    final steps = ((answer['scenes']! as List).first as Map)['steps']! as List;
    (steps[4] as Map)['who'] = 'lantern';
    final gateway = _Gateway([answer, answer]);
    final story = await OpenRouterScriptAuthor(gateway).write(stagedRequest());
    expect(story.sends, 2);
    expect(_text(gateway.requests.last), contains('"lantern" is no role'));
    expect(story.needs['a staging hint left after the repair'], 1);
  });

  test('a script goes back to the format and reads the same', () {
    final request = stagedRequest();
    final (:script, mapped: _) =
        mapWrittenStory(readStory(answerOf('write_staged')), request);
    final back = jsonDecode(jsonEncode(scriptAsAnswer(script, request)))
        as Map<String, Object?>;
    final (script: again, :mapped) = mapWrittenStory(readStory(back), request);
    expect(mapped.hints, isEmpty);
    expect(again.look, script.look);
    expect(again.opening, script.opening);
    expect(again.closing, script.closing);
    for (final (i, scene) in script.scenes.indexed) {
      expect(again.scenes[i].look, scene.look, reason: 'scene $i look');
      expect(again.scenes[i].transition, scene.transition,
          reason: 'scene $i transition');
      expect([
        for (final s in again.scenes[i].timeline) _plain(s)
      ], [
        for (final s in scene.timeline) _plain(s)
      ], reason: 'scene $i steps');
    }
  });

  test(
      'the change round keeps untouched scenes as they are and stages the '
      'changed one', () async {
    final request = stagedRequest();
    final (:script, mapped: _) =
        mapWrittenStory(readStory(answerOf('write_staged')), request);
    final current = script;
    // The answer: the outline of both scenes, only the second scene changed (a new line).
    final answer = jsonDecode(jsonEncode(scriptAsAnswer(current, request)))
        as Map<String, Object?>;
    final scenes = answer['scenes']! as List;
    answer['outline'] = [
      for (final s in scenes)
        {
          'scene': (s as Map)['scene'],
          'id': s['id'],
          'place': s['place'],
          'summary': ''
        },
    ];
    final second = scenes[1] as Map;
    (second['steps'] as List).insert(1, {
      'action': 'say',
      'who': 'narrator',
      'text': 'Es wird still.',
    });
    answer['scenes'] = [second];
    final gateway = _Gateway([answer]);
    final changed = await OpenRouterScriptAuthor(gateway).change(
        request, current, [const ChangeRequest('scene_2', 'Mehr Ruhe.')]);
    final [one, two] = changed.script.scenes;
    expect(identical(one, current.scenes.first), isTrue);
    expect(two.look, current.scenes[1].look);
    expect(two.transition, current.scenes[1].transition);
    expect(two.timeline.whereType<LightStep>(),
        current.scenes[1].timeline.whereType<LightStep>());
    expect(two.timeline.whereType<SayStep>().map((s) => s.text),
        contains('Es wird still.'));
    expect(changed.script.look, current.look);
    expect(changed.script.opening, current.opening);
    // The change round's request sends the looks and the current staging.
    final sent = _text(gateway.requests.single);
    expect(sent, contains('"moodLook":"cheerful"'));
    expect(sent, contains('"action":"light"'));
  });

  test('a change round repairs only its own unknown ids, not a kept scene\'s',
      () async {
    final request = stagedRequest();
    final (:script, mapped: _) =
        mapWrittenStory(readStory(answerOf('write_unknown_look')), request);
    // Scene 1 keeps its unknown weather; the change round touches scene 2 only (and drops
    // its unknown wash).
    final answer = jsonDecode(jsonEncode(scriptAsAnswer(script, request)))
        as Map<String, Object?>;
    final scenes = answer['scenes']! as List;
    final second = scenes[1] as Map;
    (second['steps'] as List)
        .removeWhere((s) => (s as Map)['action'] == 'wash');
    second.remove('washes');
    (second['steps'] as List).insert(1, {
      'action': 'say',
      'who': 'narrator',
      'text': 'Es wird still.',
    });
    answer['scenes'] = [second];
    final gateway = _Gateway([answer]);
    final changed = await OpenRouterScriptAuthor(gateway).change(
        request, script, [const ChangeRequest('scene_2', 'Mehr Ruhe.')]);
    expect(changed.sends, 1);
    expect(identical(changed.script.scenes.first, script.scenes.first), isTrue);
    expect(changed.needs, isNot(contains('an unknown look id (kept)')));
  });

  test('a translation keeps every look and light', () {
    final (:script, mapped: _) =
        mapWrittenStory(readStory(answerOf('write_staged')), stagedRequest());
    final texts = storyTexts(script);
    final translated = switch (withTexts(script, {
      for (final t in texts) t.id: '${t.text} (en)',
    })) {
      Edited(:final script) => script,
      _ => throw StateError('not translated'),
    };
    expect(translated.look, script.look);
    expect(translated.opening, script.opening);
    for (final (i, scene) in script.scenes.indexed) {
      final other = translated.scenes[i];
      expect(other.look, scene.look);
      expect(other.transition, scene.transition);
      expect([
        for (final s in other.timeline)
          if (s is! SayStep) s
      ], [
        for (final s in scene.timeline)
          if (s is! SayStep) s
      ]);
    }
  });

  test('a repair round sends the answer without its unused fields', () {
    final answer = answerOf('write_unknown_look');
    final compact = compactAnswer(answer);
    final step = ((compact['scenes']! as List).first as Map)['steps'][0] as Map;
    expect(step, {
      'action': 'say',
      'who': 'narrator',
      'text': 'Hoppel sucht seinen Ball.'
    });
    expect(
        jsonEncode(compact).length, lessThan(jsonEncode(answer).length * 0.7));
    // It reads back to the same story.
    final request = stagedRequest();
    final again = mapWrittenStory(readStory(compact), request).script;
    final before = mapWrittenStory(readStory(answer), request).script;
    expect(again.look, before.look);
    for (final (i, scene) in before.scenes.indexed) {
      expect(again.scenes[i].look, scene.look);
      expect(again.scenes[i].transition, scene.transition);
      expect([for (final s in again.scenes[i].timeline) _plain(s)],
          [for (final s in scene.timeline) _plain(s)]);
    }
    final repair = repairRequestOf(request, answer, const ['a problem']);
    expect(_text(repair), contains(jsonEncode(compact)));
  });

  test('the cost estimate prices the request with the looks', () async {
    final gateway = _Gateway(const []);
    await OpenRouterScriptAuthor(gateway).estimateCostUsd(stagedRequest());
    expect(_text(gateway.estimated.single),
        contains('Looks (use only these ids):'));
  });

  group('review fixes', () {
    test(
        'a story with only hints is kept when its repair fails or comes back '
        'worse', () async {
      final answer = answerOf('write_staged');
      final steps =
          ((answer['scenes']! as List).first as Map)['steps']! as List;
      (steps[4] as Map)['who'] = 'lantern';
      // The AI fails on the repair.
      var gateway = _Gateway([answer, const AiOffline()]);
      var story = await OpenRouterScriptAuthor(gateway).write(stagedRequest());
      expect(story.sends, 2);
      expect(story.answer, answer);
      expect(story.needs['no repair answer (the AI failed)'], 1);
      expect(story.needs['a staging hint left after the repair'], 1);
      // The repair answer names a place the request doesn't have.
      final worse = jsonDecode(jsonEncode(answer)) as Map<String, Object?>;
      ((worse['scenes']! as List).first as Map)['place'] = 'p9';
      gateway = _Gateway([answer, worse]);
      story = await OpenRouterScriptAuthor(gateway).write(stagedRequest());
      expect(story.answer, answer);
      expect(story.needs['a repair answer not taken (it broke a rule)'], 1);
      expect(validateScript(story.script), isA<ValidScript>());
    });

    test('a look\'s lightOn that names no role is a hint, not a block', () {
      final answer = answerOf('write_staged');
      ((answer['scenes']! as List)[1] as Map)['look'] =
          'clear moonlitNight lightOn:lamp';
      final (:script, :mapped) =
          mapWrittenStory(readStory(answer), stagedRequest());
      expect(script.scenes[1].look.lightOn, isNull);
      expect(mapped.hints, contains(contains('"lightOn:lamp"')));
      expect(validateScript(script), isA<ValidScript>());
    });

    test(
        'a change round takes a written neutral day look and a staging answer '
        'with a blank opening', () async {
      final request = stagedRequest();
      final current =
          mapWrittenStory(readStory(answerOf('write_staged')), request).script;
      final answer = jsonDecode(jsonEncode(scriptAsAnswer(current, request)))
          as Map<String, Object?>;
      final second = (answer['scenes']! as List)[1] as Map;
      second['look'] = 'neutral day';
      answer['scenes'] = [second];
      answer['season'] = 'winter';
      answer['opening'] = '';
      final changed = await OpenRouterScriptAuthor(_Gateway([answer])).change(
          request, current, [const ChangeRequest('scene_2', 'Drinnen.')]);
      expect(changed.script.scenes[1].look.weather, LookIds.neutralWeather);
      expect(changed.script.scenes[1].look.time, LookIds.day);
      expect(changed.script.look.season, const LookId('winter'));
    });

    test(
        'a change round keeps the stored opening and scene transition when the '
        'words read the same', () async {
      final request = stagedRequest();
      final written =
          mapWrittenStory(readStory(answerOf('write_staged')), request).script;
      const iris = Change(
          kind: ChangeKind.iris,
          pace: ChangePace.slow,
          edge: ChangeEdge.dreamy,
          at: StagePoint(0.3, 0.6));
      final current = written.copyWith(
          opening: const Change(
              kind: ChangeKind.iris,
              pace: ChangePace.normal,
              at: StagePoint(0.2, 0.4)),
          scenes: [
            written.scenes[0],
            written.scenes[1].copyWith(transition: iris),
          ]);
      final answer = jsonDecode(jsonEncode(scriptAsAnswer(current, request)))
          as Map<String, Object?>;
      final second = (answer['scenes']! as List)[1] as Map;
      (second['steps'] as List).insert(
          0, {'action': 'say', 'who': 'narrator', 'text': 'Es wird still.'});
      answer['scenes'] = [second];
      final changed = await OpenRouterScriptAuthor(_Gateway([answer]))
          .change(request, current, [const ChangeRequest('scene_2', 'Ruhe.')]);
      expect(identical(changed.script.opening, current.opening), isTrue);
      expect(changed.script.scenes[1].transition, iris);
      expect(identical(changed.script.look, current.look), isTrue);
    });

    test(
        'a glow put out inside a together goes out as a step of its own and '
        'comes back out', () {
      final request = stagedRequest();
      final written =
          mapWrittenStory(readStory(answerOf('write_staged')), request).script;
      final group = TogetherStep(const [
        GlowStep(_mimi, strength: LookStrength.off),
        SayStep(RoleSpeaker(RoleId('hoppel')), 'Gute Nacht.'),
        WaitStep(Duration(seconds: 1)),
      ]);
      final current = written.copyWith(scenes: [
        written.scenes[0],
        written.scenes[1].copyWith(timeline: [group]),
      ]);
      final answer = jsonDecode(jsonEncode(scriptAsAnswer(current, request)))
          as Map<String, Object?>;
      final steps = ((answer['scenes']! as List)[1] as Map)['steps'] as List;
      expect(steps.first, containsPair('action', 'glow'));
      expect(steps.first, containsPair('strength', 'off'));
      expect((steps[1] as Map)['parts'], hasLength(2));
      final again = mapWrittenStory(readStory(answer), request).script;
      expect(again.scenes[1].timeline.first,
          const GlowStep(_mimi, strength: LookStrength.off));
    });

    test('a toolkit entry with a preset and settings is counted', () {
      final answer = answerOf('write_staged');
      final scene = (answer['scenes']! as List)[1] as Map;
      final entry = (scene['washes']! as List).single as Map;
      entry['preset'] = 'wash.sunsetSky';
      final (script: _, :mapped) =
          mapWrittenStory(readStory(answer), stagedRequest());
      expect(
          mapped.needs['toolkit settings beside a preset (the preset plays)'],
          1);
    });

    test('a light word outside the theater\'s kinds is an other light', () {
      expect(lightKindWord('lantern'), 'otherLight');
      expect(lightKindWord('other_light'), 'otherLight');
      expect(lightKindWord('window'), 'window');
      expect(
          describeLights([
            LightTags('lantern'),
            LightTags('other_light'),
          ]),
          'otherLight 1; otherLight 2');
    });
  });

  group('what the AI asked for (plan ai-wishes-and-test-stories)', () {
    Map<String, Object?> staged(
        void Function(Map<String, Object?> answer, Map<String, Object?> scene,
                List<Object?> steps)
            change) {
      final answer = answerOf('write_staged');
      final scene = (answer['scenes']! as List).first as Map<String, Object?>;
      change(answer, scene, scene['steps']! as List<Object?>);
      return answer;
    }

    Map<String, Object?> step(String action, String who, String text) => {
          'action': action,
          'who': who,
          'text': text,
          'x': 0,
          'y': 0,
          'side': 'none',
          'seconds': 0,
          'amount': 0,
          'to': '',
          'strength': 'normal',
          'parts': <Object?>[],
        };

    Future<AuthoredStory> write(List<Map<String, Object?>> answers) =>
        OpenRouterScriptAuthor(_Gateway([...answers])).write(stagedRequest());

    test('an unknown weather is asked for by its word, once', () async {
      final answer = staged((_, scene, __) => scene['look'] = 'aurora night');
      final story = await write([answer, answer]);
      expect(story.script.scenes.first.look.weather, const LookId('aurora'));
      expect(story.asked, [const AiWish(AiWishKind.weather, 'aurora')]);
    });

    test('a transition word the format lacks is asked for; needs unchanged',
        () async {
      final story = await write([
        staged(
            (_, scene, __) => scene['transition'] = 'fade normal paper glitter')
      ]);
      expect(story.sends, 1);
      expect(story.asked, [const AiWish(AiWishKind.transition, 'glitter')]);
      expect(story.needs, {'a transition word "glitter"': 1});
    });

    test('the cover colours day and sunset are words of the format (v6)',
        () async {
      final story = await write([
        staged(
            (_, scene, __) => scene['transition'] = 'fade normal paper sunset')
      ]);
      expect(story.asked, isEmpty);
      expect(story.needs, isEmpty);
    });

    test('a word of the story\'s texts is kept without its name', () async {
      // "und" is in the title and the lines; "hoppel" is a cast name.
      final story = await write([
        staged((_, scene, __) => scene['transition'] = 'fade normal paper und'),
      ]);
      expect(story.asked, [const AiWish(AiWishKind.transition, null)]);
      expect(story.needs, {'a transition word "und"': 1});

      final named = staged((_, scene, __) => scene['look'] = 'hoppel day');
      final cast = await write([named, named]);
      expect(cast.asked, [const AiWish(AiWishKind.weather, null)]);
    });

    test('a word of the family\'s prompt is kept without its name', () async {
      final answer = staged((_, scene, __) => scene['look'] = 'ballzauber day');
      final story = await OpenRouterScriptAuthor(_Gateway([answer, answer]))
          .write(stagedRequest(
              brief: meadowBrief(prompt: 'Hoppel und der Ballzauber.')));
      expect(story.asked, [const AiWish(AiWishKind.weather, null)]);
    });

    test('an effect without a kind is asked for without its text', () async {
      final story = await write([
        staged((_, __, steps) =>
            steps.add(step('effect', 'stage', 'ein hüpfender Hut'))),
      ]);
      expect(story.asked, [const AiWish(AiWishKind.effect, null)]);
      expect(story.needs['a stage effect the stage has no kind for'], 1);
    });

    test('an unknown action, story mood and story look are asked for',
        () async {
      final story = await write([
        staged((answer, __, steps) {
          answer['mood'] = 'sleepy';
          answer['look'] = 'pastel';
          steps.add(step('dance', 'hoppel', ''));
        }),
      ]);
      expect(
          story.asked,
          unorderedEquals(const [
            AiWish(AiWishKind.storyMood, 'sleepy'),
            AiWish(AiWishKind.storyLook, 'pastel'),
            AiWish(AiWishKind.action, 'dance'),
          ]));
    });

    test('ids the repair took away still count, once each', () async {
      final repaired = await write(
          [answerOf('write_unknown_look'), answerOf('write_staged')]);
      final kept = await write(
          [answerOf('write_unknown_look'), answerOf('write_unknown_look')]);
      const asked = [
        AiWish(AiWishKind.weather, 'sunnyish'),
        AiWish(AiWishKind.mood, 'grumpy'),
        AiWish(AiWishKind.wash, 'wash.rainbowSky'),
      ];
      expect(repaired.needs, isEmpty);
      expect(repaired.asked, unorderedEquals(asked));
      expect(kept.asked, unorderedEquals(asked));
    });

    test('a story without wishes asks for nothing', () async {
      expect((await write([answerOf('write_staged')])).asked, isEmpty);
    });
  });
}

/// A step comparable by value: a line as its speaker and text, any other step as it is.
Object _plain(TimelineStep step) => switch (step) {
      SayStep(:final speaker, :final text) => (
          speaker is RoleSpeaker ? speaker.role : 'narrator',
          text
        ),
      EnterStep(:final role, :final to) => ('enter', role, to),
      StageEffectStep(:final effect, :final target, :final variant) => (
          effect,
          target,
          variant
        ),
      _ => step,
    };
