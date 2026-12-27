// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The model per slot: the parent's choice over the bundled default (ADR-0016 item 6).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
      'the settings read the model choice through the port, which is the '
      'stored settings (review G4)', () async {
    final settings = ModelSettings();
    final container = ProviderContainer(
        overrides: [modelSettingsProvider.overrideWithValue(settings)]);
    addTearDown(container.dispose);
    final preferences = container.read(modelPreferencesProvider);
    expect(preferences, isA<ModelPreferences>());
    expect(preferences, same(settings));
    await preferences.choose(AiModelSlot.story, 'some/model');
    expect(await settings.chosenFor(AiModelSlot.story), 'some/model');
  });

  test(
      'the model catalog and the consent check are views: no cast leads back '
      'to the raw provider or the consent store (review G4)', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(aiModelCatalogProvider), isNot(isA<AiProvider>()));
    expect(container.read(consentCheckProvider),
        isNot(same(container.read(consentStoreProvider))));
  });

  test('the bundled defaults name a model for every slot', () async {
    final defaults =
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>;
    for (final slot in AiModelSlot.values) {
      expect(defaults[slot.name], isA<String>(), reason: slot.name);
    }
    // And the app loads them from the bundle.
    expect(
        await ModelSettings().modelFor(AiModelSlot.vision), defaults['vision']);
  });

  test(
      'the story slot: Muse Ember 1.1 at low, the free one first, Haiku 5.5 '
      'as fallback (plan script-author, Decision 6)', () async {
    final settings = ModelSettings();
    expect(await settings.defaultFor(AiModelSlot.story), 'meta/muse-ember-1.1');
    expect(await settings.recommendedFor(AiModelSlot.story), [
      'meta/muse-ember-1.1:free',
      'meta/muse-ember-1.1',
      'anthropic/claude-haiku-5.5',
    ]);
    for (final model in await settings.recommendedFor(AiModelSlot.story)) {
      expect(await settings.reasoningEffortFor(AiModelSlot.story, model), 'low',
          reason: model);
    }
  });

  test(
      'the writer: Gemini 3.8 Flash at low, the stager\'s models below it as '
      'the cheaper choices (plan writer-slot, owner 2026-12-27)', () async {
    final settings = ModelSettings();
    expect(await settings.defaultFor(AiModelSlot.writer),
        'google/gemini-3.8-flash');
    final recommended = await settings.recommendedFor(AiModelSlot.writer);
    expect(recommended, [
      'google/gemini-3.8-flash',
      'meta/muse-ember-1.1',
      'meta/muse-ember-1.1:free',
      'anthropic/claude-haiku-5.5',
    ]);
    for (final model in recommended) {
      expect(
          await settings.reasoningEffortFor(AiModelSlot.writer, model), 'low',
          reason: model);
    }
    // The stager stays today's default.
    expect(await settings.defaultFor(AiModelSlot.story), 'meta/muse-ember-1.1');
  });

  group('the writer follows an earlier story choice until it has its own', () {
    const defaults = '{"story": "story/default", "writer": "writer/default"}';

    test('a stored story choice and no writer choice: that model for both',
        () async {
      SharedPreferences.setMockInitialValues(
          {'ai_access.model.story': 'family/pick'});
      final settings = ModelSettings(defaults: () async => defaults);
      expect(await settings.modelFor(AiModelSlot.story), 'family/pick');
      expect(await settings.modelFor(AiModelSlot.writer), 'family/pick');
      expect(await settings.chosenFor(AiModelSlot.writer), 'family/pick');
    });

    test('no choice at all: each slot its own default', () async {
      final settings = ModelSettings(defaults: () async => defaults);
      expect(await settings.modelFor(AiModelSlot.writer), 'writer/default');
      expect(await settings.chosenFor(AiModelSlot.writer), isNull);
    });

    test('later story choices never move the writer (the copy is once)',
        () async {
      final settings = ModelSettings(defaults: () async => defaults);
      // A fresh install: the parent picks a stager; the writer keeps its default.
      await settings.choose(AiModelSlot.story, 'stager/pick');
      expect(await settings.modelFor(AiModelSlot.story), 'stager/pick');
      expect(await settings.modelFor(AiModelSlot.writer), 'writer/default');
      // And back to the stager's default: still the writer's default.
      await settings.choose(AiModelSlot.story, null);
      expect(await settings.modelFor(AiModelSlot.writer), 'writer/default');
    });

    test('an earlier story choice is copied once; a new one is the stager\'s',
        () async {
      SharedPreferences.setMockInitialValues(
          {'ai_access.model.story': 'family/pick'});
      final settings = ModelSettings(defaults: () async => defaults);
      // Choosing a stager first settles the writer with the earlier choice.
      await settings.choose(AiModelSlot.story, 'new/stager');
      expect(await settings.modelFor(AiModelSlot.writer), 'family/pick');
      expect(await settings.modelFor(AiModelSlot.story), 'new/stager');
      expect(
          (await SharedPreferences.getInstance())
              .getString('ai_access.model.writer'),
          'family/pick');
    });

    test('a writer choice wins; choosing its default stops the following',
        () async {
      SharedPreferences.setMockInitialValues(
          {'ai_access.model.story': 'family/pick'});
      final settings = ModelSettings(defaults: () async => defaults);
      await settings.choose(AiModelSlot.writer, 'other/writer');
      expect(await settings.modelFor(AiModelSlot.writer), 'other/writer');
      expect(await settings.modelFor(AiModelSlot.story), 'family/pick');

      await settings.choose(AiModelSlot.writer, 'writer/default');
      expect(await settings.modelFor(AiModelSlot.writer), 'writer/default');
      expect(await settings.chosenFor(AiModelSlot.writer), isNull);
      await settings.choose(AiModelSlot.writer, null);
      expect(await settings.modelFor(AiModelSlot.writer), 'writer/default');
      // The story choice is untouched.
      expect(await settings.modelFor(AiModelSlot.story), 'family/pick');
    });
  });

  test('a chosen model wins, the default or null goes back to the default',
      () async {
    final settings =
        ModelSettings(defaults: () async => '{"vision": "default/model"}');
    expect(await settings.modelFor(AiModelSlot.vision), 'default/model');
    expect(await settings.chosenFor(AiModelSlot.vision), isNull);

    await settings.choose(AiModelSlot.vision, 'other/model');
    expect(await settings.modelFor(AiModelSlot.vision), 'other/model');
    expect(
        (await SharedPreferences.getInstance())
            .getString('ai_access.model.vision'),
        'other/model');

    await settings.choose(AiModelSlot.vision, 'default/model');
    expect(await settings.chosenFor(AiModelSlot.vision), isNull);
    await settings.choose(AiModelSlot.vision, 'other/model');
    await settings.choose(AiModelSlot.vision, null);
    expect(await settings.modelFor(AiModelSlot.vision), 'default/model');
  });

  test('a defaults file without the slot is an error', () async {
    final settings = ModelSettings(defaults: () async => '{}');
    await expectLater(settings.modelFor(AiModelSlot.vision), throwsStateError);
  });

  test('a reasoning effort is read per slot and model, only a known value',
      () async {
    final settings = ModelSettings(
        defaults: () async => jsonEncode({
              'vision': 'default/model',
              'reasoning': {
                'vision': {
                  'default/model': 'low',
                  'odd/model': 'turbo',
                  'number/model': 3,
                },
              },
            }));
    expect(
        await settings.reasoningEffortFor(AiModelSlot.vision, 'default/model'),
        'low');
    expect(await settings.reasoningEffortFor(AiModelSlot.vision, 'other/model'),
        isNull);
    expect(await settings.reasoningEffortFor(AiModelSlot.vision, 'odd/model'),
        isNull);
    expect(
        await settings.reasoningEffortFor(AiModelSlot.vision, 'number/model'),
        isNull);
    expect(
        await ModelSettings(defaults: () async => '{"vision": "m"}')
            .reasoningEffortFor(AiModelSlot.vision, 'm'),
        isNull);
  });

  test('the bundled reasoning efforts are known values', () async {
    final defaults =
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>;
    final reasoning = defaults['reasoning'] as Map? ?? const {};
    for (final MapEntry(:key, :value) in reasoning.entries) {
      expect(AiModelSlot.values.map((s) => s.name), contains(key));
      for (final effort in (value as Map).values) {
        expect(reasoningEfforts, contains(effort));
      }
    }
  });

  test('the recommended models per slot, in order; none without the entry',
      () async {
    final settings = ModelSettings(
        defaults: () async => jsonEncode({
              'vision': 'a/free:free',
              'recommended': {
                'vision': ['a/free:free', 'b/paid', 3, ''],
              },
            }));
    expect(await settings.recommendedFor(AiModelSlot.vision),
        ['a/free:free', 'b/paid']);
    expect(
        await ModelSettings(defaults: () async => '{"vision": "m"}')
            .recommendedFor(AiModelSlot.vision),
        isEmpty);
  });

  test(
      'the bundled default is the paid Muse Ember 1.1, among the recommended '
      'models, and every recommended one has its effort (owner, 2026-12-16)',
      () async {
    final settings = ModelSettings();
    final recommended = await settings.recommendedFor(AiModelSlot.vision);
    expect(recommended, [
      'meta/muse-ember-1.1:free',
      'meta/muse-ember-1.1',
      'anthropic/claude-haiku-5.5',
    ]);
    // The free variant was withdrawn on 2026-12-16: listed while OpenRouter offers it, not
    // the default.
    expect(
        await settings.defaultFor(AiModelSlot.vision), 'meta/muse-ember-1.1');
    expect([
      for (final model in recommended)
        await settings.reasoningEffortFor(AiModelSlot.vision, model),
    ], [
      'minimal',
      'minimal',
      'medium'
    ]);
  });
}
