// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/look_choice.dart';
import '../domain/look_definitions.dart';
import '../domain/look_memory.dart';

/// The family's look choice on this device (`shared_preferences`, keys prefixed `themes.`;
/// ADR-0031): `themes.preset` (the preset id, kept as stored even when unknown),
/// `themes.graphite` (a [GraphiteUse] name), `themes.lessMotion` and `themes.soundsOn`.
///
/// The sounds are off by default (owner, 2026-12-29). Their first key, `themes.sounds`, is no
/// longer read: it was written with every change of the look while the default was on, so a
/// stored "on" never said that a family had touched the switch. The next write removes it.
///
/// Beside it what the app remembers about choosing ([LookMemory], plan look-setting):
/// `themes.firstStartDone`, `themes.firstStartAsked`, `themes.firstStartLook` (the look picked
/// at the first start while the shell's follow-up is open; no entry once settled),
/// `themes.offeredFor` (the story audiences
/// the matching look was offered for) and `themes.offeredAudienceFor` (the looks the matching
/// story audience was offered for).
///
/// Reads never fail: a missing or unreadable value, or an unavailable store, gives its default
/// ([LookChoice.defaults], [LookMemory.fresh]). Writes throw when the store is unavailable.
final class PreferencesLookChoiceStore
    implements LookChoiceStore, LookMemoryStore {
  PreferencesLookChoiceStore([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const presetKey = 'themes.preset';
  static const graphiteKey = 'themes.graphite';
  static const lessMotionKey = 'themes.lessMotion';
  static const soundsKey = 'themes.soundsOn';

  /// The switch's key while the sounds were on by default; ignored, removed by [write].
  static const formerSoundsKey = 'themes.sounds';
  static const firstStartDoneKey = 'themes.firstStartDone';
  static const firstStartAskedKey = 'themes.firstStartAsked';
  static const firstStartLookKey = 'themes.firstStartLook';
  static const offeredLookForKey = 'themes.offeredFor';
  static const offeredAudienceForKey = 'themes.offeredAudienceFor';

  @override
  Future<LookChoice> read() async {
    final SharedPreferences store;
    try {
      store = await _store();
    } on Object {
      return LookChoice.defaults;
    }
    T? value<T>(String key) {
      try {
        final v = store.get(key);
        return v is T ? v : null;
      } on Object {
        return null;
      }
    }

    const d = LookChoice.defaults;
    final preset = value<String>(presetKey);
    final graphite = value<String>(graphiteKey);
    return LookChoice(
      preset: preset == null || preset.isEmpty ? d.preset : PresetId(preset),
      graphite:
          GraphiteUse.values.where((g) => g.name == graphite).firstOrNull ??
              d.graphite,
      lessMotion: value<bool>(lessMotionKey) ?? d.lessMotion,
      sounds: value<bool>(soundsKey) ?? d.sounds,
    );
  }

  @override
  Future<void> write(LookChoice choice) async {
    final store = await _store();
    await store.setString(presetKey, choice.preset.id);
    await store.setString(graphiteKey, choice.graphite.name);
    await store.setBool(lessMotionKey, choice.lessMotion);
    await store.setBool(soundsKey, choice.sounds);
    await store.remove(formerSoundsKey);
  }

  @override
  Future<LookMemory> readMemory() async {
    final SharedPreferences store;
    try {
      store = await _store();
    } on Object {
      return LookMemory.fresh;
    }
    bool flag(String key) {
      try {
        return store.get(key) == true;
      } on Object {
        return false;
      }
    }

    Set<String> ids(String key) {
      try {
        final v = store.get(key);
        return v is List ? {...v.whereType<String>()} : const {};
      } on Object {
        return const {};
      }
    }

    String? id(String key) {
      try {
        final v = store.get(key);
        return v is String && v.isNotEmpty ? v : null;
      } on Object {
        return null;
      }
    }

    return LookMemory(
      firstStartDone: flag(firstStartDoneKey),
      firstStartAsked: flag(firstStartAskedKey),
      firstStartLook: id(firstStartLookKey),
      offeredLookFor: ids(offeredLookForKey),
      offeredAudienceFor: ids(offeredAudienceForKey),
    );
  }

  @override
  Future<void> writeMemory(LookMemory memory) async {
    final store = await _store();
    await store.setBool(firstStartDoneKey, memory.firstStartDone);
    await store.setBool(firstStartAskedKey, memory.firstStartAsked);
    final look = memory.firstStartLook;
    if (look == null) {
      await store.remove(firstStartLookKey);
    } else {
      await store.setString(firstStartLookKey, look);
    }
    await store.setStringList(
        offeredLookForKey, memory.offeredLookFor.toList()..sort());
    await store.setStringList(
        offeredAudienceForKey, memory.offeredAudienceFor.toList()..sort());
  }
}
