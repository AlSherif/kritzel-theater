// SPDX-License-Identifier: AGPL-3.0-or-later

// "Translate this story" (plan versions-and-translation, T3): the translator's adapter on a
// gateway (its one loop) with recorded answers (`test/fixtures/stories/llm/translate_*.json`, written by
// hand for the meadow story below: no child's story in them) — one send for a complete
// answer, a repair round for a missing id or a too long text, then the failure; failures one to
// one; the gateway's repair in the estimate (plan provider-port); and the use case that stores a new story based on the
// original, in the other language, without recordings.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show FixedAudience;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/library.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show StageSetId;
import 'package:kritzel_theater/features/stories/translation/data/translation_format.dart';
import 'package:kritzel_theater/features/stories/translation/data/openrouter_story_translator.dart';
import 'package:kritzel_theater/features/stories/translation/translation.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_format.dart'
    show askedLimits;
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';

import '../../editor/editor_fakes.dart';
import '../../ai_access/support.dart' show ScriptedGateway;

Map<String, Object?> _answer(String name) =>
    jsonDecode(File('test/fixtures/stories/llm/$name.json').readAsStringSync())
        as Map<String, Object?>;

/// Answers in turn: a map is returned, an [AiFailure] thrown.
/// The real gateway with its one loop (plan provider-port, D3), answering in turn.
final class _FakeGateway extends ScriptedGateway {
  _FakeGateway(super.answers)
      : super(costUsd: 0.0005, model: 'meta/muse-ember-1.1');
}

String _text(AiRequest request) =>
    request.parts.whereType<AiText>().map((t) => t.text).join();

const _hoppel = RoleId('hoppel');
const _igel = RoleId('igel');

/// A German meadow story: two roles, a line inside a together step, a recorded line and a
/// stage wish.
StoryScript meadowScript() => StoryScript(
      cast: const [
        CastMember(id: _hoppel, name: 'Hoppel', figure: FigureRef('rabbit')),
        CastMember(id: _igel, name: 'Igel', figure: FigureRef('hedgehog')),
      ],
      scenes: [
        Scene(
          id: 'meadow',
          onStage: const [
            Placement(role: _hoppel, at: StagePoint(0.3, 0.9)),
            Placement(role: _igel, at: StagePoint(0.7, 0.9)),
          ],
          timeline: [
            SayStep(const Narrator(),
                'An einem sonnigen Morgen findet Hoppel einen roten Ball.'),
            SayStep(const RoleSpeaker(_hoppel), 'Schau, Igel! Ein Ball!',
                recording: const ClipRef('rec-1')),
            const BounceStep(_hoppel),
            TogetherStep([
              const WiggleStep(_hoppel),
              SayStep(const RoleSpeaker(_igel), 'Lass uns zusammen spielen!'),
            ]),
          ],
          stageWish: 'Ein Regenbogen über der Wiese',
        ),
      ],
    );

Story meadowStory() => Story(
      id: const StoryId('orig'),
      title: 'Hoppel und der Ball',
      language: 'de',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
      tags: const ['wiese'],
      marks: const [
        SystemMark.sample,
        SystemMark('made-from-picture'),
        SystemMark('future-mark'),
      ],
      sources: const [DrawingRef('d1')],
      brief: StoryBrief(prompt: 'Hoppel findet einen Ball'),
      content: ScriptedStory(meadowScript()),
      extras: JsonExtras({'futureField': 1}),
    );

void main() {
  final texts = storyTexts(meadowScript());

  group('the adapter', () {
    test('a complete answer: one send, text only, every id', () async {
      final gateway = _FakeGateway([_answer('translate_complete')]);
      final result = await OpenRouterStoryTranslator(gateway)
          .translate(texts, 'Hoppel und der Ball', from: 'de', to: 'en');

      final request = gateway.requests.single;
      expect(request.slot, AiModelSlot.story);
      expect(request.parts, everyElement(isA<AiText>()));
      expect(request.instructions, contains('from German into English'));
      expect(request.instructions, contains(translateTask));
      expect(request.fieldLimits, translationFieldLimits);
      final input = jsonDecode(_text(request)) as Map<String, Object?>;
      expect(input['from'], 'de');
      expect(input['to'], 'en');
      expect((input['texts']! as List).map((t) => (t as Map)['id']),
          texts.map((t) => t.id));
      // Asked below the stored limits.
      for (final t in (input['texts']! as List).cast<Map<String, Object?>>()) {
        final kind = ScriptTextKind.values.byName(t['kind']! as String);
        expect(t['max'] as int, lessThan(kind.maxLength));
      }
      expect(result.title, 'Hoppel and the Ball');
      expect(result.texts['n1'], 'Hedgehog');
      expect(result.texts.keys, texts.map((t) => t.id));
      expect(result.sends, 1);
      expect(result.costUsd, 0.0005);
      expect(result.model, 'meta/muse-ember-1.1');
      expect(result.answer, _answer('translate_complete'));
    });

    test('a missing id goes to one repair round; an unknown id is ignored',
        () async {
      final gateway = _FakeGateway(
          [_answer('translate_missing'), _answer('translate_complete')]);
      final result = await OpenRouterStoryTranslator(gateway)
          .translate(texts, 'Hoppel und der Ball', from: 'de', to: 'en');
      expect(gateway.requests, hasLength(2));
      final repair = gateway.requests.last;
      expect(repair.instructions, contains(repairTranslationTask));
      expect(_text(repair), contains('the text "s0.t1" is missing or empty'));
      expect(_text(repair).split('Problems:').last, isNot(contains('s9.t9')));
      expect(result.sends, 2);
      expect(result.costUsd, closeTo(0.001, 1e-12));
      expect(result.texts.keys, texts.map((t) => t.id));
    });

    test('a story without a title needs none back', () async {
      final answer = _answer('translate_complete')..['title'] = '';
      final gateway = _FakeGateway([answer]);
      final result = await OpenRouterStoryTranslator(gateway)
          .translate(texts, '', from: 'de', to: 'en');
      expect(gateway.requests, hasLength(1));
      expect(result.title, '');
      expect(result.texts.keys, texts.map((t) => t.id));
    });

    test('a too long name is repaired; still too long, the translation fails',
        () async {
      Map<String, Object?> tooLong() {
        final answer = _answer('translate_complete');
        (answer['texts']! as List)[1] = {
          'id': 'n1',
          'text': 'H' * (ScriptLimits.maxNameLength + 1),
        };
        return answer;
      }

      final fixed = _FakeGateway([tooLong(), _answer('translate_complete')]);
      final result = await OpenRouterStoryTranslator(fixed)
          .translate(texts, 'Hoppel und der Ball', from: 'de', to: 'en');
      expect(_text(fixed.requests.last),
          contains('the text "n1" is too long (at most 30 characters)'));
      expect(result.texts['n1'], 'Hedgehog');

      final broken = _FakeGateway([tooLong(), tooLong()]);
      final failure = await OpenRouterStoryTranslator(broken)
          .translate(texts, 'Hoppel und der Ball', from: 'de', to: 'en')
          .then<Object>((r) => r, onError: (Object e) => e);
      expect(failure, isA<TranslationInvalid>());
      failure as TranslationInvalid;
      expect(failure.problems.single, contains('"n1" is too long'));
      expect(failure.sends, 2);
      expect(failure.costUsd, closeTo(0.001, 1e-12));
      expect(failure.answer, tooLong());
    });

    test('a cut-off answer is retried once; failures map one to one', () async {
      final retried = _FakeGateway(
          [const AiInvalidOutput(), _answer('translate_complete')]);
      final result = await OpenRouterStoryTranslator(retried)
          .translate(texts, 'T', from: 'de', to: 'en');
      expect(result.sends, 2);

      for (final (failure, problem) in [
        (const AiNoCredit(), TranslationAiProblem.noCredit),
        (const AiOffline(), TranslationAiProblem.offline),
        (
          const AiRateLimited(freeModelBusy: true),
          TranslationAiProblem.freeModelBusy
        ),
        (const AiNoConsent(), TranslationAiProblem.noConsent),
        (const AiNotConnected(), TranslationAiProblem.notConnected),
        (const AiInvalidKey(), TranslationAiProblem.invalidKey),
        (const AiRateLimited(), TranslationAiProblem.rateLimited),
        (
          const AiProviderUnavailable(),
          TranslationAiProblem.providerUnavailable
        ),
        (const AiModelUnsupported(), TranslationAiProblem.modelUnsupported),
      ]) {
        final gateway = _FakeGateway([failure]);
        final error = await OpenRouterStoryTranslator(gateway)
            .translate(texts, 'T', from: 'de', to: 'en')
            .then<Object>((r) => r, onError: (Object e) => e);
        expect((error as TranslationAiFailed).problem, problem);
      }
      final twice =
          _FakeGateway([const AiInvalidOutput(), const AiInvalidOutput()]);
      final error = await OpenRouterStoryTranslator(twice)
          .translate(texts, 'T', from: 'de', to: 'en')
          .then<Object>((r) => r, onError: (Object e) => e);
      expect((error as TranslationAiFailed).problem,
          TranslationAiProblem.invalidOutput);
      expect(error.sends, 2);
    });

    test('the screen finds every problem\'s message by its name', () {
      expect([for (final p in TranslationAiProblem.values) p.name],
          [for (final p in AiProblem.values) p.name]);
    });

    test('words in the request are refused with their places', () async {
      final error = await OpenRouterStoryTranslator(_FakeGateway([
        AiUnsuitableInput([
          InputFinding(const AiTextOrigin(SentTextKind.storyLine, 's0.t1'),
              const ['zonk']),
        ], audience: AiAudience.child),
      ]))
          .translate(texts, 'T', from: 'de', to: 'en')
          .then<Object>((r) => r, onError: (Object e) => e);
      error as TranslationUnsuitableRequest;
      expect(error.audience, 'child');
      final finding = error.findings.single;
      expect((finding.kind, finding.ref), (SentTextKind.storyLine, 's0.t1'));
      expect(finding.words, ['zonk']);
    });

    test('a short text is asked for at the writer\'s length', () {
      for (final (kind, field) in [
        (ScriptTextKind.name, 'name'),
        (ScriptTextKind.line, 'narration'),
        (ScriptTextKind.stageWish, 'stageWish'),
      ]) {
        expect(askedLimitOf(kind, 'x'), askedLimits[field], reason: field);
      }
      expect(askedTitleLimitOf('x'), askedLimits['title']);
    });

    test(
        'the estimate counts the repair (two sends of 8,000 output tokens at '
        '1e-7 USD); too long a story sends nothing', () async {
      final gateway = _FakeGateway([]);
      final translator = OpenRouterStoryTranslator(gateway);
      expect(await translator.estimateCostUsd(texts, 'T', from: 'de', to: 'en'),
          closeTo(0.0016, 1e-12));
      final huge = [
        for (var i = 0; i < 12; i++)
          ScriptText('s0.t$i', ScriptTextKind.line, 'x' * 1990),
      ];
      expect(await translator.estimateCostUsd(huge, 'T', from: 'de', to: 'en'),
          isNull);
      expect(() => translator.translate(huge, 'T', from: 'de', to: 'en'),
          throwsA(isA<TranslationTooLong>()));
      expect(gateway.requests, isEmpty);
    });
  });

  group('the use case', () {
    late FakeStoryLibrary library;
    setUp(() {
      library = FakeStoryLibrary()
        ..storiesById[meadowStory().id] = meadowStory();
    });

    TranslateStory translateWith(List<Object> answers) => TranslateStory(
          library: library,
          translator: OpenRouterStoryTranslator(_FakeGateway(answers)),
          newId: () => const StoryId('copy'),
          now: () => DateTime.utc(2026, 12, 21, 10),
        );

    test(
        'stores a new story based on the original in the other language, '
        'without recordings', () async {
      final translated = await translateWith([_answer('translate_complete')])
          .call(const StoryId('orig'));

      expect(translated.id, const StoryId('copy'));
      expect(translated.basedOn, const StoryId('orig'));
      expect(translated.language, 'en');
      expect(translated.title, 'Hoppel and the Ball');
      expect(translated.createdAt, DateTime.utc(2026, 12, 21, 10));
      // The draft mark; the original's other marks (unknown ones included), no sample mark.
      expect(translated.marks.map((m) => m.name).toSet(),
          {'draft', 'made-from-picture', 'future-mark'});
      expect(translated.origin, ResourceOrigin.madeHere);
      expect(translated.brief!.prompt, 'Hoppel findet einen Ball');
      expect(translated.sources, const [DrawingRef('d1')]);
      expect(translated.tags, const ['wiese']);
      expect(translated.extras, JsonExtras({'futureField': 1}));
      final script = switch (translated.content) {
        ScriptedStory(:final script) => script,
      };
      expect(script.cast.map((c) => (c.id, c.name, c.figure)), [
        (_hoppel, 'Hoppel', const FigureRef('rabbit')),
        (_igel, 'Hedgehog', const FigureRef('hedgehog')),
      ]);
      final lines = linesWithPaths(script.scenes.single);
      expect(lines.map((l) => l.line.text), [
        'One sunny morning Hoppel finds a red ball.',
        'Look, Hedgehog! A ball!',
        "Let's play together!",
      ]);
      expect(lines.map((l) => l.line.recording), everyElement(isNull));
      expect(script.scenes.single.stageWish, 'A rainbow over the meadow');
      expect(script.scenes.single.timeline[2], isA<BounceStep>());
      // Stored; the original is unchanged.
      expect(library.storiesById[const StoryId('copy')], same(translated));
      final original = library.storiesById[const StoryId('orig')]!;
      expect(original.language, 'de');
      expect(
          linesWithPaths(switch (original.content) {
            ScriptedStory(:final script) => script,
          }
                  .scenes
                  .single)[1]
              .line
              .recording,
          const ClipRef('rec-1'));
    });

    test(
        'the translation is for the audience it was written under, with the '
        'extra rules\' mark only when they were in force (plan '
        'audience-setting, Decision 5)', () async {
      library.storiesById[const StoryId('orig')] =
          meadowStory().copyWith(audience: StoryAudience.adult, marks: [
        ...meadowStory().marks,
        StoryMarks.extraAudienceRules,
      ]);
      final child = await translateWith([_answer('translate_complete')])
          .call(const StoryId('orig'));
      expect(child.audience, StoryAudience.child);
      expect(child.marks, isNot(contains(StoryMarks.extraAudienceRules)));

      library.storiesById[const StoryId('orig')] = meadowStory();
      final teen = await TranslateStory(
        library: library,
        translator: OpenRouterStoryTranslator(ScriptedGateway(
            [_answer('translate_complete')],
            audience: FixedAudience(
                AudienceRules(AiAudience.teen, extraRules: 'Rhymes.')))),
        newId: () => const StoryId('copy2'),
      ).call(const StoryId('orig'));
      expect(teen.audience, StoryAudience.teen);
      expect(teen.marks, contains(StoryMarks.extraAudienceRules));
      expect(teen.marks, contains(SystemMark.draft));
      // The original keeps its own.
      expect(library.storiesById[const StoryId('orig')]!.audience,
          StoryAudience.child);

      // Under the little ones' rules: a translation for the little ones.
      final little = await TranslateStory(
        library: library,
        translator: OpenRouterStoryTranslator(ScriptedGateway(
            [_answer('translate_complete')],
            audience: FixedAudience(AudienceRules(AiAudience.little)))),
        newId: () => const StoryId('copy3'),
      ).call(const StoryId('orig'));
      expect(little.audience, StoryAudience.little);
    });

    test('the brief keeps the wish but not the original\'s own lines',
        () async {
      library.storiesById[const StoryId('orig')] = meadowStory().copyWith(
          brief: () => StoryBrief(
              prompt: 'Hoppel findet einen Ball',
              ownLines: parseOwnLines('Hoppel: Schau, Igel! Ein Ball!'),
              tone: 'funny',
              stageSets: const [StageSetId('wiese')]));
      final translated = await translateWith([_answer('translate_complete')])
          .call(const StoryId('orig'));
      final brief = translated.brief!;
      expect(brief.ownLines, isEmpty);
      expect((brief.prompt, brief.tone), ('Hoppel findet einen Ball', 'funny'));
      expect(brief.stageSets, const [StageSetId('wiese')]);
    });

    test('an untitled story keeps its empty title', () async {
      library.storiesById[const StoryId('orig')] =
          meadowStory().copyWith(title: '');
      final translated =
          await translateWith([_answer('translate_complete')..['title'] = ''])
              .call(const StoryId('orig'));
      expect(translated.title, '');
    });

    test('an English story is translated into German', () async {
      library.storiesById[const StoryId('orig')] =
          meadowStory().copyWith(language: 'en');
      final translate = translateWith([_answer('translate_complete')]);
      final translated = await translate(const StoryId('orig'));
      expect(translated.language, 'de');
      expect(translationTargetOf('en'), 'de');
      expect(translationTargetOf('de'), 'en');
    });

    test('a translator failure stores nothing', () async {
      final translate = translateWith([const AiOffline()]);
      await expectLater(translate(const StoryId('orig')),
          throwsA(isA<TranslationAiFailed>()));
      expect(library.storiesById.keys, [const StoryId('orig')]);
    });

    test('a refused save keeps the translation for another try', () async {
      library.failSave = StateError('disk full');
      final translate = translateWith([_answer('translate_complete')]);
      final error = await translate(const StoryId('orig'))
          .then<Object>((r) => r, onError: (Object e) => e);
      expect(error, isA<TranslationNotStored>());
      library.failSave = null;
      final kept =
          await translate.keep((error as TranslationNotStored).translation);
      expect(kept.language, 'en');
      expect(library.storiesById, contains(const StoryId('copy')));
    });

    test('the estimate asks the translator for the story\'s texts', () async {
      final translate = translateWith([]);
      expect(await translate.estimate(meadowStory()), closeTo(0.0016, 1e-12));
    });
  });

  test('the writer asks for role names in the story\'s language', () {
    expect(storyInstructions(task: writeTask),
        contains('in the story\'s language'));
  });
}
