// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

/// The parent's dictation setting on this device (`shared_preferences`, key
/// `audio.dictation.allowDeviceService`): whether the device's speech recognition, which may send
/// the voice to Apple or Google, may listen when no on-device recognizer exists (ADR-0024).
///
/// Reads never fail: a missing value or an unavailable store means "not allowed". Writes throw
/// when the store is unavailable.
class DictationPreferences {
  DictationPreferences([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const allowDeviceServiceKey = 'audio.dictation.allowDeviceService';

  Future<bool> allowDeviceService() async {
    try {
      return (await _store()).getBool(allowDeviceServiceKey) ?? false;
    } on Object {
      return false;
    }
  }

  Future<void> setAllowDeviceService(bool allowed) async {
    final store = await _store();
    if (allowed) {
      await store.setBool(allowDeviceServiceKey, true);
    } else {
      await store.remove(allowDeviceServiceKey);
    }
  }
}
