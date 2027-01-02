// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../library/library_model.dart' show SentTextKind, StoryAudience;
import '../../script/script.dart';
import '../domain/story_translator.dart';
import 'translation_format.dart';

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
      // The places are [SentTextKind]'s; one `ai_access` found itself keeps its own kind.
      throw TranslationUnsuitableRequest([
        for (final f in failure.findings)
          (kind: f.origin.kind, ref: f.origin.ref, words: f.words),
      ], audience: failure.audience.id);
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
        throw TranslationAiFailed(TranslationAiProblem.invalidOutput,
            costUsd: failure.costUsd, sends: failure.sends);
      }
      throw TranslationInvalid(failure.problems,
          answer: answer, costUsd: failure.costUsd, sends: failure.sends);
    } on AiFailure catch (failure) {
      final (problem, dailyLimitResetsAt) = _problemOf(failure);
      throw TranslationAiFailed(problem,
          dailyLimitResetsAt: dailyLimitResetsAt,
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
      // The audience whose rules the gateway sent under, as the story's own type.
      audience: StoryAudience(result.audience.id),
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
          outgoing: translationOutgoing(texts, title)),
      outgoing: translationOutgoing(texts, title),
    );
  }

  /// What went wrong, one to one, with a free model's reset time.
  static (TranslationAiProblem, DateTime?) _problemOf(AiFailure failure) =>
      switch (failure) {
        AiNotConnected() => (TranslationAiProblem.notConnected, null),
        AiNoConsent() => (TranslationAiProblem.noConsent, null),
        AiInvalidKey() => (TranslationAiProblem.invalidKey, null),
        AiNoCredit() => (TranslationAiProblem.noCredit, null),
        AiRateLimited(freeModelBusy: true, dailyLimitResetsAt: null) => (
            TranslationAiProblem.freeModelBusy,
            null
          ),
        AiRateLimited(:final dailyLimitResetsAt) => (
            TranslationAiProblem.rateLimited,
            dailyLimitResetsAt
          ),
        AiOffline() => (TranslationAiProblem.offline, null),
        AiProviderUnavailable() => (
            TranslationAiProblem.providerUnavailable,
            null
          ),
        AiModelUnsupported() => (TranslationAiProblem.modelUnsupported, null),
        AiInvalidOutput() => (TranslationAiProblem.invalidOutput, null),
        AiUnsuitableInput() || AiUnsuitableContent() => (
            TranslationAiProblem.unsuitable,
            null
          ),
      };
}

/// The story's [texts], each by its id, and its [title] as the gateway's labelled outgoing
/// text: what the language check reads before a translation is sent.
List<AiTextPart> translationOutgoing(List<ScriptText> texts, String title) => [
      for (final t in texts)
        if (t.text.trim().isNotEmpty)
          AiTextPart(t.text, AiTextOrigin(SentTextKind.storyLine, t.id)),
      if (title.trim().isNotEmpty)
        AiTextPart(title, const AiTextOrigin(SentTextKind.storyTitle)),
    ];
