// SPDX-License-Identifier: AGPL-3.0-or-later

// The writer's effect words (plan script-author, Decision 15; grown from the story spike's
// dry run): a free text that ends lasting weather maps to its end step, only the weather of its
// own clause and only where a word says it ends.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_format.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';

import 'writing_fixtures.dart';

Map<String, Object?> _effect(String text) => {
      'action': 'effect',
      'who': 'stage',
      'text': text,
      'x': 0,
      'y': 0,
      'side': 'none',
      'seconds': 0,
      'amount': 0,
      'parts': const [],
    };

void main() {
  test('a stage effect that ends the weather maps to its end step', () {
    final (:script, :mapped) = mapWrittenStory(
        readStory({
          'title': 'Regen',
          'mood': 'calm',
          'look': 'paper',
          'outline': const [],
          'cast': const [],
          'scenes': [
            {
              'scene': 1,
              'id': '',
              'place': 'p1',
              'transition': 'fade',
              'journey': false,
              'start': const [],
              'steps': [
                _effect('rain starts'),
                {
                  ..._effect(''),
                  'action': 'say',
                  'who': 'narrator',
                  'text': 'Es regnet!'
                },
                _effect('rain stops'),
                _effect('rain starts'),
                _effect('rain stops, sun shines bright'),
                _effect('Der Regen hört auf'),
                _effect('rainbow over the clouds'),
                {..._effect('rain'), 'action': 'end'},
                {..._effect('all'), 'action': 'end'},
              ],
              'stageWish': '',
            },
          ],
        }),
        meadowRequest());
    expect(mapped.problems, isEmpty);
    expect(validateScript(script), isA<ValidScript>());
    expect(
        [
          for (final step in script.scenes.single.timeline)
            switch (step) {
              StageEffectStep(:final effect) =>
                'play ${stageEffectWord(effect)}',
              StageEffectEnd(:final effect) =>
                'end ${effect == null ? null : stageEffectWord(effect)}',
              _ => null,
            },
        ].nonNulls,
        [
          'play rain',
          'end rain',
          'play rain',
          'end rain',
          'play day',
          'end rain',
          'play rainbow',
          'end rain',
          'end null',
        ]);
    // A rainbow is a stage effect now (plan writer-looks); nothing is left for a wish.
    expect(script.scenes.single.stageWish, isNull);
  });

  test('an end names only the weather of its own clause', () {
    List<String> ends(String effect) => [
          for (final end in stageEffectEndsOf(effect).ends)
            stageEffectWord(end.effect!),
        ];
    expect(ends('the rain is over'), ['rain']);
    expect(
        ends('Der Schnee ist vorbei und der Wind hört auf'), ['snow', 'wind']);
    expect(ends('the clouds go away and rain starts'), ['clouds']);
    expect(stageEffectEndsOf('the clouds go away and rain starts').rest,
        'rain starts');
    expect(ends('the rain stops and snow starts'), ['rain']);
    expect(ends('the rain stops at the window'), ['rain']);
    for (final starts in [
      'the sun comes back',
      'Es regnet auf den Weg',
      'Man hört den Wind, es regnet auf das Dach',
      'In the end, rain falls',
    ]) {
      expect(ends(starts), isEmpty, reason: starts);
      expect(stageEffectEndsOf(starts).rest, starts);
    }
  });

  test('effect words: the exact ones first, then the free text', () {
    expect(stageEffectOf('night'), EffectIds.dayToNight);
    expect(stageEffectOf('Es wird Nacht'), EffectIds.dayToNight);
    expect(stageEffectOf('thunder and lightning'), EffectIds.weatherThunder);
    expect(stageEffectOf('a rainbow'), EffectIds.weatherRainbow);
    expect(stageEffectOf('the stage shakes'), isNull);
    expect(figureEffectOf('fall over'), EffectIds.figureFallOver);
    expect(figureEffectOf('hüpft'), EffectIds.figureHop);
    expect(figureEffectOf('a song'), isNull);
    for (final id in figureEffectIds.values) {
      expect(figureEffectOf(figureEffectWord(id)), id);
    }
    for (final MapEntry(key: word, value: id) in stageEffectIds.entries) {
      expect(stageEffectOf(word), id);
      expect(stageEffectWord(id), word);
    }
    // An id without a word of this format is written as itself.
    expect(stageEffectWord(const EffectId('shadow:area')), 'shadow:area');
    expect(lastingEffectsIn('rain and wind'),
        [EffectIds.weatherRain, EffectIds.weatherWind]);
    expect(lastingEffectsIn('the rainbow'), [EffectIds.weatherRainbow]);
    expect(lastingEffectsIn('the rain'), [EffectIds.weatherRain]);
  });
}
