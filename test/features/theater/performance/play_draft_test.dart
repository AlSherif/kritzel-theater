// SPDX-License-Identifier: AGPL-3.0-or-later

// `StoryStage.playDraft` (plan prompt-screen, T4): the theater plays a story as it is, without
// loading it from the store, in the story's own language; one that breaks a rule shows a note.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../stories/library/stories_tab_test.dart' show LanguageVoice;

Story _draft(String text, {StoryAudience audience = StoryAudience.child}) =>
    Story(
      id: const StoryId('draft'),
      title: 'Entwurf',
      language: 'de',
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 20),
      content: ScriptedStory(StoryScript(cast: const [], scenes: [
        Scene(id: 'one', timeline: [SayStep(const Narrator(), text)]),
      ])),
      audience: audience,
    );

void main() {
  final h = LibraryTabHarness.install();

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 600 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a draft plays as it is, in its own language, without the store',
      (tester) async {
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final voice = LanguageVoice();
    final stage = TheaterStoryStage(voice: voice);
    await h.pump(
        tester,
        const Size(1180, 820),
        Consumer(
            builder: (context, ref, _) => FilledButton(
                key: const ValueKey('play'),
                onPressed: () =>
                    stage.playDraft(context, _draft('Es war einmal.')),
                child: const Text('Play'))),
        locale: 'en');
    await tester.tap(find.byKey(const ValueKey('play')));
    await pumpUntil(
        tester, () => find.byType(TheaterScreen).evaluate().isNotEmpty);
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).language,
        'de-DE');
    // Played with the story's audience (plan audience-setting).
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).audience,
        StoryAudience.child);
    await pumpUntil(tester, () => voice.languages.isNotEmpty);
    expect(voice.languages, ['de-DE']);
    // Never stored.
    expect(await tester.runAsync(h.stories.stories), isEmpty);
  });

  testWidgets('a grown-ups\' story plays with its audience', (tester) async {
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final stage = TheaterStoryStage(voice: LanguageVoice());
    await h.pump(
        tester,
        const Size(1180, 820),
        Consumer(
            builder: (context, ref, _) => FilledButton(
                key: const ValueKey('play'),
                onPressed: () => stage.playDraft(context,
                    _draft('Es war einmal.', audience: StoryAudience.adult)),
                child: const Text('Play'))),
        locale: 'en');
    await tester.tap(find.byKey(const ValueKey('play')));
    await pumpUntil(
        tester, () => find.byType(TheaterScreen).evaluate().isNotEmpty);
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).audience,
        StoryAudience.adult);
  });

  testWidgets('a draft that breaks a rule shows a note instead',
      (tester) async {
    const stage = TheaterStoryStage();
    await h.pump(
        tester,
        const Size(390, 844),
        Builder(
            builder: (context) => FilledButton(
                key: const ValueKey('play'),
                onPressed: () => stage.playDraft(context, _draft('')),
                child: const Text('Play'))),
        locale: 'en');
    await h.tapKey(tester, 'play');
    expect(find.byType(TheaterScreen), findsNothing);
    expect(find.text('This story can\'t be played.'), findsOneWidget);
  });
}
