// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_ports.dart';
import '../domain/ai_request.dart';

/// The model per slot (ADR-0016 item 6): the parent's choice (`shared_preferences`, keys
/// `ai_access.model.<slot>`) over the default from `assets/ai_access/models.json`. The same file
/// lists the recommended models per slot, best first, and may set a reasoning effort per slot
/// and model (`"reasoning": {"vision": {"<model>": "low"}}`): only for the models named there,
/// because a model without reasoning support has no endpoint for a request that carries it
/// (`require_parameters`).
///
/// The slot `writer` (plan writer-slot, ADR-0038 decision 5) came after `story`: a family that
/// chose a story model and no writer model has that model as the writer too, until they choose
/// one. Choosing the writer's default (or going back to it) is stored as an empty choice, so the
/// writer no longer follows the story choice once a parent has picked for it.
final class ModelSettings implements ModelPreferences {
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

  Future<Map<String, Object?>> _parsed() async => _parsedDefaults ??=
      (jsonDecode(await _defaults()) as Map).cast<String, Object?>();

  /// The default model of [slot]. Throws [StateError] when the defaults file lacks it (a
  /// broken build, caught by a test).
  @override
  Future<String> defaultFor(AiModelSlot slot) async {
    final defaults = await _parsed();
    final model = defaults[slot.name];
    if (model is! String || model.isEmpty) {
      throw StateError('No default model for ${slot.name} in $defaultsAsset');
    }
    return model;
  }

  /// The parent's choice for [slot], or null; for the writer without a choice of its own, the
  /// story choice.
  @override
  Future<String?> chosenFor(AiModelSlot slot) async {
    try {
      final store = await _store();
      final chosen = store.getString(_key(slot));
      if (slot == AiModelSlot.writer) {
        if (chosen == null) return store.getString(_key(AiModelSlot.story));
        return chosen.isEmpty ? null : chosen;
      }
      return chosen;
    } on Object {
      return null;
    }
  }

  @override
  Future<String> modelFor(AiModelSlot slot) async =>
      await chosenFor(slot) ?? await defaultFor(slot);

  /// Stores [model] for [slot]; null or the default goes back to the default (for the writer,
  /// an empty choice: see the class comment).
  @override
  Future<void> choose(AiModelSlot slot, String? model) async {
    final store = await _store();
    if (model == null || model == await defaultFor(slot)) {
      if (slot == AiModelSlot.writer) {
        await store.setString(_key(slot), '');
      } else {
        await store.remove(_key(slot));
      }
    } else {
      await store.setString(_key(slot), model);
    }
  }

  /// The models recommended for [slot], best first (`"recommended": {"vision": [...]}`); the
  /// model picker lists them first, in this order.
  @override
  Future<List<String>> recommendedFor(AiModelSlot slot) async {
    final recommended = (await _parsed())['recommended'];
    final list = recommended is Map ? recommended[slot.name] : null;
    return [
      if (list is List)
        for (final model in list)
          if (model is String && model.isNotEmpty) model,
    ];
  }

  static const _showUnmeasuredFreeKey = 'ai_access.showUnmeasuredFree';

  /// Whether the model picker also lists the unmeasured free models (plan provider-port; the
  /// parent's switch, off by default).
  @override
  Future<bool> showUnmeasuredFree() async {
    try {
      return (await _store()).getBool(_showUnmeasuredFreeKey) ?? false;
    } on Object {
      return false;
    }
  }

  /// Stores the switch for the unmeasured free models.
  @override
  Future<void> setShowUnmeasuredFree(bool show) async {
    final store = await _store();
    if (show) {
      await store.setBool(_showUnmeasuredFreeKey, true);
    } else {
      await store.remove(_showUnmeasuredFreeKey);
    }
  }

  /// The reasoning effort set for [model] in [slot] (one of [reasoningEfforts]), or null: then
  /// the request carries none and the model reasons as its provider's default.
  Future<String?> reasoningEffortFor(AiModelSlot slot, String model) async {
    final reasoning = (await _parsed())['reasoning'];
    final perModel = reasoning is Map ? reasoning[slot.name] : null;
    final effort = perModel is Map ? perModel[model] : null;
    return reasoningEfforts.contains(effort) ? effort as String : null;
  }
}

/// OpenRouter's `reasoning.effort` values (its reasoning-tokens guide, 2026-12-16); which of them a
/// model takes is in its `reasoning.supported_efforts` on the model list.
const reasoningEfforts = {
  'max',
  'xhigh',
  'high',
  'medium',
  'low',
  'minimal',
  'none',
};
