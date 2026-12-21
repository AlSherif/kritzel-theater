// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/writing/data/create_story_choices.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The way of creating a story chosen last on this device (plan one-tap-story, Decision 13).
void main() {
  test('none at first; remembers the last choice', () async {
    SharedPreferences.setMockInitialValues({});
    final choices = CreateStoryChoices();
    expect(await choices.last(), isNull);
    await choices.remember(StoryMaking.picture);
    expect(await CreateStoryChoices().last(), StoryMaking.picture);
    await choices.remember(StoryMaking.picks);
    expect(await CreateStoryChoices().last(), StoryMaking.picks);
  });

  test('an unknown value (a later version\'s way) means none', () async {
    SharedPreferences.setMockInitialValues(
        {CreateStoryChoices.lastKey: 'idea-from-the-future'});
    expect(await CreateStoryChoices().last(), isNull);
  });

  test('a failing store reads as none and writes quietly', () async {
    final choices =
        CreateStoryChoices(() async => throw StateError('no store'));
    expect(await choices.last(), isNull);
    await choices.remember(StoryMaking.picture);
  });

  test('the library switch: on at first, remembered per way', () async {
    SharedPreferences.setMockInitialValues({});
    final choices = CreateStoryChoices();
    expect(await choices.withLibrary(StoryMaking.picture), isTrue);
    expect(await choices.withLibrary(StoryMaking.picks), isTrue);
    await choices.rememberWithLibrary(StoryMaking.picture, false);
    expect(
        await CreateStoryChoices().withLibrary(StoryMaking.picture), isFalse);
    expect(await CreateStoryChoices().withLibrary(StoryMaking.picks), isTrue);
    final failing =
        CreateStoryChoices(() async => throw StateError('no store'));
    expect(await failing.withLibrary(StoryMaking.picks), isTrue);
    await failing.rememberWithLibrary(StoryMaking.picks, false);
  });
}
