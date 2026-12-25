// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fixtures/drawings/synthetic.dart';
import 'support/parent_gate.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/typing.dart';

/// The language check on a real device (plan language-check, T3): a gateway that runs the real
/// word check over what the real writer sends (a made-up listed word, "zonk"; nothing leaves the
/// device). The walk: Stories → Make a story → the stage set whose figure is named "Zonk" →
/// write → blocked: "Show where" → "Rename the figure" opens the figure's sheet → renamed →
/// written again → the answer is flagged twice → "Show anyway" behind the parent gate → the
/// review. Screenshot `language-check-where`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(find.byType(CircularProgressIndicator, skipOffstage: false))
          ? 0
          : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final clock = Stopwatch()..start();
    while (!shows(finder)) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
          reason: '$finder');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  Future<void> tapFinder(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    final clock = Stopwatch()..start();
    final free = finder.hitTestable();
    while (true) {
      await tester.ensureVisible(finder.first);
      await tester.pumpAndSettle();
      if (shows(free)) break;
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
          reason: '$finder never took a tap');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    await tester.tap(free.first);
    await settle(tester);
  }

  Future<void> tapKey(WidgetTester tester, String key) =>
      tapFinder(tester, find.byKey(ValueKey(key)));

  testWidgets(
      'a blocked figure name is renamed and sent again; a flagged story is '
      'shown anyway', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    SharedPreferences.setMockInitialValues({
      // The family's own OpenRouter account is the chosen way (the store build's default
      // would be Kritzel AI without an own key; plan kritzel-ai-provider).
      'ai_access.provider': 'openrouter-own',
      'ai_access.consent.version': 1,
      'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
      'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
    });
    final root = await Directory.systemTemp.createTemp('language_check_test');
    addTearDown(() => root.delete(recursive: true));
    final library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    final db = StoriesDatabase(NativeDatabase.memory());
    final stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    final stories = DriftStoryLibrary(db, closeDatabase: false);
    addTearDown(stories.close);
    final gateway = _CheckedGateway();
    late Figure fox;
    await tester.runAsync(() async {
      final sheets = await separateSheets(width: 1000, height: 714);
      final png = await renderPng(paintFox, const ui.Size(200, 200));
      final drawing = await library.addDrawing(sheets[0].jpeg);
      [fox] = await library.saveFigures(drawing.id, [
        FigureDraft(
          spritePng: png,
          maskPng: png,
          box: PixelBox(x: 50, y: 100, width: 200, height: 200),
          defaultRole: DefaultRole.actor,
          name: 'Zonk',
        ),
      ]);
      final plate = await library.storePlate(
          drawing.id, sheets[0].jpeg, const AllCutOutsRemoved());
      await stageSets.save(StageSet(
        id: const StageSetId('meadow'),
        title: 'Meadow',
        screens: [
          StageScreen(
              id: const ScreenId('sc1'),
              base: PlateScreenBase(FigureRef(plate.id.value)),
              figures: [
                PlacedFigure(
                    figure: FigureRef(fox.id.value),
                    x: 0.3,
                    y: 0.9,
                    role: StageRole.actor,
                    makesSounds: true),
              ]),
        ],
        createdAt: DateTime.utc(2026, 12, 11),
        updatedAt: DateTime.utc(2026, 12, 11),
      ));
    });
    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester, key: UniqueKey(), overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
      aiGatewayProvider.overrideWithValue(gateway),
    ]);
    await tester.pumpAndSettle();
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stories');
    await tapKey(tester, 'storiesMakeStory');
    await tapKey(tester, 'createFromLibrary');
    await waitFor(tester, find.byKey(const ValueKey('makerWithLibrary')));
    await tapKey(tester, 'makerAddStageSet');
    await tapKey(tester, 'makerChooseStageSet-meadow');
    await typeInto(tester, find.byKey(const ValueKey('makerPrompt')),
        'The fox looks for his ball.');
    await settle(tester);

    // Blocked before anything is sent: the figure's name holds the word.
    await tapKey(tester, 'makerWrite');
    await waitFor(tester, find.byKey(const ValueKey('writingShowWhere')));
    expect(gateway.sent, 0);
    expect(gateway.blocked, 1);
    await tapKey(tester, 'writingShowWhere');
    expect(find.text('Figure “Zonk”'), findsOneWidget);
    await binding.takeScreenshot('language-check-where');
    await tapFinder(tester, find.text('Rename the figure').first);

    // The figure's own sheet: renamed there.
    await waitFor(tester, find.byKey(const ValueKey('figureSheet')));
    await typeInto(tester, find.byKey(const ValueKey('figureName')), 'Fox',
        submit: TextInputAction.done);
    await settle(tester);
    await tester.runAsync(() async {
      expect((await library.figure(fox.id))!.name, 'Fox');
    });
    await tapKey(tester, 'figureSheetClose');

    // Sent again: the answer is flagged twice and kept.
    gateway.flagAnswer = true;
    await tapKey(tester, 'makerWrite');
    await waitFor(tester, find.byKey(const ValueKey('writingShowAnyway')));
    expect(gateway.sent, 1);
    expect(await stories.stories(), isEmpty);
    await tapKey(tester, 'writingShowAnyway');
    await passParentGate(tester);
    await settle(tester);
    await waitFor(tester, find.byKey(const ValueKey('storyReview')));
    expect(gateway.sent, 1, reason: 'shown without a new request');
    expect((await stories.stories()).single.title, 'The fox and the ball');
    expect(tester.takeException(), isNull);
  });
}

/// Runs the real word check (one made-up listed word) over each request as the gateway does;
/// answers with a two-scene story, flagged when [flagAnswer] is set.
class _CheckedGateway implements AiGateway {
  final _check =
      WordCheck(WordLists(lists: [parseWordList('en', 'zonk\tstrong\n')]));
  var sent = 0, blocked = 0;
  var flagAnswer = false;

  @override
  Future<CostEstimate?> estimate(AiRequest request) async =>
      const CostEstimate(minUsd: 0.001, maxUsd: 0.004);

  @override
  Future<AiResult> complete(AiRequest request) async {
    final findings =
        PolicyGateway.inputFindings(request, AudienceRules.child, _check);
    if (findings.isNotEmpty) {
      blocked++;
      throw AiUnsuitableInput(findings, audience: AiAudience.child);
    }
    sent++;
    Map<String, Object?> step(String who, String line) => {
          'action': 'say',
          'who': who,
          'text': line,
          'x': 0,
          'y': 0,
          'side': 'none',
          'seconds': 0,
          'amount': 0,
          'parts': [],
        };
    Map<String, Object?> scene(int n, List<Object?> steps) => {
          'scene': n,
          'id': '',
          'place': 'p1',
          'transition': 'fade',
          'journey': false,
          'start': [
            {
              'role': 'fox',
              'figure': 'f1',
              'x': 0.4,
              'y': 0.85,
              'size': 1,
              'looks': 'right',
            },
          ],
          'steps': steps,
          'stageWish': '',
        };
    final result = AiResult(
        json: {
          'title': 'The fox and the ball',
          'mood': 'cheerful',
          'look': 'crayon',
          'outline': [
            {'scene': 1, 'id': '', 'place': 'p1', 'summary': 'The fox looks.'},
            {'scene': 2, 'id': '', 'place': 'p1', 'summary': 'It is found.'},
          ],
          'cast': [
            {'role': 'fox', 'name': 'Fox', 'figure': 'f1', 'voice': 'normal'},
          ],
          'scenes': [
            scene(1, [
              step('narrator', 'Once upon a time.'),
              step('fox', 'Zonk, where is my ball?'),
            ]),
            scene(2, [step('fox', 'There it is!')]),
          ],
        },
        model: 'fake/story',
        usage: const AiUsage(
            inputTokens: 1000, outputTokens: 500, costUsd: 0.001));
    if (flagAnswer) {
      throw AiUnsuitableContent(const ['zonk'], result, sends: 2);
    }
    return result;
  }
}
