// SPDX-License-Identifier: AGPL-3.0-or-later

// "Create a story" and "One picture, one tap" (plan one-tap-story, T3) at phone and tablet
// sizes, in English and German: the chooser with the way used last time, the one-tap screen
// without an AI account, a run from picked photos to the review, the crop step for a photo
// whose paper isn't found, "Stop" and the writer failing. A fake chain, a fake writer and fake
// photos: nothing leaves the device. Synthetic pictures only.

import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_de.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_en.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show stageSetFlatsProvider;
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_text.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/maker/data/create_story_choices.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnTile, WaitingMark;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/made_together.dart';
import '../../../support/real_io.dart';
import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../writing/fake_find_figures.dart';
import '../writing/fake_script_author.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import '../playwright/fake_playwright.dart';
import '../writing/look_vocabulary_fixture.dart';
import '../playwright/craft_deck_fixture.dart';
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

class _Photo implements PickedPhoto {
  _Photo(this.bytes);

  final Uint8List bytes;
  var discarded = false;

  @override
  Future<Uint8List> readBytes() async => bytes;

  @override
  Future<void> discard() async => discarded = true;
}

class _Source implements PhotoSource {
  List<_Photo> next = [];
  int? limit;

  @override
  Future<PickedPhoto?> takePhoto() async =>
      next.isEmpty ? null : next.removeAt(0);

  @override
  Future<List<PickedPhoto>> pickPhotos(
      {int limit = maxPhotosPerSession}) async {
    this.limit = limit;
    final picked = next;
    next = [];
    return picked;
  }
}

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

void main() {
  final h = LibraryTabHarness.install();
  late FakeFindFigures chain;
  late FakeScriptAuthor author;
  late FakePlaywright playwright;
  late _Source source;
  late _Stage stage;

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    h.remover.painted = libraryRealJpeg;
    chain = FakeFindFigures(h);
    author = FakeScriptAuthor(title: 'Mimi im Garten');
    playwright = FakePlaywright(title: 'Mimi im Garten');
    source = _Source();
    stage = _Stage();
  });

  Future<void> pumpHome(WidgetTester tester, Size size,
      {String locale = 'en',
      bool connected = true,
      List<Override> extra = const []}) async {
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openCreate'),
                onPressed: () => openCreateStory(context),
                child: const Text('open'))),
        locale: locale,
        extra: [
          findFiguresProvider.overrideWithValue(chain),
          scriptAuthorProvider.overrideWithValue(author),
          playwrightProvider.overrideWithValue(playwright),
          ...lookVocabularyOverrides(shippedVocabulary),
          ...craftDeckOverrides(),
          photoSourceProvider.overrideWithValue(source),
          storyStageProvider.overrideWithValue(stage),
          stageSetFlatsProvider
              .overrideWithValue(StageSetFlats(h.stageSets, _Painter())),
          aiAccountConnectedProvider.overrideWith((ref) async => connected),
          ...storyOpensInReview(),
          ...extra,
        ]);
  }

  /// Scrolls the screen's list until [key] is built: on a phone in landscape the photo buttons
  /// sit below the prompt, the language and the library switch.
  Future<void> scrollTo(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 100,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  Future<void> tapBelow(WidgetTester tester, String key) async {
    await scrollTo(tester, key);
    await h.tapKey(tester, key);
  }

  Future<void> openOneTap(WidgetTester tester) async {
    await h.tapKey(tester, 'openCreate');
    await h.tapKey(tester, 'createFromPicture');
    expect(find.byType(OneTapScreen), findsOneWidget);
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    final l10n = locale == 'en' ? AppLocalizationsEn() : AppLocalizationsDe();

    testWidgets(
        'the chooser: two ways in order, the last one marked ($label, '
        '$locale)', (tester) async {
      await pumpHome(tester, size, locale: locale);
      await h.tapKey(tester, 'openCreate');
      expect(saying(l10n.createStory), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-createStory')), findsOneWidget);
      expect(find.byTooltip(l10n.hintAgain), findsOneWidget);
      final picture =
          tester.getTopLeft(find.byKey(const ValueKey('createFromPicture')));
      final library =
          tester.getTopLeft(find.byKey(const ValueKey('createFromLibrary')));
      // In reading order: above it, or before it in the same row (held sideways).
      expect(
          picture.dy < library.dy ||
              (picture.dy == library.dy && picture.dx < library.dx),
          isTrue);
      expect(saying(l10n.createFromPicture), findsOneWidget);
      expect(saying(l10n.createFromLibraryLine), findsOneWidget);
      expect(saying(l10n.createStoryLastTime), findsNothing);
      expect(
          tester
              .getSize(find.byKey(const ValueKey('createFromLibrary')))
              .height,
          greaterThanOrEqualTo(96));

      // "Build from your library" opens the maker and is remembered.
      await h.tapKey(tester, 'createFromLibrary');
      expect(find.byType(StoryMakerScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-maker')), findsOneWidget);
      expect(
          await tester.runAsync(CreateStoryChoices().last), StoryMaking.picks);
      await tester.tap(backMark());
      await h.settle(tester);
      await h.tapKey(tester, 'openCreate');
      expect(
          find.byKey(const ValueKey('createFromLibrary-last')), findsOneWidget);
      expect(
          find.byKey(const ValueKey('createFromPicture-last')), findsNothing);
      // The way used last has the keyboard's focus.
      expect(
          tester
              .widget<DrawnTile>(
                  find.byKey(const ValueKey('createFromLibrary')))
              .autofocus,
          isTrue);
      expect(
          tester
              .widget<DrawnTile>(
                  find.byKey(const ValueKey('createFromPicture')))
              .autofocus,
          isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without an AI account it says so ($label, $locale)',
        (tester) async {
      await pumpHome(tester, size, locale: locale, connected: false);
      await openOneTap(tester);
      expect(saying(l10n.oneTapNoAccount), findsOneWidget);
      expect(find.byKey(const ValueKey('oneTapSettings')), findsOneWidget);
      expect(find.byKey(const ValueKey('oneTapPickPhotos')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'two picked photos: one tap makes the story and opens its review '
        '($label, $locale)', (tester) async {
      await pumpHome(tester, size, locale: locale);
      await openOneTap(tester);
      expect(saying(l10n.createFromPicture), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-oneTap')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('oneTapPrompt')), 'Die Katze heißt Mimi');
      await h.tapKey(tester, 'oneTapLanguage-de');
      source.next = [
        _Photo(Uint8List.fromList([1, 2, 3])),
        _Photo(Uint8List.fromList([4, 5, 6])),
      ];
      await tapBelow(tester, 'oneTapPickPhotos');
      await h.settle(tester);
      expect(source.limit, StageSetLimits.maxScreens);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-storyReview')), findsOneWidget);
      expect(chain.hints, ['Die Katze heißt Mimi', 'Die Katze heißt Mimi']);
      // "Everyone plays" is on for a story from pictures: the fake writer casts only the
      // first figure, so it is asked once to bring the other on (plan one-tap-from-anywhere).
      expect(author.requests.first.language, 'de');
      expect(author.changes.single.single.text, startsWith('Everyone plays:'));
      final stored = (await tester.runAsync(h.stories.stories))!.single;
      expect(stored.title, 'Mimi im Garten');
      expect(stored.marks, contains(StoryMarks.madeFromPicture));
      expect((await tester.runAsync(h.stageSets.stageSets))!, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a photo without found paper opens the crop step ($label, $locale)',
        (tester) async {
      await pumpHome(tester, size, locale: locale);
      await openOneTap(tester);
      chain.paperNotFound = 1;
      source.next = [
        _Photo(Uint8List.fromList([1, 2, 3]))
      ];
      await tapBelow(tester, 'oneTapTakePhoto');
      expect(find.byKey(const ValueKey('cropCornerEditor')), findsOneWidget);
      expect(saying(l10n.scanAdjustHint), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-scan.adjust')), findsOneWidget);
      await h.tapKey(tester, 'scanSave');
      await h.settle(tester);
      expect(chain.corners, hasLength(2));
      expect(chain.corners.last, isNotNull);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'de' : 'en';
    final l10n = locale == 'en' ? AppLocalizationsEn() : AppLocalizationsDe();

    testWidgets(
        '"From a stage set": the fourth way picks one in the library and '
        'starts on it; "From my pictures" picks saved pictures ($label, '
        '$locale)', (tester) async {
      // A stage set and a cut picture, made by a first run.
      await pumpHome(tester, size, locale: locale, extra: [
        ...pickForOneTapOverrides(PickForOneTap(
            pictures: (context) async =>
                [(await h.library.drawings()).single.id],
            stageSet: (context) async =>
                (await h.stageSets.stageSets()).firstOrNull?.id)),
      ]);
      await h.tapKey(tester, 'openCreate');
      // No stage set yet: the way says what it needs.
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('createFromStageSet')), 100,
          scrollable: find
              .descendant(
                  of: find.byKey(const ValueKey('createStoryWays')),
                  matching: find.byType(Scrollable))
              .first);
      expect(find.byKey(const ValueKey('createFromStageSet-disabled')),
          findsOneWidget);
      expect(saying(l10n.createFromStageSetNeedsOne), findsOneWidget);
      await tester.tap(backMark());
      await h.settle(tester);
      await openOneTap(tester);
      await scrollTo(tester, 'oneTapFromMyPictures');
      expect(saying(l10n.oneTapFromMyPictures), findsOneWidget);
      source.next = [
        _Photo(Uint8List.fromList([1, 2, 3]))
      ];
      await tapBelow(tester, 'oneTapPickPhotos');
      await h.settle(tester);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      // Back from the review to "Made together", and from there to where the run started.
      await tester.tap(backMark());
      await h.settle(tester);
      await tester.tap(backMark());
      await h.settle(tester);

      // The fourth way, last in the list, now open.
      await h.tapKey(tester, 'openCreate');
      await h.settle(tester);
      final ways = find.descendant(
          of: find.byKey(const ValueKey('createStoryWays')),
          matching: find.byType(Scrollable));
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('createFromStageSet')), 100,
          scrollable: ways.first);
      final third = tester.getTopLeft(
          find.byKey(const ValueKey('createFromLibrary'), skipOffstage: false));
      final fourth =
          tester.getTopLeft(find.byKey(const ValueKey('createFromStageSet')));
      expect(
          third.dy < fourth.dy ||
              (third.dy == fourth.dy && third.dx < fourth.dx),
          isTrue);
      expect(saying(l10n.createFromStageSet), findsOneWidget);
      expect(
          tester
              .getSize(find.byKey(const ValueKey('createFromStageSet')))
              .height,
          greaterThanOrEqualTo(96));
      await h.tapKey(tester, 'createFromStageSet');
      await h.settle(tester);
      expect(find.byType(OneTapScreen), findsOneWidget);
      await scrollTo(tester, 'oneTapStageSet');
      expect(find.byKey(const ValueKey('oneTapStageSet')), findsOneWidget);
      expect(find.byKey(const ValueKey('oneTapPickPhotos')), findsNothing);
      await tester.tap(backMark());
      await h.settle(tester);
      // "Last time" marks the card that was used, not the picture way beside it.
      await h.tapKey(tester, 'openCreate');
      await h.settle(tester);
      expect(
          find.byKey(const ValueKey('createFromPicture-last')), findsNothing);
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('createFromStageSet')), 100,
          scrollable: ways.first);
      expect(find.byKey(const ValueKey('createFromStageSet-last')),
          findsOneWidget);

      // "From my pictures" on the picture way: the saved picture, nothing scanned again.
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('createFromPicture')), -100,
          scrollable: ways.first);
      await h.tapKey(tester, 'createFromPicture');
      await tapBelow(tester, 'oneTapFromMyPictures');
      await h.settle(tester);
      final picture = (await tester.runAsync(h.library.drawings))!.single;
      expect(
          find.byKey(ValueKey('oneTapPicture-${picture.id.value}'),
              skipOffstage: false),
          findsOneWidget);
      expect(find.byKey(const ValueKey('oneTapPickPhotos')), findsNothing);
      // "Other pictures" leads back to the photos.
      await tapBelow(tester, 'oneTapStartOver');
      await h.settle(tester);
      await scrollTo(tester, 'oneTapPickPhotos');
      expect(find.byKey(const ValueKey('oneTapPickPhotos')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without the app\'s pick door neither way is offered',
      (tester) async {
    await pumpHome(tester, librarySizes.first.$1);
    await h.tapKey(tester, 'openCreate');
    expect(
        find.byKey(const ValueKey('createFromStageSet'), skipOffstage: false),
        findsNothing);
    await h.tapKey(tester, 'createFromPicture');
    expect(
        find.byKey(const ValueKey('oneTapFromMyPictures'), skipOffstage: false),
        findsNothing);
  });

  testWidgets('skipping the crop step makes nothing', (tester) async {
    await pumpHome(tester, librarySizes.first.$1);
    await openOneTap(tester);
    chain.paperNotFound = 1;
    source.next = [
      _Photo(Uint8List.fromList([1, 2, 3]))
    ];
    await tapBelow(tester, 'oneTapTakePhoto');
    await h.tapKey(tester, 'scanSkip');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('oneTapChoosing')), findsOneWidget);
    expect(chain.hints, isEmpty);
    expect(author.requests, isEmpty);
  });

  testWidgets(
      'the writer fails: try again writes on the same stage set; the '
      'progress shows every step', (tester) async {
    await pumpHome(tester, librarySizes[2].$1);
    await openOneTap(tester);
    author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
    // Plan mouths: the parts row, one actor left without its mouth.
    chain
      ..parts = true
      ..partsFor[0] = const PartsFound(found: 0, failed: 1);
    source.next = [
      _Photo(Uint8List.fromList([1, 2, 3]))
    ];
    await tapBelow(tester, 'oneTapPickPhotos');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('writingProblem')), findsOneWidget);
    expect(saying(AppLocalizationsEn().oneTapRowParts(1)), findsOneWidget);
    expect(find.textContaining(AppLocalizationsEn().oneTapRowPartsPartly),
        findsOneWidget);
    for (final key in [
      'oneTapRow-looking-0',
      'oneTapRow-cutting-0',
      'oneTapRow-parts-0',
      'oneTapRow-stageSet-all',
      'oneTapRow-writing-all',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    expect(find.byKey(const ValueKey('oneTapToMaker')), findsOneWidget);
    await h.tapKey(tester, 'writingRetry');
    await h.settle(tester);
    // The run ends on "Made together"; the review is one tap away.
    await openStoryFromChain(tester, h.settle);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    expect(author.requests, hasLength(2));
    expect((await tester.runAsync(h.stageSets.stageSets))!, hasLength(1));
  });

  testWidgets(
      'the writer fails: the screen stays with its ways out; "Made together" '
      'shows what the run kept, without a note', (tester) async {
    await pumpHome(tester, librarySizes[0].$1);
    await openOneTap(tester);
    author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
    source.next = [
      _Photo(Uint8List.fromList([1, 2, 3]))
    ];
    await tapBelow(tester, 'oneTapPickPhotos');
    await h.settle(tester);
    // Not replaced: only this screen offers "try again" on the same stage set.
    expect(find.byType(OneTapScreen), findsOneWidget);
    expect(find.byType(MadeTogetherScreen), findsNothing);
    expect(find.byKey(const ValueKey('writingProblem')), findsOneWidget);
    final toChain = find.byKey(const ValueKey('oneTapToChain'));
    await tester.ensureVisible(toChain);
    await h.settle(tester);
    expect(tester.getSize(toChain).height, greaterThanOrEqualTo(48));
    await tester.tap(toChain);
    await h.settle(tester);
    expect(find.byType(OneTapScreen), findsNothing);
    final page =
        tester.widget<MadeTogetherScreen>(find.byType(MadeTogetherScreen));
    expect(page.subject.kind, ResourceKind.drawing);
    // The screen said what happened: no note on the way.
    expect(find.byKey(const ValueKey('oneTapEndNote')), findsNothing);
    // The stage set is made, the story still open.
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('chainRow-stageSet')),
            matching: find.byKey(const ValueKey('stepRowOpen'))),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('chainRow-story')),
            matching: find.byKey(const ValueKey('stepRowOpen'))),
        findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'declining the gate keeps the pictures; the notice names them; "Make '
      'the story" takes one tap while the gate is asked', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final l10n = AppLocalizationsEn();
    await pumpHome(tester, librarySizes.first.$1);
    await openOneTap(tester);
    source.next = [
      _Photo(Uint8List.fromList([1, 2, 3]))
    ];
    await tapBelow(tester, 'oneTapPickPhotos');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    await h.tapKey(tester, 'parentGateCancel');
    expect(find.byKey(const ValueKey('oneTapPictures')), findsOneWidget);
    // The picture goes to the AI scan: the notice says so, not "text only".
    await scrollTo(tester, 'oneTapNotice');
    expect(find.textContaining(l10n.aiSendNoticePictures(1)), findsOneWidget);
    expect(find.textContaining(l10n.aiSendNoticeText), findsNothing);
    expect(chain.hints, isEmpty);

    await scrollTo(tester, 'oneTapGo');
    await tester.tap(find.byKey(const ValueKey('oneTapGo')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    expect(actionEnabled(tester, 'oneTapGo'), isFalse);
    await h.tapKey(tester, 'parentGateCancel');
    expect(actionEnabled(tester, 'oneTapGo'), isTrue);
    expect(author.requests, isEmpty);
  });

  testWidgets(
      'while "try again" writes, the failure and its buttons are gone and the '
      'writing row runs', (tester) async {
    await pumpHome(tester, librarySizes[1].$1);
    await openOneTap(tester);
    author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
    source.next = [
      _Photo(Uint8List.fromList([1, 2, 3]))
    ];
    await tapBelow(tester, 'oneTapPickPhotos');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('writingProblem')), findsOneWidget);
    author.hold();
    await tester.ensureVisible(find.byKey(const ValueKey('writingRetry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('writingRetry')));
    await pumpUntilRealIo(tester, () => author.requests.length >= 2,
        what: 'the second request to the writer', frame: Duration.zero);
    expect(author.requests, hasLength(2));
    expect(find.byKey(const ValueKey('writingProblem')), findsNothing);
    expect(find.byKey(const ValueKey('oneTapToMaker')), findsNothing);
    expect(find.byKey(const ValueKey('oneTapStop')), findsNothing);
    // The playbill covers the steps while it writes again; that wait has no "Stop".
    expect(find.byKey(const ValueKey('writingBusy')), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('oneTapRow-writing-all')),
            matching: find.byType(WaitingMark)),
        findsOneWidget);
    author.release();
    await h.settle(tester);
    // The run ends on "Made together"; the review is one tap away.
    await openStoryFromChain(tester, h.settle);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
  });

  testWidgets(
      'stop while writing keeps the stage set; the late story is a draft',
      (tester) async {
    await pumpHome(tester, librarySizes[3].$1);
    await openOneTap(tester);
    author.hold();
    source.next = [
      _Photo(Uint8List.fromList([1, 2, 3]))
    ];
    // Not settled: the writing row's spinner runs until the writer answers.
    await scrollTo(tester, 'oneTapPickPhotos');
    await tester.tap(find.byKey(const ValueKey('oneTapPickPhotos')));
    await pumpUntilRealIo(tester, () => author.requests.isNotEmpty,
        what: 'the request to the writer', frame: Duration.zero);
    expect(author.requests, hasLength(1));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('oneTapStop')));
    await tester.pump();
    expect(find.byKey(const ValueKey('oneTapStopped')), findsOneWidget);
    // A stopped run leaves for "Made together" of its picture and says so on the way.
    expect(find.byKey(const ValueKey('oneTapEndNote')), findsOneWidget);
    expect((await tester.runAsync(h.stageSets.stageSets))!, hasLength(1));
    author.release();
    await h.settle(tester);
    final stored = (await tester.runAsync(h.stories.stories))!;
    expect(stored.single.isDraft, isTrue);
    expect(find.byType(OneTapScreen), findsNothing);
    // The page shows what was kept: the stage set, and the late story once it is there.
    final page =
        tester.widget<MadeTogetherScreen>(find.byType(MadeTogetherScreen));
    expect(page.subject.kind, ResourceKind.drawing);
    for (final step in const ['stageSet', 'story']) {
      expect(
          find.descendant(
              of: find.byKey(ValueKey('chainRow-$step')),
              matching: find.byKey(const ValueKey('stepRowOpen'))),
          findsOneWidget,
          reason: step);
    }
    await tester.tap(backMark());
    await h.settle(tester);
    expect(find.byKey(const ValueKey('openCreate')), findsOneWidget);
  });

  for (final (size, label) in librarySizes) {
    testWidgets(
        'while the story is written the playbill lies over the steps; its '
        '"Stop waiting" is the run\'s "Stop" ($label)', (tester) async {
      await pumpHome(tester, size);
      await openOneTap(tester);
      // The play is written at once; the stage is held, so the wait stays.
      author.hold();
      source.next = [
        _Photo(Uint8List.fromList([1, 2, 3]))
      ];
      await scrollTo(tester, 'oneTapPickPhotos');
      await tester.tap(find.byKey(const ValueKey('oneTapPickPhotos')));
      Finder line(String kind) => find.byKey(ValueKey('playbill-$kind'));
      await pumpUntilRealIo(tester, () => line('title').evaluate().isNotEmpty,
          what: 'the title on the playbill', frame: Duration.zero);
      expect(find.byKey(const ValueKey('writingBusy')), findsOneWidget);
      expect(saying('Writing your story…'), findsOneWidget);
      expect(tester.widget<PlaybillLine>(line('title')).text, 'Mimi im Garten');
      // The figures cut out of the picture, by the names they were given.
      expect(
          tester
              .widget<PlaybillLine>(find.byKey(const ValueKey('playbillNames')))
              .text,
          startsWith('With '));
      await pumpUntilRealIo(
          tester, () => line('firstLine').evaluate().isNotEmpty,
          what: 'the first line on the playbill',
          frame: const Duration(milliseconds: 100));
      // One "Stop", on the playbill, in view and free; the steps stay below it.
      final stop = find.byKey(const ValueKey('oneTapStop'));
      expect(stop, findsOneWidget);
      expect(stop.hitTestable(), findsOneWidget);
      expect(tester.getRect(stop).bottom, lessThanOrEqualTo(size.height));
      expect(tester.getRect(stop).height, greaterThanOrEqualTo(48));
      expect(
          find.byKey(const ValueKey('oneTapRow-writing-all')), findsOneWidget);
      // The story is there: the playbill ends at once and the review opens.
      author.release();
      await h.settle(tester);
      expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
      // The run ends on "Made together"; the review is one tap away.
      await openStoryFromChain(tester, h.settle);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'steps of a writer the family stopped waiting for reach no playbill',
      (tester) async {
    final size = librarySizes.first.$1;
    await pumpHome(tester, size);
    await openOneTap(tester);
    author.hold();
    source.next = [
      _Photo(Uint8List.fromList([1, 2, 3]))
    ];
    await scrollTo(tester, 'oneTapPickPhotos');
    await tester.tap(find.byKey(const ValueKey('oneTapPickPhotos')));
    Finder line(String kind) => find.byKey(ValueKey('playbill-$kind'));
    await pumpUntilRealIo(tester, () => line('title').evaluate().isNotEmpty,
        what: 'the title on the playbill', frame: Duration.zero);
    await tester.tap(find.byKey(const ValueKey('oneTapStop')));
    await tester.pump();
    expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
    // The writer goes on and stages the story: nothing of it shows any more.
    author.release();
    await h.settle(tester);
    expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
    expect(find.byKey(const ValueKey('playbill')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
