// SPDX-License-Identifier: AGPL-3.0-or-later

/// The version of the own account's consent text. Raise it when the consent's content changes:
/// every family is then asked again (FIRST_DRAFT Q7, ADR-0016 item 5). A managed way (Kritzel AI)
/// has its own text and version (`ManagedAiAccess.consentVersion`, plan kritzel-ai-provider).
const consentVersion = 1;

/// The base URLs consents were bound to before providers had ids (plan provider-port), with the
/// id each one is now: a consent stored for such a URL counts for that provider.
const legacyConsentProviders = {
  'https://openrouter.ai/api/v1': 'openrouter-own',
  'https://openrouter.ai/api/v1/': 'openrouter-own',
};

/// The provider id a stored consent's [provider] value stands for: an id as it is, a base URL of
/// [legacyConsentProviders] as its id.
String consentProviderId(String provider) =>
    legacyConsentProviders[provider] ?? provider;

/// A parent's consent to send data to an AI provider: the [version] of the text they agreed to,
/// when, and the [provider] (its id, `AiProviderDefinition.id`) it was given for. Another
/// provider (Kritzel AI, an own endpoint later) needs its own consent.
final class AiConsent {
  const AiConsent(
      {required this.version, required this.givenAt, required this.provider});

  final int version;
  final DateTime givenAt;
  final String provider;

  /// Whether this consent covers requests to [currentProvider] with today's consent text
  /// ([currentVersion], the own account's [consentVersion] unless the provider has its own text).
  bool isCurrentFor(String currentProvider,
          {int currentVersion = consentVersion}) =>
      version == currentVersion &&
      consentProviderId(provider) == currentProvider;
}
