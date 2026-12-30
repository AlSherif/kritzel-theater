// SPDX-License-Identifier: AGPL-3.0-or-later

// The writer's effect menu (LLM format 3, plan effects-round-2, T10): every id of the theater's
// definitions by category, the settings with their words, hints while they fit, within the
// request's size budget.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart'
    show maxTextCharacters;
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';
import 'package:kritzel_theater/features/stories/writing/domain/effect_menu_text.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_request.dart'
    show maxStoryInputCharacters;
import 'package:kritzel_theater/features/stories/writing/domain/look_choices_text.dart'
    show lookChoicesCap;

import 'look_vocabulary_fixture.dart';
import 'writing_fixtures.dart';

void main() {
  final effects = shippedLookCatalog.writerEffects;

  test('the menu names every id below a category, within its cap', () {
    final menu = describeEffectMenu(effects);
    expect(menu.length, lessThanOrEqualTo(effectMenuCap));
    for (final e in effects.entries) {
      if (e.id.segments.length < 2) continue;
      final line = menu
          .split('\n')
          .firstWhere((l) => l.startsWith(e.id.category), orElse: () => '');
      expect(line, contains(e.id.segments.skip(1).join(':')), reason: e.id.id);
    }
    // The categories in the menu's order, the settings with their words.
    expect(menu.indexOf('weather:'), lessThan(menu.indexOf('light:')));
    expect(menu, contains('tint warm/cold/'));
    expect(menu, contains('flicker none/soft/normal/strong/stutter'));
    expect(menu, contains('tint as for light'));
    expect(
        menu,
        contains('time (steady states): day, dawn, sunrise, morning, noon, '
            'afternoon, golden-hour, evening, sunset, blue-hour, dusk, night, '
            'moonlit-night.'));
    expect(menu, contains('dark (steady states): night, room, pitch-black.'));
    // The new lights, shapes and settings (plan writer-lights); a free setting names what
    // its words mean.
    expect(menu, contains('window, torch, cool, lightning.'));
    expect(menu, contains('shape wash/pool/glow/beam/side/patch;'));
    expect(
        menu,
        contains('kelvin 1000-20000; from left/right/above; radius 0.1-1.0; '
            'beam hidden/visible; stars few/some/many; '
            'shine faint/twinkling/shining; starlight yes/no.'));
    // The stars' hint names the presets (shown where the cap has room for hints).
    expect(
        describeEffectMenu(effects, cap: 5000),
        contains('star (Stars of light in the night sky: faint, twinkling, '
            'starry (a sky full) or shining (bright, they light the scene).)'));
    expect(menu, contains('storm:thunder'));
    // A larger cap adds hints, in order.
    final hinted = describeEffectMenu(effects, cap: 5000);
    expect(hinted, contains('clouds (Clouds drift'));
    expect(hinted.length, greaterThan(menu.length));
    expect(describeEffectMenu(EffectVocabulary.empty), isEmpty);
  });

  test('the request carries the menu; the budget holds', () {
    expect(
        meadowRequest().inputText, contains('Effects: an id is its category'));
    // The evals' largest request without the menu (about 10,050) with the menu fits the input
    // (the eval's dry run checks every prompt); the longest instructions with the largest
    // input fit the gateway.
    expect(10050 + describeEffectMenu(effects).length,
        lessThanOrEqualTo(maxStoryInputCharacters));
    expect(lookChoicesCap + effectMenuCap, lessThan(maxStoryInputCharacters));
    for (final task in [writeTask, changeTask, repairTask, repairChangeTask]) {
      expect(storyInstructions(task: task).length + maxStoryInputCharacters,
          lessThanOrEqualTo(maxTextCharacters));
    }
  });
}
