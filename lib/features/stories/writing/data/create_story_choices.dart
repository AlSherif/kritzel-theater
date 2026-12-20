// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/story_making.dart';

/// The way of creating a story the family chose last on this device (`shared_preferences`, key
/// `stories.createStory.last`; plan one-tap-story, Decision 13): "Create a story" marks it and
/// gives it the focus. A choice made while creating, never a setting.
///
/// Reads never fail: a missing or unknown value or an unavailable store means none. Writes fail
/// quietly.
class CreateStoryChoices {
  CreateStoryChoices([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const lastKey = 'stories.createStory.last';

  Future<StoryMaking?> last() async {
    try {
      final name = (await _store()).getString(lastKey);
      return StoryMaking.values.where((m) => m.name == name).firstOrNull;
    } on Object {
      return null;
    }
  }

  Future<void> remember(StoryMaking making) async {
    try {
      await (await _store()).setString(lastKey, making.name);
    } on Object {
      // Not remembered: the chooser marks nothing next time.
    }
  }
}
