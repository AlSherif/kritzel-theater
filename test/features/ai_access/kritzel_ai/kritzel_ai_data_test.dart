// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/ai_access_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/provider_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/secure_key_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/consent.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/data/generated_key_service.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/data/kritzel_ai_config.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/data/secure_kritzel_ai_vault.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/install_id.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_registration_use_case.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support.dart';
import 'fakes.dart';

void main() {
  final id = InstallId.random(Random(5));
  final service = Uri.parse('https://keys.example.org');

  group('GeneratedKeyService (the generated client)', () {
    late List<http.Request> sent;

    GeneratedKeyService serviceAnswering(int status, Object body) =>
        GeneratedKeyService(service, client: MockClient((request) async {
          sent.add(request);
          return http.Response(jsonEncode(body), status,
              headers: {'content-type': 'application/json'});
        }));

    setUp(() => sent = []);

    test('the challenge', () async {
      final challenge =
          await serviceAnswering(200, {'challenge': 'abc'}).challenge();
      expect(challenge, 'abc');
      expect(sent.single.method, 'GET');
      expect(
          sent.single.url.toString(), 'https://keys.example.org/v1/challenge');
    });

    test('a registration sends only the spec\'s fields and the chosen variant',
        () async {
      final registration = await serviceAnswering(201, {
        'openRouterKey': 'sk-or-v1-x',
        'installSecret': 'sec',
        'allowance': {'kind': 'starter', 'limitUsd': 0.05, 'resets': 'never'},
      }).register(
          installId: id,
          platform: 'ios',
          attestation: const AppAttestProof(
              keyId: 'kid', attestationObject: 'obj', challenge: 'ch'),
          inviteCode: 'CODE');
      expect(registration.key, 'sk-or-v1-x');
      expect(registration.installSecret, 'sec');
      expect(registration.allowance.starter, isTrue);
      expect(registration.allowance.monthly, isFalse);
      final request = sent.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/v1/installs');
      expect(request.headers['Authorization'], isNull);
      expect(jsonDecode(request.body), {
        'installId': id.value,
        'platform': 'ios',
        'attestation': {
          'kind': 'appAttest',
          'keyId': 'kid',
          'attestationObject': 'obj',
          'challenge': 'ch'
        },
        'inviteCode': 'CODE',
      });
    });

    test(
        'a rotation sends the secret as a bearer token; Play and none variants',
        () async {
      final ok = {
        'openRouterKey': 'k',
        'installSecret': 's',
        'allowance': {'kind': 'invite', 'limitUsd': 1, 'resets': 'monthly'},
      };
      await serviceAnswering(201, ok).register(
          installId: id,
          platform: 'android',
          attestation: const NoAttestation(),
          installSecret: 'sec');
      await serviceAnswering(201, ok).register(
          installId: id,
          platform: 'android',
          attestation: const PlayIntegrityProof('tok'));
      expect(sent.first.headers['Authorization'], 'Bearer sec');
      final first = jsonDecode(sent.first.body) as Map;
      expect(first['attestation'], {'kind': 'none'});
      expect(first.containsKey('inviteCode'), isFalse);
      expect((jsonDecode(sent.last.body) as Map)['attestation'],
          {'kind': 'playIntegrity', 'token': 'tok'});
    });

    test('an allowance kind this app doesn\'t know is read, not refused',
        () async {
      final registration = await serviceAnswering(201, {
        'openRouterKey': 'k',
        'installSecret': 's',
        'allowance': {
          'kind': 'subscription',
          'limitUsd': 5,
          'resets': 'monthly'
        },
      }).register(
          installId: id, platform: 'ios', attestation: const NoAttestation());
      expect(registration.allowance.kind, 'subscription');
      expect(registration.allowance.monthly, isTrue);
    });

    test('a failure carries the status and the error code', () async {
      await expectLater(
          serviceAnswering(410, {'error': 'invite_used_up'}).register(
              installId: id,
              platform: 'ios',
              attestation: const NoAttestation()),
          throwsA(isA<KeyServiceFailure>()
              .having((f) => f.status, 'status', 410)
              .having((f) => f.code, 'code', 'invite_used_up')));
    });

    test('the invite route', () async {
      final allowance = await serviceAnswering(200, {
        'allowance': {'kind': 'invite', 'limitUsd': 1.08, 'resets': 'monthly'}
      }).redeemInvite(installId: id, installSecret: 'sec', inviteCode: 'CODE');
      expect(allowance.limitUsd, 1.08);
      expect(sent.single.url.path, '/v1/installs/${id.value}/invite');
      expect(sent.single.headers['Authorization'], 'Bearer sec');
      expect(jsonDecode(sent.single.body), {'inviteCode': 'CODE'});
    });

    test('no connection is status 0', () async {
      final offline = GeneratedKeyService(service,
          client:
              MockClient((_) async => throw const SocketException('no route')));
      await expectLater(
          offline.challenge(),
          throwsA(
              isA<KeyServiceFailure>().having((f) => f.status, 'status', 0)));
      await expectLater(
          KritzelAiRegistration(
                  service: offline,
                  attestation: FakeAttestation(),
                  vault: MemoryVault())
              .register(),
          throwsA(isA<KritzelAiFailure>()
              .having((f) => f.problem, 'problem', KritzelAiProblem.offline)));
    });
  });

  group('the secure storage', () {
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
    });

    test(
        'the install id, key and secret live only there, never in the preferences',
        () async {
      final vault = SecureKritzelAiVault();
      await KritzelAiRegistration(
              service: FakeKeyService(),
              attestation: FakeAttestation(),
              vault: vault)
          .register(inviteCode: 'CODE');
      const storage = FlutterSecureStorage();
      final stored = await storage.readAll();
      // Every entry but the subscription's period end (an invite's allowance has none).
      expect(
          stored.keys.toSet(),
          SecureKritzelAiVault.entries.toSet()
            ..remove(SecureKritzelAiVault.periodEndEntry));
      expect(stored[SecureKritzelAiVault.keyEntry], 'sk-or-v1-install');
      expect(stored[SecureKritzelAiVault.secretEntry], 'secret-1');
      expect(InstallId.tryParse(stored[SecureKritzelAiVault.installIdEntry]),
          isNotNull);
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        final value = '${prefs.get(key)}';
        for (final secret in stored.values) {
          expect(value, isNot(contains(secret)));
        }
      }
      await vault.clear();
      expect(await storage.readAll(), isEmpty);
    });

    test(
        'the key\'s entry is the kritzel-ai definition\'s, so the gateway sends with it',
        () async {
      final catalog = readProviderCatalog(
          File('assets/ai_access/providers.json').readAsStringSync());
      expect(
          catalog.byId('kritzel-ai')!.keyEntry, SecureKritzelAiVault.keyEntry);
    });
  });

  group('the gateway with Kritzel AI', () {
    final definition = readProviderCatalog(
            File('assets/ai_access/providers.json').readAsStringSync())
        .byId('kritzel-ai')!;
    late List<http.Request> sent;

    MockClient openRouter() => MockClient((request) async {
          if (request.url.path.endsWith('/models')) {
            return http.Response('{"data": []}', 200);
          }
          sent.add(request);
          return http.Response(
              jsonEncode({
                'model': 'm',
                'choices': [
                  {
                    'message': {
                      'role': 'assistant',
                      'content': '{"figures": []}'
                    }
                  }
                ],
                'usage': {'prompt_tokens': 10, 'completion_tokens': 5},
              }),
              200,
              headers: {'content-type': 'application/json'});
        });

    setUp(() {
      sent = [];
      SharedPreferences.setMockInitialValues({});
    });

    Future<ConsentStore> consented() async {
      final store = ConsentStore(provider: 'kritzel-ai', versionOf: (_) => 1);
      await store.give();
      return store;
    }

    test('sends with the Kritzel AI key and deny', () async {
      final gateway = PolicyGateway(
        consent: await consented(),
        keys: MemoryKeyStore('sk-or-v1-install'),
        models: const FixedModels('google/gemini-3.1-flash-lite'),
        provider: OpenAiCompatibleProvider(
            http: openRouter(), definition: definition),
      );
      await gateway.complete(visionRequest());
      expect(sent.single.headers['Authorization'], 'Bearer sk-or-v1-install');
      expect((jsonDecode(sent.single.body) as Map)['provider'],
          {'data_collection': 'deny', 'require_parameters': true});
    });

    test('refuses a free model', () async {
      final gateway = PolicyGateway(
        consent: await consented(),
        keys: MemoryKeyStore('sk-or-v1-install'),
        models: const FixedModels('meta-llama/llama-4:free'),
        provider: OpenAiCompatibleProvider(
            http: openRouter(), definition: definition),
      );
      await expectLater(gateway.complete(visionRequest()),
          throwsA(isA<AiModelUnsupported>()));
      expect(sent, isEmpty);
    });
  });

  group('the Kritzel AI consent', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('is its own version, bound to its id, apart from the own account\'s',
        () async {
      var version = 1;
      final kritzel =
          ConsentStore(provider: 'kritzel-ai', versionOf: (_) => version);
      final own = ConsentStore(provider: openRouterOwnId);
      final given = await kritzel.give();
      expect(given.provider, 'kritzel-ai');
      expect(await kritzel.hasCurrentConsent(), isTrue);
      // The own account's consent is another one.
      expect(await own.hasCurrentConsent(), isFalse);
      await own.give();
      expect(await kritzel.hasCurrentConsent(), isTrue);
      // A new Kritzel AI text asks again; the own account's stays.
      version = 2;
      expect(await kritzel.hasCurrentConsent(), isFalse);
      expect(await own.hasCurrentConsent(), isTrue);
      expect(consentVersion, 1);
    });

    test('withdrawing it stops Kritzel AI sends', () async {
      final store = ConsentStore(provider: 'kritzel-ai', versionOf: (_) => 1);
      await store.give();
      final gateway = PolicyGateway(
        consent: store,
        keys: MemoryKeyStore('sk-or-v1-install'),
        models: const FixedModels('m'),
        provider: OpenAiCompatibleProvider(
            http: MockClient((_) async => http.Response('{"data": []}', 200))),
      );
      await store.withdraw();
      await expectLater(
          gateway.complete(visionRequest()), throwsA(isA<AiNoConsent>()));
    });
  });

  group('the chosen way', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
    });

    ProviderSettings settings({String? managedId, bool ownKey = false}) =>
        ProviderSettings(
            source: () async =>
                File('assets/ai_access/providers.json').readAsStringSync(),
            managedId: managedId,
            ownKeyStored: () async => ownKey);

    test('Kritzel AI is the default of a store build without an own key',
        () async {
      expect(await settings(managedId: 'kritzel-ai').currentId(), 'kritzel-ai');
      expect(await settings(managedId: 'kritzel-ai', ownKey: true).currentId(),
          openRouterOwnId);
    });

    test('the own account found by its key stays the way when the key goes',
        () async {
      expect(await settings(managedId: 'kritzel-ai', ownKey: true).chosenId(),
          openRouterOwnId);
      expect(
          (await SharedPreferences.getInstance())
              .getString('ai_access.provider'),
          openRouterOwnId);
      expect(
          await settings(managedId: 'kritzel-ai').chosenId(), openRouterOwnId);
    });

    test('without a managed way (F-Droid) it is never used, even when chosen',
        () async {
      final fdroid = settings();
      expect(await fdroid.currentId(), openRouterOwnId);
      SharedPreferences.setMockInitialValues(
          {'ai_access.provider': 'kritzel-ai'});
      expect((await settings().current()).id, openRouterOwnId);
    });

    test('the own account chosen in a store build stays chosen', () async {
      final store = settings(managedId: 'kritzel-ai');
      await store.choose(openRouterOwnId);
      expect(await store.currentId(), openRouterOwnId);
      await store.choose('kritzel-ai');
      expect((await store.current()).keyEntry, 'ai_access.kritzelAi.key');
    });

    test('the own key store reads the own entry', () async {
      FlutterSecureStorage.setMockInitialValues(
          {SecureKeyStore.defaultEntry: 'sk-own'});
      expect(await SecureKeyStore().read(), 'sk-own');
    });
  });

  group('an update of an install that has an own key', () {
    // The bundled definitions come through the asset bundle.
    setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

    test(
        'keeps the own account: the way, the key and the consent, also when '
        'the key goes later', () async {
      SharedPreferences.setMockInitialValues({
        'ai_access.consent.version': 1,
        'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
        'ai_access.consent.provider': 'openrouter-own',
      });
      FlutterSecureStorage.setMockInitialValues(
          {'ai_access.openrouter_key': 'sk-or-v1-own'});
      // The store build's wiring, as lib/main.dart brings it.
      final container = ProviderContainer(overrides: aiAccessStoreOverrides());
      addTearDown(container.dispose);
      expect(await container.read(aiWayProvider.future), openRouterOwnId);
      expect(await container.read(keyStoreProvider).read(), 'sk-or-v1-own');
      expect(await container.read(consentStoreProvider).currentConsent(),
          isNotNull);
      expect(await container.read(aiNeedsSetUpProvider.future), isFalse);
      expect(await container.read(aiAllowanceInUseProvider.future), isFalse);
      expect(await container.read(aiAccountConnectedProvider.future), isTrue);

      await container.read(keyStoreProvider).delete();
      container
        ..invalidate(aiWayProvider)
        ..invalidate(aiNeedsSetUpProvider);
      expect(await container.read(aiWayProvider.future), openRouterOwnId);
      expect(await container.read(aiNeedsSetUpProvider.future), isFalse);
    });

    test('a store install without an own key starts on Kritzel AI, not set up',
        () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final container = ProviderContainer(overrides: aiAccessStoreOverrides());
      addTearDown(container.dispose);
      expect(await container.read(aiWayProvider.future), 'kritzel-ai');
      expect(await container.read(aiNeedsSetUpProvider.future), isTrue);
      expect(await container.read(aiAllowanceInUseProvider.future), isTrue);
    });

    test('the F-Droid build has no managed way: the own account', () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(await container.read(aiWayProvider.future), openRouterOwnId);
      expect(await container.read(aiNeedsSetUpProvider.future), isFalse);
    });
  });

  group('KritzelAiConfig', () {
    test('the bundled file', () {
      final config = KritzelAiConfig.read(
          File('assets/ai_access/kritzel_ai.json').readAsStringSync());
      expect(config.serviceUrl, Uri.parse('https://keys.kritzeltheater.app'));
      // A whole story with Gemini 3.8 Flash for plan and play and the default stager costs
      // 0.0071 USD at the 90th percentile (round 1 of story-quality; plan writer-slot, Decision
      // 4, choice (c)), rounded up to two significant digits: 150 stories for 1.08 USD stay.
      expect(config.storyCostUsd, 0.0072);
      expect((config.subscriptionUsd / config.storyCostUsd).floor(), 150);
      expect(config.cleanUpStories, 12);
      expect(config.playCloudProjectNumber, isNull);
    });

    test('a broken file or a URL other than https keeps the built-in values',
        () {
      expect(KritzelAiConfig.read('nope').serviceUrl,
          KritzelAiConfig.fallback.serviceUrl);
      expect(
          KritzelAiConfig.read(
                  '{"serviceUrl": "http://evil.example", "storyCostUsd": -1}')
              .serviceUrl,
          KritzelAiConfig.fallback.serviceUrl);
    });
  });
}
