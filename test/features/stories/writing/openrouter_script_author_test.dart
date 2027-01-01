// SPDX-License-Identifier: AGPL-3.0-or-later

// The writer's adapter (plan script-author, T3) on a fake gateway with answers in the writer's
// format (`test/fixtures/stories/llm/`, written by hand for the meadow fixtures: no child's
// drawing or story in them), on the gateway's one loop (plan provider-port): one send for a
// valid answer, one retry when it is cut off or unreadable, one repair round, own lines word for
// word with the writer's own repair, failures one to one, the repair and the own lines' repair
// in the estimate, the look and the mood, the end step, and the change round that keeps the
// scenes it doesn't touch.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show
        FixedAudience,
        FixedWordLists,
        WordLists,
        littlePreamble,
        parseWordList;
import 'package:kritzel_theater/features/stories/library/library.dart'
    show
        AnyoneSpeaks,
        FigureSpeaks,
        LineSpeaker,
        NarratorSpeaks,
        OneOfSpeaks,
        OwnLine,
        StoryAudience,
        StoryBrief;
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show StageSetId;
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../../ai_access/support.dart' show ScriptedGateway;
import 'writing_fixtures.dart';

Map<String, Object?> _answer(String name) =>
    jsonDecode(File('test/fixtures/stories/llm/$name.json').readAsStringSync())
        as Map<String, Object?>;

/// The real gateway with its one loop (plan provider-port, D3) on a provider that answers in
/// turn: a map is returned, an [AiFailure] thrown; each send costs 0.002 USD.
final class _FakeGateway extends ScriptedGateway {
  _FakeGateway(super.answers);
}

String _text(AiRequest request) =>
    request.parts.whereType<AiText>().map((t) => t.text).join();

void main() {
  test('a valid answer: one send, text only, mapped to format v3', () async {
    final gateway = _FakeGateway([_answer('write_valid')]);
    final story = await OpenRouterScriptAuthor(gateway).write(meadowRequest());

    expect(gateway.requests, hasLength(1));
    final request = gateway.requests.single;
    expect(request.slot, AiModelSlot.story);
    expect(request.parts, everyElement(isA<AiText>()));
    expect(request.instructions, contains(writeTask));
    expect(_text(request), contains('p1'));
    expect(_text(request), contains('Hoppel sucht seinen Ball.'));

    expect(story.sends, 1);
    expect(story.costUsd, 0.002);
    expect(story.model, 'meta/muse-ember-1.1');
    expect(story.title, 'Hoppel und der Ball');
    expect(story.language, 'de');
    expect(story.answer, _answer('write_valid'));
    expect(story.outline.map((o) => o.scene), ['scene_1', 'scene_2']);
    final script = story.script;
    expect(validateScript(script), isA<ValidScript>());
    expect(script.style, StoryStyle.crayon);
    expect(script.mood, StoryMood.cheerful);
    expect(script.cast.map((c) => (c.id.value, c.figure.id)),
        [('hoppel', 'rabbit'), ('mimi', 'cat')]);
    final [one, two] = script.scenes;
    expect(one.id, 'scene_1');
    expect((one.backdrop as ScreenBackdrop).screen.id, 'set1/a');
    expect((two.backdrop as ScreenBackdrop).screen.id, 'set1/b');
    // The rabbit starts at its placement's size on the meadow; the cat enters at its own.
    expect(one.onStage.single.scale, closeTo(0.8, 1e-9));
    final enter = one.timeline.whereType<EnterStep>().single;
    expect(enter.from, StageDirection.left);
    expect(enter.scale, closeTo(0.7, 1e-9));
    // The rain starts and ends inside the scene (Decision 15); a together group.
    expect(one.timeline.first, isA<StageEffectStep>());
    expect(one.timeline.whereType<StageEffectEnd>().single.effect,
        EffectIds.weatherRain);
    expect(one.timeline.last, isA<TogetherStep>());
    // The pan goes the way into screen 2; the rainbow stays a stage wish.
    expect((two.transition as Pan).toward, StageDirection.right);
    expect(two.stageWish, 'Ein Regenbogen am Himmel.');
    expect(two.timeline.whereType<FigureEffectStep>().single.effect,
        EffectIds.figureHop);
  });

  test(
      'the story says whose rules it was written under (plan audience-setting)',
      () async {
    final child =
        await OpenRouterScriptAuthor(_FakeGateway([_answer('write_valid')]))
            .write(meadowRequest());
    expect(child.audience, StoryAudience.child);
    expect(child.extraRules, isFalse);

    final gateway = ScriptedGateway([_answer('write_valid')],
        audience: FixedAudience(
            AudienceRules(AiAudience.teen, extraRules: 'No spiders.')));
    final teen = await OpenRouterScriptAuthor(gateway).write(meadowRequest());
    expect(
        gateway.requests.single.instructions,
        startsWith('You are part of a drawing and puppet theater app that a '
            'family uses together; the stories are for older children'));
    expect(teen.audience, StoryAudience.teen);
    expect(teen.extraRules, isTrue);

    final littleGateway = ScriptedGateway([_answer('write_valid')],
        audience: FixedAudience(AudienceRules(AiAudience.little)));
    final little =
        await OpenRouterScriptAuthor(littleGateway).write(meadowRequest());
    expect(littleGateway.requests.single.instructions,
        startsWith('$littlePreamble\n\n'));
    expect(little.audience, StoryAudience.little);
    expect(little.extraRules, isFalse);
  });

  test('an answer cut off at the cap or unreadable is asked once more',
      () async {
    final gateway =
        _FakeGateway([const AiInvalidOutput(), _answer('write_valid')]);
    final story = await OpenRouterScriptAuthor(gateway).write(meadowRequest());
    expect(story.sends, 2);
    expect(gateway.requests[0].instructions, gateway.requests[1].instructions);

    final twice = _FakeGateway([
      const AiInvalidOutput(),
      const AiInvalidOutput(),
      _answer('write_valid')
    ]);
    await expectLater(
        OpenRouterScriptAuthor(twice).write(meadowRequest()),
        throwsA(isA<AuthorAiFailed>().having(
            (f) => f.problem, 'problem', AuthorAiProblem.invalidOutput)));
    expect(twice.requests, hasLength(2));
  });

  test('an answer that breaks a rule gets one repair round', () async {
    final gateway =
        _FakeGateway([_answer('write_unknown_place'), _answer('write_valid')]);
    final story = await OpenRouterScriptAuthor(gateway).write(meadowRequest());
    expect(story.sends, 2);
    final repair = gateway.requests[1];
    expect(repair.instructions, contains(repairTask));
    expect(_text(repair), contains('unknown place "p9"'));
    expect(_text(repair), contains('"place":"p9"'));
    expect(story.script.scenes, hasLength(2));

    final still = _FakeGateway(
        [_answer('write_unknown_place'), _answer('write_unknown_place')]);
    await expectLater(
        OpenRouterScriptAuthor(still).write(meadowRequest()),
        throwsA(isA<AuthorInvalid>().having((i) => i.problems, 'problems',
            contains('scene 2: unknown place "p9"'))));
    expect(still.requests, hasLength(2));
  });

  test('the family\'s own lines are kept word for word or reported', () async {
    final request = meadowRequest(
        brief: meadowBrief(ownLines: const ['Hoppel: Wo ist nur mein Ball?']));
    final kept = _FakeGateway([_answer('write_valid')]);
    expect((await OpenRouterScriptAuthor(kept).write(request)).sends, 1);

    final lostRequest = meadowRequest(
        brief: meadowBrief(ownLines: const ['Mimi: Ich habe Hunger.']));
    final lost = _FakeGateway([_answer('write_valid'), _answer('write_valid')]);
    await expectLater(
        OpenRouterScriptAuthor(lost).write(lostRequest),
        throwsA(isA<AuthorOwnLinesLost>()
            .having((l) => l.lost.single.text, 'lost', 'Ich habe Hunger.')));
    expect(_text(lost.requests[1]), contains('"Ich habe Hunger."'));
  });

  test(
      'an own line said by somebody it was not given to is repaired once, '
      'then reported (ADR-0044)', () async {
    const text = 'Wo ist nur mein Ball?';
    StoryRequest given(LineSpeaker speaker) => meadowRequest(
        brief: StoryBrief(
            ownLines: [OwnLine(speaker, text)],
            stageSets: const [StageSetId('set1')],
            figures: const [FigureRef('cat')]));
    // The story says it by Hoppel (the rabbit): right for him, for one of him and the cat,
    // and for anyone.
    for (final speaker in [
      const FigureSpeaks('Hase', ref: FigureRef('rabbit')),
      OneOfSpeaks(const [
        FigureSpeaks('Mimi', ref: FigureRef('cat')),
        FigureSpeaks('Hoppel', ref: FigureRef('rabbit')),
      ]),
      const AnyoneSpeaks(),
    ]) {
      final kept = _FakeGateway([_answer('write_valid')]);
      expect(
          (await OpenRouterScriptAuthor(kept).write(given(speaker))).sends, 1,
          reason: '$speaker');
    }
    // Given to the cat or to the narrator: one repair, then reported with the story.
    for (final (speaker, saidBy) in [
      (const FigureSpeaks('Mimi', ref: FigureRef('cat')), 'Mimi'),
      (const NarratorSpeaks(), 'narrator'),
    ]) {
      final gateway =
          _FakeGateway([_answer('write_valid'), _answer('write_valid')]);
      await expectLater(
          OpenRouterScriptAuthor(gateway).write(given(speaker)),
          throwsA(isA<AuthorOwnLinesLost>()
              .having((l) => l.lost, 'lost', isEmpty)
              .having((l) => l.misgiven.single.text, 'misgiven', text)
              .having((l) => l.story, 'story', isNotNull)
              .having((l) => l.sends, 'sends', 2)));
      expect(
          _text(gateway.requests[1]),
          contains('the family\'s line "$text" is said by the wrong speaker: '
              'it is said by $saidBy'));
    }
  });

  test('failures come one to one and are never retried', () async {
    for (final (failure, problem) in [
      (const AiNoCredit(), AuthorAiProblem.noCredit),
      (const AiOffline(), AuthorAiProblem.offline),
      (const AiRateLimited(freeModelBusy: true), AuthorAiProblem.freeModelBusy),
      (const AiNoConsent(), AuthorAiProblem.noConsent),
    ]) {
      final gateway = _FakeGateway([failure]);
      await expectLater(
          OpenRouterScriptAuthor(gateway).write(meadowRequest()),
          throwsA(isA<AuthorAiFailed>()
              .having((f) => f.problem, 'problem', problem)));
      expect(gateway.requests, hasLength(1));
    }
  });

  test(
      'the estimate covers the sends of one tap: the gateway\'s repair, and '
      'the own lines\' repair when there are own lines (review B7)', () async {
    // Output only (16,000 tokens at 1e-7 USD): one send at most 0.0016 USD.
    final author = OpenRouterScriptAuthor(_FakeGateway([]));
    expect(
        await author.estimateCostUsd(meadowRequest()), closeTo(0.0032, 1e-12));
    expect(
        await author.estimateCostUsd(meadowRequest(
            brief: meadowBrief(ownLines: const ['Mimi: Ich habe Hunger.']))),
        closeTo(0.0048, 1e-12));
  });

  test(
      'the one-tap bound: the largest input, three sends, within the limits '
      '(plan one-tap-story)', () async {
    final gateway = _FakeGateway([]);
    final author = OpenRouterScriptAuthor(gateway);
    for (final language in ['de', 'en']) {
      expect(await author.maxCostUsd(language), closeTo(0.0048, 1e-12));
    }
    expect(gateway.requests, isEmpty, reason: 'only estimated');
  });

  test('without a look the effects are paper; a tone sets the mood', () async {
    final story =
        await OpenRouterScriptAuthor(_FakeGateway([_answer('write_no_look')]))
            .write(meadowRequest(brief: meadowBrief(tone: 'spooky')));
    expect(story.script.style, StoryStyle.paper);
    expect(story.script.mood, StoryMood.spookyButKind);
    expect(story.needs, contains('no look (paper played)'));
    // The answer keeps what it said.
    expect(story.answer['mood'], 'cheerful');
  });

  test(
      'the instructions ask for the end step, a look per scene and the '
      'staging rules, and fit the limits with the longest input', () {
    final instructions = storyInstructions(task: writeTask);
    expect(instructions, contains('write an "end" for it'));
    expect(instructions,
        contains('A scene\'s weather and time of day are its "look"'));
    expect(instructions, contains('the story is king'));
    expect(instructions, contains('an optional one only with a glow step'));
    expect(instructions, contains('"neutral" weather switches every look off'));
    expect(instructions, isNot(contains('curtain')));
    for (final task in [writeTask, changeTask, repairTask, repairChangeTask]) {
      expect(storyInstructions(task: task).length + maxStoryInputCharacters,
          lessThanOrEqualTo(maxTextCharacters),
          reason: task);
    }
  });

  test('a free-text effect that ends the rain becomes an end step', () {
    final answer = _answer('write_valid');
    final steps = ((answer['scenes']! as List).first as Map)['steps']! as List;
    steps[5] = {
      ...(steps[5] as Map),
      'action': 'effect',
      'text': 'the rain stops and the sun comes out',
    };
    final (:script, :mapped) =
        mapWrittenStory(readStory(answer), meadowRequest());
    final timeline = script.scenes.first.timeline;
    expect(timeline[5], isA<StageEffectEnd>());
    expect((timeline[5] as StageEffectEnd).effect, EffectIds.weatherRain);
    // Format 3 reads "the sun comes out" by the vocabulary: sunlight.
    expect(
        (timeline[6] as StageEffectStep).effect, const EffectId('light:sun'));
    expect(mapped.problems, isEmpty);
  });

  test('a change round keeps the scenes it doesn\'t touch', () async {
    final request = meadowRequest();
    final first =
        await OpenRouterScriptAuthor(_FakeGateway([_answer('write_valid')]))
            .write(request);
    final gateway = _FakeGateway([_answer('change_scene_2')]);
    final changed = await OpenRouterScriptAuthor(gateway).change(
        request,
        first.script,
        const [
          ChangeRequest('scene_2', 'Mimi soll den Ball finden.'),
          ChangeRequest(null, 'Am Ende spielen sie zu Hause.'),
        ],
        title: first.title);

    final sent = gateway.requests.single;
    expect(sent.instructions, contains(changeTask));
    expect(_text(sent), contains('Scene 2 (id "scene_2"): Mimi soll den Ball'));
    expect(_text(sent), contains('The whole story: Am Ende spielen'));
    expect(_text(sent), contains('"id":"scene_1"'));

    final scenes = changed.script.scenes;
    expect(scenes.map((s) => s.id), ['scene_1', 'scene_2', 'scene_3']);
    expect(identical(scenes[0], first.script.scenes[0]), isTrue);
    expect(
        scenes[1].timeline.whereType<SayStep>().single.text, 'Da liegt er ja!');
    expect(scenes[2].backdrop, isA<CanvasBackdrop>());
    expect(
        changed.outline.map((o) => o.scene), ['scene_1', 'scene_2', 'scene_3']);
    expect(validateScript(changed.script), isA<ValidScript>());
  });

  test('a change round blocks the words of the family\'s change texts',
      () async {
    // Plan ai-wishes-and-test-stories, review: a name only in a change text.
    final request = meadowRequest();
    final first =
        await OpenRouterScriptAuthor(_FakeGateway([_answer('write_valid')]))
            .write(request);
    Map<String, Object?> dancing() {
      final answer = _answer('change_scene_2');
      final scene = (answer['scenes']! as List).first as Map<String, Object?>;
      (scene['steps']! as List).add({
        'action': 'willi',
        'who': 'stage',
        'text': '',
        'x': 0,
        'y': 0,
        'side': 'none',
        'seconds': 0,
        'amount': 0,
        'parts': <Object?>[],
      });
      return answer;
    }

    Future<List<AiWish>> askedFor(String text) async =>
        (await OpenRouterScriptAuthor(_FakeGateway([dancing(), dancing()]))
                .change(request, first.script, [ChangeRequest(null, text)]))
            .asked;
    expect(await askedFor('Mehr Tanz!'),
        contains(const AiWish(AiWishKind.action, 'willi')));
    final blocked = await askedFor('Opa Willi soll tanzen');
    expect(blocked, contains(const AiWish(AiWishKind.action, null)));
    expect(blocked.map((w) => w.word), isNot(contains('willi')));
  });

  test('a change round keeps two new scenes with the same number', () async {
    final request = meadowRequest();
    final first =
        await OpenRouterScriptAuthor(_FakeGateway([_answer('write_valid')]))
            .write(request);
    final answer = _answer('change_scene_2');
    final scenes = [...answer['scenes']! as List<Object?>];
    answer['scenes'] = [...scenes, scenes.last];
    final changed = await OpenRouterScriptAuthor(_FakeGateway([answer]))
        .change(request, first.script, const [ChangeRequest(null, 'Mehr!')]);
    expect(changed.script.scenes.map((s) => s.id),
        ['scene_1', 'scene_2', 'scene_3', 'scene_4']);
    expect(changed.needs['a new scene outside the outline'], 1);
    expect(
        changed.outline.map((o) => o.scene), ['scene_1', 'scene_2', 'scene_3']);
  });

  test('a change round keeps a voice whose word the answer keeps', () async {
    final request = meadowRequest();
    final first =
        await OpenRouterScriptAuthor(_FakeGateway([_answer('write_valid')]))
            .write(request);
    const own = Voice(pitch: 1.1, speed: 0.9);
    final current = StoryScript(
      cast: [
        for (final c in first.script.cast)
          c.id.value == 'hoppel'
              ? CastMember(id: c.id, name: c.name, figure: c.figure, voice: own)
              : c,
      ],
      scenes: first.script.scenes,
      mood: first.script.mood,
      style: first.script.style,
    );
    final changed =
        await OpenRouterScriptAuthor(_FakeGateway([_answer('change_scene_2')]))
            .change(
                request, current, const [ChangeRequest('scene_2', 'Mehr!')]);
    // The answer says "high" for Hoppel, the word of pitch 1.1: the voice stays.
    expect(changed.script.cast.firstWhere((c) => c.id.value == 'hoppel').voice,
        same(own));
  });

  test('sizes go back over the figure a role plays in the scene', () {
    final request = meadowRequest();
    final answer = _answer('write_valid');
    final scene2 =
        (answer['scenes']! as List<Object?>)[1]! as Map<String, Object?>;
    final owl = request.aliasOf(const FigureRef('owl'))!;
    // Hoppel plays the owl in scene 2 and grows to twice its usual size.
    ((scene2['start']! as List<Object?>).first!
        as Map<String, Object?>)['figure'] = owl;
    (scene2['steps']! as List<Object?>).insert(0, {
      'action': 'grow',
      'who': 'hoppel',
      'text': '',
      'x': 0,
      'y': 0,
      'side': 'none',
      'seconds': 0,
      'amount': 2,
      'parts': <Object?>[],
    });
    final (:script, mapped: _) = mapWrittenStory(readStory(answer), request);
    final back = scriptAsAnswer(script, request);
    final steps = ((back['scenes']! as List<Object?>)[1]!
        as Map<String, Object?>)['steps']! as List<Object?>;
    final grow = steps
        .cast<Map<String, Object?>>()
        .firstWhere((s) => s['action'] == 'grow');
    expect(grow['amount'], 2);
  });

  test('a problem after an answer keeps the paid answer', () async {
    final still = _FakeGateway(
        [_answer('write_unknown_place'), _answer('write_unknown_place')]);
    await expectLater(
        OpenRouterScriptAuthor(still).write(meadowRequest()),
        throwsA(isA<AuthorInvalid>()
            .having((i) => i.answer?['title'], 'answer', isNotNull)
            .having((i) => i.costUsd, 'cost', closeTo(0.004, 1e-12))
            .having((i) => i.sends, 'sends', 2)));

    // The repair's own failure, with the paid answer kept (the gateway's `lastAnswer`).
    final failed =
        _FakeGateway([_answer('write_unknown_place'), const AiOffline()]);
    await expectLater(
        OpenRouterScriptAuthor(failed).write(meadowRequest()),
        throwsA(isA<AuthorAiFailed>()
            .having((f) => f.problem, 'problem', AuthorAiProblem.offline)
            .having((f) => f.answer, 'answer', isNotNull)
            // The paid first send's cost is kept (code review).
            .having((f) => f.costUsd, 'cost', closeTo(0.002, 1e-12))
            .having((f) => f.sends, 'sends', 2)));

    final lost = _FakeGateway([_answer('write_valid'), _answer('write_valid')]);
    await expectLater(
        OpenRouterScriptAuthor(lost).write(meadowRequest(
            brief: meadowBrief(ownLines: const ['Mimi: Ich habe Hunger.']))),
        throwsA(isA<AuthorOwnLinesLost>()
            .having((l) => l.story?.script.scenes, 'story', hasLength(2))
            .having((l) => l.sends, 'sends', 2)));
  });

  test(
      'a flagged answer that lost own lines is not offered; a flagged repair is counted',
      () async {
    // A made-up list: the answer fixtures' "Regenbogen" counts as a strong word.
    final words = FixedWordLists(
        WordLists(lists: [parseWordList('de', 'regenbogen\tstrong\n')]));
    final request = meadowRequest(
        brief: meadowBrief(ownLines: const ['Mimi: Ich habe Hunger.']));
    // The answer and its word retry both flagged, an own line lost: kept, but no story to show.
    final flagged = ScriptedGateway(
        [_answer('write_valid'), _answer('write_valid')],
        words: words);
    await expectLater(
        OpenRouterScriptAuthor(flagged).write(request),
        throwsA(isA<AuthorUnsuitableAnswer>()
            .having((a) => a.story, 'story', isNull)
            .having((a) => a.answer, 'answer', isNotNull)
            .having((a) => a.sends, 'sends', 2)));

    // A clean answer that lost the line; its repair and the repair's word retry flagged: the
    // first answer stays, every send and its cost counted, the lost line reported.
    final clean = jsonDecode(jsonEncode(_answer('write_valid'))
        .replaceAll('Regenbogen', 'Sonne')) as Map<String, Object?>;
    final repair = ScriptedGateway([
      clean,
      _answer('write_valid'),
      _answer('write_valid'),
    ], words: words);
    await expectLater(
        OpenRouterScriptAuthor(repair).write(request),
        throwsA(isA<AuthorOwnLinesLost>()
            .having((l) => l.sends, 'sends', 3)
            .having((l) => l.costUsd, 'cost', closeTo(0.006, 1e-12))
            .having(
                (l) => l.story?.needs.keys,
                'needs',
                contains(
                    'a repair answer not taken (the language check flagged it)'))));
  });

  test('a script goes back to the format unchanged', () async {
    final request = meadowRequest();
    final (:script, mapped: _) =
        mapWrittenStory(readStory(_answer('write_valid')), request);
    final once = scriptAsAnswer(script, request, title: 't');
    final (script: again, mapped: _) = mapWrittenStory(
        readStory(jsonDecode(jsonEncode(once)) as Map<String, Object?>),
        request);
    expect(scriptAsAnswer(again, request, title: 't'), once);
  });
}
