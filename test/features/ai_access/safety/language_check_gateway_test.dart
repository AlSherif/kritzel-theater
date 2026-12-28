// SPDX-License-Identifier: AGPL-3.0-or-later

// The gateway's language check (plan language-check, T2; plan story-audiences): for the little
// ones, kids and (crude sexual words and slurs only) teens the whole outgoing package first (labelled texts, the extra rules, the complete text as a backstop),
// before consent, key and limits, with nothing sent or spent; the findings carry the origins and
// a backstop word inside a labelled text is reported once; the device's fine words are skipped;
// grown-ups are not checked; an answer with words gets exactly one retry (counted by the estimate
// and the spend), a second hit returns AiUnsuitableContent with the answer kept.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/cost_gate.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';

import '../support.dart';

const _model = 'paid/model';

final _lists = WordLists(lists: [
  parseWordList('de',
      'mist*\tstrong\nblöd\tmild\nhetzwort*\tslur\nschmuddelwort\tsexual\n'),
  parseWordList('en', 'darn\tmild\n'),
], allow: [
  'mistel'
]);

AiModelInfo _info() => const AiModelInfo(
      id: _model,
      name: _model,
      takesImages: true,
      structuredOutputs: true,
      jsonMode: true,
      promptUsdPerToken: 1e-6,
      completionUsdPerToken: 1e-5,
    );

AiRequest _request(
        {String instructions = 'Write a story.',
        String text = 'The family asks for: a dragon.',
        List<AiTextPart> outgoing = const [],
        AnswerCheck? check}) =>
    AiRequest(
      slot: AiModelSlot.story,
      instructions: instructions,
      parts: [AiText(text)],
      schemaName: 'story',
      jsonSchema: const {
        'type': 'object',
        'properties': {
          'text': {'type': 'string'}
        },
        'required': ['text'],
        'additionalProperties': false,
      },
      maxOutputTokens: 1000,
      outgoingText: outgoing,
      check: check,
    );

final class _Spend implements CostGateStore {
  final added = <double>[];

  @override
  Future<void> addSpent(double costUsd) async => added.add(costUsd);

  @override
  Future<CostGate> gate() async => const CostGate();

  @override
  Future<void> saveGate(CostGate gate) async {}

  @override
  Future<double> spentToday() async => added.fold<double>(0, (a, b) => a + b);
}

final class _Fine implements FineWords {
  _Fine(this.words);

  final List<String> words;

  @override
  Future<List<String>> read() async => words;

  @override
  Future<void> add(String word) async => words.add(word);

  @override
  Future<void> remove(String word) async => words.remove(word);
}

final class _CountingConsent implements ConsentCheck {
  var asked = 0;

  @override
  Future<bool> hasCurrentConsent() async {
    asked++;
    return true;
  }
}

void main() {
  late FakeProvider provider;
  late _Spend spend;
  late _CountingConsent consent;
  late MemoryKeyStore keys;

  PolicyGateway gateway(
          {AiAudience audience = AiAudience.child,
          String? extraRules,
          List<String> fine = const []}) =>
      PolicyGateway(
        consent: consent,
        keys: keys,
        models: const FixedModels(_model),
        provider: provider,
        costs: spend,
        audience:
            FixedAudience(AudienceRules(audience, extraRules: extraRules)),
        words: FixedWordLists(_lists),
        fineWords: _Fine([...fine]),
      );

  setUp(() {
    provider = FakeProvider(costUsd: 0.01, list: [_info()]);
    spend = _Spend();
    consent = _CountingConsent();
    keys = MemoryKeyStore('sk');
  });

  group('the outgoing package', () {
    test('a hit blocks before consent, key and limits; nothing sent or spent',
        () async {
      final request = _request(
          text: 'The family asks for: so ein Mist. ${'x' * 30000}',
          outgoing: const [
            AiTextPart('so ein Mist', AiTextOrigin('prompt')),
          ]);
      await expectLater(
          gateway().complete(request),
          throwsA(isA<AiUnsuitableInput>()
              .having((f) => f.audience, 'audience', AiAudience.child)
              .having((f) => f.findings.single.origin, 'origin',
                  const AiTextOrigin('prompt'))
              .having((f) => f.findings.single.words, 'words', ['Mist']).having(
                  (f) => f.sends, 'sends', 0)));
      expect(consent.asked, 0);
      expect(keys.reads, 0);
      expect(provider.requests, isEmpty);
      expect(spend.added, isEmpty);
    });

    test('each labelled text with its origin, in order; words once', () async {
      final request = _request(
          text: 'Figures: Mistkäfer. Lines: blöd, blöd. Idea: darn.',
          outgoing: const [
            AiTextPart('Mistkäfer', AiTextOrigin('figureName', 'f1')),
            AiTextPart('blöd, blöd', AiTextOrigin('ownLine', '0')),
            AiTextPart('a dragon', AiTextOrigin('prompt')),
            AiTextPart('darn', AiTextOrigin('ownLine', '1')),
          ]);
      try {
        await gateway().complete(request);
        fail('not blocked');
      } on AiUnsuitableInput catch (failure) {
        expect([
          for (final f in failure.findings) '${f.origin} ${f.words}'
        ], [
          'figureName:f1 [Mistkäfer]',
          'ownLine:0 [blöd]',
          'ownLine:1 [darn]',
        ]);
        expect(failure.words, ['Mistkäfer', 'blöd', 'darn']);
      }
    });

    test('the extra rules carry their own origin', () async {
      try {
        await gateway(extraRules: 'Never say darn.').complete(_request());
        fail('not blocked');
      } on AiUnsuitableInput catch (failure) {
        expect(failure.findings.single.origin, AiTextOrigin.extraRules);
        expect(failure.findings.single.words, ['darn']);
      }
    });

    test('the backstop: a word outside every labelled text is unlabelled',
        () async {
      try {
        await gateway().complete(_request(
            instructions: 'Write a darn story.',
            text: 'Idea: Mist',
            outgoing: const [AiTextPart('Mist', AiTextOrigin('prompt'))]));
        fail('not blocked');
      } on AiUnsuitableInput catch (failure) {
        expect([for (final f in failure.findings) '${f.origin} ${f.words}'],
            ['prompt [Mist]', 'unlabelled [darn]']);
      }
    });

    test('a backstop word inside a labelled text is reported once', () async {
      try {
        await gateway().complete(_request(
            text: '{"line":"so ein Mist"}',
            outgoing: const [
              AiTextPart('so ein Mist', AiTextOrigin('storyLine', 's0.t1'))
            ]));
        fail('not blocked');
      } on AiUnsuitableInput catch (failure) {
        expect(failure.findings, hasLength(1));
        expect(failure.findings.single.origin.kind, 'storyLine');
      }
    });

    test('teens: mild and strong words pass, a sexual word and a slur block',
        () async {
      await expectLater(
          gateway(audience: AiAudience.teen)
              .complete(_request(text: 'so ein Schmuddelwort')),
          throwsA(isA<AiUnsuitableInput>()
              .having((f) => f.audience, 'audience', AiAudience.teen)));
      expect(
          (await gateway(audience: AiAudience.adult)
                  .complete(_request(text: 'so ein Schmuddelwort')))
              .sends,
          1);
      final result = await gateway(audience: AiAudience.teen).complete(_request(
          text: 'blöd darn Mist',
          outgoing: const [AiTextPart('blöd darn Mist', AiTextOrigin('p'))]));
      expect(result.sends, 1);
      await expectLater(
          gateway(audience: AiAudience.teen)
              .complete(_request(text: 'so ein Hetzwort')),
          throwsA(isA<AiUnsuitableInput>()
              .having((f) => f.audience, 'audience', AiAudience.teen)));
    });

    test('the little ones are checked like kids', () async {
      for (final text in ['blöd', 'Mist', 'Hetzwort']) {
        await expectLater(
            gateway(audience: AiAudience.little).complete(_request(text: text)),
            throwsA(isA<AiUnsuitableInput>()
                .having((f) => f.audience, 'audience', AiAudience.little)),
            reason: text);
      }
      expect(provider.requests, isEmpty);
    });

    test('grown-ups are not checked', () async {
      final result = await gateway(audience: AiAudience.adult)
          .complete(_request(text: 'Mist darn blöd'));
      expect(result.json, {'ok': true});
    });

    test('the device\'s fine words are skipped', () async {
      final result = await gateway(fine: ['Mistkäfer']).complete(_request(
          text: 'Mistkäfer',
          outgoing: const [
            AiTextPart('Mistkäfer', AiTextOrigin('figureName'))
          ]));
      expect(result.sends, 1);
    });

    test('a false friend never matches', () async {
      final result = await gateway().complete(_request(text: 'Die Mistel.'));
      expect(result.sends, 1);
    });
  });

  group('the answer', () {
    test('clean: one send, nothing flagged', () async {
      provider.answer = {'text': 'A kind dragon.'};
      final result = await gateway().complete(_request());
      expect(result.sends, 1);
      expect(result.flaggedAnswer, isNull);
    });

    test('a hit gets exactly one retry naming the words; the clean retry wins',
        () async {
      provider.script.addAll([
        {
          'text': 'So ein Mist!',
          'list': ['darn']
        },
        {'text': 'Oh dear!'},
      ]);
      final result = await gateway().complete(_request());
      expect(result.json, {'text': 'Oh dear!'});
      expect(result.sends, 2);
      expect(result.flaggedAnswer, {
        'text': 'So ein Mist!',
        'list': ['darn']
      });
      expect(result.flaggedWords, ['Mist', 'darn']);
      expect(result.usage.costUsd, closeTo(0.02, 1e-12));
      expect(spend.added, [0.01, 0.01]);
      final retry = provider.requests.last.parts.whereType<AiText>().last.text;
      expect(retry, contains('not suitable for young children'));
      expect(retry, contains('"Mist", "darn"'));
      // The checked package goes again unchanged, the words after it.
      expect(provider.requests.last.parts.first, isA<AiText>());
      expect((provider.requests.last.parts.first as AiText).text,
          'The family asks for: a dragon.');
    });

    test('teens: a strong word in the answer gets no retry', () async {
      provider.answer = {'text': 'Mist'};
      final result =
          await gateway(audience: AiAudience.teen).complete(_request());
      expect(result.sends, 1);
      expect(result.json, {'text': 'Mist'});
    });

    test('teens: a slur gets the retry, which names teens', () async {
      provider.script.addAll([
        {'text': 'Hetzwort'},
        {'text': 'ok'},
      ]);
      await gateway(audience: AiAudience.teen).complete(_request());
      expect(provider.requests.last.parts.whereType<AiText>().last.text,
          contains('not suitable for teens: "Hetzwort"'));
    });

    test('the little ones: the retry names very young children', () async {
      provider.script.addAll([
        {'text': 'Mist'},
        {'text': 'ok'},
      ]);
      await gateway(audience: AiAudience.little).complete(_request());
      expect(provider.requests.last.parts.whereType<AiText>().last.text,
          contains('not suitable for very young children: "Mist"'));
    });

    test('a second hit: AiUnsuitableContent with the answer kept', () async {
      provider.script.addAll([
        {'text': 'Mist'},
        {'text': 'darn'},
      ]);
      try {
        await gateway().complete(_request());
        fail('not flagged');
      } on AiUnsuitableContent catch (failure) {
        expect(failure.words, ['darn']);
        expect(failure.result.json, {'text': 'darn'});
        expect(failure.otherAnswer, {'text': 'Mist'});
        expect(failure.result.flaggedAnswer, {'text': 'Mist'});
        expect(failure.sends, 2);
        expect(failure.result.audience, AiAudience.child);
      }
      expect(provider.requests, hasLength(2));
    });

    test('a retry that the consumer\'s check blocks keeps the first answer',
        () async {
      provider.script.addAll([
        {'text': 'Mist'},
        {'broken': true},
      ]);
      try {
        await gateway().complete(_request(
            check: (answer) => answer.containsKey('text')
                ? AnswerVerdict.passed
                : const AnswerVerdict(problems: ['no text'])));
        fail('not flagged');
      } on AiUnsuitableContent catch (failure) {
        expect(failure.result.json, {'text': 'Mist'});
        expect(failure.otherAnswer, {'broken': true});
      }
    });

    test('a failed retry keeps the first answer', () async {
      provider.script.addAll([
        {'text': 'Mist'},
        const AiOffline(),
      ]);
      try {
        await gateway().complete(_request());
        fail('not flagged');
      } on AiUnsuitableContent catch (failure) {
        expect(failure.result.json, {'text': 'Mist'});
        expect(failure.sends, 2);
      }
    });

    test('with a check: send, repair and word retry, at most three', () async {
      provider.script.addAll([
        {'no': 1},
        {'text': 'Mist'},
        {'text': 'fine'},
      ]);
      final result = await gateway().complete(_request(
          check: (answer) => answer.containsKey('text')
              ? AnswerVerdict.passed
              : const AnswerVerdict(problems: ['no text'])));
      expect(result.json, {'text': 'fine'});
      expect(result.sends, 3);
      expect(spend.added, hasLength(3));
    });

    test('grown-ups get no retry', () async {
      provider.answer = {'text': 'Mist'};
      final result =
          await gateway(audience: AiAudience.adult).complete(_request());
      expect(result.sends, 1);
    });
  });

  test('the estimate counts the word retry for a checked audience', () async {
    // The same audience's rules without lists: no word retry.
    final unchecked = PolicyGateway(
        consent: consent,
        keys: keys,
        models: const FixedModels(_model),
        provider: provider);
    final single = (await unchecked.estimate(_request()))!;
    final child = (await gateway().estimate(_request()))!;
    expect(child.maxUsd, closeTo(2 * single.maxUsd, 1e-12));
    final repairOnly = (await unchecked
        .estimate(_request(check: (_) => AnswerVerdict.passed)))!;
    final all = (await gateway()
        .estimate(_request(check: (_) => AnswerVerdict.passed)))!;
    expect(all.maxUsd - repairOnly.maxUsd, closeTo(single.maxUsd, 1e-12));
    // Grown-ups: no word retry.
    final adult =
        (await gateway(audience: AiAudience.adult).estimate(_request()))!;
    expect(adult.maxUsd, lessThan(child.maxUsd / 1.5));
  });

  test('without lists the gateway checks nothing and estimates as before',
      () async {
    final plain = PolicyGateway(
        consent: consent,
        keys: keys,
        models: const FixedModels(_model),
        provider: provider);
    provider.answer = {'text': 'Mist'};
    expect((await plain.complete(_request(text: 'Mist'))).sends, 1);
  });
}
