// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show SpokenLine, VoiceSource;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import 'story_fixtures.dart';

/// Speaks every line at once and records its language.
class LanguageVoice implements VoiceSource {
  final languages = <String>[];

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async => languages.add(line.language);

  @override
  Future<void> stop() async {}
}

/// A story on paper with one narrated line, in [language], made from [sources].
Story paperStory(String id, String title, String language,
        {List<DrawingId> sources = const [], DateTime? created}) =>
    Story(
      id: StoryId(id),
      title: title,
      language: language,
      createdAt: created ?? DateTime.utc(2026, 12, 1),
      updatedAt: created ?? DateTime.utc(2026, 12, 1),
      sources: [for (final s in sources) DrawingRef(s.value)],
      content: ScriptedStory(StoryScript(cast: const [], scenes: [
        Scene(id: 'one', timeline: [
          SayStep(
              const Narrator(), language == 'de' ? 'Es war einmal.' : 'Once.'),
        ]),
      ])),
    );

void main() {
  final h = LibraryTabHarness.install();

  Future<void> seed(WidgetTester tester) async {
    await h.fill(tester);
    await tester.runAsync(() async {
      await h.stories.save(paperStory('de', 'Drachenreise', 'de',
          sources: [h.room.id], created: DateTime.utc(2026, 12, 2)));
      await h.stories.save(paperStory('en', 'Bedtime', 'en'));
    });
  }

  for (final (size, label) in librarySizes) {
    for (final (locale, empty) in [
      ('en', 'No stories yet.'),
      ('de', 'Noch keine Geschichten.'),
    ]) {
      testWidgets(
          'without stories it says where they come from ($label, $locale)',
          (tester) async {
        await h.pump(tester, size, const StoriesTab(), locale: locale);
        expect(find.byKey(const ValueKey('storiesEmpty')), findsOneWidget);
        expect(find.textContaining(empty), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'lists the stories newest first with picture, language and date '
        '($label)', (tester) async {
      await seed(tester);
      await h.pump(tester, size, const StoriesTab(), locale: 'en');
      final de = find.byKey(const ValueKey('story-de'));
      final en = find.byKey(const ValueKey('story-en'));
      expect(de, findsOneWidget);
      expect(en, findsOneWidget);
      // Newest first: the German story was made later.
      final dePos = tester.getTopLeft(de);
      final enPos = tester.getTopLeft(en);
      expect(
          dePos.dy < enPos.dy || (dePos.dy == enPos.dy && dePos.dx < enPos.dx),
          isTrue);
      expect(find.text('Drachenreise'), findsOneWidget);
      expect(find.text('Bedtime'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('storyLanguage-de')),
              matching: find.text('DE')),
          findsOneWidget);
      // The German story shows its source picture, the English one paper.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('storyPicture-de')),
              matching: find.byType(DrawingThumbnail)),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('storyPicture-en')),
              matching: find.byKey(const ValueKey('storyPaper'))),
          findsOneWidget);
      expect(find.textContaining('Dec 2'), findsOneWidget);
      // Every card button is a big target.
      expect(
          tester.getSize(find.byKey(const ValueKey('deleteStory-de'))).height,
          greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'a story plays with the voices of its own language, not the app\'s',
      (tester) async {
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await seed(tester);
    final voice = LanguageVoice();
    // The theater wired as the app wires it, with a voice that records the language.
    await h.pump(tester, const Size(1180, 820), const StoriesTab(),
        locale: 'en',
        extra: storyStageOverrides(TheaterStoryStage(voice: voice)));
    await tester.tap(find.byKey(const ValueKey('playStory-de')));
    for (var i = 0;
        i < 100 && find.byType(TheaterScreen).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).language,
        'de-DE');
    for (var i = 0; i < 600 && voice.languages.isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(voice.languages, ['de-DE']);
  });

  testWidgets('deleting a story is behind the parent gate', (tester) async {
    await seed(tester);
    await h.pump(tester, const Size(390, 844), const StoriesTab(),
        locale: 'de');
    await h.tapKey(tester, 'deleteStory-en');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    expect(find.text('Diese Geschichte löschen?'), findsOneWidget);
    await h.holdGate(tester, const Duration(milliseconds: 1500));
    expect(find.byKey(const ValueKey('story-en')), findsOneWidget);
    await h.holdGate(tester, const Duration(milliseconds: 2200));
    expect(find.byKey(const ValueKey('story-en')), findsNothing);
    expect([
      for (final s in (await tester.runAsync(h.stories.stories))!) s.id.value
    ], [
      'de'
    ]);
  });

  testWidgets(
      'a story of a newer app version shows but does not play; an invalid one '
      'says it can\'t be played', (tester) async {
    await tester.runAsync(() async {
      await h.storiesDb
          .into(h.storiesDb.stories)
          .insert(StoriesCompanion.insert(
            id: 'future',
            title: 'From the future',
            language: 'en',
            createdAt: DateTime.utc(2026, 12, 3),
            updatedAt: DateTime.utc(2026, 12, 3),
            documentJson: '{}',
            formatVersion: storyFormatVersion + 1,
          ));
      await h.storiesDb
          .into(h.storiesDb.stories)
          .insert(StoriesCompanion.insert(
            id: 's-invalid',
            title: 'Old rules',
            language: 'en',
            createdAt: DateTime.utc(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 1),
            documentJson: jsonEncode(good('invalid_script.json')),
            formatVersion: storyFormatVersion,
          ));
    });
    await h.pump(tester, const Size(1366, 1024), const StoriesTab(),
        locale: 'en', extra: storyStageOverrides(const TheaterStoryStage()));
    expect(find.text('Needs a newer app version'), findsOneWidget);
    await h.tapKey(tester, 'playStory-future');
    expect(find.byType(TheaterScreen), findsNothing);
    await h.tapKey(tester, 'playStory-s-invalid');
    expect(find.byType(TheaterScreen), findsNothing);
    expect(find.text('This story can\'t be played.'), findsOneWidget);
  });
}
