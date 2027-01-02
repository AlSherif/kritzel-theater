// SPDX-License-Identifier: AGPL-3.0-or-later

// The language check on "Make a story" and the review (plan language-check, T3 and T4) at phone
// and tablet sizes: a blocked request shows "Show where" with its places and fixes (the idea is
// focused with the word selected, an own line removed), a word marked fine sends again; a
// flagged answer is kept behind "Show anyway" and the parent gate; "Report this" on the review.
// A fake writer: nothing leaves the device. Synthetic figures only.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show SentTextKind;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/parent_gate.dart';
import '../../audio/dictation/dictation_fakes.dart';
import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../writing/fake_script_author.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import '../playwright/fake_playwright.dart';
import '../writing/look_vocabulary_fixture.dart';
import '../writing/writing_fixtures.dart';
import '../playwright/craft_deck_fixture.dart';
import '../../../support/finding.dart';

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

final class _Editing implements StoryEditing {
  final at = <LinePath?>[];

  @override
  Future<void> edit(BuildContext context, StoryId story,
          {LinePath? at}) async =>
      this.at.add(at);
}

void main() {
  final h = LibraryTabHarness.install();
  late FakeScriptAuthor author;
  late FakePlaywright playwright;
  late _Editing editing;

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    author = FakeScriptAuthor();
    playwright = FakePlaywright();
    editing = _Editing();
  });

  Future<void> pumpMaker(WidgetTester tester, Size size,
      {String locale = 'en', String prompt = '', String lines = ''}) async {
    await h.fill(tester);
    final maker = StoryMakerScreen(
        inputs: MakerInputs(
            figures: [
          for (final name in const ['Ball', 'Mia'])
            FigureRef(h.figures[name]!.id.value),
        ],
            prompt: prompt,
            ownLines: parseOwnLines(lines),
            ownLinesMode: lines.isNotEmpty,
            language: locale));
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
        extra: [
          scriptAuthorProvider.overrideWithValue(author),
          playwrightProvider.overrideWithValue(playwright),
          ...lookVocabularyOverrides(shippedVocabulary),
          ...craftDeckOverrides(),
          dictationProvider
              .overrideWithValue(FakeDictation(DictationAvailability.onDevice)),
          storyStageProvider.overrideWithValue(_Stage()),
          ...storyEditingOverrides(editing),
        ].cast());
    await h.tapKey(tester, 'openMaker');
  }

  for (final (size, label) in librarySizes) {
    for (final locale in const ['en', 'de']) {
      testWidgets('a blocked idea: show where, change it ($label, $locale)',
          (tester) async {
        await pumpMaker(tester, size,
            locale: locale, prompt: 'Mia finds a zonk.');
        author.failNext = AuthorUnsuitableRequest(const [
          (kind: SentTextKind.prompt, ref: null, words: ['zonk']),
        ], audience: 'child');
        await h.tapKey(tester, 'makerWrite');
        await h.settle(tester);
        final l10n = lookupAppLocalizations(Locale(locale));
        // Nothing was written; the card says why and offers "Show where", no "Try again".
        expect(find.byKey(const ValueKey('storyReview')), findsNothing);
        expect(
            saying(l10n.unsuitableInputSummary(l10n.unsuitableAudienceChild)),
            findsOneWidget);
        expect(find.byKey(const ValueKey('writingRetry')), findsNothing);
        final where = find.byKey(const ValueKey('writingShowWhere'));
        expect(tester.getSize(where).height, greaterThanOrEqualTo(48));
        await h.tapKey(tester, 'writingShowWhere');
        expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('unsuitablePlace-0')))
                .data,
            l10n.unsuitablePlacePrompt);
        await h.tapKey(tester, 'unsuitableFix-0-0');
        await tester.pumpAndSettle();
        final field =
            tester.widget<TextField>(find.byKey(const ValueKey('makerPrompt')));
        expect(field.focusNode!.hasFocus, isTrue);
        final selection = field.controller!.selection;
        expect(field.controller!.text.substring(selection.start, selection.end),
            'zonk');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('an own line removed from the dialog', (tester) async {
    await pumpMaker(tester, librarySizes.first.$1,
        lines: 'Mia: Hallo\nBall: zonk zonk\nMia: Tschüss');
    author.failNext = AuthorUnsuitableRequest(const [
      (kind: SentTextKind.ownLine, ref: '1', words: ['zonk']),
    ], audience: 'child');
    await h.tapKey(tester, 'makerWrite');
    await h.settle(tester);
    await h.tapKey(tester, 'writingShowWhere');
    // "Change the line" and "Remove the line".
    expect(find.byKey(const ValueKey('unsuitableFix-0-1')), findsOneWidget);
    await h.tapKey(tester, 'unsuitableFix-0-1');
    await tester.pumpAndSettle();
    // The row is gone, the others keep their speakers and words.
    expect([
      for (var i = 0; i < 2; i++)
        tester
            .widget<TextField>(find.byKey(ValueKey('ownLineText-$i')))
            .controller!
            .text,
    ], [
      'Hallo',
      'Tschüss'
    ]);
    expect(find.byKey(const ValueKey('ownLineText-2')), findsNothing);
  });

  testWidgets('every word marked fine: sent again', (tester) async {
    await pumpMaker(tester, librarySizes.last.$1, prompt: 'Mia and Mist.');
    author.failNext = AuthorUnsuitableRequest(const [
      (kind: SentTextKind.prompt, ref: null, words: ['Mist']),
    ], audience: 'child');
    await h.tapKey(tester, 'makerWrite');
    await h.settle(tester);
    await h.tapKey(tester, 'writingShowWhere');
    await h.tapKey(tester, 'unsuitableMarkFine-0-Mist');
    await passParentGate(tester);
    await h.tapKey(tester, 'unsuitableTryAgain');
    await h.settle(tester);
    expect(author.requests, hasLength(2));
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
  });

  for (final (size, label) in [librarySizes.first, librarySizes.last]) {
    testWidgets('a flagged story is kept behind show anyway ($label)',
        (tester) async {
      await pumpMaker(tester, size, prompt: 'Mia looks for her ball.');
      final kept = await FakeScriptAuthor(title: 'Kept anyway')
          .write(meadowRequest(language: 'en'));
      author.failNext = AuthorUnsuitableAnswer(const ['zonk'],
          audience: 'child', story: kept);
      await h.tapKey(tester, 'makerWrite');
      await h.settle(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.textContaining(l10n.unsuitableAnswerText('zonk')),
          findsOneWidget);
      await h.tapKey(tester, 'writingShowAnyway');
      // The gate first: nothing is stored before a parent answers.
      expect((await tester.runAsync(h.stories.stories))!, isEmpty);
      await passParentGate(tester);
      await h.settle(tester);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      final stored = (await tester.runAsync(h.stories.stories))!.single;
      expect(stored.title, 'Kept anyway');
      expect(author.requests, hasLength(1));
      // "Report this" on the review: the gate first.
      await h.tapKey(tester, 'reviewReport');
      expect(find.byKey(const ValueKey('reportSheet')), findsNothing);
      await passParentGate(tester);
      expect(find.byKey(const ValueKey('reportSheet')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
