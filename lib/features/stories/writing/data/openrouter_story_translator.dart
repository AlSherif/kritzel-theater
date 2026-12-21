// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../script/script.dart';
import '../domain/script_author.dart' show AuthorAiProblem;
import '../domain/story_translator.dart';
import 'llm/translation_format.dart';
import 'openrouter_script_author.dart' show authorFailureOf;

/// The translator on `ai_access`'s gateway (plan versions-and-translation, Decisions 5 and 6),
/// on the `story` slot with its model and reasoning effort from the settings. The gateway checks
/// consent, the key and the limits, adds the kid-safe preamble and sends with
/// `data_collection: deny`; only the story's texts are sent. As the writer: one answer, one
/// retry when it is cut off or unreadable (`AiInvalidOutput`), one repair round when an id is
/// missing or a text is too long; at most three sends per tap, which [estimateCostUsd] covers.
/// A story too long for one request is refused before anything is sent.
final class OpenRouterStoryTranslator implements StoryTranslator {
  OpenRouterStoryTranslator(this._gateway);

  final AiGateway _gateway;

  @override
  Future<double?> estimateCostUsd(List<ScriptText> texts, String title,
      {required String from, required String to}) async {
    final CostEstimate? estimate;
    try {
      estimate = await _gateway.estimate(_first(texts, title, from, to));
    } on ArgumentError {
      return null;
    }
    // The first send, the retry and the repair, each up to the full output cap.
    return estimate == null ? null : 3 * estimate.maxUsd;
  }

  @override
  Future<TranslatedTexts> translate(List<ScriptText> texts, String title,
      {required String from, required String to}) async {
    var sends = 0;
    double? cost;
    String? model;
    Future<Map<String, Object?>> send(AiRequest r, {bool retry = false}) async {
      for (var attempt = 0;; attempt++) {
        sends++;
        try {
          final result = await _gateway.complete(r);
          model = result.model;
          if (result.usage.costUsd case final c?) cost = (cost ?? 0) + c;
          return result.json;
        } on AiInvalidOutput {
          if (retry && attempt == 0) continue;
          throw TranslationAiFailed(AuthorAiProblem.invalidOutput,
              costUsd: cost, sends: sends);
        } on AiFailure catch (failure) {
          final f = authorFailureOf(failure);
          throw TranslationAiFailed(f.problem,
              dailyLimitResetsAt: f.dailyLimitResetsAt,
              costUsd: cost,
              sends: sends);
        } on ArgumentError {
          // Beyond the gateway's limits: nothing was sent.
          sends--;
          throw const TranslationTooLong();
        }
      }
    }

    var answer = await send(_first(texts, title, from, to), retry: true);
    var read = readTranslation(answer);
    // A story without a title gets none back (the use case keeps the original's).
    final withTitle = title.trim().isNotEmpty;
    var problems = translationProblems(read, texts, withTitle: withTitle);
    if (problems.isNotEmpty) {
      try {
        answer = await send(translationAiRequest(
            translationInstructions(
                from: from, to: to, task: repairTranslationTask),
            repairTranslationInputOf(texts, title, answer, problems,
                from: from, to: to)));
      } on TranslationTooLong {
        throw TranslationInvalid(
            [...problems, 'the story is too long for a repair round'],
            answer: answer, costUsd: cost, sends: sends);
      }
      read = readTranslation(answer);
      problems = translationProblems(read, texts, withTitle: withTitle);
      if (problems.isNotEmpty) {
        throw TranslationInvalid(problems,
            answer: answer, costUsd: cost, sends: sends);
      }
    }
    final asked = {for (final t in texts) t.id};
    return TranslatedTexts(
      title: read.title ?? '',
      texts: {
        for (final MapEntry(:key, :value) in read.texts.entries)
          if (asked.contains(key)) key: value,
      },
      answer: answer,
      model: model,
      costUsd: cost,
      sends: sends,
    );
  }

  AiRequest _first(
          List<ScriptText> texts, String title, String from, String to) =>
      translationAiRequest(
          translationInstructions(from: from, to: to, task: translateTask),
          translationInputOf(texts, title, from: from, to: to));
}
