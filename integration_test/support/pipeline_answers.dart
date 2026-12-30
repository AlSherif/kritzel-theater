// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart'
    show AiAnswerKind;

// What a test's fake AI answers the writer's pipeline with (ADR-0038): the playwright asks for
// a play as text on the slot `writer`, then the stager for its staging on the slot `story`. A
// fake that answers with a story in the LLM format (its lines typed) gives the play of that
// story first; the stager's typed lines are then the play's, word for word.

/// Whether [request] is the playwright's (a play as text).
bool isPlayRequest(AiRequest request) => request.slot == AiModelSlot.writer;

/// Whether [request] asks the playwright to revise a play (a change of the story).
bool isReviseRequest(AiRequest request) =>
    isPlayRequest(request) &&
    request.instructions.contains('The family watched the play below');

/// The play that [story] (an answer in the LLM format) says, as the playwright's text answer:
/// a short plan, the marker, the title and every `say` step's line under its speaker's name.
AiResult playAnswerOf(Map<String, Object?> story,
    {String model = 'fake/play'}) {
  final names = {
    for (final member in (story['cast'] as List? ?? const []))
      '${(member as Map)['role']}': '${member['name']}',
  };
  final lines = <String>['TITLE: ${story['title']}'];
  for (final (i, scene) in (story['scenes']! as List).indexed) {
    if (i > 0) lines.add('---');
    for (final step in (scene as Map)['steps']! as List) {
      if (step case {'action': 'say', 'who': final who, 'text': final text}) {
        lines.add('${names[who] ?? 'Narrator'}: $text');
      }
    }
  }
  return AiResult(
      json: {
        'text': 'WANT: the ball\nBEATS:\n1. It begins.\n2. BUT it ends well.\n'
            'TITLE: ${story['title']}\n=== PLAY ===\n${lines.join('\n')}',
      },
      kind: AiAnswerKind.text,
      model: model,
      usage:
          const AiUsage(inputTokens: 800, outputTokens: 300, costUsd: 0.0005));
}

/// The figures "Everyone plays" (ADR-0035) asks for in the stager's request [text], as the
/// request names them (`f1`, `f2`, …); empty when the family didn't ask.
List<String> everyonePlaysAliases(String text) {
  final line = RegExp(r'^Everyone plays: .*$', multiLine: true)
      .firstMatch(text)
      ?.group(0);
  if (line == null) return const [];
  return [for (final m in RegExp(r'(f\d+) "').allMatches(line)) m.group(1)!];
}
