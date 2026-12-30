// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../safety/safety_model.dart' show AiAudience;
import 'ai_request.dart' show AiTextOrigin;
import 'ai_result.dart';

/// Why a request or the connection failed; never raw HTTP. No failure is retried automatically:
/// each call may cost money, so the consumer offers "try again".
sealed class AiFailure implements Exception {
  const AiFailure({this.lastAnswer, this.sends = 0, this.costUsd});

  /// The last answer that came back before the failure (the gateway's repair could not be sent
  /// or failed: plan provider-port), paid for and kept, never dropped; null when none came.
  final Map<String, Object?>? lastAnswer;

  /// How many requests the gateway sent for the failed `complete` (0 when the provider
  /// reported the failure alone).
  final int sends;

  /// What those sends cost as the provider reported it; null when unknown.
  final double? costUsd;

  /// This failure with what the gateway's run had come to: [answer] as its [lastAnswer], the
  /// run's [sends] and [costUsd] (a repair that failed after a paid answer: plan provider-port).
  AiFailure withRun(Map<String, Object?>? answer,
          {required int sends, double? costUsd}) =>
      switch (this) {
        AiNotConnected() =>
          AiNotConnected(lastAnswer: answer, sends: sends, costUsd: costUsd),
        AiNoConsent() =>
          AiNoConsent(lastAnswer: answer, sends: sends, costUsd: costUsd),
        AiInvalidKey() =>
          AiInvalidKey(lastAnswer: answer, sends: sends, costUsd: costUsd),
        AiNoCredit() =>
          AiNoCredit(lastAnswer: answer, sends: sends, costUsd: costUsd),
        AiRateLimited(:final dailyLimitResetsAt, :final freeModelBusy) =>
          AiRateLimited(
              dailyLimitResetsAt: dailyLimitResetsAt,
              freeModelBusy: freeModelBusy,
              lastAnswer: answer,
              sends: sends,
              costUsd: costUsd),
        AiOffline() =>
          AiOffline(lastAnswer: answer, sends: sends, costUsd: costUsd),
        AiProviderUnavailable() => AiProviderUnavailable(
            lastAnswer: answer, sends: sends, costUsd: costUsd),
        AiModelUnsupported() => AiModelUnsupported(
            lastAnswer: answer, sends: sends, costUsd: costUsd),
        AiUnsuitableInput(:final findings, :final audience) =>
          AiUnsuitableInput(findings, audience: audience),
        AiUnsuitableContent(:final words, :final result, :final otherAnswer) =>
          AiUnsuitableContent(words, result,
              otherAnswer: otherAnswer ?? answer,
              sends: sends,
              costUsd: costUsd),
        AiInvalidOutput(:final problems, :final otherAnswer) => AiInvalidOutput(
            answer: answer,
            problems: problems,
            otherAnswer: otherAnswer,
            sends: sends,
            costUsd: costUsd),
      };
}

/// No OpenRouter key on this device: the parent has to connect first.
final class AiNotConnected extends AiFailure {
  const AiNotConnected({super.lastAnswer, super.sends, super.costUsd});
}

/// The parent hasn't given the current consent: nothing was sent (ADR-0016 item 5).
final class AiNoConsent extends AiFailure {
  const AiNoConsent({super.lastAnswer, super.sends, super.costUsd});
}

/// The provider doesn't accept the key (deleted, disabled or mistyped): reconnect.
final class AiInvalidKey extends AiFailure {
  const AiInvalidKey({super.lastAnswer, super.sends, super.costUsd});
}

/// The key's limit or the account's credit is used up.
final class AiNoCredit extends AiFailure {
  const AiNoCredit({super.lastAnswer, super.sends, super.costUsd});
}

/// Too many requests: try again later. With [dailyLimitResetsAt], the daily request limit of
/// OpenRouter's free models is used up (50 a day, 1,000 with at least 10 USD of credits bought)
/// and resets at that time; with [freeModelBusy], a free model's upstream provider is busy (a
/// 429 that is neither the daily limit nor the key's daily count: try again in a few minutes or
/// use the paid model; plan provider-port, Decision 5); otherwise a short wait is enough (e.g.
/// 20 requests a minute).
final class AiRateLimited extends AiFailure {
  const AiRateLimited(
      {this.dailyLimitResetsAt,
      this.freeModelBusy = false,
      super.lastAnswer,
      super.sends,
      super.costUsd});

  /// When the daily limit resets (UTC), or null for a short-term limit.
  final DateTime? dailyLimitResetsAt;

  /// Whether a free model is busy upstream (never together with [dailyLimitResetsAt]).
  final bool freeModelBusy;
}

/// No network.
final class AiOffline extends AiFailure {
  const AiOffline({super.lastAnswer, super.sends, super.costUsd});
}

/// The provider or the model is down, timed out or answered with an error.
final class AiProviderUnavailable extends AiFailure {
  const AiProviderUnavailable({super.lastAnswer, super.sends, super.costUsd});
}

/// The chosen model can't handle the request (e.g. no image input or no structured output):
/// choose another model.
final class AiModelUnsupported extends AiFailure {
  const AiModelUnsupported({super.lastAnswer, super.sends, super.costUsd});
}

/// The answer wasn't usable: cut off, refused or malformed, over the output check, or still
/// failing the consumer's check after the gateway's one repair (plan provider-port, D3). The last
/// answer that came back is kept in [answer] (paid for, never dropped: the owner's "never cut or
/// drop AI output"), with the [problems] found in it, the number of [sends] and what they cost
/// ([costUsd], as far as the provider reported it).
final class AiInvalidOutput extends AiFailure {
  const AiInvalidOutput(
      {Map<String, Object?>? answer,
      this.problems = const [],
      this.otherAnswer,
      super.sends,
      super.costUsd})
      : super(lastAnswer: answer);

  /// The last answer that came back, or null when none could be read ([lastAnswer]).
  Map<String, Object?>? get answer => lastAnswer;

  /// What is wrong with it, as short English sentences (empty when it couldn't be read).
  final List<String> problems;

  /// The other answer that came back and isn't [answer] (the repair's, when it failed the
  /// output check and the checked first answer is kept): paid for, never dropped.
  final Map<String, Object?>? otherAnswer;
}

/// Where the word check found words in the outgoing package (plan language-check): the text's
/// [origin] as the consumer labelled it and the [words] as they are written there.
final class InputFinding {
  InputFinding(this.origin, List<String> words)
      : words = List.unmodifiable(words);

  final AiTextOrigin origin;
  final List<String> words;

  @override
  String toString() => 'InputFinding($origin, $words)';
}

/// The outgoing package holds words not suitable for [audience] (plan language-check, Decision
/// 3): nothing was asked, sent or spent. Each of the [findings] names the place (its origin) and
/// the words; the consumer shows where and offers that place's fix. No "send anyway".
final class AiUnsuitableInput extends AiFailure {
  AiUnsuitableInput(List<InputFinding> findings, {required this.audience})
      : findings = List.unmodifiable(findings);

  final List<InputFinding> findings;
  final AiAudience audience;

  /// Every word found, each once.
  List<String> get words =>
      {for (final f in findings) ...f.words}.toList(growable: false);
}

/// The answer still held words not suitable for the audience after the gateway's one word retry
/// (plan language-check, Decision 4): the [words] and the kept answer as a [result] (paid for,
/// never dropped: a parent may choose "Show anyway", and the consumer continues with it as if it
/// had succeeded); [otherAnswer] is the other answer that came back.
final class AiUnsuitableContent extends AiFailure {
  AiUnsuitableContent(List<String> words, this.result,
      {this.otherAnswer, super.sends, super.costUsd})
      : words = List.unmodifiable(words),
        super(lastAnswer: result.json);

  final List<String> words;
  final AiResult result;
  final Map<String, Object?>? otherAnswer;
}
