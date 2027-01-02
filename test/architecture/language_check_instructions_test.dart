// SPDX-License-Identifier: AGPL-3.0-or-later

// The instructions pass (plan language-check, Decision 2): the app's own fixed texts that go out
// with a request (every consumer's instructions in both languages, the writer's tasks, the story
// modifiers' labels and instructions, the audience preambles and the gateway's repair and word
// retry templates) pass the word check for young children with the bundled lists (a preamble for
// its own audience). The check
// runs over the whole payload as a backstop, so a fixed text with a listed word would block
// every request of its kind.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/safety/data/asset_word_lists.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/drawing_parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/figure_assessment_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/ai/stage_set_request.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';
import 'package:kritzel_theater/features/stories/translation/data/translation_format.dart';

import '../features/stories/playwright/craft_deck_fixture.dart';

WordLists _bundled() {
  String read(String name) =>
      File('${AssetWordLists.folder}/$name').readAsStringSync();
  return WordLists(lists: [
    for (final language in AssetWordLists.languages)
      parseWordList(language, read('$language.txt')),
  ], allow: parseAllowList(read('allow.txt')));
}

void main() {
  final check = WordCheck(_bundled());

  void passes(String name, String text,
      [AiAudience audience = AiAudience.child]) {
    final hits = [for (final h in check.check(text, audience)) h.word];
    expect(hits, isEmpty, reason: '$name holds listed words');
  }

  test('every consumer\'s instructions pass, in German and English', () {
    for (final language in ['de', 'en']) {
      passes('scan ($language)', scanInstructions(language));
      passes('parts ($language)', partsInstructions(language));
      passes('drawing parts ($language)', drawingPartsInstructions(language));
      passes('assessment ($language)', figureAssessmentInstructions(language));
      passes('stage set ($language)', stageSetInstructions(language));
    }
    for (final task in [writeTask, changeTask, repairTask, repairChangeTask]) {
      passes('story instructions', storyInstructions(task: task));
    }
    // The stager's (plan writer-pipeline); the playwright's are the deck's cards, below.
    for (final task in [
      stageTask,
      '$stageTask\n$stageChangeTask',
      repairStageTask,
    ]) {
      passes('stage instructions', stageInstructions(task: task));
    }
    for (final (from, to) in [('de', 'en'), ('en', 'de')]) {
      for (final task in [translateTask, repairTranslationTask]) {
        passes('translation $from→$to',
            translationInstructions(from: from, to: to, task: task));
      }
    }
  });

  test('every craft card\'s labels and text pass', () {
    // The cards the family picks and the playwright's prompt cards (the craft core, the
    // audience, language and step cards).
    // With what a card says to one audience and the device notes it names (plan new-cards).
    expect(shippedCraftDeck.cards, hasLength(56));
    for (final card in shippedCraftDeck.cards) {
      passes(
          '${card.kind} ${card.id}',
          [
            card.label('en'),
            card.label('de'),
            card.text,
            ...card.textByAudience.values,
            ...card.insteadFor.values,
          ].join('\n'));
    }
    expect(shippedCraftDeck.deviceNotes, hasLength(9));
    for (final MapEntry(key: id, value: note)
        in shippedCraftDeck.deviceNotes.entries) {
      passes('device note $id', note);
    }
  });

  test('the preambles and the gateway\'s templates pass', () {
    // Each preamble goes out only under its own audience, so it must pass that audience's
    // check (the teens' names "bloody detail", a mild word that teens are not checked for). The
    // little ones' and the kids' pass the full check.
    expect(AiAudience.known, hasLength(4));
    for (final audience in AiAudience.known) {
      passes('preamble ${audience.id}', AudienceRules(audience).preamble(),
          audience);
    }
    passes('preamble little, as kids', littlePreamble);
    passes('preamble child, as the little ones', kidSafePreamble,
        AiAudience.little);
    passes(
        'extra rules frame',
        AudienceRules(AiAudience.child, extraRules: 'Be kind.')
            .preamble()
            .replaceAll('Be kind.', ''));
    final request = AiRequest(
      slot: AiModelSlot.story,
      instructions: '',
      parts: const [],
      schemaName: 'x',
      jsonSchema: const {'type': 'object'},
      maxOutputTokens: 10,
    );
    String textOf(AiRequest r) =>
        [for (final p in r.parts.whereType<AiText>()) p.text].join();
    passes('repair template',
        textOf(PolicyGateway.repairOf(request, const {}, const ['x'])));
    for (final audience in AiAudience.known) {
      passes(
          'word retry template ${audience.id}',
          textOf(PolicyGateway.wordRetryOf(request, audience, const ['x'])),
          audience);
    }
  });
}
