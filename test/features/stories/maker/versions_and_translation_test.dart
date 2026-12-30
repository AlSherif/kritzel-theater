// SPDX-License-Identifier: AGPL-3.0-or-later

// Versions in the Stories tab and "Translate this story" (plan versions-and-translation, T4) at
// phone and tablet sizes in both languages: a chain's one card with its newest version, its
// number and its languages, the versions sheet with every version and its actions, the drafts
// filter listing stories singly, and translating from a card's menu (the screen, the send, the
// new draft in the review) with a fake translator: nothing leaves the device.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/maker/maker.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';

/// Translates every text by adding " (en)"; or fails with [failure] once.
final class _FakeTranslator implements StoryTranslator {
  TranslationProblem? failure;
  var calls = 0;

  @override
  Future<double?> estimateCostUsd(List<ScriptText> texts, String title,
          {required String from, required String to}) async =>
      0.003;

  @override
  Future<TranslatedTexts> translate(List<ScriptText> texts, String title,
      {required String from, required String to}) async {
    calls++;
    if (failure case final f?) {
      failure = null;
      throw f;
    }
    return TranslatedTexts(
        title: '$title ($to)',
        texts: {for (final t in texts) t.id: '${t.text} ($to)'});
  }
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

Story _story(String id, String language,
        {String? basedOn, Set<SystemMark> marks = const {}}) =>
    Story(
      id: StoryId(id),
      title: 'Story $id',
      language: language,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
      basedOn: basedOn == null ? null : StoryId(basedOn),
      marks: marks,
      content: ScriptedStory(StoryScript(cast: const [
        CastMember(id: RoleId('igel'), name: 'Igel', figure: FigureRef('f')),
      ], scenes: [
        Scene(id: 'one', timeline: [
          SayStep(const Narrator(), 'Es war einmal.',
              recording: const ClipRef('rec')),
          SayStep(const RoleSpeaker(RoleId('igel')), 'Hallo!'),
        ]),
      ])),
    );

void main() {
  final h = LibraryTabHarness.install();
  late _FakeTranslator translator;
  late _Stage stage;

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    translator = _FakeTranslator();
    stage = _Stage();
  });

  List<Override> extra() => [
        storyTranslatorProvider.overrideWithValue(translator),
        storyStageProvider.overrideWithValue(stage),
      ];

  /// v1 (German) → v2 (German) → v3 (English, a translation, a draft); and a single story.
  Future<void> seedChain(WidgetTester tester) => tester.runAsync(() async {
        await h.stories.save(_story('single', 'en'));
        await h.stories.save(_story('v1', 'de'));
        await h.stories.save(_story('v2', 'de', basedOn: 'v1'));
        await h.stories.save(
            _story('v3', 'en', basedOn: 'v2', marks: const {SystemMark.draft}));
      });

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'a chain is one card with its newest version; the versions sheet lists '
        'them all ($label, $locale)', (tester) async {
      await seedChain(tester);
      await h.pump(
          tester,
          size,
          StoriesTab(
              onMakeNewFrom: (_, __) async {},
              onTranslate: (_, __) async {},
              onOpenDraft: (_, id) async =>
                  stage.played.add('draft ${id.value}')),
          locale: locale,
          extra: extra());

      expect(find.byKey(const ValueKey('story-v3')), findsOneWidget);
      for (final hidden in ['v1', 'v2']) {
        expect(find.byKey(ValueKey('story-$hidden')), findsNothing);
      }
      expect(find.byKey(const ValueKey('story-single')), findsOneWidget);
      expect(find.byKey(const ValueKey('storyVersions-single')), findsNothing);
      final versions = find.byKey(const ValueKey('storyVersions-v3'));
      expect(
          find.descendant(
              of: versions,
              matching: find.text(locale == 'en' ? 'Version 3' : 'Version 3')),
          findsOneWidget);
      expect(tester.getSize(versions).height, greaterThanOrEqualTo(48));
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('storyLanguages-v3')),
              matching: find.text('EN · DE')),
          findsOneWidget);

      await h.tapKey(tester, 'storyVersions-v3');
      expect(find.byKey(const ValueKey('storyVersionsSheet')), findsOneWidget);
      for (final (id, number) in [('v3', 3), ('v2', 2), ('v1', 1)]) {
        expect(
            tester
                .widget<Text>(find.byKey(ValueKey('storyVersionNumber-$id')))
                .data,
            'Version $number');
        expect(
            find.byKey(ValueKey('storyVersionTranslate-$id')), findsOneWidget);
      }
      // Newest first.
      expect(
          tester.getTopLeft(find.byKey(const ValueKey('storyVersion-v3'))).dy,
          lessThan(tester
              .getTopLeft(find.byKey(const ValueKey('storyVersion-v2')))
              .dy));
      await h.tapKey(tester, 'storyVersionOpen-v1');
      expect(find.byKey(const ValueKey('storyVersionsSheet')), findsNothing);
      expect(stage.played, ['v1']);

      // The drafts filter lists stories singly, without version numbers.
      await h.scrollToTop(tester, 'libraryStories');
      await h.tapKey(tester, 'findQuick');
      expect(find.byKey(const ValueKey('story-v3')), findsOneWidget);
      expect(find.byKey(const ValueKey('storyVersions-v3')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'de' : 'en';
    testWidgets(
        'translate from a card: the notice, the send and the new draft in the '
        'review ($label, $locale)', (tester) async {
      await tester.runAsync(() => h.stories.save(_story('v1', 'de')));
      await h.pump(
          tester,
          size,
          const StoriesTab(
              onOpenDraft: openStoryDraft,
              onMakeNewFrom: makeNewStoryFrom,
              onTranslate: translateStoryFrom),
          locale: locale,
          extra: extra());
      await h.tapKey(tester, 'storyMenu-v1');
      expect(
          find.text(locale == 'en'
              ? 'Translate into English'
              : 'Ins Englische übersetzen'),
          findsOneWidget);
      await h.tapKey(tester, 'translateStory-v1');
      expect(find.byType(TranslateStoryScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-translate')), findsOneWidget);
      expect(find.byKey(const ValueKey('translateExplain')), findsOneWidget);
      final start = find.byKey(const ValueKey('translateStart'));
      expect(tester.getSize(start).height, greaterThanOrEqualTo(64));

      await h.tapKey(tester, 'translateStart');
      expect(translator.calls, 1);
      expect(find.byType(StoryReviewScreen), findsOneWidget);
      expect(find.byType(TranslateStoryScreen), findsNothing);
      final stories = (await tester.runAsync(h.stories.stories))!;
      expect(stories, hasLength(2));
      final translation = stories.firstWhere((s) => s.id.value != 'v1');
      expect(translation.basedOn, const StoryId('v1'));
      expect(translation.language, 'en');
      expect(translation.isDraft, isTrue);
      expect(translation.title, 'Story v1 (en)');
      // The review offers the way back into German, and shows the translated cast.
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('reviewTranslate')),
              matching: find.text(locale == 'en'
                  ? 'Translate into German'
                  : 'Ins Deutsche übersetzen')),
          findsOneWidget);
      expect(find.text('Igel (en)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a failed translation says so and tries again', (tester) async {
    await tester.runAsync(() => h.stories.save(_story('v1', 'de')));
    translator.failure = TranslationInvalid(const ['the text "n0" is missing']);
    await h.pump(tester, const Size(390, 844),
        const StoriesTab(onTranslate: translateStoryFrom),
        locale: 'en', extra: extra());
    await h.tapKey(tester, 'storyMenu-v1');
    await h.tapKey(tester, 'translateStory-v1');
    await h.tapKey(tester, 'translateStart');
    expect(find.text('The translation didn\'t come out right. Try again?'),
        findsOneWidget);
    expect((await tester.runAsync(h.stories.stories))!, hasLength(1));
    await h.tapKey(tester, 'writingRetry');
    expect(translator.calls, 2);
    expect(find.byType(StoryReviewScreen), findsOneWidget);
    expect((await tester.runAsync(h.stories.stories))!, hasLength(2));
  });
}
