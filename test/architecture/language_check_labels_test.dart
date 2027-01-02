// SPDX-License-Identifier: AGPL-3.0-or-later

// The labelling guard (plan language-check, T3): every consumer labels each text of the family's
// it sends with its place, so a word the check finds there is reported at that place, once, and
// never as "somewhere in the request" (the backstop's unlabelled finding). One made-up listed
// word ("zonk") is put into one text at a time.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/drawing_parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/figure_assessment_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/sent_texts.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/stories/library/library.dart'
    show SentText, SentTextKind;
import 'package:kritzel_theater/features/stories/stage_sets/data/ai/stage_set_request.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/playwright/data/openrouter_playwright.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/stage_requests.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart';
import 'package:kritzel_theater/features/stories/translation/data/openrouter_story_translator.dart';
import 'package:kritzel_theater/features/stories/translation/data/translation_format.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../features/ai_access/support.dart' show ScriptedGateway;
import '../features/stories/script/sample_script.dart';
import '../features/stories/writing/look_vocabulary_fixture.dart'
    show shippedLookCatalog;
import '../features/stories/writing/writing_fixtures.dart';
import '../features/stories/playwright/craft_deck_fixture.dart';

final _check =
    WordCheck(WordLists(lists: [parseWordList('en', 'zonk\tstrong\n')]));
final _jpeg = Uint8List.fromList(const [1, 2, 3]);

/// The findings of [request] for young children, as `kind:ref` strings.
List<String> _found(AiRequest request) => [
      for (final f
          in PolicyGateway.inputFindings(request, AudienceRules.child, _check))
        f.origin.toString(),
    ];

StoryRequest _request(
        {StoryBrief? brief,
        Map<FigureRef, FigureFacts>? facts,
        StageSet? stageSet}) =>
    switch (buildStoryRequest(brief ?? meadowBrief(),
        deck: shippedCraftDeck,
        language: 'de',
        stageSets: [stageSet ?? meadowSet()],
        facts: facts ?? meadowFacts,
        effects: shippedLookCatalog.writerEffects)) {
      StoryRequestReady(:final request) => request,
      StoryRequestTooMuch() => throw StateError('too much'),
    };

void main() {
  group('the writer', () {
    test('a clean request has no finding', () {
      expect(_found(writeRequestOf(_request())), isEmpty);
    });

    test('the wish, an own line, a figure and a stage set', () {
      expect(
          _found(writeRequestOf(_request(brief: meadowBrief(prompt: 'Zonk!')))),
          [SentTextKind.prompt]);
      expect(
          _found(writeRequestOf(_request(
              brief: meadowBrief(
                  prompt: null,
                  ownLines: const ['Hoppel: Hallo', 'Mimi: zonk'])))),
          ['${SentTextKind.ownLine}:1']);
      expect(
          _found(writeRequestOf(_request(facts: {
            ...meadowFacts,
            const FigureRef('cat'): FigureFacts(name: 'Zonk', what: 'Katze'),
          }))),
          ['${SentTextKind.figureName}:cat']);
      final set = meadowSet();
      expect(
          _found(writeRequestOf(_request(
              stageSet: StageSet(
                  id: set.id,
                  title: 'Zonkwiese',
                  setting: set.setting,
                  tags: set.tags,
                  createdAt: set.createdAt,
                  updatedAt: set.updatedAt,
                  screens: set.screens)))),
          // A stem isn't listed: only the word itself.
          isEmpty);
      expect(
          _found(writeRequestOf(_request(
              stageSet: StageSet(
                  id: set.id,
                  title: set.title,
                  setting: 'eine zonk Wiese',
                  tags: set.tags,
                  createdAt: set.createdAt,
                  updatedAt: set.updatedAt,
                  screens: set.screens)))),
          ['${SentTextKind.stageSetDescription}:set1']);
    });

    test('a change round: a story line, the title and a change wish', () {
      final request = _request();
      final script = sampleScript();
      final line =
          storyTexts(script).firstWhere((t) => t.kind == ScriptTextKind.line);
      final changed = withTexts(script, {line.id: 'Zonk, sagt er.'});
      final flagged = switch (changed) {
        Edited(:final script) => script,
        _ => throw StateError('$changed'),
      };
      expect(
          _found(changeRequestOf(
              request, flagged, const [ChangeRequest(null, 'kürzer')])),
          ['${SentTextKind.storyLine}:${line.id}']);
      expect(
          _found(changeRequestOf(
              request, script, const [ChangeRequest(null, 'kürzer')],
              title: 'Zonk')),
          [SentTextKind.storyTitle]);
      expect(
          _found(changeRequestOf(
              request, script, const [ChangeRequest('meadow', 'mehr zonk')])),
          ['${SentTextKind.changeRequest}:meadow']);
    });
  });

  group('the pipeline (plan writer-pipeline)', () {
    final play = Play('Der Ball', [
      [
        const PlayLine(null, 'Es war einmal.'),
        const PlayLine('Hoppel', 'Hallo')
      ],
    ]);

    /// The findings of the playwright's request for [request], as `kind:ref` strings.
    Future<List<String>> playFound(StoryRequest request,
        {Iterable<SentText> more = const []}) async {
      final gateway = ScriptedGateway([
        {'text': 'TITLE: Der Ball\nNarrator: Es war einmal.'},
      ],
          words: FixedWordLists(WordLists(lists: [
            parseWordList('en', 'zonk\tstrong\n'),
          ])));
      try {
        await OpenRouterPlaywright(gateway, deck: () async => shippedCraftDeck)
            .planAndWrite(commissionOf(request, audience: 'child', more: more));
        return const [];
      } on PlaywrightUnsuitableRequest catch (problem) {
        return [
          for (final f in problem.findings)
            f.ref == null ? f.kind : '${f.kind}:${f.ref}',
        ];
      }
    }

    test('the play request: the wish, an own line, a figure and a stage set',
        () async {
      expect(await playFound(_request()), isEmpty);
      expect(await playFound(_request(brief: meadowBrief(prompt: 'Zonk!'))),
          [SentTextKind.prompt]);
      expect(
          await playFound(_request(
              brief: meadowBrief(
                  prompt: null,
                  ownLines: const ['Hoppel: Hallo', 'Mimi: zonk']))),
          ['${SentTextKind.ownLine}:1']);
      expect(
          await playFound(_request(facts: {
            ...meadowFacts,
            const FigureRef('cat'): FigureFacts(name: 'Zonk', what: 'Katze'),
          })),
          ['${SentTextKind.figureName}:cat']);
      final set = meadowSet();
      expect(
          await playFound(_request(
              stageSet: StageSet(
                  id: set.id,
                  title: set.title,
                  setting: 'eine zonk Wiese',
                  tags: set.tags,
                  createdAt: set.createdAt,
                  updatedAt: set.updatedAt,
                  screens: set.screens))),
          ['${SentTextKind.stageSetDescription}:set1']);
      // A revision: the change wish by its scene.
      expect(
          await playFound(_request(), more: [
            (kind: SentTextKind.changeRequest, ref: 's2', text: 'mehr zonk'),
          ]),
          ['${SentTextKind.changeRequest}:s2']);
    });

    test('the stage request: a figure, a stage set, a line of the play', () {
      expect(_found(stageRequestOf(_request(), play)), isEmpty);
      // The wish is not sent to the stager.
      expect(
          _found(stageRequestOf(
              _request(brief: meadowBrief(prompt: 'Zonk!')), play)),
          isEmpty);
      expect(
          _found(stageRequestOf(
              _request(facts: {
                ...meadowFacts,
                const FigureRef('cat'):
                    FigureFacts(name: 'Zonk', what: 'Katze'),
              }),
              play)),
          ['${SentTextKind.figureName}:cat']);
      expect(
          _found(stageRequestOf(
              _request(),
              Play('Der Ball', [
                [const PlayLine('Hoppel', 'Zonk, sagt er.')],
              ]))),
          ['${SentTextKind.playLine}:L1']);
    });

    test('a restaging: a story line, the title and a change wish', () {
      final request = _request();
      final script = sampleScript();
      final line =
          storyTexts(script).firstWhere((t) => t.kind == ScriptTextKind.line);
      final flagged = switch (withTexts(script, {line.id: 'Zonk, sagt er.'})) {
        Edited(:final script) => script,
        final other => throw StateError('$other'),
      };
      AiRequest restage(StoryScript current, String change,
              {String title = 'Der Ball', String? scene}) =>
          stageRequestOf(request, playOf(current, title: title),
              restaging: (
                current: current,
                changes: [ChangeRequest(scene, change)]
              ),
              title: title);
      expect(_found(restage(script, 'Nacht')), isEmpty);
      expect(_found(restage(flagged, 'Nacht')),
          ['${SentTextKind.storyLine}:${line.id}']);
      expect(_found(restage(script, 'Nacht', title: 'Zonk')),
          [SentTextKind.storyTitle]);
      expect(_found(restage(script, 'zonk Nacht', scene: 'meadow')),
          ['${SentTextKind.changeRequest}:meadow']);
    });
  });

  test('the translator labels the lines and the title', () {
    final script = sampleScript();
    AiRequest translation(StoryScript script, String title) =>
        translationAiRequest(
            translationInstructions(from: 'de', to: 'en', task: translateTask),
            translationInputOf(storyTexts(script), title, from: 'de', to: 'en'),
            outgoing: translationOutgoing(storyTexts(script), title));
    expect(_found(translation(script, 'Der Igel')), isEmpty);
    expect(_found(translation(script, 'Der Zonk')), [SentTextKind.storyTitle]);
    final line =
        storyTexts(script).firstWhere((t) => t.kind == ScriptTextKind.line);
    final flagged = switch (withTexts(script, {line.id: 'Zonk!'})) {
      Edited(:final script) => script,
      final other => throw StateError('$other'),
    };
    expect(_found(translation(flagged, 'Der Igel')),
        ['${SentTextKind.storyLine}:${line.id}']);
  });

  test('the stage set analysis labels each figure by its place', () {
    final input = StageSetAnalysisInput(scenes: [
      _jpeg
    ], figures: [
      SceneFigureText(scene: 0, name: 'Hoppel', role: StageRole.actor),
      SceneFigureText(scene: 0, name: 'Zonk', role: StageRole.actor),
    ], language: 'de');
    expect(_found(stageSetRequest(input, _jpeg)),
        ['${StageSetTextKind.figureName}:1']);
  });

  test('the drawings\' requests label the hint and the figure texts', () {
    expect(_found(scanRequest(_jpeg, 'de', hint: 'ein Zonk')),
        [ScanTextKind.hint]);
    expect(_found(scanRequest(_jpeg, 'de', hint: 'ein Hase')), isEmpty);
    expect(_found(partsRequest(_jpeg, 'de', name: 'Zonk', what: 'Hase')),
        [ScanTextKind.figureName]);
    expect(
        _found(
            figureAssessmentRequest(_jpeg, 'de', name: 'Hoppel', what: 'zonk')),
        [ScanTextKind.figureName]);
    expect(
        _found(drawingPartsRequest(_jpeg, 'de', [
          PartsActor(box: NormRect(0, 0, 0.5, 0.5), name: 'Hoppel'),
          PartsActor(box: NormRect(0.5, 0, 1, 0.5), what: 'Zonk'),
        ])),
        ['${ScanTextKind.figureName}:1']);
  });
}
