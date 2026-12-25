// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

/// The kind of provider today's one adapter speaks: OpenAI's chat-completions API, as OpenRouter
/// and most own endpoints offer it (`OpenAiCompatibleProvider`).
const openAiCompatibleKind = 'openai-compatible';

/// The id of the family's own OpenRouter key, the default provider.
const openRouterOwnId = 'openrouter-own';

/// The login a provider offers: OpenRouter's PKCE login, which returns a new key.
const openRouterPkceLogin = 'openrouter-pkce';

/// One AI provider the gateway can send to, as data (ADR-0026, ADR-0027 decision 1): today the
/// family's own OpenRouter key; Kritzel AI (plan kritzel-ai-provider) and an own endpoint (the
/// offline batch) become further definitions, not further clients. Read from
/// `assets/ai_access/providers.json` ([readProviderCatalog]).
final class AiProviderDefinition {
  const AiProviderDefinition({
    required this.id,
    required this.kind,
    required this.baseUrl,
    required this.keyEntry,
    this.providerFields = const {},
    this.allowsFreeModels = true,
    this.reasoning = false,
    this.login,
    this.managed = false,
    this.extras = const {},
  });

  /// The built-in definition of [openRouterOwnId], used when the definitions file can't be read
  /// (a test checks that the bundled file holds the same).
  static final openRouterOwn = AiProviderDefinition(
    id: openRouterOwnId,
    kind: openAiCompatibleKind,
    baseUrl: Uri.parse('https://openrouter.ai/api/v1'),
    keyEntry: 'ai_access.openrouter_key',
    providerFields: const {
      'data_collection': 'deny',
      'require_parameters': true
    },
    allowsFreeModels: true,
    reasoning: true,
    login: openRouterPkceLogin,
  );

  /// The provider's id; the parent's consent is bound to it.
  final String id;

  /// Which adapter speaks to it ([openAiCompatibleKind]); another kind is kept but not usable.
  final String kind;

  /// The API's base URL (https only).
  final Uri baseUrl;

  /// The secure-storage entry the provider's key is kept in.
  final String keyEntry;

  /// Sent as the request's `provider` object when not empty (OpenRouter's privacy and routing
  /// fields: `data_collection: deny`, `require_parameters`).
  final Map<String, Object?> providerFields;

  /// Whether `…:free` models may be listed and sent to (false for Kritzel AI, decision 11).
  final bool allowsFreeModels;

  /// Whether the provider takes OpenRouter's `reasoning: {effort: …}` (sent only for the models
  /// `models.json` names an effort for).
  final bool reasoning;

  /// The login it offers ([openRouterPkceLogin]), or null: then only a pasted key.
  final String? login;

  /// Whether it is a way the app provides itself (Kritzel AI, plan kritzel-ai-provider): usable only
  /// in a build that wires it (the store builds' `ManagedAiAccess`), never chosen otherwise.
  final bool managed;

  /// The definition's keys nobody here knows, kept as written (ADR-0026).
  final Map<String, Object?> extras;

  /// Whether an adapter for its [kind] exists.
  bool get usable => kind == openAiCompatibleKind;
}

/// The definitions file read: the [providers] that could be read, the top level's unknown
/// [extras], and [notes] on everything that was not understood or was left out (an unknown key,
/// a newer version, a broken or unsafe entry): reported, never silently dropped (ADR-0026).
final class AiProviderCatalog {
  AiProviderCatalog(List<AiProviderDefinition> providers,
      {List<String> notes = const [], Map<String, Object?> extras = const {}})
      : providers = List.unmodifiable(providers),
        notes = List.unmodifiable(notes),
        extras = Map.unmodifiable(extras);

  final List<AiProviderDefinition> providers;
  final List<String> notes;
  final Map<String, Object?> extras;

  /// The definition with [id], or null.
  AiProviderDefinition? byId(String id) {
    for (final provider in providers) {
      if (provider.id == id) return provider;
    }
    return null;
  }
}

/// The envelope's format name.
const providerCatalogFormat = 'kritzel-theater.ai-providers';

/// The newest version this reader knows.
const providerCatalogVersion = 1;

const _knownTopKeys = {'format', 'version', 'providers'};
const _knownProviderKeys = {
  'id',
  'kind',
  'baseUrl',
  'keyEntry',
  'providerFields',
  'allowsFreeModels',
  'reasoning',
  'login',
  'managed',
};
final _id = RegExp(r'^[a-z0-9][a-z0-9-]{0,63}$');

/// Reads the definitions file [source] (`{"format": "kritzel-theater.ai-providers", "version":
/// 1, "providers": [...]}`). Throws a [FormatException] when it is no such file (not JSON, another
/// format, no version or no provider list). A newer version is read as far as its keys are known;
/// unknown keys are kept in `extras`; an entry that is broken (no id, kind, base URL or key entry),
/// unsafe (a base URL other than https) or a second one with the same id is left out; an entry of
/// an unknown kind is kept (not [AiProviderDefinition.usable]); each of these adds a note.
AiProviderCatalog readProviderCatalog(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw const FormatException('providers: not JSON');
  }
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('providers: not an object');
  }
  if (decoded['format'] != providerCatalogFormat) {
    throw const FormatException('providers: not $providerCatalogFormat');
  }
  final version = decoded['version'];
  if (version is! int || version < 1) {
    throw const FormatException('providers: no version');
  }
  final list = decoded['providers'];
  if (list is! List) throw const FormatException('providers: no list');
  final notes = <String>[
    if (version > providerCatalogVersion)
      'version $version is newer than $providerCatalogVersion: read as far as known',
    for (final key in decoded.keys)
      if (!_knownTopKeys.contains(key)) 'unknown key "$key" kept',
  ];
  final providers = <AiProviderDefinition>[];
  for (final (index, entry) in list.indexed) {
    final where = 'provider ${index + 1}';
    if (entry is! Map<String, Object?>) {
      notes.add('$where: not an object, left out');
      continue;
    }
    final id = entry['id'], kind = entry['kind'];
    final baseUrl = entry['baseUrl'], keyEntry = entry['keyEntry'];
    if (id is! String || !_id.hasMatch(id)) {
      notes.add('$where: no valid id, left out');
      continue;
    }
    if (kind is! String || kind.isEmpty) {
      notes.add('$where ("$id"): no kind, left out');
      continue;
    }
    final url = baseUrl is String ? Uri.tryParse(baseUrl) : null;
    if (url == null || url.scheme != 'https' || url.host.isEmpty) {
      notes.add('$where ("$id"): no https base URL, left out');
      continue;
    }
    if (keyEntry is! String || keyEntry.isEmpty) {
      notes.add('$where ("$id"): no key entry, left out');
      continue;
    }
    if (providers.any((p) => p.id == id)) {
      notes.add('$where ("$id"): a second definition with this id, left out');
      continue;
    }
    final fields = entry['providerFields'];
    if (fields != null && fields is! Map) {
      // The privacy fields can't be read: no guess at what the requests would carry.
      notes.add('$where ("$id"): "providerFields" not an object, left out');
      continue;
    }
    final free = entry['allowsFreeModels'];
    final reasoning = entry['reasoning'];
    final login = entry['login'];
    final managed = entry['managed'];
    for (final (key, value, ok) in [
      ('managed', managed, managed == null || managed is bool),
      ('allowsFreeModels', free, free == null || free is bool),
      ('reasoning', reasoning, reasoning == null || reasoning is bool),
      ('login', login, login == null || login is String),
    ]) {
      if (!ok) notes.add('$where ("$id"): "$key" not understood: $value');
    }
    final extras = {
      for (final MapEntry(:key, :value) in entry.entries)
        if (!_knownProviderKeys.contains(key)) key: value,
    };
    for (final key in extras.keys) {
      notes.add('$where ("$id"): unknown key "$key" kept');
    }
    final definition = AiProviderDefinition(
      id: id,
      kind: kind,
      baseUrl: url,
      keyEntry: keyEntry,
      providerFields: fields is Map
          ? Map.unmodifiable(fields.cast<String, Object?>())
          : const {},
      // Unclear means the safer reading: no free models.
      allowsFreeModels: free is bool ? free : free == null,
      reasoning: reasoning is bool && reasoning,
      login: login is String ? login : null,
      // Unclear means the safer reading: managed, so only a build that wires it uses it.
      managed: managed is bool ? managed : managed != null,
      extras: Map.unmodifiable(extras),
    );
    if (!definition.usable) {
      notes.add('$where ("$id"): unknown kind "$kind" kept, not usable');
    }
    providers.add(definition);
  }
  return AiProviderCatalog(providers, notes: notes, extras: {
    for (final MapEntry(:key, :value) in decoded.entries)
      if (!_knownTopKeys.contains(key)) key: value,
  });
}
