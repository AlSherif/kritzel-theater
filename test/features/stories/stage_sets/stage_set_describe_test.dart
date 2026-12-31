// SPDX-License-Identifier: AGPL-3.0-or-later

// "Let the AI describe this stage set" (plan stage-set-drafts, T3): the tab's entry with the
// send notice, consent and failures as the AI scan's, the card's mark, the editor's rows with
// undo. A fake analyzer: no request leaves the test.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_ai.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/core/l10n/app_localizations_en.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;

import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../../../support/finding.dart';

/// Answers with [answers] in turn (a [StageSetAnalysis] or a [StageSetAnalysisFailure]).
class _FakeStageSetAnalyzer implements StageSetAnalyzer {
  _FakeStageSetAnalyzer(this.answers);

  final List<Object> answers;
  final sent = <StageSetAnalysisInput>[];
  var estimates = 0;

  @override
  Future<StageSetAnalysis> analyze(StageSetAnalysisInput input) async {
    sent.add(input);
    final answer = answers[(sent.length - 1) % answers.length];
    if (answer is StageSetAnalysisFailure) throw answer;
    return answer as StageSetAnalysis;
  }

  @override
  Future<StageSetAnalysisCost?> estimate(StageSetAnalysisInput input) async {
    estimates++;
    return const StageSetAnalysisCost(minUsd: 0.001, maxUsd: 0.002);
  }
}

StageSetAnalysis _answer(String language,
        {String title = 'On the meadow',
        String summary = 'Mia plays in her room.'}) =>
    StageSetAnalysis(
      summary: summary,
      tags: TagSet.fromPrefixed(const ['mood:cheerful', 'theme:friendship']),
      title: title,
      setting: 'a sunny room',
      model: 'test/model',
      language: language,
    );

void main() {
  final h = LibraryTabHarness.install();
  setUp(() => SharedPreferences.setMockInitialValues(aiTestConsent));

  Future<void> saveSet(WidgetTester tester, {String? title}) async {
    await tester.runAsync(() => h.stageSets.save(StageSet(
          id: const StageSetId('a'),
          title: title,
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
  }

  /// What was prepared (languages asked for); the painting is replaced by one tiny image.
  final prepared = <String>[];
  List<Object> extra(_FakeStageSetAnalyzer analyzer) => [
        stageSetAnalyzerProvider.overrideWithValue(analyzer),
        stageSetAnalysisInputProvider.overrideWithValue((set, language) async {
          prepared.add(language);
          return StageSetAnalysisInput(scenes: [
            Uint8List.fromList(const [1, 2, 3])
          ], language: language);
        }),
      ];
  setUp(prepared.clear);

  for (final locale in ['en', 'de']) {
    for (final (size, label) in librarySizes) {
      testWidgets(
          'describes a stage set, marks it, checks and undoes ($label, $locale)',
          (tester) async {
        await h.fill(tester);
        await saveSet(tester);
        final analyzer = _FakeStageSetAnalyzer([_answer(locale)]);
        await h.pump(tester, size, const StageSetsTab(),
            locale: locale, extra: [...extra(analyzer)].cast());
        expect(
            find.byKey(const ValueKey('stageSetAnalysedMark-a')), findsNothing);
        await h.tapKey(tester, 'stageSet-a');
        await h.tapKey(tester, 'stageSetDescribe');
        expect(find.byKey(const ValueKey('stageSetDescribeQuestion')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('stageSetDescribedOn')), findsNothing);
        expect(
            find.textContaining(
                locale == 'de' ? 'weniger als 1 Cent' : 'less than 1 cent'),
            findsOneWidget);
        expect(analyzer.sent, isEmpty);
        await h.tapKey(tester, 'stageSetDescribeConfirm');
        expect(analyzer.sent, hasLength(1));
        expect(prepared, [locale], reason: 'painted once, in the app language');
        expect(find.byKey(const ValueKey('stageSetDescribeSummary')),
            findsOneWidget);
        await h.tapKey(tester, 'stageSetDescribeCheck');

        // The editor shows the AI's title, setting, description and tags, each with an undo.
        expect(find.byType(StageSetEditorScreen), findsOneWidget);
        // It opens scrolled to them (exploration U22): the title is in the panel's view.
        final panel =
            tester.getRect(find.byKey(const ValueKey('stageSetPanel')));
        final title =
            tester.getRect(find.byKey(const ValueKey('stageSetTitle')));
        expect(panel.top <= title.top && title.bottom <= panel.bottom, isTrue,
            reason: 'title $title in panel $panel');
        TextField field(String key) =>
            tester.widget<TextField>(find.byKey(ValueKey(key)));
        expect(field('stageSetTitle').controller!.text, 'On the meadow');
        expect(field('stageSetSetting').controller!.text, 'a sunny room');
        expect(field('stageSetSummary').controller!.text,
            'Mia plays in her room.');
        expect(
            find.byKey(const ValueKey('aiTag-mood-cheerful')), findsOneWidget);
        for (final row in [
          'stageSetTitle',
          'stageSetSetting',
          'stageSetSummary',
          'stageSetAiTags'
        ]) {
          expect(find.byKey(ValueKey('fieldUndo-$row')), findsOneWidget,
              reason: row);
        }
        await h.tapKey(tester, 'fieldUndo-stageSetTitle');
        expect(field('stageSetTitle').controller!.text, isEmpty);
        expect(find.byKey(const ValueKey('fieldUndo-stageSetTitle')),
            findsNothing);
        // Undo and redo take turns (plan exploration-fixes, U21).
        await h.tapKey(tester, 'fieldRedo-stageSetTitle');
        expect(field('stageSetTitle').controller!.text, 'On the meadow');
        expect(
            (await tester.runAsync(
                    () => h.stageSets.stageSet(const StageSetId('a'))))!
                .title,
            'On the meadow');
        expect(find.byKey(const ValueKey('fieldRedo-stageSetTitle')),
            findsNothing);
        await h.tapKey(tester, 'fieldUndo-stageSetTitle');
        expect(field('stageSetTitle').controller!.text, isEmpty);
        // The tags too.
        await h.tapKey(tester, 'fieldUndo-stageSetAiTags');
        expect(find.byKey(const ValueKey('aiTag-mood-cheerful')), findsNothing);
        await h.tapKey(tester, 'fieldRedo-stageSetAiTags');
        expect(
            find.byKey(const ValueKey('aiTag-mood-cheerful')), findsOneWidget);
        expect(find.byKey(const ValueKey('fieldUndo-stageSetAiTags')),
            findsOneWidget);
        final set = await tester
            .runAsync(() => h.stageSets.stageSet(const StageSetId('a')));
        expect(set!.title, isNull);
        expect(set.setting, 'a sunny room');
        // Nothing unsaved: leaving doesn't ask.
        await Navigator.of(tester.element(find.byType(StageSetEditorScreen)))
            .maybePop();
        await h.settle(tester);
        expect(find.byType(StageSetEditorScreen), findsNothing);
        // Back on its page, then on the tab, which marks it.
        expect(find.byKey(const ValueKey('stageSetPage')), findsOneWidget);
        await h.closeSheet(tester);
        expect(find.byKey(const ValueKey('stageSetAnalysedMark-a')),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'describing again says when; cancel sends nothing; the family\'s title stays',
      (tester) async {
    await h.fill(tester);
    await saveSet(tester, title: 'Our room');
    final analyzer = _FakeStageSetAnalyzer([_answer('en')]);
    await tester.runAsync(() => h.stageSets.applyAnalysis(
        const StageSetId('a'), _answer('en', title: 'First'),
        analysedAt: DateTime.utc(2026, 12, 16)));
    await h.pump(tester, const Size(390, 844), const StageSetsTab(),
        extra: [...extra(analyzer)].cast());
    expect(saying('Our room'), findsOneWidget);
    await h.tapKey(tester, 'stageSet-a');
    await h.tapKey(tester, 'stageSetDescribe');
    expect(saying('Describe again?'), findsOneWidget);
    expect(find.byKey(const ValueKey('stageSetDescribedOn')), findsOneWidget);
    expect(find.textContaining('Dec 16, 2026'), findsOneWidget);
    await h.tapKey(tester, 'stageSetDescribeCancel');
    expect(analyzer.sent, isEmpty);

    // Still on the stage set's page.
    await h.tapKey(tester, 'stageSetDescribe');
    await h.tapKey(tester, 'stageSetDescribeConfirm');
    await h.tapKey(tester, 'stageSetDescribeClose');
    expect(analyzer.sent, hasLength(1));
    await h.closeSheet(tester);
    expect(saying('Our room'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failure says why, offers the settings and tries again',
      (tester) async {
    await h.fill(tester);
    await saveSet(tester);
    final analyzer = _FakeStageSetAnalyzer([
      StageSetAnalysisFailure(StageSetAnalysisProblem.rateLimited,
          dailyLimitResetsAt: DateTime.utc(2026, 12, 18)),
      _answer('en'),
    ]);
    await h.pump(tester, const Size(1366, 1024), const StageSetsTab(),
        extra: [...extra(analyzer)].cast());
    await h.tapKey(tester, 'stageSet-a');
    await h.tapKey(tester, 'stageSetDescribe');
    await h.tapKey(tester, 'stageSetDescribeConfirm');
    expect(find.byKey(const ValueKey('stageSetDescribeError')), findsOneWidget);
    expect(find.textContaining('daily limit'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('stageSetDescribeSettings')), findsOneWidget);
    expect(find.byKey(const ValueKey('stageSetDescribeCheck')), findsNothing);
    await h.tapKey(tester, 'stageSetDescribeRetry');
    expect(analyzer.sent, hasLength(2));
    expect(find.byKey(const ValueKey('stageSetDescribeError')), findsNothing);
    await h.tapKey(tester, 'stageSetDescribeClose');
    await h.closeSheet(tester);
    expect(saying('On the meadow'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('stageSetAnalysedMark-a')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'over a description of a newer version: nothing is sent, no "try '
      'again" (architecture review A8)', (tester) async {
    await h.fill(tester);
    await saveSet(tester);
    await tester.runAsync(() => h.storiesDb
        .into(h.storiesDb.stageSetDescriptions)
        .insert(StageSetDescriptionsCompanion.insert(
            stageSetId: 'a',
            descriptionJson: '{"summary":"newer"}',
            version: 99,
            source: 'family')));
    final analyzer = _FakeStageSetAnalyzer([_answer('en')]);
    await h.pump(tester, const Size(390, 844), const StageSetsTab(),
        extra: [...extra(analyzer)].cast());
    await h.tapKey(tester, 'stageSet-a');
    await h.tapKey(tester, 'stageSetDescribe');
    await h.tapKey(tester, 'stageSetDescribeConfirm');
    expect(find.byKey(const ValueKey('stageSetDescribeError')), findsOneWidget);
    expect(saying(AppLocalizationsEn().actionFailed), findsOneWidget);
    expect(find.byKey(const ValueKey('stageSetDescribeRetry')), findsNothing);
    expect(analyzer.sent, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'in the editor: waits for unsaved changes, describes, keeps the family\'s '
      'description', (tester) async {
    await h.fill(tester);
    await saveSet(tester);
    final analyzer = _FakeStageSetAnalyzer([
      _answer('en'),
      _answer('en', title: 'Again', summary: 'Another summary.'),
    ]);
    final set = await tester
        .runAsync(() => h.stageSets.stageSet(const StageSetId('a')));
    await h.pump(
        tester, const Size(1024, 1366), StageSetEditorScreen(stageSet: set),
        extra: [...extra(analyzer)].cast());
    final describe = find.byKey(const ValueKey('stageSetDescribeAi'));
    await tester.ensureVisible(describe);
    expect(actionEnabled(tester, 'stageSetDescribeAi'), isTrue);
    await tester.enterText(find.byKey(const ValueKey('stageSetTitle')), 'X');
    await tester.pump();
    expect(actionEnabled(tester, 'stageSetDescribeAi'), isFalse);
    expect(find.byKey(const ValueKey('stageSetDescribeSaveFirst')),
        findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('stageSetTitle')), '');
    await tester.pump();

    await h.tapKey(tester, 'stageSetDescribeAi');
    await h.tapKey(tester, 'stageSetDescribeConfirm');
    expect(find.byKey(const ValueKey('stageSetDescribeCheck')), findsNothing);
    await h.tapKey(tester, 'stageSetDescribeClose');
    TextField field(String key) =>
        tester.widget<TextField>(find.byKey(ValueKey(key)));
    expect(field('stageSetTitle').controller!.text, 'On the meadow');

    // The family writes their own description; describing again keeps it.
    await tester.enterText(
        find.byKey(const ValueKey('stageSetSummary')), 'Our words.');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await h.settle(tester);
    expect(
        find.byKey(const ValueKey('fieldUndo-stageSetSummary')), findsNothing);
    await h.tapKey(tester, 'stageSetDescribeAi');
    expect(find.byKey(const ValueKey('stageSetDescribedOn')), findsOneWidget);
    await h.tapKey(tester, 'stageSetDescribeConfirm');
    await h.tapKey(tester, 'stageSetDescribeClose');
    expect(field('stageSetSummary').controller!.text, 'Our words.');
    expect(field('stageSetTitle').controller!.text, 'Again');
    expect(tester.takeException(), isNull);
  });

  test('failure messages: every problem has one; settings where they help', () {
    final en = AppLocalizationsEn();
    for (final problem in StageSetAnalysisProblem.values) {
      expect(stageSetFailureMessage(en, StageSetAnalysisFailure(problem), 'en'),
          isNotEmpty);
    }
    expect(
        stageSetFailureMessage(
            en,
            const StageSetAnalysisFailure(StageSetAnalysisProblem.notStored),
            'en'),
        en.actionFailed,
        reason: 'a description of a newer version is left as it is (A8)');
    expect(
        stageSetFailureNeedsSettings(
            const StageSetAnalysisFailure(StageSetAnalysisProblem.offline)),
        isFalse);
    expect(
        stageSetFailureNeedsSettings(const StageSetAnalysisFailure(
            StageSetAnalysisProblem.modelUnsupported)),
        isTrue);
  });
}
