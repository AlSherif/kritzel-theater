// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

/// The family's last choice for "Find figures" on this device (`shared_preferences`, key
/// `drawings.findFigures.withAi`; plan one-tap-story, Decision 8): whether the AI scan runs first
/// when an AI account is connected. On by default.
///
/// Reads never fail: a missing value or an unavailable store means "with the AI". Writes fail
/// quietly (the switch still applies to this tap).
class FindFiguresPreferences {
  FindFiguresPreferences([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const withAiKey = 'drawings.findFigures.withAi';

  Future<bool> withAi() async {
    try {
      return (await _store()).getBool(withAiKey) ?? true;
    } on Object {
      return true;
    }
  }

  Future<void> setWithAi(bool withAi) async {
    try {
      await (await _store()).setBool(withAiKey, withAi);
    } on Object {
      // Kept for this tap only.
    }
  }
}
