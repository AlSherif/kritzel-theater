// SPDX-License-Identifier: AGPL-3.0-or-later

// More from the library (plan story-types-b-c, T3 and T4) at phone and tablet sizes, in English
// and German: the chooser's three ways (the idea way disabled without figures), "One idea, one
// tap" from the idea to the review, an empty idea, the library switch on the one-tap screen and
// in the maker (remembered per way), and the maker's "Get more from the library" with what
// comes back marked "New". A fake writer and a fake trip: nothing leaves the device. Synthetic
// figures only.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_de.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_en.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/maker/data/create_story_choices.dart';
import 'package:kritzel_theater/features/stories/maker/maker.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_text.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../../support/made_together.dart';
import '../../../support/finding.dart';
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/real_io.dart';
import '../writing/fake_find_figures.dart';
import '../writing/fake_script_author.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import '../playwright/fake_playwright.dart';
import '../writing/look_vocabulary_fixture.dart';
import '../playwright/craft_deck_fixture.dart';

void main() {
  final h = LibraryTabHarness.install();
  late FakeScriptAuthor author;
  late FakePlaywright playwright;

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    author = FakeScriptAuthor(title: 'Der dunkle Ritter');
    playwright = FakePlaywright(title: 'Der dunkle Ritter');
  });

  Future<void> pumpHome(WidgetTester tester, Size size,
      {String locale = 'en', VisitLibrary? visit}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => Column(children: [
                  TextButton(
                      key: const ValueKey('openCreate'),
                      onPressed: () => openCreateStory(context),
                      child: const Text('open')),
                  TextButton(
                      key: const ValueKey('openMaker'),
                      onPressed: () => openStoryMaker(context),
                      child: const Text('maker')),
                ])),
        locale: locale,
        extra: [
          findFiguresProvider.overrideWithValue(FakeFindFigures(h)),
          scriptAuthorProvider.overrideWithValue(author),
          playwrightProvider.overrideWithValue(playwright),
          ...lookVocabularyOverrides(shippedVocabulary),
          ...craftDeckOverrides(),
          aiAccountConnectedProvider.overrideWith((ref) async => true),
          ...storyOpensInReview(),
          if (visit != null) ...visitLibraryOverrides(visit),
        ]);
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    final l10n = locale == 'en' ? AppLocalizationsEn() : AppLocalizationsDe();

    testWidgets(
        'the chooser: three ways in order; the idea way waits for figures '
        '($label, $locale)', (tester) async {
      await pumpHome(tester, size, locale: locale);
      await h.tapKey(tester, 'openCreate');
      // In reading order: above, or before it in the same row.
      bool before(String a, String b) {
        final first = tester.getTopLeft(find.byKey(ValueKey(a)));
        final second = tester.getTopLeft(find.byKey(ValueKey(b)));
        return first.dy < second.dy ||
            (first.dy == second.dy && first.dx < second.dx);
      }

      expect(before('createFromPicture', 'createFromIdea'), isTrue);
      expect(before('createFromIdea', 'createFromLibrary'), isTrue);
      expect(saying(l10n.createFromIdea), findsOneWidget);
      expect(saying(l10n.createFromIdeaLine), findsOneWidget);
      expect(saying(l10n.createFromLibraryLine), findsOneWidget);
      // No cut-out figure yet: disabled, and it says why.
      expect(find.byKey(const ValueKey('createFromIdea-disabled')),
          findsOneWidget);
      expect(saying(l10n.createFromIdeaNeedsFigures), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('createFromIdea')));
      await h.settle(tester);
      expect(find.byType(OneTapScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'one idea, one tap: the idea, the story from the library, the review '
        '($label, $locale)', (tester) async {
      await h.fill(tester);
      await pumpHome(tester, size, locale: locale);
      await h.tapKey(tester, 'openCreate');
      expect(
          find.byKey(const ValueKey('createFromIdea-disabled')), findsNothing);
      await h.tapKey(tester, 'createFromIdea');
      expect(find.byType(OneTapScreen), findsOneWidget);
      expect(saying(l10n.createFromIdea), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-oneTapIdea')), findsOneWidget);
      expect(saying(l10n.oneTapIdeaLabel), findsOneWidget);
      // The idea way always takes from the library: no switch, no photos.
      expect(find.byKey(const ValueKey('oneTapWithLibrary')), findsNothing);
      expect(find.byKey(const ValueKey('oneTapTakePhoto')), findsNothing);
      await tester.enterText(
          find.byKey(const ValueKey('oneTapPrompt')), 'Mia und der Ball');
      // The list builds its end only when scrolled there, and knows its length only then.
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('oneTapGo')), 100,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.byKey(const ValueKey('oneTapGo')));
      await tester.pumpAndSettle();
      await h.tapKey(tester, 'oneTapGo');
      await h.settle(tester);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      final request = author.requests.single;
      expect(request.figures.first.facts!.name, anyOf('Mia', 'Ball'));
      expect(request.figures.every((f) => f.optional), isTrue);
      final stored = (await tester.runAsync(h.stories.stories))!.single;
      expect(stored.marks,
          containsAll([StoryMarks.madeFromIdea, StoryMarks.withLibraryThings]));
      expect(
          await tester.runAsync(CreateStoryChoices().last), StoryMaking.idea);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the library switch: on the one-tap screen and in the maker, '
        'remembered per way ($label, $locale)', (tester) async {
      await h.fill(tester);
      await pumpHome(tester, size, locale: locale);
      await h.tapKey(tester, 'openCreate');
      await h.tapKey(tester, 'createFromPicture');
      final picture = find.byKey(const ValueKey('oneTapWithLibrary'));
      expect(picture, findsOneWidget);
      expect(saying(l10n.withLibrarySwitch), findsOneWidget);
      // Off by default (owner, 2026-12-25).
      expect(tester.widget<SwitchListTile>(picture).value, isFalse);
      await h.tapKey(tester, 'oneTapWithLibrary');
      expect(tester.widget<SwitchListTile>(picture).value, isTrue);
      expect(
          await tester.runAsync(
              () => CreateStoryChoices().withLibrary(StoryMaking.picture)),
          isTrue);
      await tester.tap(backMark());
      await h.settle(tester);

      // The maker's own switch starts off and keeps its own state.
      await h.tapKey(tester, 'openMaker');
      final maker = find.byKey(const ValueKey('makerWithLibrary'));
      expect(tester.widget<SwitchListTile>(maker).value, isFalse);
      await h.tapKey(tester, 'makerWithLibrary');
      expect(tester.widget<SwitchListTile>(maker).value, isTrue);
      expect(
          await tester.runAsync(
              () => CreateStoryChoices().withLibrary(StoryMaking.picks)),
          isTrue);

      // "Everyone plays" (plan one-tap-from-anywhere): off in the builder, where the family
      // picks; switched on, it is remembered for the builder and written with the story.
      final everyone = find.byKey(const ValueKey('makerEveryonePlays'));
      await tester.scrollUntilVisible(everyone, 100,
          scrollable: find
              .descendant(
                  of: find.byKey(const ValueKey('storyMaker')),
                  matching: find.byType(Scrollable))
              .first);
      expect(saying(l10n.everyonePlays), findsOneWidget);
      expect(tester.widget<SwitchListTile>(everyone).value, isFalse);
      expect(tester.getSize(everyone).height, greaterThanOrEqualTo(48));
      await tester.ensureVisible(everyone);
      await tester.pumpAndSettle();
      await tester.tap(everyone);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(everyone).value, isTrue);
      expect(
          await tester.runAsync(
              () => CreateStoryChoices().everyonePlays(StoryMaking.picks)),
          isTrue);
      expect(
          await tester.runAsync(
              () => CreateStoryChoices().everyonePlays(StoryMaking.idea)),
          isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'get more from the library: back with the picks kept, the added ones '
        'picked and the new ones marked ($label, $locale)', (tester) async {
      await h.fill(tester);
      final trip = Completer<LibraryTrip>();
      var visits = 0;
      await pumpHome(tester, size, locale: locale, visit: (context) {
        visits++;
        return trip.future;
      });
      await h.tapKey(tester, 'openMaker');
      expect(actionSaying(l10n.makerVisitLibrary), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('makerPrompt')), 'Ein Fest');
      await h.tapKey(tester, 'maker-tone-funny');
      await h.tapKey(tester, 'makerVisitLibrary');
      expect(visits, 1);
      // The family scans a new picture on the trip and adds one of its figures.
      final made = (await tester.runAsync(() async {
        final drawing = await h.library.addDrawing(libraryTestJpeg);
        final [fox, _] = await h.library.saveFigures(drawing.id, [
          h.draft(DefaultRole.actor, 'Fox'),
          h.draft(DefaultRole.actor, 'Owl', x: 80),
        ]);
        return fox;
      }))!;
      trip.complete(LibraryTrip(figures: [made.id]));
      await h.settle(tester);
      expect(
          find.byKey(ValueKey('makerFigure-${made.id.value}')), findsOneWidget);
      expect(saying('Ein Fest'), findsOneWidget);
      expect(
          tester
              .widget<ChoiceChip>(
                  find.byKey(const ValueKey('maker-tone-funny')))
              .selected,
          isTrue);
      // The figure made on the trip and not added: first in the chooser, marked new.
      await h.tapKey(tester, 'makerAddFigures');
      final cards = find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('makerChooseFigure-'));
      expect((tester.widget(cards.first).key! as ValueKey<String>).value,
          isNot(contains(made.id.value)));
      final owl = (await tester.runAsync(h.library.figures))!
          .firstWhere((f) => f.name == 'Owl');
      expect((tester.widget(cards.first).key! as ValueKey<String>).value,
          'makerChooseFigure-${owl.id.value}');
      expect(find.byKey(ValueKey('makerNewFigure-${owl.id.value}')),
          findsOneWidget);
      expect(saying(l10n.makerNew), findsWidgets);
      // The chooser's bar searches the figures by name (plan library-filter-sort).
      await searchFor(tester, 'tree', settle: h.settle);
      expect(
          [for (final e in cards.evaluate()) (e.widget.key! as ValueKey).value],
          ['makerChooseFigure-${h.figures['Tree']!.id.value}']);
      await searchFor(tester, 'giraffe', settle: h.settle);
      expect(cards, findsNothing);
      await h.tapKey(tester, 'nothingFoundClear');
      expect(cards, findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'one idea, one tap: the playbill while the story is written, with the '
        'family\'s idea when it takes longer ($label)', (tester) async {
      await h.fill(tester);
      await pumpHome(tester, size);
      await h.tapKey(tester, 'openCreate');
      await h.tapKey(tester, 'createFromIdea');
      await tester.enterText(
          find.byKey(const ValueKey('oneTapPrompt')), 'Mia und der Ball');
      await tester.pump();
      // The play is written at once; the stage is held, so the wait stays.
      author.hold();
      final go = find.byKey(const ValueKey('oneTapGo'));
      await tester.scrollUntilVisible(go, 100,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(go);
      await tester.pumpAndSettle();
      await tester.tap(go);
      Finder line(String kind) => find.byKey(ValueKey('playbill-$kind'));
      await pumpUntilRealIo(tester, () => line('title').evaluate().isNotEmpty,
          what: 'the title on the playbill');
      expect(
          tester.widget<PlaybillLine>(line('title')).text, 'Der dunkle Ritter');
      // The library only offers its figures: none is the family's pick, none is named.
      expect(find.byKey(const ValueKey('playbillNames')), findsNothing);
      expect(find.byKey(const ValueKey('playbillCards')), findsNothing);
      expect(line('wish'), findsNothing);
      for (var i = 0; i < 24 && line('wish').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(tester.widget<PlaybillLine>(line('wish')).text,
          'You asked for: Mia und der Ball');
      final stop = find.byKey(const ValueKey('oneTapStop'));
      expect(stop.hitTestable(), findsOneWidget);
      expect(tester.getRect(stop).bottom, lessThanOrEqualTo(size.height));
      author.release();
      await h.settle(tester);
      expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an empty idea takes a story idea from the writer\'s list',
      (tester) async {
    await h.fill(tester);
    await pumpHome(tester, librarySizes.first.$1);
    await h.tapKey(tester, 'openCreate');
    await h.tapKey(tester, 'createFromIdea');
    await h.tapKey(tester, 'oneTapGo');
    await h.settle(tester);
    // The run ends on "Made together"; the review is one tap away.
    await openStoryFromChain(tester, h.settle);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    final brief = author.requests.single.brief;
    expect(brief.prompt, isNull);
    expect(shippedCraftDeck.ideas.map((s) => s.id), contains(brief.seed));
  });

  testWidgets('without the door the maker offers no trip', (tester) async {
    await h.fill(tester);
    await pumpHome(tester, librarySizes.first.$1);
    await h.tapKey(tester, 'openMaker');
    expect(find.byKey(const ValueKey('makerVisitLibrary')), findsNothing);
  });
}
