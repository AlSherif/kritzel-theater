// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_model.dart';
import '../domain/ai_ports.dart';
import '../domain/ai_provider_definition.dart';
import '../domain/ai_request.dart';
import '../domain/ai_result.dart';

/// The provider definitions (`assets/ai_access/providers.json`, plan provider-port) and the
/// chosen one (`shared_preferences`, `ai_access.provider`, absent = [openRouterOwnId]). A file
/// that can't be read leaves the built-in [AiProviderDefinition.openRouterOwn]; a chosen id the
/// file doesn't hold, or holds with a kind no adapter speaks, leaves the default.
///
/// A managed way (Kritzel AI, plan kritzel-ai-provider) counts only in a build that wires it
/// ([managedId], the store builds); there it is the default as long as no own key is stored
/// ([ownKeyStored]; decision 1), and a managed definition of another id is never used.
final class ProviderSettings {
  ProviderSettings({
    Future<SharedPreferences> Function()? store,
    Future<String> Function()? source,
    this.managedId,
    Future<bool> Function()? ownKeyStored,
  })  : _store = store ?? SharedPreferences.getInstance,
        _source = source ?? _bundled,
        _ownKeyStored = ownKeyStored ?? _noOwnKey;

  final Future<SharedPreferences> Function() _store;
  final Future<String> Function() _source;
  final Future<bool> Function() _ownKeyStored;

  /// The id of the managed way this build wires, or null (the F-Droid build, tests).
  final String? managedId;

  static Future<bool> _noOwnKey() async => false;
  Future<AiProviderCatalog>? _catalog;

  static const asset = 'assets/ai_access/providers.json';
  static const _key = 'ai_access.provider';

  static Future<String> _bundled() => rootBundle.loadString(asset);

  /// The definitions file read once; when it can't be read, the built-in definition with a note.
  Future<AiProviderCatalog> catalog() => _catalog ??= () async {
        try {
          return readProviderCatalog(await _source());
        } on Object catch (error) {
          return AiProviderCatalog([AiProviderDefinition.openRouterOwn],
              notes: ['$asset not read ($error): the built-in definition']);
        }
      }();

  /// The chosen provider's id: the stored choice, otherwise the default (the managed way when
  /// this build wires one and no own key is stored, else the own account). A default of the own
  /// account in a build with a managed way is stored at once, so the way stays when the key goes
  /// (disconnecting must not switch the family to Kritzel AI behind the screen's back).
  Future<String> chosenId() async {
    String? stored;
    try {
      stored = (await _store()).getString(_key);
    } on Object {
      stored = null;
    }
    if (stored != null) return stored;
    final managed = managedId;
    if (managed == null) return openRouterOwnId;
    try {
      if (!await _ownKeyStored()) return managed;
    } on Object {
      return openRouterOwnId;
    }
    try {
      await choose(openRouterOwnId);
    } on Object {
      // Not stored: read again next time, still the own account while its key is there.
    }
    return openRouterOwnId;
  }

  /// Stores [id] as the chosen provider; null goes back to the default. Choosing the own account
  /// is stored too where a managed way exists (it would otherwise be the default again).
  Future<void> choose(String? id) async {
    final store = await _store();
    if (id == null || (id == openRouterOwnId && managedId == null)) {
      await store.remove(_key);
    } else {
      await store.setString(_key, id);
    }
  }

  /// The id of the definition requests go to now, the same as `current().id`; for the default
  /// without reading the definitions (whichever definition of it counts, the file's or the
  /// built-in one, it has that id).
  Future<String> currentId() async {
    final chosen = await chosenId();
    if (chosen == openRouterOwnId) return chosen;
    return (await current()).id;
  }

  /// The definition requests go to now.
  Future<AiProviderDefinition> current() async {
    final catalog = await this.catalog();
    final chosen = catalog.byId(await chosenId());
    if (chosen != null &&
        chosen.usable &&
        (!chosen.managed || chosen.id == managedId)) {
      return chosen;
    }
    final fallback = catalog.byId(openRouterOwnId);
    return fallback != null && fallback.usable
        ? fallback
        : AiProviderDefinition.openRouterOwn;
  }
}

/// The provider requests go to, as the gateway sees it: the adapter [build] makes for the
/// definition [definitionOf] names, made on first use (the definitions are read from an asset)
/// and made anew when the definition changes ([release] lets go of the one it replaces).
final class ChosenProvider implements AiProvider {
  ChosenProvider(this._definitionOf, this._build, {this.release});

  final Future<AiProviderDefinition> Function() _definitionOf;
  final AiProvider Function(AiProviderDefinition definition) _build;

  /// Lets go of an adapter that is no longer used (closes its HTTP client).
  final void Function(AiProvider adapter)? release;
  AiProviderDefinition? _builtFor;
  AiProvider? _adapter;

  Future<AiProvider> _current() async {
    final definition = await _definitionOf();
    final adapter = _adapter;
    if (adapter != null && identical(_builtFor, definition)) return adapter;
    if (adapter != null) release?.call(adapter);
    _builtFor = definition;
    return _adapter = _build(definition);
  }

  /// Lets go of the current adapter.
  void close() {
    final adapter = _adapter;
    _adapter = null;
    _builtFor = null;
    if (adapter != null) release?.call(adapter);
  }

  @override
  Future<AiProviderDefinition> definition() => _definitionOf();

  @override
  Future<AiResult> send(
          {required String apiKey,
          required String model,
          required AiRequest request,
          AiOutputMode mode = AiOutputMode.strictSchema}) async =>
      (await _current())
          .send(apiKey: apiKey, model: model, request: request, mode: mode);

  @override
  Future<KeyInfo> keyStatus(String apiKey) async =>
      (await _current()).keyStatus(apiKey);

  @override
  Future<List<AiModelInfo>> models() async => (await _current()).models();

  @override
  Future<String> exchangeCode(String code, String verifier) async =>
      (await _current()).exchangeCode(code, verifier);
}
