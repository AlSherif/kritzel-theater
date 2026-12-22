// SPDX-License-Identifier: AGPL-3.0-or-later

// The live checks' "What the AI asked for" table (plan ai-wishes-and-test-stories, T7): from
// the jobs' filtered wishes and from the older round files' needs; no request leaves the
// machine.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';

import 'ai_wishes_report.dart';

void main() {
  test('the table counts stories per wish and names the models', () {
    final table = wishesTable({
      'anthropic/claude-haiku-5.5@low|owl-night|write': const [
        AiWish(AiWishKind.weather, 'aurora'),
        AiWish(AiWishKind.effect, null),
      ],
      'meta/muse-ember-1.1@low|owl-night|write': const [
        AiWish(AiWishKind.weather, 'aurora'),
        AiWish(AiWishKind.weather, 'aurora'),
      ],
      'test-muse-cat-hearts': const [AiWish(AiWishKind.action, 'dance')],
    });
    final lines = table.split('\n');
    expect(lines[0], '| Kind | Word | Stories | Models |');
    expect(
        lines[2],
        '| weather | `aurora` | 2 | anthropic/claude-haiku-5.5@low, '
        'meta/muse-ember-1.1@low |');
    expect(
        table,
        contains(
            '| effect | (no name) | 1 | anthropic/claude-haiku-5.5@low |'));
    expect(table, contains('| action | `dance` | 1 | muse |'));
    expect(table, contains('3 stories.'));
  });

  test('the older rounds\' needs give their wishes', () {
    final wishes = wishesFromNeeds({
      'm|a|write': {
        'needs': {
          'a transition word "und"': 1,
          'a change "Es"': 1,
          'a edge "ragged"': 1,
          'a transition "swirl" (a fade played)': 1,
          'an unknown action "dance"': 2,
          'a stage effect the stage has no kind for': 1,
          'an unknown mood': 1,
          'no look (paper played)': 1,
          'an unknown look id (kept)': 3,
          'a scene without a weather': 1,
          'a time strength "deep"': 1,
          'a wash motion "swirl"': 1,
        },
        'answeredMood': 'sleepy',
        'answeredLook': '',
      },
      'm|b|write': {'needs': null},
    });
    expect(
        wishes['m|a|write'],
        unorderedEquals(const [
          AiWish(AiWishKind.transition, 'und'),
          AiWish(AiWishKind.transition, 'Es'),
          AiWish(AiWishKind.transition, 'ragged'),
          AiWish(AiWishKind.transition, 'swirl'),
          AiWish(AiWishKind.action, 'dance'),
          AiWish(AiWishKind.effect, null),
          AiWish(AiWishKind.storyMood, 'sleepy'),
          AiWish(AiWishKind.time, 'deep'),
          AiWish(AiWishKind.wash, 'swirl'),
        ]));
    expect(wishes['m|b|write'], isEmpty);
  });

  test('the writer-looks rounds read', () {
    for (final round in ['round-1', 'round-2']) {
      final json = jsonDecode(File('docs/evaluations/looks/written/$round.json')
          .readAsStringSync());
      final wishes = wishesFromNeeds(json as Map<String, Object?>);
      expect(wishes, isNotEmpty, reason: round);
      expect(wishesTable(wishes), startsWith('| Kind |'));
    }
  });

  test('asked goes to JSON and back', () {
    const asked = [
      AiWish(AiWishKind.weather, 'aurora'),
      AiWish(AiWishKind.effect, null),
    ];
    expect(askedOf(jsonDecode(jsonEncode(askedJson(asked)))), asked);
  });
}
