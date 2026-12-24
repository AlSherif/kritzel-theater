// SPDX-License-Identifier: AGPL-3.0-or-later

// The gateway's one send-check-repair loop (plan provider-port, T3, the review's D3): valid at
// once, valid after a repair, invalid twice (the last answer kept), an unreadable answer sent
// once more, an answer with only problems that don't block kept when its repair can't be sent,
// fails or comes back worse, the repair counted in the estimate and in today's spend, the output
// mode from the model's capabilities, and what the slot and the provider allow.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/cost_gate.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart';

import 'support.dart';

const _model = 'paid/model';

AiModelInfo _info(
        {String id = _model,
        bool structured = true,
        bool json = true,
        bool images = true,
        int? context}) =>
    AiModelInfo(
      id: id,
      name: id,
      takesImages: images,
      structuredOutputs: structured,
      jsonMode: json,
      contextTokens: context,
      promptUsdPerToken: 1e-6,
      completionUsdPerToken: 1e-5,
    );

/// A check: an answer `{"ok": true}` passes, `{"soft": …}` has a problem that doesn't block,
/// anything else blocks.
AnswerVerdict _check(Map<String, Object?> answer) => switch (answer) {
      {'ok': true} => AnswerVerdict.passed,
      {'soft': _} => const AnswerVerdict(problems: ['a hint'], block: false),
      _ => const AnswerVerdict(problems: ['"ok" is missing']),
    };

AiRequest _request({RepairRequest? repair, String text = 'Boxes 1 and 2.'}) =>
    AiRequest(
      slot: AiModelSlot.story,
      instructions: 'Answer ok.',
      parts: [AiText(text)],
      schemaName: 'ok',
      jsonSchema: const {
        'type': 'object',
        'properties': {
          'ok': {'type': 'boolean'}
        },
        'required': ['ok'],
        'additionalProperties': false,
      },
      maxOutputTokens: 1000,
      fieldLimits: const {'text': 10},
      check: _check,
      repair: repair,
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

void main() {
  late FakeProvider provider;
  late _Spend spend;

  PolicyGateway gateway({String model = _model}) => PolicyGateway(
        consent: const FixedConsent(true),
        keys: MemoryKeyStore('sk'),
        models: FixedModels(model),
        provider: provider,
        costs: spend,
      );

  setUp(() {
    provider = FakeProvider(costUsd: 0.01, list: [_info()]);
    spend = _Spend();
  });

  test('valid at once: one send, no repair', () async {
    provider.script.add({'ok': true});
    final result = await gateway().complete(_request());
    expect(result.json, {'ok': true});
    expect(result.sends, 1);
    expect(result.repair, AiRepair.none);
    expect(provider.requests, hasLength(1));
  });

  test('valid after a repair: the gateway\'s repair names answer and problems',
      () async {
    provider.script.addAll([
      {'no': 1},
      {'ok': true},
    ]);
    final result = await gateway().complete(_request());
    expect(result.json, {'ok': true});
    expect(result.sends, 2);
    expect(result.repair, AiRepair.repaired);
    expect(result.otherAnswer, {'no': 1});
    expect(result.usage.costUsd, closeTo(0.02, 1e-12));
    final repair = provider.requests.last;
    final text = repair.parts.whereType<AiText>().map((t) => t.text).join();
    expect(text, contains('Boxes 1 and 2.'));
    expect(text, contains('Your answer:\n{"no":1}'));
    expect(text, contains('- "ok" is missing'));
    // Today's spend counts both sends.
    expect(spend.added, [0.01, 0.01]);
  });

  test('the consumer\'s repair request is used when it has one', () async {
    provider.script.addAll([
      {'no': 1},
      {'ok': true},
    ]);
    await gateway().complete(_request(
        repair: (answer, problems) => _request(text: 'fix: $problems')));
    final text = provider.requests.last.parts.whereType<AiText>().single.text;
    expect(text, 'fix: ["ok" is missing]');
  });

  test('invalid twice: AiInvalidOutput keeps the last answer and its problems',
      () async {
    provider.script.addAll([
      {'no': 1},
      {'no': 2},
    ]);
    await expectLater(
        gateway().complete(_request()),
        throwsA(isA<AiInvalidOutput>()
            .having((f) => f.answer, 'answer', {'no': 2})
            .having((f) => f.problems, 'problems', ['"ok" is missing'])
            .having((f) => f.sends, 'sends', 2)
            .having((f) => f.costUsd, 'cost', closeTo(0.02, 1e-12))));
    expect(provider.requests, hasLength(2));
  });

  test('an answer it couldn\'t read is asked once more, the same request',
      () async {
    provider.script.addAll([
      const AiInvalidOutput(),
      {'ok': true}
    ]);
    final result = await gateway().complete(_request());
    expect(result.sends, 2);
    expect(provider.requests[1].parts, provider.requests[0].parts);

    provider.script.addAll([const AiInvalidOutput(), const AiInvalidOutput()]);
    await expectLater(
        gateway().complete(_request()),
        throwsA(
            isA<AiInvalidOutput>().having((f) => f.answer, 'answer', null)));
  });

  test('an answer over the output check is repaired with the field named',
      () async {
    provider.script.addAll([
      {'ok': true, 'text': 'far too long a text'},
      {'ok': true, 'text': 'short'},
    ]);
    final result = await gateway().complete(_request());
    expect(result.json['text'], 'short');
    final text = provider.requests.last.parts
        .whereType<AiText>()
        .map((t) => t.text)
        .join();
    expect(text, contains('a text in "text" is longer than 10 characters'));
  });

  group('an answer with only problems that don\'t block is kept', () {
    test('when the repair comes back worse', () async {
      provider.script.addAll([
        {'soft': 1},
        {'no': 1},
      ]);
      final result = await gateway().complete(_request());
      expect(result.json, {'soft': 1});
      expect(result.repair, AiRepair.notTaken);
      expect(result.problems, ['a hint']);
      expect(result.otherAnswer, {'no': 1});
      expect(result.sends, 2);
    });

    test('when the repair fails', () async {
      provider.script.addAll([
        {'soft': 1},
        const AiOffline(),
      ]);
      final result = await gateway().complete(_request());
      expect(result.json, {'soft': 1});
      expect(result.repair, AiRepair.failed);
    });

    test('when the repair would be beyond the limits', () async {
      provider.script.add({'soft': 1});
      final result = await gateway().complete(_request(
          repair: (answer, problems) =>
              _request(text: 'x' * (maxTextCharacters + 1))));
      expect(result.repair, AiRepair.notSent);
      expect(provider.requests, hasLength(1));
    });

    test('and a repair with only such problems is taken', () async {
      provider.script.addAll([
        {'soft': 1},
        {'soft': 2},
      ]);
      final result = await gateway().complete(_request());
      expect(result.json, {'soft': 2});
      expect(result.repair, AiRepair.repaired);
    });
  });

  test(
      'a repair that fails after a blocking answer: its failure, the answer '
      'kept', () async {
    provider.script.addAll([
      {'no': 1},
      const AiRateLimited(freeModelBusy: true),
    ]);
    await expectLater(
        gateway().complete(_request()),
        throwsA(isA<AiRateLimited>()
            .having((f) => f.freeModelBusy, 'busy', isTrue)
            .having((f) => f.lastAnswer, 'answer', {'no': 1})
            // The paid first send counts: both sends and the reported cost.
            .having((f) => f.sends, 'sends', 2)
            .having((f) => f.costUsd, 'cost', closeTo(0.01, 1e-12))));
  });

  test(
      'a repair over the output check: the checked first answer is kept, the '
      'repair\'s beside it', () async {
    provider.script.addAll([
      {'no': 1},
      {'ok': true, 'text': 'far too long a text'},
    ]);
    await expectLater(
        gateway().complete(_request()),
        throwsA(isA<AiInvalidOutput>()
            .having((f) => f.answer, 'answer', {'no': 1}).having(
                (f) => f.otherAnswer, 'other', {
          'ok': true,
          'text': 'far too long a text'
        }).having((f) => f.problems, 'problems', [
          '"ok" is missing',
          contains('a text in "text" is longer than 10 characters'),
        ]).having((f) => f.sends, 'sends', 2)));
  });

  test('without a check: one send, as before', () async {
    provider.script.add({'no': 1});
    final result = await gateway().complete(_request().copyWithoutCheck());
    expect(result.json, {'no': 1});
    expect(provider.requests, hasLength(1));
  });

  test('the estimate counts the repair: a second send with the answer as input',
      () async {
    final g = gateway();
    final once = (await g.estimate(_request().copyWithoutCheck()))!;
    final withRepair = (await g.estimate(_request()))!;
    expect(withRepair.minUsd, once.minUsd);
    expect(withRepair.maxUsd, closeTo(2 * once.maxUsd + 1000 * 1e-6, 1e-12));
  });

  group('the output mode and what is allowed', () {
    test(
        'a model without structured outputs: JSON mode, schema in the '
        'instructions', () async {
      provider.list = [_info(structured: false)];
      provider.script.add({'ok': true});
      await gateway().complete(_request());
      expect(provider.modes.single, AiOutputMode.jsonObject);
      expect(provider.requests.single.instructions,
          contains('matches this JSON Schema exactly:\n{"type":"object"'));
    });

    test(
        'structured outputs, or a model the list doesn\'t name: the strict '
        'schema', () async {
      provider.script.addAll([
        {'ok': true},
        {'ok': true}
      ]);
      await gateway().complete(_request());
      provider.list = const [];
      await gateway().complete(_request());
      expect(provider.modes,
          [AiOutputMode.strictSchema, AiOutputMode.strictSchema]);
    });

    test('a model that can\'t answer in JSON is refused before sending',
        () async {
      provider.list = [_info(structured: false, json: false)];
      await expectLater(
          gateway().complete(_request()), throwsA(isA<AiModelUnsupported>()));
      expect(provider.requests, isEmpty);
    });

    test('a model a parent chose with a smaller context still gets the request',
        () async {
      // The context minimum is only for what the picker offers (code review).
      provider.list = [_info(context: 4000)];
      provider.script.add({'ok': true});
      await gateway().complete(_request());
      expect(provider.requests, hasLength(1));
    });

    test('a provider that allows no free models sends none', () async {
      provider.defined = AiProviderDefinition(
          id: 'kritzel-ai',
          kind: openAiCompatibleKind,
          baseUrl: Uri.parse('https://ai.example.org/v1'),
          keyEntry: 'ai_access.kritzel_ai',
          allowsFreeModels: false);
      await expectLater(
          gateway(model: 'meta/muse-ember-1.1:free').complete(_request()),
          throwsA(isA<AiModelUnsupported>()));
      expect(provider.requests, isEmpty);
    });

    test('the model list is read once for many requests', () async {
      provider.script.addAll([
        {'ok': true},
        {'ok': true}
      ]);
      final g = gateway();
      await g.complete(_request());
      await g.complete(_request());
      expect(provider.calls.where((c) => c == 'models'), hasLength(1));
    });
  });
}

extension on AiRequest {
  /// This request without a check (sent once).
  AiRequest copyWithoutCheck() => AiRequest(
        slot: slot,
        instructions: instructions,
        parts: parts,
        schemaName: schemaName,
        jsonSchema: jsonSchema,
        maxOutputTokens: maxOutputTokens,
        fieldLimits: fieldLimits,
      );
}
