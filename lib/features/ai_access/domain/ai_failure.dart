// SPDX-License-Identifier: AGPL-3.0-or-later

/// Why a request or the connection failed; never raw HTTP. No failure is retried automatically:
/// each call may cost money, so the consumer offers "try again".
sealed class AiFailure implements Exception {
  const AiFailure();
}

/// No OpenRouter key on this device: the parent has to connect first.
final class AiNotConnected extends AiFailure {
  const AiNotConnected();
}

/// The parent hasn't given the current consent: nothing was sent (ADR-0016 item 5).
final class AiNoConsent extends AiFailure {
  const AiNoConsent();
}

/// The provider doesn't accept the key (deleted, disabled or mistyped): reconnect.
final class AiInvalidKey extends AiFailure {
  const AiInvalidKey();
}

/// The key's limit or the account's credit is used up.
final class AiNoCredit extends AiFailure {
  const AiNoCredit();
}

/// Too many requests: try again later.
final class AiRateLimited extends AiFailure {
  const AiRateLimited();
}

/// No network.
final class AiOffline extends AiFailure {
  const AiOffline();
}

/// The provider or the model is down, timed out or answered with an error.
final class AiProviderUnavailable extends AiFailure {
  const AiProviderUnavailable();
}

/// The chosen model can't handle the request (e.g. no image input or no structured output):
/// choose another model.
final class AiModelUnsupported extends AiFailure {
  const AiModelUnsupported();
}

/// The answer wasn't a JSON object (cut off, refused or malformed).
final class AiInvalidOutput extends AiFailure {
  const AiInvalidOutput();
}
