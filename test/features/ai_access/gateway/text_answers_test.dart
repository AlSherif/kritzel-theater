// SPDX-License-Identifier: AGPL-3.0-or-later

// Plain-text answers and the slot `writer` (plan writer-slot, ADR-0038 decision 5): a text
// request takes the gateway's one path. The word check of the outgoing package, consent and the
// key come first in the same order as for a structured request; the audience's preamble goes
// first in the system message; the sent body asks for no format and keeps `data_collection: deny`;
// a cut-off text is asked once more, a text over its cap once for a shorter one and then refused
// (never cut); the answer's word check retries once; the estimate counts the possible resend.

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/output_check.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/free_models.dart';

import '../support.dart';

const _model = 'text/model';

final _lists = WordLists(lists: [
  parseWordList('de', 'mist*\tstrong\n'),
  parseWordList('en', 'darn\tmild\n'),
]);

/// A model that takes text and gives text only: no structured outputs, no JSON mode.
AiModelInfo _textOnly({String id = _model, int? context}) => AiModelInfo(
      id: id,
      name: id,
      takesImages: false,
      structuredOutputs: false,
      contextTokens: context,
      promptUsdPerToken: 1e-6,
      completionUsdPerToken: 1e-5,
    );

AiRequest _text(
        {String instructions = 'Write the play.',
        String part = 'The family asks for: a dragon.',
        int maxAnswerCharacters = 40,
        int maxOutputTokens = 1000,
        TextCheck? check,
        TextRepair? repair,
        List<AiTextPart> outgoing = const []}) =>
    AiRequest.text(
      slot: AiModelSlot.writer,
      instructions: instructions,
      parts: [AiText(part)],
      maxOutputTokens: maxOutputTokens,
      maxAnswerCharacters: maxAnswerCharacters,
      check: check,
      repair: repair,
      outgoingText: outgoing,
    );

/// Records the order in which the gateway asks its ports.
final class _Trail {
  final steps = <String>[];
}

final class _Consent implements ConsentCheck {
  _Consent(this.trail, {this.given = true});

  final _Trail trail;
  final bool given;

  @override
  Future<bool> hasCurrentConsent() async {
    trail.steps.add('consent');
    return given;
  }
}

final class _Keys implements KeyStore {
  _Keys(this.trail, [this.key]);

  final _Trail trail;
  final String? key;

  @override
  Future<String?> read() async {
    trail.steps.add('key');
    return key;
  }

  @override
  Future<void> write(String key) async {}

  @override
  Future<void> delete() async {}
}

void main() {
  late FakeProvider provider;

  PolicyGateway gateway(
          {AiAudience audience = AiAudience.child,
          ConsentCheck consent = const FixedConsent(true),
          KeyStore? keys,
          WordListSource? words}) =>
      PolicyGateway(
        consent: consent,
        keys: keys ?? MemoryKeyStore('sk'),
        models: const FixedModels(_model),
        provider: provider,
        audience: FixedAudience(AudienceRules(audience)),
        words: words,
      );

  setUp(() {
    provider = FakeProvider(costUsd: 0.01, list: [_textOnly()]);
  });

  group('the request', () {
    test('a text request has no schema and a positive cap', () {
      final request = _text();
      expect(request.kind, AiAnswerKind.text);
      expect(request.isText, isTrue);
      expect(request.jsonSchema, isEmpty);
      expect(request.maxAnswerCharacters, 40);
      expect(() => _text(maxAnswerCharacters: 0), throwsArgumentError);
      // A copy keeps the kind and the cap.
      final copy = request.copyWith(instructions: 'Other.');
      expect(copy.kind, AiAnswerKind.text);
      expect(copy.maxAnswerCharacters, 40);
      // No schema to check against the portable subset.
      checkRequestLimits(request);
    });

    test('a structured request without a schema is refused', () {
      expect(
          () => AiRequest(
              slot: AiModelSlot.story,
              instructions: 'x',
              parts: const [],
              schemaName: 's',
              jsonSchema: const {},
              maxOutputTokens: 10),
          throwsArgumentError);
      expect(visionRequest().kind, AiAnswerKind.structured);
      expect(visionRequest().maxAnswerCharacters, isNull);
    });
  });

  group('the order, as for a structured request', () {
    for (final (name, make) in [
      ('structured', () => visionRequest(instructions: 'So ein Mist.')),
      ('text', () => _text(instructions: 'So ein Mist.')),
    ]) {
      test('$name: a word blocks before consent and key; nothing sent',
          () async {
        final trail = _Trail();
        await expectLater(
            gateway(
                    consent: _Consent(trail),
                    keys: _Keys(trail, 'sk'),
                    words: FixedWordLists(_lists))
                .complete(make()),
            throwsA(isA<AiUnsuitableInput>()));
        expect(trail.steps, isEmpty);
        expect(provider.calls, isEmpty);
      });
    }

    for (final (name, make) in [
      ('structured', () => visionRequest()),
      ('text', () => _text()),
    ]) {
      test('$name: no consent, no key read and nothing sent', () async {
        final trail = _Trail();
        await expectLater(
            gateway(consent: _Consent(trail, given: false), keys: _Keys(trail))
                .complete(make()),
            throwsA(isA<AiNoConsent>()));
        expect(trail.steps, ['consent']);
        expect(provider.calls, isEmpty);
      });

      test('$name: consent, then the key; no key, not connected', () async {
        final trail = _Trail();
        await expectLater(
            gateway(consent: _Consent(trail), keys: _Keys(trail))
                .complete(make()),
            throwsA(isA<AiNotConnected>()));
        expect(trail.steps, ['consent', 'key']);
        expect(provider.calls, isEmpty);
      });
    }
  });

  group('the send', () {
    test('the preamble first, the instructions unchanged, no schema appended',
        () async {
      provider.answer = {'text': 'A play.'};
      final result = await gateway().complete(_text());
      final sent = provider.lastRequest!;
      expect(sent.isText, isTrue);
      expect(sent.instructions,
          AudienceRules.child.systemMessage('Write the play.'));
      expect(sent.instructions, isNot(contains('JSON')));
      expect(result.kind, AiAnswerKind.text);
      expect(result.text, 'A play.');
      expect(result.json, {'text': 'A play.'});
      expect(result.sends, 1);
    });

    test('the body asks for no format and keeps data_collection deny', () {
      final provider = OpenAiCompatibleProvider(http: http.Client());
      addTearDown(provider.close);
      final body = provider.chatBody(_model, _text(), effort: 'low');
      expect(body.containsKey('response_format'), isFalse);
      expect(body['max_tokens'], 1000);
      expect(body['reasoning'], {'effort': 'low'});
      expect((body['provider']! as Map)['data_collection'], 'deny');
      expect((body['provider']! as Map)['require_parameters'], isTrue);
    });

    test('control characters go, newlines stay; a blank text is asked again',
        () async {
      provider.script.addAll([
        {'text': '  \n '},
        {'text': 'Line one\u0007\nline two'},
      ]);
      final result = await gateway().complete(_text());
      expect(result.text, 'Line one\nline two');
      expect(result.sends, 2);
    });
  });

  group('cut off and too long', () {
    test('a cut-off text is asked once more, as sent before', () async {
      provider.script.addAll([
        const AiInvalidOutput(),
        {'text': 'The whole play.'},
      ]);
      final result = await gateway().complete(_text());
      expect(result.text, 'The whole play.');
      expect(result.sends, 2);
      expect(provider.requests[1].parts.length, 1,
          reason: 'the request again, nothing added');
      expect(result.usage.costUsd, closeTo(0.01, 1e-12),
          reason: 'only the send that answered reported a cost');
    });

    test('a cut-off text is kept and its repair asks for a shorter one',
        () async {
      provider.script.addAll([
        const AiInvalidOutput(
            answer: {'text': 'TITLE: Half a pl'},
            problems: ['the answer was cut off at the length limit']),
        {'text': 'TITLE: A short play'},
      ]);
      final result = await gateway().complete(_text());
      expect(result.text, 'TITLE: A short play');
      expect(result.otherAnswer, {'text': 'TITLE: Half a pl'},
          reason: 'paid for, kept');
      final repair = provider.requests[1].parts.whereType<AiText>().last.text;
      expect(repair, contains('TITLE: Half a pl'));
      expect(repair, contains('cut off'));
    });

    test('cut off twice: AiInvalidOutput', () async {
      provider.script
          .addAll([const AiInvalidOutput(), const AiInvalidOutput()]);
      await expectLater(
          gateway().complete(_text()), throwsA(isA<AiInvalidOutput>()));
      expect(provider.requests, hasLength(2));
    });

    test('over the cap: one repair asks for a shorter text; it is never cut',
        () async {
      final long = 'x' * 41;
      provider.script.addAll([
        {'text': long},
        {'text': 'short'},
      ]);
      final result = await gateway().complete(_text());
      expect(result.text, 'short');
      expect(result.repair, AiRepair.repaired);
      expect(result.otherAnswer, {'text': long}, reason: 'paid for, kept');
      final repair = provider.requests[1].parts.whereType<AiText>().last.text;
      expect(repair, contains(long));
      expect(repair, contains('longer than 40 characters'));
      expect(repair, contains('the whole corrected text'));
      expect(repair, isNot(contains('JSON')));
    });

    test('over the cap twice: AiInvalidOutput with the text kept', () async {
      final long = 'x' * 41;
      provider.script.addAll([
        {'text': long},
        {'text': '$long!'},
      ]);
      try {
        await gateway().complete(_text());
        fail('expected AiInvalidOutput');
      } on AiInvalidOutput catch (failure) {
        expect(textOfAnswer(failure.answer), '$long!');
        expect(failure.sends, 2);
      }
    });

    test('the output check alone', () {
      expect(
          checkTextOutput({'text': 'abc'}, maxCharacters: 3), {'text': 'abc'});
      expect(
          () => checkTextOutput({'text': 'abcd'}, maxCharacters: 3),
          throwsA(isA<AiInvalidOutput>()
              .having((f) => f.answer, 'answer', {'text': 'abcd'})));
      expect(() => checkTextOutput({'other': 'a'}, maxCharacters: 3),
          throwsA(isA<AiInvalidOutput>()));
      // Code points, not UTF-16 units: three emoji fit a cap of three.
      expect(checkTextOutput({'text': '😀😀😀'}, maxCharacters: 3)['text'],
          '😀😀😀');
    });
  });

  group('the consumer\'s check and repair read the text', () {
    test('a blocking problem gets one repair built from the text', () async {
      final seen = <String>[];
      provider.script.addAll([
        {'text': 'no title'},
        {'text': 'TITLE: Dragons'},
      ]);
      final result = await gateway().complete(_text(
        check: (text) {
          seen.add(text);
          return text.startsWith('TITLE:')
              ? AnswerVerdict.passed
              : const AnswerVerdict(problems: ['the play has no title']);
        },
        repair: (text, problems) =>
            _text(part: 'Fix "$text": ${problems.join('; ')}'),
      ));
      expect(seen, ['no title', 'TITLE: Dragons']);
      expect(result.text, 'TITLE: Dragons');
      expect((provider.requests[1].parts.single as AiText).text,
          'Fix "no title": the play has no title');
    });
  });

  group('the answer\'s word check', () {
    test('one retry naming the words, asking for the whole text', () async {
      provider.script.addAll([
        {'text': 'So ein Mist!'},
        {'text': 'Oh dear!'},
      ]);
      final result =
          await gateway(words: FixedWordLists(_lists)).complete(_text());
      expect(result.text, 'Oh dear!');
      expect(result.sends, 2);
      expect(result.flaggedAnswer, {'text': 'So ein Mist!'});
      expect(result.flaggedWords, ['Mist']);
      final retry = provider.requests.last.parts.whereType<AiText>().last.text;
      expect(retry, contains('"Mist"'));
      expect(retry, endsWith('as the whole text.'));
    });

    test('a second hit: AiUnsuitableContent with the text kept', () async {
      provider.script.addAll([
        {'text': 'Mist'},
        {'text': 'darn'},
      ]);
      try {
        await gateway(words: FixedWordLists(_lists)).complete(_text());
        fail('expected AiUnsuitableContent');
      } on AiUnsuitableContent catch (failure) {
        expect(failure.result.text, 'darn');
        expect(failure.otherAnswer, {'text': 'Mist'});
      }
    });
  });

  group('the estimate', () {
    test('a text request counts the possible resend, like a checked one',
        () async {
      final request = _text(maxOutputTokens: 1000);
      final single = estimateCost(
          request.copyWith(
              instructions:
                  AudienceRules.child.systemMessage('Write the play.')),
          _textOnly());
      final estimate = (await gateway().estimate(request))!;
      expect(estimate.minUsd, closeTo(single.minUsd, 1e-12));
      expect(estimate.maxUsd, closeTo(2 * single.maxUsd + 1000 * 1e-6, 1e-12));
    });

    test('a story\'s steps add up; one unknown step makes the sum unknown', () {
      const a = CostEstimate(minUsd: 0.001, maxUsd: 0.004);
      const b = CostEstimate(minUsd: 0.002, maxUsd: 0.003);
      final sum = CostEstimate.sum([a, b])!;
      expect(sum.minUsd, closeTo(0.003, 1e-12));
      expect(sum.maxUsd, closeTo(0.007, 1e-12));
      expect(CostEstimate.sum([a, null]), isNull);
      expect(CostEstimate.sum(const []), isA<CostEstimate>());
    });

    test('the typical writer request: text, about 2,000 tokens in, 1,000 out',
        () {
      final typical = typicalRequestOf(AiModelSlot.writer);
      expect(typical.isText, isTrue);
      expect(typical.slot, AiModelSlot.writer);
      expect(typical.instructions.length ~/ charactersPerToken, 2000);
      expect(typical.maxOutputTokens, 1000);
    });
  });

  group('the slot writer', () {
    test('takes a model without structured outputs; needs 32,000 of context',
        () {
      final requirements = SlotRequirements.of(AiModelSlot.writer);
      expect(requirements.structured, isFalse);
      expect(requirements.images, isFalse);
      expect(requirements.accepts(_textOnly()), isTrue);
      expect(requirements.accepts(_textOnly(context: 32000)), isTrue);
      expect(requirements.accepts(_textOnly(context: 31999)), isFalse);
      // The stager still wants a structured answer.
      expect(
          SlotRequirements.of(AiModelSlot.story).accepts(_textOnly()), isFalse);
      expect(_textOnly().fits(AiModelSlot.writer), isTrue);
    });

    test('the picker lists a text-only model for the writer, not the stager',
        () {
      final all = [_textOnly(id: 'a/text')];
      expect(
          pickerModels(all,
                  slot: AiModelSlot.writer,
                  listed: {'a/text'},
                  showUnmeasuredFree: false,
                  allowsFreeModels: true)
              .measured
              .map((m) => m.id),
          ['a/text']);
      expect(
          pickerModels(all,
                  slot: AiModelSlot.story,
                  listed: {'a/text'},
                  showUnmeasuredFree: false,
                  allowsFreeModels: true)
              .measured,
          isEmpty);
    });

    test('the gateway sends a text request to a text-only writer model',
        () async {
      provider.answer = {'text': 'A play.'};
      expect((await gateway().complete(_text())).text, 'A play.');
    });

    test('a structured request needs a model that gives JSON, in any slot',
        () async {
      await expectLater(
          gateway().complete(AiRequest(
              slot: AiModelSlot.writer,
              instructions: 'x',
              parts: const [],
              schemaName: 's',
              jsonSchema: visionRequest().jsonSchema,
              maxOutputTokens: 10)),
          throwsA(isA<AiModelUnsupported>()));
      expect(provider.requests, isEmpty);
    });
  });
}
