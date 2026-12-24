// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart' show AiText;
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart'
    show writeRequestOf;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'effect_structure_eval.dart';
import 'story_eval.dart';
import 'story_inputs.dart';

/// The structure rounds' dry run (plan effects-round-2, T3): every arm's menu replaces the
/// app's effect lines in a real request (strict), the made-up inputs build, the draft vocabulary
/// reads, and two recorded made-up answers score as expected. No key, nothing leaves the machine.
void main() {
  final vocabulary =
      readEffectVocabulary(File(draftVocabularyPath).readAsStringSync());

  test('the draft vocabulary reads, every id well formed and unique', () {
    expect(vocabulary.entries, isNotEmpty);
    final ids = [for (final e in vocabulary.entries) e.id.id];
    expect(ids.toSet(), hasLength(ids.length));
    for (final e in vocabulary.entries) {
      expect(e.id.wellFormed, isTrue, reason: e.id.id);
      final parent = e.id.parent;
      if (parent != null && !e.isState) {
        expect(vocabulary.entry(parent), isNotNull, reason: e.id.id);
      }
    }
  });

  test('every arm\'s menu replaces the effect lines of a real request', () {
    final input =
        folderInputs(loadInputPhotos(names: {'kite-over-the-meadow'})).single;
    for (final arm in EffectArm.values) {
      final job = j16.firstWhere((j) => j.photo == 'kite-over-the-meadow');
      final prompt = armPrompt(job, arm);
      final build = requestOf(input, prompt, withLights: arm != EffectArm.s2u);
      final request = (build as StoryRequestReady).request;
      final sent = rewriteRequest(writeRequestOf(request), const [],
          strict: true, instructions: prompt.instructionRewrites);
      expect(sent.instructions, contains('weather:clouds'));
      expect(sent.instructions, isNot(contains('on the stage day, night')));
      expect(
          sent.instructions,
          arm == EffectArm.s1
              ? contains('weather:rainstorm')
              : contains('weather:storm:rain'));
      if (arm == EffectArm.s3) expect(sent.instructions, contains('tint:<'));
      final text = (sent.parts.single as AiText).text;
      expect(text.contains('Its lights'),
          arm != EffectArm.s2u && text.contains('Its lights'));
    }
  });

  test('J16 has 16 jobs, 13 on the real set, half the prompts not cuddly', () {
    expect(j16, hasLength(16));
    expect(j16.where((j) => j.realSet), hasLength(13));
    final prompts = j16.where((j) => j.text.isNotEmpty);
    expect(prompts, hasLength(12));
    expect(prompts.where((j) => j.labels.notCuddly.isNotEmpty), hasLength(6));
    expect({for (final j in prompts) j.language}, {'de', 'en'});
  });

  test('scores the recorded made-up answers', () {
    final scores =
        scoreRecords('test/eval/fixtures/effect_structure', j16, vocabulary);
    final s = scores['model-a']!;
    expect(s['stories'], 2);
    expect(s['effects'], 7);
    expect(s['well-formed'], 6);
    expect(s['valid after repair'], 1);
    expect(s['how/unknownCategory'], 1);
    expect(s['unknown ids/sound:owl'], 1);
    expect(s['shadow ids/shadow:looming'], 1);
    expect(s['tint asked'], 1);
    expect(s['tint right'], 1);
    expect(s['light source named'], 1);
    expect(s['steady or change asked'], 2);
    expect(s['steady or change right'], 2);
    expect(s['not cuddly asked'], 1);
    expect(s['not cuddly present'], 1);
    expect(s['light used for darkness'], isNull);
    expect(s['shadow words in wishes or looks'], 1);
    expect(s['rate/tint right %'], 100);
  });
}
