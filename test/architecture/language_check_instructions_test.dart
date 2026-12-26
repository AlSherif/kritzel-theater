// SPDX-License-Identifier: AGPL-3.0-or-later

// The instructions pass (plan language-check, Decision 2): the app's own fixed texts that go out
// with a request (every consumer's instructions in both languages, the writer's tasks, the story
// modifiers' labels and instructions, the audience preambles and the gateway's repair and word
// retry templates) pass the word check for young children with the bundled lists. The check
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
import 'package:kritzel_theater/features/stories/writing/data/llm/translation_format.dart';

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

  void passes(String name, String text) {
    final hits = [for (final h in check.check(text, AiAudience.child)) h.word];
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
    for (final (from, to) in [('de', 'en'), ('en', 'de')]) {
      for (final task in [translateTask, repairTranslationTask]) {
        passes('translation $from→$to',
            translationInstructions(from: from, to: to, task: task));
      }
    }
  });

  test('every craft card\'s labels and text pass', () {
    expect(shippedCraftDeck.cards, hasLength(40));
    for (final card in shippedCraftDeck.cards) {
      passes('${card.kind} ${card.id}',
          '${card.label('en')}\n${card.label('de')}\n${card.text}');
    }
  });

  test('the preambles and the gateway\'s templates pass', () {
    for (final audience in const [
      AiAudience.child,
      AiAudience.teen,
      AiAudience.adult
    ]) {
      passes('preamble ${audience.id}', AudienceRules(audience).preamble());
    }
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
    passes(
        'word retry template',
        textOf(
            PolicyGateway.wordRetryOf(request, AiAudience.child, const ['x'])));
  });
}
