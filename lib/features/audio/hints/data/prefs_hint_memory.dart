// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/hint_memory.dart';

/// The hints' memory on this device (`shared_preferences`): `audio.hints.on` (absent = on) and
/// `audio.hints.heard` (the heard screen ids, a string list kept as it is, unknown ids included,
/// ADR-0026). A device preference with no version: a plain set of ids has nothing more to keep.
///
/// Reads never fail: an unavailable store answers "off" and "heard" (nothing plays by itself).
/// Writes throw when the store is unavailable.
class PrefsHintMemory implements HintMemory {
  PrefsHintMemory([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const onKey = 'audio.hints.on';
  static const heardKey = 'audio.hints.heard';

  @override
  Future<bool> hintsOn() async {
    try {
      return (await _store()).getBool(onKey) ?? true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> setHintsOn(bool on) async {
    final store = await _store();
    if (on) {
      await store.remove(onKey);
    } else {
      await store.setBool(onKey, false);
    }
  }

  @override
  Future<bool> heard(String id) async {
    try {
      return ((await _store()).getStringList(heardKey) ?? const [])
          .contains(id);
    } on Object {
      return true;
    }
  }

  @override
  Future<void> markHeard(String id) async {
    final store = await _store();
    final heard = store.getStringList(heardKey) ?? const [];
    if (heard.contains(id)) return;
    await store.setStringList(heardKey, [...heard, id]);
  }

  @override
  Future<void> forgetAll() async => (await _store()).remove(heardKey);
}
