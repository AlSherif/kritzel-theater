// SPDX-License-Identifier: AGPL-3.0-or-later

// The provider port (plan provider-port, T2): the definitions file and its reader (unknown keys
// kept, a newer version, an unknown kind, broken and unsafe entries reported), the bundled file
// against the built-in definition, the chosen provider, the consent bound to the provider id
// with the stored base URL migrated, the adapter built from a definition (deny fields, reasoning
// only where configured, JSON mode, the login only where offered) and the slot requirements.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/provider_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/consent.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/free_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

String _file(List<Object?> providers, {int version = 1, Map? more}) =>
    jsonEncode({
      'format': providerCatalogFormat,
      'version': version,
      'providers': providers,
      ...?more,
    });

Map<String, Object?> _entry(
        {String id = 'kritzel-ai',
        String kind = openAiCompatibleKind,
        String baseUrl = 'https://ai.example.org/v1',
        Map<String, Object?> more = const {}}) =>
    {
      'id': id,
      'kind': kind,
      'baseUrl': baseUrl,
      'keyEntry': 'ai_access.$id',
      ...more,
    };

void main() {
  group('the definitions file', () {
    test(
        'the bundled file holds the built-in definition and Kritzel AI, '
        'nothing more', () {
      final catalog = readProviderCatalog(
          File('assets/ai_access/providers.json').readAsStringSync());
      expect(catalog.notes, isEmpty);
      final [own, kritzelAi] = catalog.providers;
      // Kritzel AI (plan kritzel-ai-provider): OpenRouter with the per-install key, deny, no free
      // models, a managed way only a store build uses.
      expect(kritzelAi.id, 'kritzel-ai');
      expect(kritzelAi.baseUrl, Uri.parse('https://openrouter.ai/api/v1'));
      expect(kritzelAi.keyEntry, 'ai_access.kritzelAi.key');
      expect(kritzelAi.providerFields['data_collection'], 'deny');
      expect(kritzelAi.allowsFreeModels, isFalse);
      expect(kritzelAi.managed, isTrue);
      expect(kritzelAi.login, isNull);
      expect(own.managed, isFalse);
      final builtIn = AiProviderDefinition.openRouterOwn;
      expect(own.id, builtIn.id);
      expect(own.kind, builtIn.kind);
      expect(own.baseUrl, builtIn.baseUrl);
      expect(own.keyEntry, builtIn.keyEntry);
      expect(own.providerFields, builtIn.providerFields);
      expect(own.providerFields['data_collection'], 'deny');
      expect(own.allowsFreeModels, builtIn.allowsFreeModels);
      expect(own.reasoning, builtIn.reasoning);
      expect(own.login, builtIn.login);
      expect(own.usable, isTrue);
    });

    test('unknown keys are kept and reported; a newer version reads as known',
        () {
      final catalog = readProviderCatalog(_file(
          [
            _entry(more: {
              'allowsFreeModels': false,
              'quota': {'stories': 150},
            }),
          ],
          version: 2,
          more: {'signature': 'abc'}));
      final [provider] = catalog.providers;
      expect(provider.allowsFreeModels, isFalse);
      expect(provider.extras, {
        'quota': {'stories': 150}
      });
      expect(catalog.extras, {'signature': 'abc'});
      expect(catalog.notes, [
        'version 2 is newer than 1: read as far as known',
        'unknown key "signature" kept',
        'provider 1 ("kritzel-ai"): unknown key "quota" kept',
      ]);
    });

    test('an unknown kind is kept but not usable', () {
      final catalog =
          readProviderCatalog(_file([_entry(kind: 'anthropic-native')]));
      final [provider] = catalog.providers;
      expect(provider.kind, 'anthropic-native');
      expect(provider.usable, isFalse);
      expect(catalog.notes.single, contains('unknown kind "anthropic-native"'));
    });

    test('broken, unsafe and repeated entries are left out with a note', () {
      final catalog = readProviderCatalog(_file([
        'not an entry',
        _entry(id: 'Bad Id'),
        _entry(id: 'plain', baseUrl: 'http://ai.example.org/v1'),
        {'id': 'no-key', 'kind': openAiCompatibleKind, 'baseUrl': 'https://x'},
        _entry(id: 'twice'),
        _entry(id: 'twice', baseUrl: 'https://other.example.org/v1'),
        _entry(id: 'odd', more: {'allowsFreeModels': 'yes'}),
        _entry(id: 'fields', more: {
          'providerFields': ['data_collection', 'deny']
        }),
      ]));
      expect(catalog.providers.map((p) => p.id), ['twice', 'odd']);
      expect(catalog.byId('twice')!.baseUrl.host, 'ai.example.org');
      // Unclear means the safer reading: no free models.
      expect(catalog.byId('odd')!.allowsFreeModels, isFalse);
      expect(catalog.notes, hasLength(7));
      // Privacy fields that can't be read: no guess, the entry is left out.
      expect(
          catalog.notes,
          contains(
              'provider 8 ("fields"): "providerFields" not an object, left out'));
      expect(catalog.notes,
          contains('provider 3 ("plain"): no https base URL, left out'));
    });

    test('no such file is a format error', () {
      for (final source in [
        'not json',
        '[]',
        jsonEncode({'format': 'other', 'version': 1, 'providers': []}),
        jsonEncode({'format': providerCatalogFormat, 'providers': []}),
        jsonEncode({'format': providerCatalogFormat, 'version': 1}),
      ]) {
        expect(() => readProviderCatalog(source), throwsFormatException,
            reason: source);
      }
    });
  });

  group('the chosen provider', () {
    test('the default, a chosen one, and the default for an unusable choice',
        () async {
      SharedPreferences.setMockInitialValues({});
      final settings = ProviderSettings(
          source: () async => _file([
                _ownEntry,
                _entry(),
                _entry(id: 'native', kind: 'other-kind'),
              ]));
      expect(await settings.chosenId(), openRouterOwnId);
      expect((await settings.current()).id, openRouterOwnId);
      await settings.choose('kritzel-ai');
      expect(
          (await SharedPreferences.getInstance())
              .getString('ai_access.provider'),
          'kritzel-ai');
      expect((await settings.current()).id, 'kritzel-ai');
      expect(await settings.currentId(), 'kritzel-ai');
      // A kind no adapter speaks: the default, and the consent is asked for the default.
      await settings.choose('native');
      expect((await settings.current()).id, openRouterOwnId);
      expect(await settings.currentId(), openRouterOwnId);
      await settings.choose(null);
      expect(await settings.chosenId(), openRouterOwnId);
    });

    test('a file that can\'t be read leaves the built-in definition', () async {
      SharedPreferences.setMockInitialValues({});
      final settings =
          ProviderSettings(source: () async => throw StateError('no asset'));
      expect(
          await settings.current(), same(AiProviderDefinition.openRouterOwn));
      expect((await settings.catalog()).notes.single, contains('not read'));
    });

    test(
        'the adapter is built for the current definition, anew when it changes',
        () async {
      var definition = AiProviderDefinition.openRouterOwn;
      final built = <String>[];
      final released = <String>[];
      final provider = ChosenProvider(
        () async => definition,
        (d) {
          built.add(d.id);
          return FakeProvider(definition: d);
        },
        release: (adapter) => released.add('one'),
      );
      await provider.models();
      await provider.models();
      expect(built, [openRouterOwnId]);
      definition = AiProviderDefinition(
          id: 'kritzel-ai',
          kind: openAiCompatibleKind,
          baseUrl: Uri.parse('https://ai.example.org/v1'),
          keyEntry: 'ai_access.kritzel_ai');
      await provider.keyStatus('k');
      expect(built, [openRouterOwnId, 'kritzel-ai']);
      expect(released, ['one']);
      expect((await provider.definition()).id, 'kritzel-ai');
      provider.close();
      expect(released, ['one', 'one']);
    });
  });

  group('the consent is bound to the provider id', () {
    test(
        'a consent stored for OpenRouter\'s base URL counts for openrouter-own '
        'and is rewritten with the id', () async {
      SharedPreferences.setMockInitialValues({
        'ai_access.consent.version': consentVersion,
        'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
        'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
      });
      final store = ConsentStore(provider: openRouterOwnId);
      final consent = await store.currentConsent();
      expect(consent, isNotNull);
      expect(consent!.provider, openRouterOwnId);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ai_access.consent.provider'), openRouterOwnId);
      // Another provider (Kritzel AI) needs its own consent.
      expect(await ConsentStore(provider: 'kritzel-ai').hasCurrentConsent(),
          isFalse);
    });

    test('a new consent stores the id the provider names when asked', () async {
      SharedPreferences.setMockInitialValues({});
      var id = openRouterOwnId;
      final store = ConsentStore.of(() async => id);
      await store.give();
      expect(await store.hasCurrentConsent(), isTrue);
      id = 'kritzel-ai';
      expect(await store.hasCurrentConsent(), isFalse);
    });
  });

  group('the adapter built from a definition', () {
    late List<http.Request> sent;

    OpenAiCompatibleProvider adapter(AiProviderDefinition definition,
            {String? effort}) =>
        OpenAiCompatibleProvider(
          definition: definition,
          reasoningEffort: (slot, model) async => effort,
          http: MockClient((request) async {
            sent.add(request);
            return http.Response(fixture('chat_completion.json'), 200,
                headers: {'content-type': 'application/json; charset=utf-8'});
          }),
        );

    setUp(() => sent = []);

    test('OpenRouter: the deny fields and the configured reasoning', () async {
      await adapter(AiProviderDefinition.openRouterOwn, effort: 'low')
          .send(apiKey: 'k', model: 'm', request: visionRequest());
      final body = jsonDecode(sent.single.body) as Map<String, Object?>;
      expect(body['provider'],
          {'data_collection': 'deny', 'require_parameters': true});
      expect(body['reasoning'], {'effort': 'low'});
      expect((body['response_format'] as Map)['type'], 'json_schema');
    });

    test(
        'on OpenRouter\'s host the deny fields go out whatever the definition '
        'says', () async {
      final careless = AiProviderDefinition(
          id: 'openrouter-careless',
          kind: openAiCompatibleKind,
          baseUrl: Uri.parse('https://openrouter.ai/api/v1'),
          keyEntry: 'ai_access.openrouter_key',
          providerFields: const {'data_collection': 'allow', 'sort': 'price'});
      await adapter(careless)
          .send(apiKey: 'k', model: 'm', request: visionRequest());
      final body = jsonDecode(sent.single.body) as Map<String, Object?>;
      expect(body['provider'], {
        'data_collection': 'deny',
        'require_parameters': true,
        'sort': 'price',
      });
    });

    test('a definition without reasoning or fields sends neither', () async {
      final plain = AiProviderDefinition(
          id: 'own-endpoint',
          kind: openAiCompatibleKind,
          baseUrl: Uri.parse('https://llm.example.org/v1'),
          keyEntry: 'ai_access.own');
      await adapter(plain, effort: 'low')
          .send(apiKey: 'k', model: 'm', request: visionRequest());
      final body = jsonDecode(sent.single.body) as Map<String, Object?>;
      expect(sent.single.url.toString(),
          'https://llm.example.org/v1/chat/completions');
      expect(body.containsKey('provider'), isFalse);
      expect(body.containsKey('reasoning'), isFalse);
      await expectLater(adapter(plain).exchangeCode('c', 'v'),
          throwsA(isA<AiModelUnsupported>()));
    });

    test('JSON mode asks for a JSON object instead of the strict schema',
        () async {
      await adapter(AiProviderDefinition.openRouterOwn).send(
          apiKey: 'k',
          model: 'm',
          request: visionRequest(),
          mode: AiOutputMode.jsonObject);
      final body = jsonDecode(sent.single.body) as Map<String, Object?>;
      expect(body['response_format'], {'type': 'json_object'});
    });

    test('the model list reads JSON mode and the context window', () async {
      final provider = OpenAiCompatibleProvider(
          http: MockClient(
              (_) async => http.Response(fixture('models.json'), 200)));
      final models = await provider.models();
      final flash =
          models.firstWhere((m) => m.id == 'google/gemini-3.1-flash-lite');
      expect(flash.jsonMode, isTrue);
      expect(flash.contextTokens, isNotNull);
    });
  });

  group('slot requirements', () {
    AiModelInfo model(String id,
            {bool images = true,
            bool structured = true,
            bool json = true,
            int? context}) =>
        AiModelInfo(
          id: id,
          name: id,
          takesImages: images,
          structuredOutputs: structured,
          jsonMode: json,
          contextTokens: context,
          promptUsdPerToken: 0,
          completionUsdPerToken: 0,
        );

    test('images for vision, a structured answer, enough context', () {
      final vision = SlotRequirements.of(AiModelSlot.vision);
      final story = SlotRequirements.of(AiModelSlot.story);
      expect(vision.accepts(model('a')), isTrue);
      expect(vision.accepts(model('a', images: false)), isFalse);
      expect(story.accepts(model('a', images: false)), isTrue);
      // JSON mode is enough: the gateway checks the answer itself.
      expect(story.accepts(model('a', structured: false)), isTrue);
      expect(
          story.accepts(model('a', structured: false, json: false)), isFalse);
      expect(story.accepts(model('a', context: 8000)), isFalse);
      expect(story.accepts(model('a', context: 128000)), isTrue);
      // The context minimum is the picker's: the gateway still sends to a model a parent chose
      // earlier with a smaller context.
      expect(story.sendable(model('a', context: 8000)), isTrue);
      expect(vision.sendable(model('a', images: false)), isFalse);
      expect(
          story.sendable(model('a', structured: false, json: false)), isFalse);
      expect(story.sendable(model('m:free'), allowsFreeModels: false), isFalse);
    });

    test('the picker keeps the model in use, even with a smaller context', () {
      final all = [
        model('listed'),
        model('in-use', context: 8000),
        model('other:free'),
        model('paid-unlisted'),
        model('small:free', context: 8000),
      ];
      final off = pickerModels(all,
          slot: AiModelSlot.story,
          listed: {'listed', 'in-use'},
          showUnmeasuredFree: false,
          allowsFreeModels: true,
          inUse: 'in-use');
      expect(off.measured.map((m) => m.id), ['listed', 'in-use']);
      expect(off.unmeasured, isEmpty);
      final on = pickerModels(all,
          slot: AiModelSlot.story,
          listed: {'listed'},
          showUnmeasuredFree: true,
          allowsFreeModels: true);
      expect(on.measured.map((m) => m.id), ['listed']);
      expect(on.unmeasured.map((m) => m.id), ['other:free']);
    });

    test('a provider that allows no free models never takes one', () {
      final story = SlotRequirements.of(AiModelSlot.story);
      expect(story.accepts(model('m:free')), isTrue);
      expect(story.accepts(model('m:free'), allowsFreeModels: false), isFalse);
      expect(story.accepts(model('m'), allowsFreeModels: false), isTrue);
    });
  });
}

/// The bundled definition as a file entry.
const _ownEntry = {
  'id': openRouterOwnId,
  'kind': openAiCompatibleKind,
  'baseUrl': 'https://openrouter.ai/api/v1',
  'keyEntry': 'ai_access.openrouter_key',
  'providerFields': {'data_collection': 'deny'},
};
