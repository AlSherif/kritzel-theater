// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/domain/ai_request.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The model per slot: the parent's choice over the bundled default (ADR-0016 item 6).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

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
}
