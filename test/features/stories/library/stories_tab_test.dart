// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/tile_label.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef, SystemMark;
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart'
    show StorySummary, StoryTitle;
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show SpokenLine, VoiceSource;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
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

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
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

/// The stories of [_stories], each read whole only after [release].
final class _SlowStories implements StoryLibrary {
  _SlowStories(this._stories);

  final StoryLibrary _stories;
  final _held = Completer<void>();

  void release() => _held.complete();

  @override
  Stream<void> get changes => _stories.changes;

  @override
  Future<List<StorySummary>> stories() => _stories.stories();

  @override
  Future<Story?> story(StoryId id) async {
    await _held.future;
    return _stories.story(id);
  }

  @override
  Future<Map<ResourceRef, List<StoryTitle>>> allUses(ResourceKind kind) =>
      _stories.allUses(kind);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Records the stories it was asked to play.
final class _Stage implements StoryStage {
  final played = <String>[];

  @override
  Future<void> playStory(BuildContext context, StoryId story) async =>
      played.add(story.value);

  @override
  Future<void> playDraft(BuildContext context, Story story) async =>
      played.add(story.id.value);

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
      {required bool Function(FigureRef figure) available,
      List<ShowFigure> extras = const [],
      bool stored = true}) async {}

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) async {}
}

/// Records the stories it was asked to edit.
final class _Editing implements StoryEditing {
  final edited = <String>[];

  @override
  Future<void> edit(BuildContext context, StoryId story,
          {LinePath? at}) async =>
      edited.add(story.value);
}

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
        'lists the stories with picture, language and date, by date the newest first '
        '($label)', (tester) async {
      await seed(tester);
      await h.pump(tester, size, const StoriesTab(), locale: 'en');
      final de = find.byKey(const ValueKey('story-de'));
      final en = find.byKey(const ValueKey('story-en'));
      expect(de, findsOneWidget);
      expect(en, findsOneWidget);
      // Sorted by date, the newest first: the German story was made later.
      await sortBy(tester, 'newest', settle: h.settle);
      final dePos = tester.getTopLeft(de);
      final enPos = tester.getTopLeft(en);
      expect(
          dePos.dy < enPos.dy || (dePos.dy == enPos.dy && dePos.dx < enPos.dx),
          isTrue);
      expect(saying('Drachenreise'), findsOneWidget);
      expect(saying('Bedtime'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('storyLanguage-de')),
              matching: saying('DE')),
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
    await tester.tap(find.byKey(const ValueKey('playStoryButton-de')));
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
    expect(saying('Diese Geschichte löschen?'), findsOneWidget);
    await h.answerGate(tester, right: false);
    expect(find.byKey(const ValueKey('story-en')), findsOneWidget);
    await h.answerGate(tester);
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
            // A newer story whose known parts don't read here.
            documentJson: jsonEncode({
              'format': storyFormatId,
              'version': storyFormatVersion + 1,
              'story': {'id': 'future'},
            }),
            formatVersion: storyFormatVersion + 1,
          ));
      await h.storiesDb
          .into(h.storiesDb.stories)
          .insert(StoriesCompanion.insert(
            id: 's-newer',
            title: 'Newer but readable',
            language: 'en',
            createdAt: DateTime.utc(2026, 12, 2),
            updatedAt: DateTime.utc(2026, 12, 2),
            documentJson: jsonEncode(good(newerFixture)),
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
    expect(saying('Needs a newer app version'), findsOneWidget);
    // A newer story that reads says so; its unknown mark shows no chip (ADR-0026).
    expect(find.byKey(const ValueKey('storyNewer-s-newer')), findsOneWidget);
    expect(
        saying(
            'Made by a newer version of the app; some things may be missing'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('storyMark-s-newer-favourite')),
        findsNothing);
    // A story that can't be read has no play button (plan one-tap-story).
    expect(find.byKey(const ValueKey('playStoryButton-future')), findsNothing);
    expect(
        find.byKey(const ValueKey('playStoryButton-s-newer')), findsOneWidget);
    await h.tapKey(tester, 'playStory-future');
    expect(find.byType(TheaterScreen), findsNothing);
    await h.tapKey(tester, 'playStoryButton-s-invalid');
    expect(find.byType(TheaterScreen), findsNothing);
    expect(saying('This story can\'t be played.'), findsOneWidget);
  });

  /// A draft based on story "en", and a sample.
  Future<void> seedMarks(WidgetTester tester) async {
    await seed(tester);
    await tester.runAsync(() async {
      await h.stories.save(Story(
        id: const StoryId('draft'),
        title: 'Half done',
        language: 'en',
        createdAt: DateTime.utc(2026, 12, 4),
        updatedAt: DateTime.utc(2026, 12, 4),
        marks: const {SystemMark.draft},
        basedOn: const StoryId('en'),
        content: paperStory('x', 'x', 'en').content,
      ));
      await h.stories.save(Story(
        id: const StoryId('sample'),
        title: 'Our sample',
        language: 'en',
        createdAt: DateTime.utc(2026, 11, 30),
        updatedAt: DateTime.utc(2026, 11, 30),
        marks: const {SystemMark.sample},
        content: paperStory('x', 'x', 'en').content,
      ));
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'make a story, the filters, marks, drafts open in the review and a new '
        'story from a card ($label)', (tester) async {
      await seedMarks(tester);
      var made = 0;
      final opened = <String>[], madeFrom = <String>[];
      await h.pump(
          tester,
          size,
          StoriesTab(
            onMakeStory: (_) => made++,
            onOpenDraft: (_, id) async => opened.add(id.value),
            onMakeNewFrom: (_, id) async => madeFrom.add(id.value),
          ),
          locale: 'en');
      await h.tapKey(tester, 'storiesMakeStory');
      expect(made, 1);
      expect(
          find.byKey(const ValueKey('storyMark-draft-draft')), findsOneWidget);
      expect(find.byKey(const ValueKey('storyMark-sample-sample')),
          findsOneWidget);
      await h.tapKey(tester, 'playStory-draft');
      expect(opened, ['draft']);
      await h.tapKey(tester, 'storyMenu-de');
      await h.tapKey(tester, 'makeNewFromStory-de');
      expect(madeFrom, ['de']);

      // "Drafts" is always offered as a mark; a tap sets the filter, a second takes it back.
      await h.scrollToTop(tester, 'libraryStories');
      await h.tapKey(tester, 'findQuick');
      expect(find.byKey(const ValueKey('story-draft')), findsOneWidget);
      expect(find.byKey(const ValueKey('story-de')), findsNothing);
      await h.tapKey(tester, 'filterMark-state-draft');
      expect(find.byKey(const ValueKey('story-de')), findsOneWidget);
      // The samples through the filter sheet. A filter lists every version by itself.
      await toggleFilter(tester, 'state', 'sample', settle: h.settle);
      expect(find.byKey(const ValueKey('story-sample')), findsOneWidget);
      expect(find.byKey(const ValueKey('story-draft')), findsNothing);
      await h.tapKey(tester, 'filterMark-state-sample');
      expect(find.byKey(const ValueKey('story-de')), findsOneWidget);
      // While nothing narrows, a chain shows as its newest version; "Newest version only"
      // off the sheet keeps that when something else narrows too.
      expect(find.byKey(const ValueKey('story-en')), findsNothing);
      await searchFor(tester, 'bedtime', settle: h.settle);
      expect(find.byKey(const ValueKey('story-en')), findsOneWidget,
          reason: 'a search finds an older version by itself');
      await searchFor(tester, '', settle: h.settle);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'typing while the stories are still read keeps the search field; nothing '
      'is said to be missing before they are', (tester) async {
    await seed(tester);
    final held = _SlowStories(h.stories);
    await h.pump(
        tester,
        librarySizes.first.$1,
        ProviderScope(
            overrides: [storyLibraryProvider.overrideWithValue(held)],
            child: const StoriesTab()),
        locale: 'en');
    final field = find.descendant(
        of: find.byKey(const ValueKey('filterBarSearch')),
        matching: find.byType(EditableText));
    await tester.tap(field);
    await tester.pump();
    final before = tester.state<EditableTextState>(field);
    await tester.enterText(field, 'nowhere');
    await tester.pump();
    expect(tester.state<EditableTextState>(field), same(before),
        reason: 'the same field, still focused');
    expect(before.widget.focusNode.hasFocus, isTrue);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const ValueKey('nothingFound')), findsNothing);
    // A title is found without the rest.
    await tester.enterText(field, 'bedtime');
    await tester.pump();
    expect(find.byKey(const ValueKey('story-en')), findsOneWidget);
    held.release();
    await h.settle(tester);
    await searchFor(tester, 'nowhere', settle: h.settle);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const ValueKey('nothingFound')), findsOneWidget);
  });

  // "From picture", like the Figures tab's (owner, 2026-12-30).
  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'the filter "From picture" finds the stories whose picture, figures or '
        'stage set come from it ($label, $locale)', (tester) async {
      await h.fill(tester);
      final l10n = lookupAppLocalizations(Locale(locale));
      await tester.runAsync(() async {
        final plate =
            await BackgroundPlates(h.library, h.remover).refresh(h.room.id);
        await h.stageSets.save(StageSet(
          id: const StageSetId('on-room'),
          screens: [
            StageScreen(base: PlateScreenBase(FigureRef(plate!.id.value))),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ));
        final base = paperStory('x', 'x', 'en');
        final script = (base.content as ScriptedStory).script;
        await h.stories.save(
            paperStory('by-picture', 'Picture', 'en', sources: [h.room.id]));
        for (final (id, figure) in [('by-figure', 'Mia'), ('other', 'Sun')]) {
          await h.stories.save(Story(
            id: StoryId(id),
            title: id,
            language: 'en',
            createdAt: base.createdAt,
            updatedAt: base.updatedAt,
            content: ScriptedStory(StoryScript(cast: [
              CastMember(
                  id: const RoleId('hero'),
                  name: 'Hero',
                  figure: FigureRef(h.figures[figure]!.id.value)),
            ], scenes: script.scenes)),
          ));
        }
        await h.stories.save(Story(
          id: const StoryId('by-set'),
          title: 'by-set',
          language: 'en',
          createdAt: base.createdAt,
          updatedAt: base.updatedAt,
          content: ScriptedStory(StoryScript(cast: const [], scenes: [
            Scene(
                id: 'one',
                backdrop: ScreenBackdrop(const ScreenRef('on-room/1')),
                timeline: script.scenes.single.timeline),
          ])),
        ));
        await h.stories.save(paperStory('from-nothing', 'Nothing', 'en'));
      });
      await h.pump(tester, size, const StoriesTab(), locale: locale);
      List<String> shown() => [
            for (final id in [
              'by-picture',
              'by-figure',
              'by-set',
              'other',
              'from-nothing',
            ])
              if (find
                  .byKey(ValueKey('story-$id'), skipOffstage: false)
                  .evaluate()
                  .isNotEmpty)
                id,
          ];
      await toggleFilter(tester, 'picture', h.room.id.value, settle: h.settle);
      expect(shown(), ['by-picture', 'by-figure', 'by-set']);
      // The mark says what it is, as on the Figures tab; a tap takes the filter away.
      final mark =
          find.byKey(ValueKey('filterMark-picture-${h.room.id.value}'));
      expect(
          find.descendant(
              of: mark,
              matching: find.byWidgetPredicate((w) =>
                  w is Text && (w.data ?? '').contains(l10n.findPicture))),
          findsOneWidget);
      await h.tapKey(tester, 'filterMark-picture-${h.room.id.value}');
      await toggleFilter(tester, 'picture', h.sheet.id.value, settle: h.settle);
      expect(shown(), ['other']);

      // The figure's picture is deleted with its figures: no story comes from it any more.
      await tester.runAsync(() => h.library.deleteDrawing(h.sheet.id));
      await h.settle(tester);
      expect(shown(), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  // Every story's audience as a chip on its card and in the versions sheet (plan
  // audience-setting; an unknown one says so).
  for (final (size, label) in librarySizes) {
    for (final locale in const ['en', 'de']) {
      testWidgets(
          'the audience chip on every card and version ($label, $locale)',
          (tester) async {
        await seedMarks(tester);
        await tester.runAsync(() async {
          // The older version first, so the draft made from it stays the newest.
          final en = (await h.stories.story(const StoryId('en')))!;
          await h.stories.save(en.copyWith(audience: StoryAudience.little));
          final de = (await h.stories.story(const StoryId('de')))!;
          await h.stories.save(de.copyWith(audience: StoryAudience.teen));
          final sample = (await h.stories.story(const StoryId('sample')))!;
          await h.stories.save(
              sample.copyWith(audience: const StoryAudience('grown-ups-plus')));
          final draft = (await h.stories.story(const StoryId('draft')))!;
          await h.stories.save(draft.copyWith(audience: StoryAudience.adult));
        });
        final l10n = lookupAppLocalizations(Locale(locale));
        final handle = tester.ensureSemantics();
        await h.pump(tester, size,
            StoriesTab(onMakeStory: (_) {}, onOpenDraft: (_, id) async {}),
            locale: locale);
        for (final (id, short, full) in [
          ('de', l10n.audienceChipTeen, l10n.audienceTeen),
          ('sample', l10n.audienceUnknown, l10n.audienceUnknown),
          ('draft', l10n.audienceChipAdult, l10n.audienceAdult),
        ]) {
          final chip = find.byKey(ValueKey('storyAudience-$id'));
          await tester.ensureVisible(chip);
          await tester.pump();
          expect(find.descendant(of: chip, matching: saying(short)),
              findsOneWidget,
              reason: id);
          expect(
              find.bySemanticsLabel(RegExp(RegExp.escape(full))), findsWidgets);
          final card = tester.getRect(find.byKey(ValueKey('story-$id')));
          final box = tester.getRect(chip);
          expect(card.contains(box.topLeft) && card.contains(box.bottomRight),
              isTrue,
              reason: id);
        }
        // The versions sheet: the draft (adult) and its older version "en" (little).
        await h.tapKey(tester, 'storyVersions-draft');
        for (final (id, short) in [
          ('draft', l10n.audienceChipAdult),
          ('en', l10n.audienceChipLittle),
        ]) {
          final chip = find.byKey(ValueKey('storyVersionAudience-$id'));
          await tester.ensureVisible(chip);
          expect(find.descendant(of: chip, matching: saying(short)),
              findsOneWidget,
              reason: id);
        }
        handle.dispose();
        expect(tester.takeException(), isNull);
      });
    }
  }

  // A real round "Play" button on every playable card (plan one-tap-story, Decision 13).
  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'every playable story has a big play button; a draft keeps its edit '
        'mark ($label, $locale)', (tester) async {
      await seedMarks(tester);
      final stage = _Stage();
      final handle = tester.ensureSemantics();
      await h.pump(tester, size,
          StoriesTab(onMakeStory: (_) {}, onOpenDraft: (_, id) async {}),
          locale: locale, extra: storyStageOverrides(stage));
      // "en" is an older version of the draft: it plays from the versions sheet.
      for (final id in ['de', 'sample']) {
        final button = find.byKey(ValueKey('playStoryButton-$id'));
        await tester.ensureVisible(button);
        await tester.pump();
        final box = tester.getSize(button);
        expect(box.width, greaterThanOrEqualTo(64), reason: id);
        expect(box.height, greaterThanOrEqualTo(64), reason: id);
        // Inside its card.
        final card = tester.getRect(find.byKey(ValueKey('story-$id')));
        expect(card.contains(tester.getCenter(button)), isTrue, reason: id);
      }
      expect(find.byKey(const ValueKey('playStoryButton-draft')), findsNothing);
      expect(find.byKey(const ValueKey('playStoryButton-en')), findsNothing);
      expect(
          tester
              .getSize(find.byKey(const ValueKey('storyVersions-draft')))
              .height,
          greaterThanOrEqualTo(48));
      expect(
          find.bySemanticsLabel(locale == 'en'
              ? 'Play "Drachenreise"'
              : '„Drachenreise“ abspielen'),
          findsOneWidget);
      await tester
          .ensureVisible(find.byKey(const ValueKey('playStoryButton-de')));
      await tester.pump();
      await h.tapKey(tester, 'playStoryButton-de');
      expect(stage.played, ['de']);
      handle.dispose();
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets('every readable card opens the story editor ($label)',
        (tester) async {
      await seed(tester);
      final editing = _Editing();
      await h.pump(tester, size, const StoriesTab(),
          locale: 'en', extra: storyEditingOverrides(editing));
      expect(tester.getSize(find.byKey(const ValueKey('editStory-de'))).height,
          greaterThanOrEqualTo(48));
      await h.tapKey(tester, 'editStory-de');
      await h.tapKey(tester, 'editStory-en');
      expect(editing.edited, ['de', 'en']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'the empty tab offers make a story; a filter that finds nothing says so '
      'and shows all again', (tester) async {
    var made = 0;
    await h.pump(
        tester, const Size(390, 844), StoriesTab(onMakeStory: (_) => made++),
        locale: 'de');
    expect(find.bySemanticsLabel('Geschichte erstellen'), findsOneWidget);
    await h.tapKey(tester, 'storiesMakeStory');
    expect(made, 1);
    await seed(tester);
    await h.pump(
        tester, const Size(390, 844), StoriesTab(onMakeStory: (_) => made++),
        locale: 'en');
    // No draft: the quick mark finds nothing, says so and offers the way back.
    await h.tapKey(tester, 'findQuick');
    expect(find.byKey(const ValueKey('nothingFound')), findsOneWidget);
    expect(find.byKey(const ValueKey('story-de')), findsNothing);
    await h.tapKey(tester, 'nothingFoundClear');
    expect(find.byKey(const ValueKey('story-de')), findsOneWidget);
  });

  testWidgets('deleting names the stories made from it, which stay',
      (tester) async {
    await seedMarks(tester);
    await h.pump(tester, const Size(1024, 1366), const StoriesTab(),
        locale: 'en');
    // "en" is an older version of the draft: deleted from the versions sheet.
    await h.tapKey(tester, 'storyVersions-draft');
    await h.tapKey(tester, 'storyVersionDelete-en');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    expect(
        find.textContaining('1 story was made from this one'), findsOneWidget);
    await h.answerGate(tester);
    final stories = (await tester.runAsync(h.stories.stories))!;
    expect(stories.map((s) => s.id.value), isNot(contains('en')));
    expect(stories.firstWhere((s) => s.id.value == 'draft').basedOn, isNull);
  });

  testWidgets('a double tap opens one review and makes one new story',
      (tester) async {
    await seedMarks(tester);
    final open = Completer<void>();
    var opened = 0, made = 0;
    await h.pump(
        tester,
        const Size(390, 844),
        StoriesTab(
          onOpenDraft: (_, __) {
            opened++;
            return open.future;
          },
          onMakeNewFrom: (_, __) async => made++,
        ),
        locale: 'en');
    await tester.tap(find.byKey(const ValueKey('playStory-draft')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('playStory-draft')));
    await tester.pump();
    await h.tapKey(tester, 'storyMenu-de');
    await tester.tap(find.byKey(const ValueKey('makeNewFromStory-de')));
    await tester.pump();
    expect((opened, made), (1, 0), reason: 'the review is still open');
    open.complete();
    await h.settle(tester);
    await h.tapKey(tester, 'storyMenu-de');
    await h.tapKey(tester, 'makeNewFromStory-de');
    expect(made, 1);
  });

  // Pick mode (plan library-filter-sort, Decision 6).
  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'pick mode: a long press picks, a tap neither plays nor opens, one '
        'delete for all picked ($label, $locale)', (tester) async {
      await seedMarks(tester);
      final stage = _Stage();
      final opened = <String>[];
      await h.pump(
          tester,
          size,
          StoriesTab(
              onMakeStory: (_) {},
              onOpenDraft: (_, id) async => opened.add(id.value)),
          locale: locale,
          extra: storyStageOverrides(stage));
      final l10n = lookupAppLocalizations(Locale(locale));
      Future<void> tapStory(String id, {bool long = false}) async {
        final title = find.byKey(ValueKey('playStory-$id'));
        await tester.scrollUntilVisible(title, 100,
            scrollable: h.scrollableOf('libraryStories'));
        await showInMiddle(tester, title);
        // On the story's name: the card's middle is the round "Play" button's.
        final at = tester.getCenter(
            find.descendant(of: title, matching: find.byType(TileLabel)));
        long ? await tester.longPressAt(at) : await tester.tapAt(at);
        await h.settle(tester);
      }

      await tapStory('de', long: true);
      expect(find.byKey(const ValueKey('storiesPickBar')), findsOneWidget);
      expect(find.byKey(const ValueKey('storyPicked-de')), findsOneWidget);
      // While picking: no door to a new story, no play button, and a tap only picks.
      expect(find.byKey(const ValueKey('storiesMakeStory')), findsNothing);
      expect(
          find.byKey(const ValueKey('playStoryButton-sample')), findsNothing);
      await tapStory('draft');
      expect(stage.played, isEmpty);
      expect(opened, isEmpty);
      expect(actionLabel(tester, 'storiesPickDelete'), l10n.pickDelete(2));
      await tapStory('draft');
      expect(find.byKey(const ValueKey('storyPicked-draft')), findsNothing);

      // "en" is the story the draft was made from: with a search it is listed by itself.
      await h.scrollToTop(tester, 'libraryStories');
      await searchFor(tester, 'bedtime', settle: h.settle);
      await tapStory('en');
      await searchFor(tester, '', settle: h.settle);
      await h.tapKey(tester, 'storiesPickDelete');
      expect(saying(l10n.deleteStoriesQuestion(2)), findsOneWidget);
      // The draft stays and was made from one of them.
      expect(saying(l10n.deleteStoriesBasedOn(1)), findsOneWidget);
      await h.answerGate(tester);
      final left = (await tester.runAsync(h.stories.stories))!;
      expect([for (final s in left) s.id.value],
          unorderedEquals(['draft', 'sample']));
      expect(find.byKey(const ValueKey('storiesPickBar')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
