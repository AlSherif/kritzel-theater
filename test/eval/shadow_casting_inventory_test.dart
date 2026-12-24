// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'shadow_casting_inventory.dart';

/// How the default cast shadows would show (plan shadows, T6). The dry run counts a code-built,
/// made-up story and the committed sets in every `flutter test`; the full run also reads plan
/// effects-round-2's local round-3 and round-4 scripts (when present) and writes counts only to
/// `build/shadow_inventory/`:
///
/// ```sh
/// KRITZEL_SHADOW_INVENTORY=1 flutter test test/eval/shadow_casting_inventory_test.dart
/// ```
void main() {
  final glows = weatherSunGlows('assets/theater/looks');

  test('counts the levels and signals of a made-up story (dry run)', () {
    Scene scene(String id, SceneLook look,
            [List<TimelineStep> steps = const []]) =>
        Scene(id: id, transition: const Cut(), look: look, timeline: steps);
    final script = StoryScript(
      cast: const [
        CastMember(id: RoleId('cat'), name: 'Cat', figure: FigureRef('f1')),
      ],
      scenes: [
        scene('clear', SceneLook(weather: const LookId('clear'))),
        scene('sunny', SceneLook(weather: const LookId('sunny'))),
        scene('cloudy', SceneLook(weather: const LookId('cloudy'))),
        scene('sunset', SceneLook(time: const LookId('sunset'))),
        scene('cellar', SceneLook(time: const LookId('darkRoom')), [
          const StageEffectStep(EffectId('light:candle'),
              source: PointTarget(StagePoint(0.3, 0.6))),
          const StageEffectStep(EffectId('shadow:looming'),
              target: RoleId('cat')),
        ]),
        scene('night', SceneLook(time: const LookId('night'))),
      ],
    );
    final counts = countShadows([script], sunGlow: glows);
    expect(counts['scenes'], 6);
    expect(counts['level/mild'], 2);
    expect(counts['level/real'], 2);
    expect(counts['level/none'], 2);
    expect(counts['signal/cornerSun'], 2);
    expect(counts['signal/sunnyWeather'], 1);
    expect(counts['signal/lowSun'], 1);
    expect(counts['signal/placedLight'], 1);
    expect(counts['mild by the corner sun alone'], 1);
    expect(counts['dark scenes (a drawn lamp would cast)'], 2);
    expect(counts['shadow ids/shadow:looming'], 1);
  });

  test('reads the committed sets', () {
    final pack = samplePackScripts('assets/samples');
    expect(pack, hasLength(22));
    final tests = storyScriptsIn('test/fixtures/test_stories/stories');
    expect(tests, isNotEmpty);
    final counts = countShadows([...pack, ...tests], sunGlow: glows);
    expect(
        counts['scenes'],
        (counts['level/real'] ?? 0) +
            (counts['level/mild'] ?? 0) +
            (counts['level/none'] ?? 0));
  });

  final full = Platform.environment['KRITZEL_SHADOW_INVENTORY'];
  test('counts the three sets', () {
    final sets = writeShadowInventory(
        samplesDir: 'assets/samples',
        testStoriesDir: 'test/fixtures/test_stories/stories',
        evalDataDir: '../kritzel-theater-evaldata',
        looksDir: 'assets/theater/looks',
        outDir: 'build/shadow_inventory');
    for (final MapEntry(:key, :value) in sets.entries) {
      // ignore: avoid_print
      print('$key: $value');
    }
  },
      skip: full == null || full.isEmpty
          ? 'KRITZEL_SHADOW_INVENTORY is not set'
          : false);
}
