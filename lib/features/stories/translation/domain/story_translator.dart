// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library_model.dart'
    show FlaggedText, SentTextKind, StoryAudience;
import '../../script/script.dart';

/// Translates a story's texts (plan versions-and-translation, Decision 6): the port in
/// `translation/domain`, its adapter on `ai_access`'s gateway in `translation/data` (the `story` slot,
/// text only). Nothing is sent without the family's tap: the caller asks `ensureAiSend` with
/// [estimateCostUsd] first. Throws a [TranslationProblem].
abstract interface class StoryTranslator {
  /// [texts] (as `storyTexts` lists them) and the story's [title] from language [from] into
  /// [to] (BCP 47, `de` or `en`): one answer and at most one more send, the AI gateway's repair
  /// (when it is cut off or unreadable, an id is missing or a text is empty or too long; plan
  /// provider-port). The result names every
  /// id of [texts], each within its stored limit.
  Future<TranslatedTexts> translate(List<ScriptText> texts, String title,
      {required String from, required String to});

  /// What one [translate] may cost at most in USD: the first send and the gateway's repair
  /// (review B7, plan provider-port); null when the price is unknown (offline, not connected, no consent yet).
  Future<double?> estimateCostUsd(List<ScriptText> texts, String title,
      {required String from, required String to});
}

/// What the translator wrote: the [title] (empty when the story has none) and a text per id, the [answer] as the model wrote it
/// (never cut or dropped), who answered and what it cost, and the [audience] whose rules it was
/// written under, with [extraRules] when the parent's extra rules were in force (plan
/// audience-setting, Decision 5: a translation records the rules that made its text).
final class TranslatedTexts {
  TranslatedTexts(
      {required this.title,
      required Map<String, String> texts,
      this.answer = const {},
      this.model,
      this.costUsd,
      this.sends = 1,
      this.audience = StoryAudience.child,
      this.extraRules = false})
      : texts = Map.unmodifiable(texts);

  final String title;
  final Map<String, String> texts;
  final Map<String, Object?> answer;
  final String? model;

  /// What the sends cost as the provider reported it; null when it didn't say.
  final double? costUsd;

  /// How many requests were sent (1 to 3).
  final int sends;

  /// The audience whose rules the translation was written under.
  final StoryAudience audience;

  /// Whether the parent's extra rules were added after the fixed rules.
  final bool extraRules;
}

/// Why a translation failed.
sealed class TranslationProblem implements Exception {
  const TranslationProblem({this.costUsd, this.sends = 0});

  /// What the sends so far cost, as far as known.
  final double? costUsd;

  /// How many requests were sent (0 when nothing went out).
  final int sends;
}

/// The AI request failed ([problem], one to one with `ai_access`'s `AiProblem`).
final class TranslationAiFailed extends TranslationProblem {
  const TranslationAiFailed(this.problem,
      {this.dailyLimitResetsAt, super.costUsd, super.sends});

  final TranslationAiProblem problem;

  /// When a free model's daily limit resets (UTC), for
  /// [TranslationAiProblem.rateLimited].
  final DateTime? dailyLimitResetsAt;

  @override
  String toString() => 'TranslationAiFailed(${problem.name})';
}

/// What went wrong with the AI request: `ai_access`'s problems, one to one and by the same
/// names (the domain imports no other module; the screen maps them to `AiProblem` for the
/// message).
enum TranslationAiProblem {
  notConnected,
  noConsent,
  invalidKey,
  noCredit,
  rateLimited,
  freeModelBusy,
  offline,
  providerUnavailable,
  modelUnsupported,
  invalidOutput,
  unsuitable,
}

/// The answer still misses texts, or has empty or too long ones, after the repair round
/// ([problems]); or the translated story breaks a rule the original kept (too long to play).
/// [answer] is the last answer (paid for, never dropped).
final class TranslationInvalid extends TranslationProblem {
  TranslationInvalid(List<String> problems,
      {this.answer, super.costUsd, super.sends})
      : problems = List.unmodifiable(problems);

  final List<String> problems;
  final Map<String, Object?>? answer;

  @override
  String toString() => 'TranslationInvalid($problems)';
}

/// The story is too long for one request (the gateway's text limit); nothing was sent.
final class TranslationTooLong extends TranslationProblem {
  const TranslationTooLong();

  @override
  String toString() => 'TranslationTooLong()';
}

/// The story's texts held words not suitable for the [audience] (plan language-check): nothing
/// was sent. [findings] name each text ([SentTextKind.storyLine] by its id, or the title).
final class TranslationUnsuitableRequest extends TranslationProblem {
  TranslationUnsuitableRequest(List<FlaggedText> findings,
      {required this.audience})
      : findings = List.unmodifiable(findings);

  final List<FlaggedText> findings;
  final String audience;

  @override
  String toString() => 'TranslationUnsuitableRequest($findings)';
}

/// The translation still held words not suitable for the [audience] after the gateway's word
/// retry ([words]); [texts] is the translation kept (paid for, never dropped), for a parent who
/// chooses to see it.
final class TranslationUnsuitableAnswer extends TranslationProblem {
  TranslationUnsuitableAnswer(List<String> words,
      {required this.audience, required this.texts, super.costUsd, super.sends})
      : words = List.unmodifiable(words);

  final List<String> words;
  final String audience;
  final TranslatedTexts texts;

  @override
  String toString() => 'TranslationUnsuitableAnswer($words)';
}
