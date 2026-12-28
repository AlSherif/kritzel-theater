// SPDX-License-Identifier: AGPL-3.0-or-later

// The stager's request sizes (plan writer-pipeline; review "Lights & stage", H2; the follow-up
// of plan writer-lights). Since the pipeline the writer's request is split in two: the
// playwright's carries the wish and the craft cards, the stager's the stage's grammar, the
// vocabularies, the family's material and the play. Each section of the stager's request has a
// budget (`StageBudget`); here the longest instructions and the evals' inputs (the largest
// the writer takes) are held to them, with the largest play, and the repair is counted without
// the answer it repairs. A section that grows past its budget fails here, not at a family's.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart' show AiText;
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart'
    show checkRequestLimits, maxTextCharacters;
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart'
    as app;
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';
import 'package:kritzel_theater/features/stories/writing/data/stage_requests.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'story_eval.dart';
import 'story_inputs.dart' hide ModifierKind, StoryModifier;
import 'story_modifiers.dart';

/// A play of [chars] characters at least: lines of the longest kind the play step asks for
/// (120 characters for a figure, 160 for the narrator), with stage business between them.
app.Play _playOf(int chars, {String speaker = 'Hoppel'}) {
  final scenes = <List<app.PlayItem>>[[]];
  var size = 0;
  for (var i = 0; size < chars; i++) {
    final item = switch (i % 5) {
      0 => app.StageBusiness('b' * 70),
      1 => app.PlayLine(null, 'n' * 160),
      _ => app.PlayLine(speaker, 'd' * 120),
    };
    if (i > 0 && i % 12 == 0) scenes.add([]);
    scenes.last.add(item);
    size += '$item'.length + 5;
  }
  return app.Play('T' * 40, scenes);
}

int _size(Object request) {
  final r = request as dynamic;
  return (r.instructions as String).length +
      (r.parts as List)
          .whereType<AiText>()
          .fold<int>(0, (n, p) => n + p.text.length);
}

void main() {
  late List<StoryRequest> requests;

  setUpAll(() {
    final inputs = buildInputs(loadInputPhotos());
    final prompts = [
      for (final p in storyPrompts) WriterPrompt.of(p),
      for (final p in modifierPrompts(ModifierRun.values.toSet()))
        WriterPrompt.of(p),
    ];
    requests = [
      for (final prompt in prompts)
        if (requestOf(inputsById(inputs)[prompt.input]!, prompt)
            case StoryRequestReady(:final request))
          request,
    ];
  });

  test('the budgets sum to the gateway\'s limit', () {
    expect(requestLimit, maxTextCharacters);
    for (final length in [app.PlayLength.short, app.PlayLength.full]) {
      expect(
          StageBudget.instructions +
              StageBudget.vocabulary +
              StageBudget.wish +
              StageBudget.play(length) +
              StageBudget.material(length),
          requestLimit);
    }
  });

  test('the stager\'s instructions keep to their budget, with every task', () {
    for (final task in [
      stageTask,
      '$stageTask\n$stageChangeTask',
      repairStageTask,
    ]) {
      expect(stageInstructions(task: task).length,
          lessThanOrEqualTo(StageBudget.instructions),
          reason: task);
    }
  });

  test(
      'every eval input: the vocabulary and the wish keep to their budgets, '
      'the brief sheet leaves room for a short play', () {
    expect(requests.length, greaterThan(100));
    var largest = 0, vocabulary = 0, wish = 0;
    for (final request in requests) {
      final sheet = briefStageSheet(request);
      if (sheet.material.length > largest) largest = sheet.material.length;
      if (sheet.vocabulary.length > vocabulary) {
        vocabulary = sheet.vocabulary.length;
      }
      if (sheet.wish.length > wish) wish = sheet.wish.length;
      expect(
          sheet.vocabulary.length, lessThanOrEqualTo(StageBudget.vocabulary));
      expect(sheet.wish.length, lessThanOrEqualTo(StageBudget.wish));
      expect(sheet.material.length,
          lessThanOrEqualTo(StageBudget.material(app.PlayLength.short)));
      expect(stageFits(request, app.PlayLength.short), isTrue);
    }
    // ignore: avoid_print
    print('Stager: largest brief material $largest, vocabulary $vocabulary, '
        'wish $wish characters (limit $requestLimit)');
  });

  test(
      'the stage request fits the gateway with the largest play, for every '
      'input that fits', () {
    var longest = 0, full = 0;
    for (final request in requests) {
      for (final length in [app.PlayLength.short, app.PlayLength.full]) {
        if (!stageFits(request, length)) continue;
        if (length == app.PlayLength.full) full++;
        final play = _playOf(StageBudget.play(length) - 400);
        expect(
            playBlock(play).length,
            inInclusiveRange(
                StageBudget.play(length) - 400, StageBudget.play(length)));
        final stage = stageRequestOf(request, play);
        expect(() => checkRequestLimits(stage), returnsNormally);
        if (_size(stage) > longest) longest = _size(stage);
      }
    }
    // Most inputs leave room for a full-length play too.
    expect(full, greaterThan(requests.length ~/ 2));
    // ignore: avoid_print
    print('Stager: longest request $longest characters; a full play fits '
        '$full of ${requests.length} inputs');
  });

  test(
      'the repair is counted without the answer it repairs: it leaves the '
      'answer at least 8,000 characters with the largest input and play (the '
      'longest answer of round 1, its lines as numbers: 7,232)', () {
    var least = requestLimit;
    for (final request in requests) {
      for (final length in [app.PlayLength.short, app.PlayLength.full]) {
        if (!stageFits(request, length)) continue;
        final play = _playOf(StageBudget.play(length) - 400);
        final room = repairAnswerRoom(request, play);
        if (room < least) least = room;
        expect(room, greaterThanOrEqualTo(8000));
      }
    }
    // ignore: avoid_print
    print('Stager: the repair leaves the answer at least $least characters');
  });
}
