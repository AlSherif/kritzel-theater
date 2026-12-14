// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_ports.dart';
import '../domain/ai_request.dart';

/// The model per slot (ADR-0016 item 6): the parent's choice (`shared_preferences`, keys
/// `ai_access.model.<slot>`) over the default from `assets/ai_access/models.json`.
final class ModelSettings implements ModelChoice {
  ModelSettings({
    Future<SharedPreferences> Function()? store,
    Future<String> Function()? defaults,
  })  : _store = store ?? SharedPreferences.getInstance,
        _defaults = defaults ?? _bundledDefaults;

  final Future<SharedPreferences> Function() _store;
  final Future<String> Function() _defaults;
  Map<String, Object?>? _parsedDefaults;

  static const defaultsAsset = 'assets/ai_access/models.json';

  static Future<String> _bundledDefaults() =>
      rootBundle.loadString(defaultsAsset);

  static String _key(AiModelSlot slot) => 'ai_access.model.${slot.name}';

  /// The default model of [slot]. Throws [StateError] when the defaults file lacks it (a
  /// broken build, caught by a test).
  Future<String> defaultFor(AiModelSlot slot) async {
    final defaults = _parsedDefaults ??=
        (jsonDecode(await _defaults()) as Map).cast<String, Object?>();
    final model = defaults[slot.name];
    if (model is! String || model.isEmpty) {
      throw StateError('No default model for ${slot.name} in $defaultsAsset');
    }
    return model;
  }

  /// The parent's choice for [slot], or null.
  Future<String?> chosenFor(AiModelSlot slot) async {
    try {
      return (await _store()).getString(_key(slot));
    } on Object {
      return null;
    }
  }

  @override
  Future<String> modelFor(AiModelSlot slot) async =>
      await chosenFor(slot) ?? await defaultFor(slot);

  /// Stores [model] for [slot]; null or the default goes back to the default.
  Future<void> choose(AiModelSlot slot, String? model) async {
    final store = await _store();
    if (model == null || model == await defaultFor(slot)) {
      await store.remove(_key(slot));
    } else {
      await store.setString(_key(slot), model);
    }
  }
}
