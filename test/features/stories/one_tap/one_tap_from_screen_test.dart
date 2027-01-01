// SPDX-License-Identifier: AGPL-3.0-or-later

// "Story in one tap" from saved pictures and from a stage set (plan one-tap-from-anywhere,
// T3) at phone and tablet sizes, portrait and landscape, in English and German, at text
// scale 1.0 and 2.0: the tiles of what the run starts from, the figures that would play and
// leaving one out, "Everyone plays" with its note above six, the steps that are there
// already, a row that opens what it made while the run goes on, and the review's note about
// a figure the story misses. A fake chain and a fake writer: nothing leaves the device.
// Synthetic pictures only.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_de.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_en.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/maker/data/create_story_choices.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show PlaywrightAiFailed, PlaywrightAiProblem, playwrightProvider;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show ItemLinks, stageSetFlatsProvider, storiesItemLinksProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/made_together.dart';
import '../../../support/real_io.dart';
import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../playwright/craft_deck_fixture.dart';
import '../playwright/fake_playwright.dart';
import '../writing/fake_find_figures.dart';
import '../writing/fake_script_author.dart';
import '../writing/look_vocabulary_fixture.dart';
import '../../../support/finding.dart';

class _Painter implements FlatPainter {
  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async =>
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
}

/// A stage the tests never play on.
final class _Stage implements StoryStage {
  @override
  Future<void> playStory(BuildContext context, StoryId story) async {}

  @override
  Future<void> playDraft(BuildContext context, Story story) async {}

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
      {required bool Function(FigureRef figure) available,
      List<ShowFigure> extras = const [],
      bool stored = true}) async {}

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) async {}
}

void main() {
  final h = LibraryTabHarness.install();
  late FakeFindFigures chain;
  late FakeScriptAuthor author;
  late FakePlaywright playwright;
  late OneTapStart from;
  final opened = <ResourceRef>[];

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    h.remover.painted = libraryRealJpeg;
    chain = FakeFindFigures(h)..parts = true;
    // The repair of "Everyone plays" brings everyone on stage.
    author = FakeScriptAuthor(title: 'Mimi im Garten')..repairBrings = 99;
    playwright = FakePlaywright(title: 'Mimi im Garten');
    opened.clear();
  });

  /// A page a link opens: the tests see which thing it shows.
  Future<void> open(BuildContext context, ResourceRef item) {
    // A story opens in its review, as the app opens a draft's page.
    if (item.kind == ResourceKind.story) {
      return openStoryReviewOf(context, item);
    }
    opened.add(item);
    return Navigator.of(context).push(MaterialPageRoute<void>(
        settings: ItemLinks.routeOf(item),
        builder: (_) => Scaffold(
            appBar: AppBar(),
            body: Text('page of ${item.id}',
                key: ValueKey('page-${item.kind.name}')))));
  }

  Future<void> pumpHome(WidgetTester tester, Size size,
      {String locale = 'en',
      double textScale = 1,
      List<Override> extra = const []}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openFrom'),
                onPressed: () => openOneTap(context, from),
                child: const Text('open'))),
        locale: locale,
        textScale: textScale,
        extra: [
          findFiguresProvider.overrideWithValue(chain),
          scriptAuthorProvider.overrideWithValue(author),
          playwrightProvider.overrideWithValue(playwright),
          ...lookVocabularyOverrides(shippedVocabulary),
          ...craftDeckOverrides(),
          storyStageProvider.overrideWithValue(_Stage()),
          stageSetFlatsProvider
              .overrideWithValue(StageSetFlats(h.stageSets, _Painter())),
          aiAccountConnectedProvider.overrideWith((ref) async => true),
          storiesItemLinksProvider.overrideWithValue(ItemLinks(
              open: open,
              preview: (item, {double size = 72}) => SizedBox.square(
                  dimension: size, child: const Placeholder()))),
          ...extra,
        ]);
  }

  /// A cut picture: [actors] big enough for parts (with them when [withParts]) and a tree.
  Future<(Drawing, List<Figure>)> cut(WidgetTester tester, List<String> actors,
          {bool withParts = false}) async =>
      (await tester.runAsync(() async {
        final drawing = await h.library.addDrawing(libraryTestJpeg);
        await h.library.applyAnalysis(
            drawing.id,
            DrawingAnalysis(
                formatVersion: 2,
                model: 'test/model',
                language: 'de',
                drawing: DrawingFindings(
                    title: 'Garden',
                    stageSetTitle: 'In the garden',
                    setting: 'a garden'),
                figures: const []));
        final saved = await h.library.saveFigures(drawing.id, [
          for (final (i, name) in actors.indexed)
            FigureDraft(
                spritePng: libraryTestPng,
                maskPng: libraryTestPng,
                box: PixelBox(x: 10, y: 10 + i * 20, width: 220, height: 18),
                defaultRole: DefaultRole.actor,
                name: name),
          h.draft(DefaultRole.fixed, 'Tree', height: 20, x: 250),
        ]);
        if (withParts) {
          for (final figure in saved.take(actors.length)) {
            await h.library.applyParts(
                figure.id,
                FigureParts(
                    formatVersion: 1,
                    model: 'test/model',
                    language: 'de',
                    parts: const []));
          }
        }
        return (drawing, saved);
      }))!;

  /// Every stored story, in full.
  Future<List<Story>> stored(WidgetTester tester) async =>
      (await tester.runAsync(() async => [
            for (final summary in await h.stories.stories())
              (await h.stories.story(summary.id))!
          ]))!;

  Future<void> scrollTo(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 100,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('oneTapChoosing')),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
  }

  Future<void> tapBelow(WidgetTester tester, String key) async {
    await scrollTo(tester, key);
    await h.tapKey(tester, key);
  }

  TextDecoration? decorationOf(WidgetTester tester, FigureId figure) => tester
      .widget<Text>(find.byKey(ValueKey('oneTapPlayerName-${figure.value}')))
      .style
      ?.decoration;

  for (final (i, (size, label)) in librarySizes.indexed) {
    for (final textScale in const [1.0, 2.0]) {
      final locale = (i.isEven) == (textScale == 1.0) ? 'en' : 'de';
      final AppLocalizations l10n =
          locale == 'en' ? AppLocalizationsEn() : AppLocalizationsDe();

      testWidgets(
          'from two saved pictures: the tiles, who plays, one left out, only '
          'what is missing runs ($label, $locale, text scale $textScale)',
          (tester) async {
        final (a, mimi) = await cut(tester, ['Mimi'], withParts: true);
        final (b, fox) = await cut(tester, ['Fox', 'Owl']);
        from = FromPictures([a.id, b.id]);
        await pumpHome(tester, size, locale: locale, textScale: textScale);
        await h.tapKey(tester, 'openFrom');
        await h.settle(tester);
        expect(find.byType(OneTapScreen), findsOneWidget);
        expect(find.byKey(const ValueKey('hint-oneTapFrom')), findsOneWidget);
        // New photos are not asked for: the run starts from these.
        expect(find.byKey(const ValueKey('oneTapTakePhoto')), findsNothing);
        expect(find.byKey(const ValueKey('oneTapPickPhotos')), findsNothing);
        expect(find.byKey(const ValueKey('oneTapStartOver')), findsNothing);
        await scrollTo(tester, 'oneTapPicture-${a.id.value}');
        expect(
            find.byKey(ValueKey('oneTapPicture-${b.id.value}'),
                skipOffstage: false),
            findsOneWidget);

        // Who plays: every actor of the two pictures, the tree is scenery.
        await scrollTo(tester, 'oneTapPlayers');
        for (final figure in [mimi[0], fox[0], fox[1]]) {
          expect(
              find.byKey(ValueKey('oneTapPlayer-${figure.id.value}'),
                  skipOffstage: false),
              findsOneWidget);
        }
        expect(
            find.byKey(ValueKey('oneTapPlayer-${mimi[1].id.value}'),
                skipOffstage: false),
            findsNothing);
        // A tap leaves the owl out, struck through; the screen reader hears it.
        final owl = 'oneTapPlayer-${fox[1].id.value}';
        await tapBelow(tester, owl);
        expect(decorationOf(tester, fox[1].id), TextDecoration.lineThrough);
        expect(find.bySemanticsLabel(l10n.oneTapPlayerLeftOut('Owl')),
            findsOneWidget);
        expect(
            decorationOf(tester, fox[0].id), isNot(TextDecoration.lineThrough));
        expect(tester.getSize(find.byKey(ValueKey(owl))).shortestSide,
            greaterThanOrEqualTo(48));

        // "Everyone plays" is on for a story from pictures.
        await scrollTo(tester, 'oneTapEveryonePlays');
        expect(saying(l10n.everyonePlays), findsOneWidget);
        expect(
            tester
                .widget<SwitchListTile>(
                    find.byKey(const ValueKey('oneTapEveryonePlays')))
                .value,
            isTrue);
        expect(find.byKey(const ValueKey('oneTapAboveLimit')), findsNothing);
        // One picture's figures still need their parts: that picture is sent, not both.
        await scrollTo(tester, 'oneTapNotice');
        expect(
            find.textContaining(l10n.aiSendNoticePictures(1)), findsOneWidget);

        await tapBelow(tester, 'oneTapGo');
        await h.settle(tester);
        // The run ends on "Made together"; the review is one tap away.
        await openStoryFromChain(tester, h.settle);
        expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
        // Nothing was looked at or cut again; the second picture got its parts.
        expect(chain.hints, isEmpty);
        expect(chain.partsOnly, [b.id]);
        final story = (await stored(tester)).single;
        expect(story.brief!.everyonePlays, isTrue);
        expect(story.brief!.leftOut, [FigureRef(fox[1].id.value)]);
        final script = (story.content as ScriptedStory).script;
        expect(script.cast.map((c) => c.figure.id),
            containsAll([mimi[0].id.value, fox[0].id.value]));
        expect(script.cast.map((c) => c.figure.id),
            isNot(contains(fox[1].id.value)));
        // Everyone asked for plays: the review has nothing to say about it.
        expect(
            find.byWidgetPredicate((w) => switch (w.key) {
                  ValueKey<String>(:final value) =>
                    value.startsWith('reviewEveryoneMissing-'),
                  _ => false,
                }),
            findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    final locale = i.isEven ? 'de' : 'en';
    final AppLocalizations l10n =
        locale == 'en' ? AppLocalizationsEn() : AppLocalizationsDe();

    testWidgets(
        'with the app\'s door the run ends through it, from the screen below: '
        'a "Made together" page that is open is not opened twice '
        '($label, $locale)', (tester) async {
      final (a, _) = await cut(tester, ['Mimi', 'Fox'], withParts: true);
      from = FromPictures([a.id]);
      final asked = <(ResourceRef, bool)>[];
      await pumpHome(tester, size, locale: locale, extra: [
        storiesMadeTogetherProvider.overrideWithValue((context, subject) async {
          // Asked with the navigator's context, not the run's screen (which is leaving).
          asked.add((
            subject,
            context.findAncestorWidgetOfExactType<OneTapScreen>() == null
          ));
        }),
      ]);
      await h.tapKey(tester, 'openFrom');
      await h.settle(tester);
      await tapBelow(tester, 'oneTapGo');
      await h.settle(tester);
      expect(asked, [(ResourceRef(ResourceKind.drawing, a.id.value), true)]);
      expect(find.byType(OneTapScreen), findsNothing);
      // The door opens the page (here it opens nothing): the screen itself pushed none.
      expect(find.byType(MadeTogetherScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'from a stage set: its tile, its figures, only the story is written '
        '($label, $locale)', (tester) async {
      // A stage set made by a first run from a picture.
      final (a, mimi) = await cut(tester, ['Mimi', 'Fox'], withParts: true);
      from = FromPictures([a.id]);
      await pumpHome(tester, size, locale: locale);
      await h.tapKey(tester, 'openFrom');
      await h.settle(tester);
      await tapBelow(tester, 'oneTapGo');
      await h.settle(tester);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      // Back from the review to "Made together", and from there to where the run started.
      await tester.tap(backMark());
      await h.settle(tester);
      await tester.tap(backMark());
      await h.settle(tester);
      final set = (await tester.runAsync(h.stageSets.stageSets))!.single;
      author.requests.clear();

      from = FromStageSet(set.id);
      await h.tapKey(tester, 'openFrom');
      await h.settle(tester);
      expect(saying(l10n.oneTapStartsOnStageSet), findsOneWidget);
      expect(find.byKey(const ValueKey('oneTapPictures')), findsNothing);
      // The stage set's tile opens its page; back, the screen is as it was.
      await scrollTo(tester, 'oneTapStageSet');
      expect(find.byKey(const ValueKey('oneTapStageSet')), findsOneWidget);
      await h.tapKey(tester, 'oneTapStageSet');
      expect(opened.single, ResourceRef(ResourceKind.stageSet, set.id.value));
      await tester.tap(backMark());
      await h.settle(tester);
      await scrollTo(tester, 'oneTapPlayers');
      for (final figure in mimi.take(2)) {
        expect(
            find.byKey(ValueKey('oneTapPlayer-${figure.id.value}'),
                skipOffstage: false),
            findsOneWidget);
      }
      // No picture is sent: the text only.
      await scrollTo(tester, 'oneTapNotice');
      expect(find.textContaining(l10n.aiSendNoticeText), findsOneWidget);

      await tapBelow(tester, 'oneTapGo');
      await h.settle(tester);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(chain.hints, isEmpty);
      expect((await tester.runAsync(h.stageSets.stageSets))!, hasLength(1));
      final stories = await stored(tester);
      expect(stories, hasLength(2));
      expect(stories.every((s) => s.brief!.stageSets.single == set.id), isTrue);
      expect(stories.every((s) => s.brief!.everyonePlays), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'more figures than a story can cast: the screen names the six who '
      'play; leaving one out or switching "Everyone plays" off changes it',
      (tester) async {
    final l10n = AppLocalizationsEn();
    final names = ['Ada', 'Ben', 'Cleo', 'Dan', 'Eve', 'Finn', 'Gus', 'Hal'];
    final (a, figures) = await cut(tester, names, withParts: true);
    from = FromPictures([a.id]);
    await pumpHome(tester, librarySizes.first.$1);
    await h.tapKey(tester, 'openFrom');
    await h.settle(tester);
    await scrollTo(tester, 'oneTapAboveLimit');
    expect(
        saying(l10n.oneTapAboveLimit(
            ScriptLimits.maxCharacters, names.take(6).join(', '))),
        findsOneWidget);
    // Ben stays out: Gus moves up.
    await tapBelow(tester, 'oneTapPlayer-${figures[1].id.value}');
    await scrollTo(tester, 'oneTapAboveLimit');
    expect(
        saying(l10n.oneTapAboveLimit(ScriptLimits.maxCharacters,
            ['Ada', 'Cleo', 'Dan', 'Eve', 'Finn', 'Gus'].join(', '))),
        findsOneWidget);
    // Without "Everyone plays" the writer chooses: nothing to announce. Remembered.
    await tapBelow(tester, 'oneTapEveryonePlays');
    expect(find.byKey(const ValueKey('oneTapAboveLimit')), findsNothing);
    expect(
        await tester.runAsync(
            () => CreateStoryChoices().everyonePlays(StoryMaking.picture)),
        isFalse);
    await tapBelow(tester, 'oneTapGo');
    await h.settle(tester);
    // The run ends on "Made together"; the review is one tap away.
    await openStoryFromChain(tester, h.settle);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    expect(author.changes, isEmpty, reason: 'no repair without the switch');
    final story = (await stored(tester)).single;
    expect(story.brief!.everyonePlays, isFalse);
    expect(story.brief!.leftOut, [FigureRef(figures[1].id.value)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a row that is there already opens its picture through the links, and '
      'the run goes on below: back, the rows are still there with the story',
      (tester) async {
    final l10n = AppLocalizationsEn();
    final (a, _) = await cut(tester, ['Mimi'], withParts: true);
    final b =
        (await tester.runAsync(() => h.library.addDrawing(libraryTestJpeg)))!;
    from = FromPictures([a.id, b.id]);
    await pumpHome(tester, librarySizes[2].$1);
    await h.tapKey(tester, 'openFrom');
    await h.settle(tester);
    // The second picture's cut waits: the run stays in its steps.
    final hold = chain.hold = Completer<void>();
    await scrollTo(tester, 'oneTapGo');
    await tester.tap(find.byKey(const ValueKey('oneTapGo')));
    await pumpUntilRealIo(tester, () => chain.hints.isNotEmpty,
        what: 'the second picture\'s scan', frame: Duration.zero);
    await tester.pump();
    expect(find.byKey(const ValueKey('oneTapProgress')), findsOneWidget);
    // The first picture's steps are ticked "already there".
    for (final step in ['looking', 'cutting', 'parts']) {
      expect(
          find.descendant(
              of: find.byKey(ValueKey('oneTapRow-$step-0')),
              matching: find.textContaining(l10n.lookStepAlreadyThere)),
          findsOneWidget,
          reason: step);
    }
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('oneTapRow-cutting-0')),
        matching: find.byKey(const ValueKey('stepRowOpen'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(opened.single, ResourceRef(ResourceKind.drawing, a.id.value));
    expect(find.byKey(const ValueKey('page-drawing')), findsOneWidget);
    // Meanwhile the app knows which pictures are worked on, for their pages.
    final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('page-drawing'))),
        listen: false);
    expect(container.read(oneTapPicturesProvider), {a.id, b.id});

    // The run goes on while the family looks at the picture.
    hold.complete();
    chain.hold = null;
    await pumpUntilRealIo(tester, () => author.changes.isNotEmpty,
        what: 'the writer\'s last round', frame: Duration.zero);
    await h.settle(tester);
    expect((await tester.runAsync(h.stories.stories))!, hasLength(1));
    expect(container.read(oneTapPicturesProvider), isEmpty,
        reason: 'the run is over');
    expect(find.byKey(const ValueKey('page-drawing')), findsOneWidget,
        reason: 'nothing moves under the page');
    expect(find.byKey(const ValueKey('storyReview')), findsNothing);

    await tester.tap(backMark());
    await h.settle(tester);
    expect(find.byKey(const ValueKey('oneTapProgress')), findsOneWidget);
    expect(saying(l10n.oneTapDoneNote), findsOneWidget);
    for (final key in [
      'oneTapRow-looking-0',
      'oneTapRow-cutting-1',
      'oneTapRow-stageSet-all',
      'oneTapRow-writing-all',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    // The stage set's row opens the stage set it made.
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('oneTapRow-stageSet-all')),
        matching: find.byKey(const ValueKey('stepRowOpen'))));
    await h.settle(tester);
    final set = (await tester.runAsync(h.stageSets.stageSets))!.single;
    expect(opened.last, ResourceRef(ResourceKind.stageSet, set.id.value));
    await tester.tap(backMark());
    await h.settle(tester);
    await h.tapKey(tester, 'oneTapOpenStory');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    expect(find.byType(OneTapScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the review names a figure the story misses, with "Write again"',
      (tester) async {
    final l10n = AppLocalizationsEn();
    // The repair brings nobody on: the first answer stays, the review says who is missing.
    author.repairBrings = null;
    final (a, figures) = await cut(tester, ['Mimi', 'Fox'], withParts: true);
    from = FromPictures([a.id]);
    await pumpHome(tester, librarySizes[1].$1);
    await h.tapKey(tester, 'openFrom');
    await h.settle(tester);
    await tapBelow(tester, 'oneTapGo');
    await h.settle(tester);
    // The run ends on "Made together"; the review is one tap away.
    await openStoryFromChain(tester, h.settle);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    final missing = 'reviewEveryoneMissing-${figures[1].id.value}';
    await tester.scrollUntilVisible(find.byKey(ValueKey(missing)), 100,
        scrollable: find.byType(Scrollable).first);
    expect(saying(l10n.reviewEveryoneMissing('Fox')), findsOneWidget);
    expect(find.byKey(ValueKey('reviewEveryoneMissing-${figures[0].id.value}')),
        findsNothing);
    // "Write again" opens the story maker with what was asked for, the switch still on.
    await h.tapKey(tester, 'reviewEveryoneWriteAgain-${figures[1].id.value}');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('makerEveryonePlays')), 100,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('storyMaker')),
                matching: find.byType(Scrollable))
            .first);
    expect(
        tester
            .widget<SwitchListTile>(
                find.byKey(const ValueKey('makerEveryonePlays')))
            .value,
        isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the picture is deleted on its page: back, nothing can be started '
      '(code review)', (tester) async {
    final (a, _) = await cut(tester, ['Mimi'], withParts: true);
    from = FromPictures([a.id]);
    await pumpHome(tester, librarySizes.first.$1);
    await h.tapKey(tester, 'openFrom');
    await h.settle(tester);
    await h.tapKey(tester, 'oneTapPicture-${a.id.value}');
    expect(find.byKey(const ValueKey('page-drawing')), findsOneWidget);
    await tester.runAsync(() => h.library.deleteDrawing(a.id));
    await tester.tap(backMark());
    await h.settle(tester);
    expect(saying(AppLocalizationsEn().oneTapNothingToStart), findsOneWidget);
    expect(find.byKey(const ValueKey('oneTapGo')), findsNothing);
  });

  for (final stops in [true, false]) {
    testWidgets(
        'a run that ${stops ? 'is stopped' : 'fails at the writing'} lets go of '
        'its pictures', (tester) async {
      final (a, _) = await cut(tester, ['Mimi'], withParts: true);
      from = FromPictures([a.id]);
      playwright.hold();
      if (!stops) {
        playwright.failNext =
            const PlaywrightAiFailed(PlaywrightAiProblem.offline);
      }
      await pumpHome(tester, librarySizes.first.$1);
      await h.tapKey(tester, 'openFrom');
      await h.settle(tester);
      final container = ProviderScope.containerOf(
          tester.element(find.byType(OneTapScreen)),
          listen: false);
      expect(container.read(oneTapPicturesProvider), isEmpty,
          reason: 'not started yet');
      await scrollTo(tester, 'oneTapGo');
      await tester.tap(find.byKey(const ValueKey('oneTapGo')));
      await pumpUntilRealIo(tester,
          () => find.byKey(const ValueKey('oneTapStop')).evaluate().isNotEmpty,
          what: 'the run', frame: Duration.zero);
      expect(container.read(oneTapPicturesProvider), {a.id});
      if (stops) {
        await pumpUntilRealIo(tester, () => playwright.calls.isNotEmpty,
            what: 'the writing', frame: Duration.zero);
        await tester.tap(find.byKey(const ValueKey('oneTapStop')));
      }
      playwright.release();
      await h.settle(tester);
      expect(container.read(oneTapPicturesProvider), isEmpty);
    });
  }

  testWidgets('what the run should start from is gone: the screen says so',
      (tester) async {
    from = FromPictures(const [DrawingId('gone')]);
    await pumpHome(tester, librarySizes.first.$1);
    await h.tapKey(tester, 'openFrom');
    await h.settle(tester);
    expect(saying(AppLocalizationsEn().oneTapNothingToStart), findsOneWidget);
    await h.tapKey(tester, 'oneTapClose');
    expect(find.byType(OneTapScreen), findsNothing);
  });
}
