// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart' show AiText;
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show encodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart'
    show writeRequestOf;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'effect_structure_eval.dart';
import 'story_eval.dart';
import 'story_inputs.dart';

/// The structure rounds' dry run (plan effects-round-2, T3): every arm's menu replaces the
/// app's effect lines in a real request (strict), the made-up inputs build, the draft vocabulary
/// reads, and two recorded made-up answers score as expected; rounds 3 and 4 (T12): the app arm
/// sends the app's own request, J30 holds, and a made-up written story scores. No key, nothing
/// leaves the machine.
void main() {
  final vocabulary = shippedEffectVocabulary();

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
      if (arm == EffectArm.app) continue;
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

  test('the app arm sends the app\'s own request: its menu in the input', () {
    final input =
        folderInputs(loadInputPhotos(names: {'kite-over-the-meadow'})).single;
    final job = j30.firstWhere((j) => j.id == 'weather-gale');
    final prompt = armPrompt(job, EffectArm.app);
    expect(prompt.instructionRewrites, isEmpty);
    final request = (requestOf(input, prompt) as StoryRequestReady).request;
    final sent = rewriteRequest(writeRequestOf(request), const [],
        strict: true, instructions: prompt.instructionRewrites);
    expect((sent.parts.single as AiText).text, contains('storm:rain'));
  });

  test('J30 is J16 plus two photos without a prompt and twelve prompts', () {
    expect(j30, hasLength(30));
    expect(j30.take(16), j16);
    expect({for (final j in j30) j.id}, hasLength(30));
    final more = j30.skip(16);
    expect(more.where((j) => j.text.isEmpty), hasLength(2));
    final prompts = more.where((j) => j.text.isNotEmpty);
    expect(prompts, hasLength(12));
    expect(prompts.where((j) => !j.realSet), hasLength(3));
    expect(prompts.where((j) => j.labels.notCuddly.isNotEmpty), hasLength(6));
    expect({for (final j in prompts) j.language}, {'de', 'en'});
  });

  test('scores what the mapper made of a written story', () {
    final dir = Directory.systemTemp.createTempSync('effect-written');
    addTearDown(() => dir.deleteSync(recursive: true));
    const fox = RoleId('fox');
    final script = StoryScript(
      cast: const [CastMember(id: fox, name: 'Fox', figure: FigureRef('fox'))],
      scenes: [
        Scene(
          id: 'a',
          look: SceneLook(time: const LookId('sunset')),
          onStage: const [Placement(role: fox, at: StagePoint(0.5, 0.85))],
          timeline: [
            StageEffectStep(const EffectId('light:lamp'),
                settings: EffectSettings(const {'tint': 'red'})),
            const StageEffectStep(EffectId('light:candle'),
                source: RoleTarget(fox)),
            StageEffectStep(const EffectId('weather'),
                settings: EffectSettings(const {'more': 'sandy'})),
            const SayStep(RoleSpeaker(fox), 'Hello.'),
            LookStep(time: LookIds.night),
          ],
        ),
      ],
    );
    final now = DateTime.utc(2026, 12, 24);
    final path = '${dir.path}/scripts/model-a/one.story.json';
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(encodeStory(Story(
          id: const StoryId('one'),
          title: 'One',
          language: 'en',
          createdAt: now,
          updatedAt: now,
          content: ScriptedStory(script)))));
    File('${dir.path}/raw/model-a/one-write.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode({
        'model': 'model-a',
        'prompt': 'app__light-candles',
        'script': path,
        'inputCharacters': 9000,
        'asked': [
          {'kind': 'effectTail', 'word': 'sandy'},
          {'kind': 'effect'},
        ],
      }));
    final s = scoreWrittenStories(dir.path, vocabulary)['model-a']!;
    expect(s['stories'], 1);
    expect(s['scenes with a state look'], 1);
    expect(s['look steps changing the time'], 1);
    expect(s['effect steps'], 3);
    expect(s['effect steps by category default'], 1);
    expect(s['effect steps with unread words'], 1);
    expect(s['light effects'], 2);
    expect(s['light effects with a tint given'], 1);
    expect(s['light effects with a tint derived'], 1);
    expect(s['light effects with a source'], 1);
    expect(s['wishes/effectTail'], 1);
    expect(s['wishes/effect'], 1);
    expect(s['input characters max'], 9000);
    expect(s['rate/tint given %'], 50);
  });

  test('JS16 (plan shadows): 10 jobs on the real set, 6 made up, a control',
      () {
    expect(js16, hasLength(16));
    expect({for (final j in js16) j.id}, hasLength(16));
    expect(js16.where((j) => j.realSet), hasLength(10));
    expect({for (final j in js16) j.language}, {'de', 'en'});
    final kinds = {
      for (final j in js16)
        for (final k in (j.labels.shadowKind ?? '').split('|'))
          if (k.isNotEmpty) k,
    };
    expect(kinds, {'looming', 'passing', 'cast', 'none', 'area'});
    expect(
        js16.where((j) =>
            j.labels.shadowKind == null &&
            !j.labels.sunny &&
            j.labels.castLight == null),
        hasLength(1),
        reason: 'one control without any shadow wish');
    expect(js16.where((j) => j.labels.sunny), hasLength(2));
    expect(js16.where((j) => j.labels.notCuddly.isNotEmpty), hasLength(8));
    for (final j in js16) {
      expect(j.photo.startsWith('real:'), j.realSet, reason: j.id);
    }
    // The made-up jobs' requests build with the app's own writer (the app arm).
    final madeUp = [
      for (final j in js16)
        if (!j.realSet) j
    ];
    final inputs = {
      for (final i in folderInputs(
          loadInputPhotos(names: {for (final j in madeUp) j.photo})))
        i.id: i,
    };
    for (final j in madeUp) {
      expect(requestOf(inputs[j.photo]!, armPrompt(j, EffectArm.app)),
          isA<StoryRequestReady>(),
          reason: j.id);
    }
  });

  test('scores the shadows of a written story (plan shadows)', () {
    final dir = Directory.systemTemp.createTempSync('shadow-written');
    addTearDown(() => dir.deleteSync(recursive: true));
    const girl = RoleId('girl'), monster = RoleId('monster');
    final script = StoryScript(
      cast: const [
        CastMember(id: girl, name: 'Girl', figure: FigureRef('girl')),
        CastMember(id: monster, name: 'Monster', figure: FigureRef('monster')),
      ],
      scenes: [
        Scene(
          id: 'a',
          look: SceneLook(time: const LookId('darkRoom')),
          onStage: const [Placement(role: girl, at: StagePoint(0.4, 0.85))],
          stageWish: 'a long shadow on the wall',
          timeline: const [
            StageEffectStep(EffectId('light:candle'), source: RoleTarget(girl)),
            StageEffectStep(EffectId('shadow:looming'), target: monster),
            EnterStep(monster, StagePoint(0.7, 0.85),
                from: StageDirection.right),
            StageEffectStep(EffectId('shadow:passing:bird')),
          ],
        ),
      ],
    );
    final now = DateTime.utc(2026, 12, 24);
    void write(String job, StoryScript script) {
      final path = '${dir.path}/scripts/model-a/$job.story.json';
      File(path)
        ..createSync(recursive: true)
        ..writeAsStringSync(jsonEncode(encodeStory(Story(
            id: StoryId(job),
            title: job,
            language: 'en',
            createdAt: now,
            updatedAt: now,
            content: ScriptedStory(script)))));
      File('${dir.path}/raw/model-a/$job-write.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(jsonEncode({
          'model': 'model-a',
          'prompt': 'app__$job',
          'script': path,
          'valid': true,
          'inputCharacters': 9500,
        }));
    }

    write('shadow-monster-wall', script);
    write('shadow-control', script);
    final s = scoreShadowStories(dir.path, js16)['model-a']!;
    expect(s['stories'], 2);
    expect(s['shadow kind asked'], 1);
    expect(s['shadow kind right'], 1);
    expect(s['looming off stage asked'], 1);
    expect(s['looming off stage right'], 1);
    expect(s['shadow ids where none was asked'], 1, reason: 'the control');
    expect(s['shadow kinds written/passing'], 2);
    expect(s['shadow stage wishes'], 2);
    expect(s['rate/valid after repair %'], 100);
    final signals = shadowSignalsOf(script);
    expect(signals.passingShapes, {'bird'});
    expect(signals.placedLight, isTrue);
    expect(signals.sunny, isFalse);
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
