// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../../writing/writing.dart' show StoryMaking;

/// The way of creating a story the family chose last on this device (`shared_preferences`, key
/// `stories.createStory.last`; plan one-tap-story, Decision 13): "Create a story" marks it and
/// gives it the focus; and per way the last state of its library switch (plan
/// story-types-b-c) and of "Everyone plays" (plan one-tap-from-anywhere). Choices made while
/// creating, never settings.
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

  static const lastWayKey = 'stories.createStory.lastWay';

  /// The chooser's card the family took last (its key; plan one-tap-from-anywhere: two cards
  /// make a story the same way, from pictures and from a stage set); null when none is stored.
  Future<String?> lastWay() async {
    try {
      return (await _store()).getString(lastWayKey);
    } on Object {
      return null;
    }
  }

  Future<void> rememberWay(String key) async {
    try {
      await (await _store()).setString(lastWayKey, key);
    } on Object {
      // Not remembered: the chooser marks the way's first card next time.
    }
  }

  /// The key of [making]'s switch "Everyone plays":
  /// `stories.createStory.everyonePlays.<way>`.
  static String everyonePlaysKey(StoryMaking making) =>
      'stories.createStory.everyonePlays.${making.name}';

  /// The last state of [making]'s switch "Everyone plays" on this device (ADR-0035); when
  /// never set or unreadable: on for a one-tap story from pictures or a stage set, off in the
  /// builder (owner, 2026-12-25).
  Future<bool> everyonePlays(StoryMaking making) async {
    final byDefault = making == StoryMaking.picture;
    try {
      return (await _store()).getBool(everyonePlaysKey(making)) ?? byDefault;
    } on Object {
      return byDefault;
    }
  }

  Future<void> rememberEveryonePlays(StoryMaking making, bool on) async {
    try {
      await (await _store()).setBool(everyonePlaysKey(making), on);
    } on Object {
      // Not remembered: the switch starts at its default next time.
    }
  }

  /// The key of [making]'s library switch ("The AI may add more from the library", plan
  /// story-types-b-c): `stories.createStory.withLibrary.<way>`.
  static String withLibraryKey(StoryMaking making) =>
      'stories.createStory.withLibrary.${making.name}';

  /// The last state of [making]'s library switch on this device; off when never set or when
  /// the store can't be read (owner, 2026-12-25: the AI uses only what the family picked unless
  /// they switch it on). A stored choice is kept, on or off.
  Future<bool> withLibrary(StoryMaking making) async {
    try {
      return (await _store()).getBool(withLibraryKey(making)) ?? false;
    } on Object {
      return false;
    }
  }

  Future<void> rememberWithLibrary(StoryMaking making, bool on) async {
    try {
      await (await _store()).setBool(withLibraryKey(making), on);
    } on Object {
      // Not remembered: the switch starts off next time.
    }
  }
}
