// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ai_failure.dart';

/// What went wrong with an AI request, as one value a consumer's own failure type can carry
/// across its domain (architecture review A5): the consumers keep their failure types (their
/// domain code imports no other module) and map them to and from this one, so the message and
/// the way out (`aiProblemMessage`, `aiProblemNeedsSettings`) are decided in one place.
enum AiProblem {
  notConnected,
  noConsent,
  invalidKey,
  noCredit,
  rateLimited,

  /// A free model's provider is busy (plan provider-port, Decision 5).
  freeModelBusy,
  offline,
  providerUnavailable,
  modelUnsupported,
  invalidOutput,

  /// The request or the answer holds words not suitable for the audience (plan language-check).
  unsuitable;

  /// The problem of [failure].
  static AiProblem of(AiFailure failure) => switch (failure) {
        AiNotConnected() => notConnected,
        AiNoConsent() => noConsent,
        AiInvalidKey() => invalidKey,
        AiNoCredit() => noCredit,
        AiRateLimited(freeModelBusy: true, dailyLimitResetsAt: null) =>
          freeModelBusy,
        AiRateLimited() => rateLimited,
        AiOffline() => offline,
        AiProviderUnavailable() => providerUnavailable,
        AiModelUnsupported() => modelUnsupported,
        AiInvalidOutput() => invalidOutput,
        AiUnsuitableInput() || AiUnsuitableContent() => unsuitable,
      };
}
