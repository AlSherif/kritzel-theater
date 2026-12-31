// SPDX-License-Identifier: AGPL-3.0-or-later

// "Make a story" and the review (plan prompt-screen, T2) at phone and tablet sizes: the inputs,
// the wish typed or said, tone and language, writing (stored as a draft at once), the cover
// with "Stop waiting", a failure with "Try again", the review's scenes, a change round on one
// scene, play, done, throw away, "Write again" and a new story from this. A fake writer and a
// fake dictation: nothing leaves the device. Synthetic figures only.

import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart' show FigureId;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/maker/maker.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_text.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../audio/dictation/dictation_fakes.dart';
import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/real_io.dart';
import '../writing/fake_script_author.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import '../playwright/fake_playwright.dart';
import '../writing/look_vocabulary_fixture.dart';
import '../playwright/craft_deck_fixture.dart';
import '../../../support/finding.dart';

/// Records what it was asked to play.
final class _Stage implements StoryStage {
  final played = <Story>[];

  @override
  Future<void> playStory(BuildContext context, StoryId story) async {}

  @override
  Future<void> playDraft(BuildContext context, Story story) async =>
      played.add(story);

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
      {required bool Function(FigureRef figure) available,
      List<ShowFigure> extras = const [],
      bool stored = true}) async {}

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) async {}
}

/// Records the stories it was asked to edit and runs [onEdit] on real I/O.
final class _Editing implements StoryEditing {
  final edited = <StoryId>[];
  Future<void> Function(StoryId id)? onEdit;

  @override
  Future<void> edit(BuildContext context, StoryId story, {LinePath? at}) async {
    edited.add(story);
    final run = onEdit;
    if (run != null) await run(story);
  }
}

void main() {
  final h = LibraryTabHarness.install();
  late FakeScriptAuthor author;
  late FakePlaywright playwright;
  late FakeDictation dictation;
  late _Stage stage;
  late _Editing editing;

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    author = FakeScriptAuthor();
    playwright = FakePlaywright();
    dictation = FakeDictation(DictationAvailability.onDevice);
    stage = _Stage();
    editing = _Editing();
  });

  Future<void> saveSet(WidgetTester tester) =>
      tester.runAsync(() => h.stageSets.save(StageSet(
            id: const StageSetId('garden'),
            title: 'Garden',
            screens: [
              StageScreen(base: const PaperScreenBase(), figures: [
                PlacedFigure(
                    figure: FigureRef(h.figures['Mia']!.id.value),
                    x: 0.5,
                    y: 0.8,
                    role: StageRole.actor,
                    makesSounds: true),
              ]),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          )));

  List<Object> extra({Object? cards}) => [
        scriptAuthorProvider.overrideWithValue(author),
        playwrightProvider.overrideWithValue(playwright),
        ...lookVocabularyOverrides(shippedVocabulary),
        if (cards != null) cards else ...craftDeckOverrides(),
        dictationProvider.overrideWithValue(dictation),
        storyStageProvider.overrideWithValue(stage),
        ...storyEditingOverrides(editing),
      ];

  Future<void> pumpMaker(WidgetTester tester, Size size,
      {String locale = 'en', MakerInputs? inputs, Object? cards}) async {
    await h.fill(tester);
    await saveSet(tester);
    final maker = StoryMakerScreen(
        inputs: inputs ??
            MakerInputs(
                stageSets: const [StageSetId('garden')],
                figures: [FigureRef(h.figures['Ball']!.id.value)],
                language: locale));
    // Opened on top of another screen, as from the library.
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openMaker'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => maker)),
                child: const Text('open'))),
        locale: locale,
        extra: extra(cards: cards).cast());
    await h.tapKey(tester, 'openMaker');
  }

  /// The labels of the chips of [kind], in the order they stand on the screen.
  List<String> chipLabels(WidgetTester tester, String kind) => [
        for (final chip in tester.widgetList<ChoiceChip>(find.descendant(
            of: find.byKey(ValueKey('makerChips-$kind')),
            matching: find.byType(ChoiceChip))))
          (chip.label as Text).data!,
      ];

  Future<void> write(WidgetTester tester) async {
    await h.tapKey(tester, 'makerWrite');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
  }

  for (final (size, label) in librarySizes) {
    testWidgets('writes a story from the inputs and reviews it ($label)',
        (tester) async {
      await pumpMaker(tester, size);
      expect(find.byKey(const ValueKey('hint-maker')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('makerStageSet-garden')), findsOneWidget);
      expect(saying('Garden'), findsOneWidget);
      expect(find.byKey(ValueKey('makerFigure-${h.figures['Ball']!.id.value}')),
          findsOneWidget);
      // Without a prompt the story ideas show.
      expect(find.byKey(const ValueKey('makerChips-seed')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('makerPrompt')), 'Mia looks for her ball.');
      await tester.pump();
      expect(find.byKey(const ValueKey('makerChips-seed')), findsNothing);
      await h.tapKey(tester, 'maker-tone-funny');
      await write(tester);

      final request = author.requests.single;
      expect(request.language, 'en');
      expect(request.brief.prompt, 'Mia looks for her ball.');
      final stored = (await tester.runAsync(h.stories.stories))!.single;
      expect(stored.isDraft, isTrue);
      expect(stored.title, 'The lost ball');
      // The review: title, cast, outline, the scenes.
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('reviewStoryTitle')))
              .controller!
              .text,
          'The lost ball');
      expect(find.byKey(const ValueKey('reviewScene-s1')), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-storyReview')), findsOneWidget);
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('reviewScene-s2')), 200,
          scrollable: find
              .descendant(
                  of: find.byKey(const ValueKey('storyReview')),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.byKey(const ValueKey('reviewScene-s2')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final locale in const ['en', 'de']) {
      testWidgets(
          'the review shows the audience the story was written for '
          '($label, $locale)', (tester) async {
        author.audience = StoryAudience.teen;
        await pumpMaker(tester, size, locale: locale);
        await write(tester);
        final l10n = lookupAppLocalizations(Locale(locale));
        final chip = find.byKey(const ValueKey('reviewAudience'));
        await tester.ensureVisible(chip);
        expect(
            find.descendant(of: chip, matching: saying(l10n.audienceChipTeen)),
            findsOneWidget);
        // Below the title, inside the screen.
        expect(
            tester.getTopLeft(chip).dy,
            greaterThan(tester
                .getTopLeft(find.byKey(const ValueKey('reviewStoryTitle')))
                .dy));
        expect(tester.getRect(chip).right, lessThanOrEqualTo(size.width));
        expect((await tester.runAsync(h.stories.stories))!.single.audience,
            StoryAudience.teen);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('changes one scene, plays the draft and saves it ($label)',
        (tester) async {
      await pumpMaker(tester, size);
      await write(tester);
      final s2 = find.byKey(const ValueKey('reviewSceneChange-s2'));
      await tester.ensureVisible(s2);
      await tester.enterText(s2, 'The ball rolls into the pond.');
      await tester.pump();
      await h.tapKey(tester, 'reviewSendChanges');
      // A change of the story: the playwright revises the play, the author stages it again.
      expect(playwright.revisions.single.requests,
          ['Scene 2: The ball rolls into the pond.']);
      expect(author.changes, isEmpty);
      expect(author.staged, hasLength(2));
      expect(
          find.textContaining(
              'Changed: Scene 2: The ball rolls into the pond.'),
          findsOneWidget);
      // Scene 1 stays as it was.
      expect(find.textContaining('Changed:'), findsOneWidget);

      await h.tapKey(tester, 'reviewPlay');
      expect(stage.played.single.marks,
          [SystemMark.draft, StoryMarks.madeFromPicks]);

      await h.tapKey(tester, 'reviewDone');
      expect(find.byKey(const ValueKey('reviewDoneNote')), findsOneWidget);
      final stored = (await tester.runAsync(h.stories.stories))!.single;
      expect(stored.isDraft, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'edit opens the draft in the editor and shows it as edited '
        '($label)', (tester) async {
      await pumpMaker(tester, size);
      await write(tester);
      final stored = (await tester.runAsync(h.stories.stories))!.single;
      // The editor (a fake here) changes the first line of the stored draft.
      editing.onEdit = (id) async {
        final story = (await h.stories.story(id))!;
        final script = switch (story.content) {
          ScriptedStory(:final script) => script,
        };
        final first = linesWithPaths(script.scenes.first).first.path;
        final edited =
            (setLineText(script, first, 'Edited in the editor.') as Edited)
                .script;
        await h.stories.save(story.withContent(ScriptedStory(edited)));
      };
      await h.tapKey(tester, 'reviewEdit');
      await h.settle(tester);
      expect(editing.edited, [stored.id]);
      expect(find.textContaining('Edited in the editor.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'an edit stored as a new story (a newer app\'s story) shows that one '
        '($label)', (tester) async {
      await pumpMaker(tester, size);
      await write(tester);
      final stored = (await tester.runAsync(h.stories.stories))!.single;
      // ADR-0026: the store keeps a newer app's row and saves the edit as a new story.
      editing.onEdit = (id) async {
        final story = (await h.stories.story(id))!;
        final script = switch (story.content) {
          ScriptedStory(:final script) => script,
        };
        final first = linesWithPaths(script.scenes.first).first.path;
        final edited =
            (setLineText(script, first, 'Edited as a copy.') as Edited).script;
        await h.stories.save(story.copyWith(
            id: const StoryId('copy'),
            basedOn: () => id,
            content: ScriptedStory(edited)));
      };
      await h.tapKey(tester, 'reviewEdit');
      await h.settle(tester);
      expect(editing.edited, [stored.id]);
      expect(find.textContaining('Edited as a copy.'), findsOneWidget);
      // Editing again opens the copy.
      editing.onEdit = null;
      await h.tapKey(tester, 'reviewEdit');
      await h.settle(tester);
      expect(editing.edited, [stored.id, const StoryId('copy')]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'edit without saving keeps what was typed for the change round '
        '($label)', (tester) async {
      await pumpMaker(tester, size);
      await write(tester);
      final s2 = find.byKey(const ValueKey('reviewSceneChange-s2'));
      await tester.ensureVisible(s2);
      await tester.enterText(s2, 'The ball rolls into the pond.');
      await tester.pump();
      await h.tapKey(tester, 'reviewEdit');
      expect(editing.edited, hasLength(1));
      expect(tester.widget<TextField>(s2).controller!.text,
          'The ball rolls into the pond.');
      expect(actionEnabled(tester, 'reviewSendChanges'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the playbill while the story is written: the own material, the title, '
        'the first line; then the review ($label)', (tester) async {
      await pumpMaker(tester, size);
      await tester.enterText(
          find.byKey(const ValueKey('makerPrompt')), 'Mia looks for her ball.');
      await tester.pump();
      await h.tapKey(tester, 'maker-tone-funny');
      // The play is written at once; the stage is held, so the wait stays.
      author.hold();
      final write = find.byKey(const ValueKey('makerWrite'));
      await tester.ensureVisible(write);
      await tester.pumpAndSettle();
      await tester.tap(write);
      Finder line(String kind) => find.byKey(ValueKey('playbill-$kind'));
      await pumpUntilRealIo(tester, () => line('title').evaluate().isNotEmpty,
          what: 'the title on the playbill');
      expect(saying('Writing your story…'), findsOneWidget);
      // Every figure the family gave the story, the prop too: each may be given lines.
      final names = tester
          .widget<PlaybillLine>(find.byKey(const ValueKey('playbillNames')))
          .text;
      expect(names, anyOf('With Mia and Ball', 'With Ball and Mia'));
      expect(
          tester
              .widget<PlaybillLine>(find.byKey(const ValueKey('playbillCards')))
              .text,
          isNotEmpty);
      expect(tester.widget<PlaybillLine>(line('title')).text, 'The lost ball');
      await pumpUntilRealIo(
          tester, () => line('firstLine').evaluate().isNotEmpty,
          what: 'the first line on the playbill');
      expect(tester.widget<PlaybillLine>(line('firstLine')).text,
          'Once upon a time.');
      // "Stop waiting" is in view and free.
      final stop = find.byKey(const ValueKey('writingStop'));
      expect(stop.hitTestable(), findsOneWidget);
      expect(tester.getRect(stop).bottom, lessThanOrEqualTo(size.height));
      // The story is there: the playbill ends at once.
      author.release();
      await h.settle(tester);
      expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);

      // A change of the story: the title it has; a change of the staging: the message only.
      for (final (change, title) in [
        ('The ball rolls into the pond.', true),
        ('Make it night.', false),
      ]) {
        final s2 = find.byKey(const ValueKey('reviewSceneChange-s2'));
        await tester.ensureVisible(s2);
        await tester.enterText(s2, change);
        await tester.pump();
        author.hold();
        final send = find.byKey(const ValueKey('reviewSendChanges'));
        await tester.ensureVisible(send);
        await tester.pumpAndSettle();
        await tester.tap(send);
        await pumpUntilRealIo(
            tester,
            () =>
                find.byKey(const ValueKey('writingBusy')).evaluate().isNotEmpty,
            what: 'the change round to start');
        expect(saying('Changing your story…'), findsOneWidget);
        expect(line('title'), title ? findsOneWidget : findsNothing);
        if (title) {
          expect(
              tester.widget<PlaybillLine>(line('title')).text, 'The lost ball');
        }
        expect(find.byKey(const ValueKey('writingStop')).hitTestable(),
            findsOneWidget);
        author.release();
        await h.settle(tester);
        expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('stop waiting goes back; a failure offers try again ($label)',
        (tester) async {
      await pumpMaker(tester, size);
      author.hold();
      final write = find.byKey(const ValueKey('makerWrite'));
      await tester.ensureVisible(write);
      await tester.pumpAndSettle();
      await tester.tap(write);
      await pumpUntilRealIo(tester,
          () => find.byKey(const ValueKey('writingBusy')).evaluate().isNotEmpty,
          what: 'the writer to start');
      await tester.tap(find.byKey(const ValueKey('writingStop')));
      await tester.pump();
      expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
      expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);
      author.release();
      await h.settle(tester);
      // The late story is kept as a draft; the maker stays.
      expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);

      author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
      await h.tapKey(tester, 'makerWrite');
      expect(find.byKey(const ValueKey('writingProblem')), findsOneWidget);
      expect(find.byKey(const ValueKey('writingSettings')), findsNothing);
      await h.tapKey(tester, 'writingRetry');
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      testWidgets(
          'the chips are the card file\'s tones, genres and ideas, with its '
          'labels and in its order ($label, $locale)', (tester) async {
        await pumpMaker(tester, size, locale: locale);
        final deck = shippedCraftDeck;
        expect(find.byKey(const ValueKey('makerCardsLoading')), findsNothing);
        expect(chipLabels(tester, 'tone'),
            [for (final card in deck.tones) card.label(locale)]);
        expect(chipLabels(tester, 'genre'),
            [for (final card in deck.genres) card.label(locale)]);
        expect(chipLabels(tester, 'seed'),
            [for (final card in deck.ideas) card.label(locale)]);
        expect(chipLabels(tester, 'tone').first,
            locale == 'de' ? 'Lustig' : 'Funny');
        // The ninth tone and the eighth genre (plan new-cards, Decisions 4 and 15).
        expect(chipLabels(tester, 'tone'), hasLength(9));
        expect(chipLabels(tester, 'tone').last,
            locale == 'de' ? 'Sarkastisch' : 'Sarcastic');
        expect(chipLabels(tester, 'genre').last,
            locale == 'de' ? 'Erzähltheater' : 'Narrated play');
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final locale in ['en', 'de']) {
    testWidgets(
        '"Sarcastic" on the smallest phone: nine tones fit, and its card is '
        'sent ($locale)', (tester) async {
      await pumpMaker(tester, const Size(320, 568), locale: locale);
      expect(chipLabels(tester, 'tone'), hasLength(9));
      await h.tapKey(tester, 'maker-tone-sarcastic');
      expect(tester.takeException(), isNull);
      await write(tester);
      expect(author.requests.single.brief.tone, 'sarcastic');
      // The card as the story's audience reads it (kids here): what it adds for them and its
      // device notes, for every writer of the request.
      final card = shippedCraftDeck.card(CardKinds.tone, 'sarcastic')!;
      expect(author.requests.single.tone!.text,
          shippedCraftDeck.textFor(card, 'child'));
      expect(author.requests.single.tone!.text, isNot(card.text));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a new tone is one card: its chip shows and its id is sent',
      (tester) async {
    final deck = CraftDeck([
      ...shippedCraftDeck.cards,
      CraftCard(
          kind: CardKinds.tone,
          id: 'grumpy',
          labels: const {'en': 'Grumpy', 'de': 'Grantig'},
          text: 'Tell it crossly.'),
    ]);
    await pumpMaker(tester, librarySizes.first.$1,
        cards: craftDeckOverrides(deck).first);
    expect(chipLabels(tester, 'tone').last, 'Grumpy');
    await h.tapKey(tester, 'maker-tone-grumpy');
    await write(tester);
    expect(author.requests.single.brief.tone, 'grumpy');
    expect(author.requests.single.tone!.text, 'Tell it crossly.');
    expect(tester.takeException(), isNull);
  });

  for (final (size, label) in [librarySizes.first, librarySizes.last]) {
    testWidgets(
        'while the cards are read a wheel stands in for the chips ($label)',
        (tester) async {
      final cards = Completer<CraftDeck>();
      await h.fill(tester);
      await saveSet(tester);
      final maker = StoryMakerScreen(
          inputs: MakerInputs(
              stageSets: const [StageSetId('garden')], language: 'en'));
      await h.pump(
          tester,
          size,
          Builder(
              builder: (context) => TextButton(
                  key: const ValueKey('openMaker'),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => maker)),
                  child: const Text('open'))),
          extra: extra(
                  cards: craftDeckProvider.overrideWith((ref) => cards.future))
              .cast());
      // Not settled: the wheel turns until the cards are there.
      await tester.tap(find.byKey(const ValueKey('openMaker')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(find.byKey(const ValueKey('makerCardsLoading')), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byKey(const ValueKey('makerWrite')), findsOneWidget);
      cards.complete(shippedCraftDeck);
      await h.settle(tester);
      expect(find.byKey(const ValueKey('makerCardsLoading')), findsNothing);
      expect(chipLabels(tester, 'tone'), hasLength(9));
      expect(chipLabels(tester, 'genre'), hasLength(8));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('cards that can\'t be read: no chips, and the write fails',
      (tester) async {
    await pumpMaker(tester, librarySizes.first.$1,
        cards: craftDeckProvider.overrideWith(
            (ref) => throw const FormatException('broken cards')));
    expect(find.byKey(const ValueKey('makerCardsLoading')), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    await h.tapKey(tester, 'makerWrite');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('storyReview')), findsNothing);
    expect(author.requests, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      testWidgets(
          'every story idea is a chip with its label; the last one is sent '
          '($label, $locale)', (tester) async {
        await pumpMaker(tester, size, locale: locale);
        for (final idea in shippedCraftDeck.ideas) {
          final chip = find.byKey(ValueKey('maker-seed-${idea.id}'));
          expect(chip, findsOneWidget, reason: idea.id);
          expect(
              find.descendant(of: chip, matching: saying(idea.label(locale))),
              findsOneWidget,
              reason: idea.id);
        }
        await h.tapKey(tester, 'maker-seed-${shippedCraftDeck.ideas.last.id}');
        await write(tester);
        expect(
            author.requests.single.brief.seed, shippedCraftDeck.ideas.last.id);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (size, label) in [librarySizes.first, librarySizes.last]) {
    testWidgets('a said wish goes into the prompt ($label)', (tester) async {
      await pumpMaker(tester, size);
      await h.tapKey(tester, 'dictationButton');
      dictation.hear('A dragon visits', isFinal: true);
      await dictation.end();
      await h.settle(tester);
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('makerPrompt')))
              .controller!
              .text,
          'A dragon visits');
      expect(dictation.listens.single.$1, 'en-US');
      expect(tester.takeException(), isNull);
    });

    testWidgets('own lines, story language and surprise me ($label)',
        (tester) async {
      await pumpMaker(tester, size, locale: 'de');
      expect(actionSaying('Geschichte schreiben'), findsOneWidget);
      await h.tapKey(tester, 'makerSurprise');
      await h.tapKey(tester, 'makerLanguage-en');
      await h.tapKey(tester, 'makerModeOwnLines');
      // Own lines without a line can't be written.
      expect(actionEnabled(tester, 'makerWrite'), isFalse);
      // A line gets its speaker first (the rows' own tests: own_lines_section_test.dart).
      await h.tapKey(tester, 'ownLineAdd');
      await h.tapKey(tester, 'speakerFigure-${h.figures['Mia']!.id.value}');
      await tester.enterText(
          find.byKey(const ValueKey('ownLineText-0')), 'Has anyone seen it?');
      await tester.pump();
      await write(tester);
      final request = author.requests.single;
      expect(request.language, 'en');
      expect(request.ownLines.single.text, 'Has anyone seen it?');
      expect(request.ownLines.single.speaker,
          FigureSpeaks('Mia', ref: FigureRef(h.figures['Mia']!.id.value)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('throws a draft away after a plain yes ($label)',
        (tester) async {
      await pumpMaker(tester, size);
      await write(tester);
      await h.tapKey(tester, 'reviewThrowAway');
      expect(
          find.byKey(const ValueKey('reviewThrowAwayDialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      await h.tapKey(tester, 'reviewThrowAwayYes');
      expect(await tester.runAsync(h.stories.stories), isEmpty);
      expect(find.byKey(const ValueKey('storyReview')), findsNothing);
    });

    testWidgets(
        '"Not a figure" on a role in the cast: one question, no gate, the '
        'draft is kept and the role is said to have no picture ($label)',
        (tester) async {
      await pumpMaker(tester, size);
      await write(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));
      Future<Story> stored() async => (await tester.runAsync(
          () async => h.stories.story((await h.stories.stories()).single.id)))!;
      final hero =
          ((await stored()).content as ScriptedStory).script.cast.single;
      final role = find.byKey(const ValueKey('reviewRole-hero'));
      expect(
          find.byKey(const ValueKey('reviewRoleNoPicture-hero')), findsNothing);
      await tester.ensureVisible(role);
      await tester.pumpAndSettle();
      await tester.tap(role);
      await h.settle(tester);
      // No door is wired here: only "Not a figure".
      expect(find.byKey(const ValueKey('reviewRoleOpen')), findsNothing);
      await h.tapKey(tester, 'reviewRoleNotAFigure');
      expect(find.byKey(const ValueKey('notAFigureDialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('notAFigureYes')));
      final note = find.byKey(const ValueKey('reviewRoleNoPicture-hero'));
      await pumpUntilRealIo(tester, () => note.evaluate().isNotEmpty,
          what: 'the note that the role has no picture');
      await h.settle(tester);
      expect(
          await tester
              .runAsync(() => h.library.figure(FigureId(hero.figure.id))),
          isNull);
      expect(saying(l10n.reviewRoleNoPicture(hero.name)), findsOneWidget);
      // The draft is the writer's answer: kept as it is.
      expect(((await stored()).content as ScriptedStory).script.cast.single.id,
          hero.id);
      // The role's chip only shows now; "Write again" is offered beside the note.
      expect(tester.widget<ActionChip>(role).onPressed, isNull);
      await h.tapKey(tester, 'reviewRoleWriteAgain-hero');
      expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('write again goes back to the maker with the inputs ($label)',
        (tester) async {
      await pumpMaker(tester, size);
      await tester.enterText(
          find.byKey(const ValueKey('makerPrompt')), 'A picnic.');
      await tester.pump();
      await write(tester);
      await h.tapKey(tester, 'reviewWriteAgain');
      expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('makerPrompt')))
              .controller!
              .text,
          'A picnic.');
    });

    testWidgets('a new story from this is a new draft based on it ($label)',
        (tester) async {
      await pumpMaker(tester, size);
      await write(tester);
      await h.tapKey(tester, 'reviewDone');
      final original = (await tester.runAsync(h.stories.stories))!.single;
      // Opened from the Stories tab's card, through the door the app wires.
      await h.pump(
          tester,
          size,
          const StoriesTab(
              onOpenDraft: openStoryDraft, onMakeNewFrom: makeNewStoryFrom),
          extra: extra().cast());
      await h.tapKey(tester, 'storyMenu-${original.id.value}');
      await h.tapKey(tester, 'makeNewFromStory-${original.id.value}');
      expect(find.byType(StoryReviewScreen), findsOneWidget);
      final stories = (await tester.runAsync(h.stories.stories))!;
      expect(stories, hasLength(2));
      final copy = stories.firstWhere((s) => s.id != original.id);
      expect(copy.basedOn, original.id);
      expect(copy.isDraft, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
