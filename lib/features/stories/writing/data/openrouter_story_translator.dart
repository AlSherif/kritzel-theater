// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../script/script.dart';
import '../domain/script_author.dart' show AuthorAiProblem;
import '../domain/story_translator.dart';
import 'llm/translation_format.dart';
import 'openrouter_script_author.dart'
    show authorFailureOf, flaggedTextsOf, outgoingOf, storyAudienceOf;
import '../domain/sent_texts.dart';

/// The translator on `ai_access`'s gateway (plan versions-and-translation, Decisions 5 and 6),
/// on the `story` slot with its model and reasoning effort from the settings. The gateway checks
/// consent, the key and the limits, adds the kid-safe preamble and sends with
/// `data_collection: deny`; only the story's texts are sent. The translator passes its check (an
/// id missing, a text too long) and its repair request; the gateway's one loop (plan
/// provider-port, D3) sends at most one repair, or the request once more when the answer is cut
/// off or unreadable, and the language check's one word retry (plan language-check): at most three
/// sends per tap, which the gateway's estimate counts. A story
/// too long for one request is refused before anything is sent.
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
    // The first send and the repair, each up to the full output cap (the gateway counts both).
    return estimate?.maxUsd;
  }

  @override
  Future<TranslatedTexts> translate(List<ScriptText> texts, String title,
      {required String from, required String to}) async {
    final AiResult result;
    try {
      result = await _gateway.complete(_first(texts, title, from, to));
    } on ArgumentError {
      // Beyond the gateway's limits: nothing was sent.
      throw const TranslationTooLong();
    } on AiUnsuitableInput catch (failure) {
      throw TranslationUnsuitableRequest(flaggedTextsOf(failure),
          audience: failure.audience.id);
    } on AiUnsuitableContent catch (failure) {
      // Kept (paid for, never dropped), for a parent who chooses to see it.
      throw TranslationUnsuitableAnswer(failure.words,
          audience: failure.result.audience.id,
          texts: _textsOf(failure.result, texts),
          costUsd: failure.costUsd,
          sends: failure.sends);
    } on AiInvalidOutput catch (failure) {
      final answer = failure.answer;
      if (answer == null || failure.problems.isEmpty) {
        throw TranslationAiFailed(AuthorAiProblem.invalidOutput,
            costUsd: failure.costUsd, sends: failure.sends);
      }
      throw TranslationInvalid(failure.problems,
          answer: answer, costUsd: failure.costUsd, sends: failure.sends);
    } on AiFailure catch (failure) {
      final f = authorFailureOf(failure);
      throw TranslationAiFailed(f.problem,
          dailyLimitResetsAt: f.dailyLimitResetsAt,
          costUsd: failure.costUsd,
          sends: failure.sends);
    }
    return _textsOf(result, texts);
  }

  /// The translation [result] holds for [texts].
  static TranslatedTexts _textsOf(AiResult result, List<ScriptText> texts) {
    final read = readTranslation(result.json);
    final asked = {for (final t in texts) t.id};
    return TranslatedTexts(
      title: read.title ?? '',
      texts: {
        for (final MapEntry(:key, :value) in read.texts.entries)
          if (asked.contains(key)) key: value,
      },
      answer: result.json,
      model: result.model,
      costUsd: result.usage.costUsd,
      sends: result.sends,
      audience: storyAudienceOf(result),
      extraRules: result.hasExtraRules,
    );
  }

  /// The first request, with the translator's check and repair request.
  AiRequest _first(
      List<ScriptText> texts, String title, String from, String to) {
    // A story without a title gets none back (the use case keeps the original's).
    final withTitle = title.trim().isNotEmpty;
    return translationAiRequest(
      translationInstructions(from: from, to: to, task: translateTask),
      translationInputOf(texts, title, from: from, to: to),
      check: (answer) => AnswerVerdict(
          problems: translationProblems(readTranslation(answer), texts,
              withTitle: withTitle)),
      repair: (answer, problems) => translationAiRequest(
          translationInstructions(
              from: from, to: to, task: repairTranslationTask),
          repairTranslationInputOf(texts, title, answer, problems,
              from: from, to: to),
          outgoing: outgoingOf(_sent(texts, title))),
      outgoing: outgoingOf(_sent(texts, title)),
    );
  }

  /// The story's texts this translation sends, each by its id, and the title.
  static Iterable<SentText> _sent(List<ScriptText> texts, String title) sync* {
    for (final t in texts) {
      yield (kind: SentTextKind.storyLine, ref: t.id, text: t.text);
    }
    yield (kind: SentTextKind.storyTitle, ref: null, text: title);
  }
}
