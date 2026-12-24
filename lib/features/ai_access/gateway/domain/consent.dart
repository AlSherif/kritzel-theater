// SPDX-License-Identifier: AGPL-3.0-or-later

/// The version of the consent text. Raise it when the consent's content changes: every family
/// is then asked again (FIRST_DRAFT Q7, ADR-0016 item 5).
const consentVersion = 1;

/// A parent's consent to send data to an AI provider: the [version] of the text they agreed to,
/// when, and the [provider] (its base URL) it was given for. Another provider (an own endpoint
/// later) needs its own consent.
final class AiConsent {
  const AiConsent(
      {required this.version, required this.givenAt, required this.provider});

  final int version;
  final DateTime givenAt;
  final String provider;

  /// Whether this consent covers requests to [currentProvider] with today's consent text.
  bool isCurrentFor(String currentProvider) =>
      version == consentVersion && provider == currentProvider;
}
