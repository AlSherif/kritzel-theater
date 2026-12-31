// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/maker/presentation/playbill_text.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart'
    show stageSetLibraryProvider;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/busy.dart';
import '../test/fixtures/drawings/synthetic.dart';
import 'support/item_pages.dart';
import 'support/own_ai_account.dart';
import 'support/quiet_hints.dart';
import 'support/typing.dart';
import 'support/start_app.dart';
import 'support/pipeline_answers.dart';
import 'support/look_finders.dart';
import '../test/support/finding.dart' show actionEnabled;

/// "Make a story" on a real device (plan prompt-screen): a fake gateway behind the real writer
/// answers in the LLM format (nothing leaves the device; the parent's consent is seeded). The
/// acceptance walk: Stories → Make a story → pick the stage set → type the wish → a tone →
/// write → the review → play the draft → change scene 2 → done → it plays from the Stories tab.
/// Then the doors of the Stage sets, Figures and Images tabs (a picture with a stage set offers
/// it; one without opens "stage set from an image"), a draft kept over a fresh provider scope
/// on the same database, "Make a new story from this", and a German story made in the English
/// app playing with German voices; the library switch is on and marks the story.
/// The first walk sees the playbill while the story is written (plan playbill): the family's
/// figure, the title and the first line, then the review.
/// A second walk makes a story from the family's own lines (plan own-lines-speakers,
/// ADR-0043): two rows, the fox's and the narrator's, each with its speaker picked first; the
/// story says them by those speakers.
/// Screenshots `make-story-maker`, `make-story-playbill`, `make-story-review`,
/// `make-story-speaker-picker`, `make-story-own-lines`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Waits (bounded by real time) for database and file work to finish.
  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(busyMarks()) ? 0 : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  /// Waits (bounded by real time) until [finder] shows, pumping frames (the theater never
  /// settles).
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final clock = Stopwatch()..start();
    while (!shows(finder)) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
          reason: '$finder');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  /// Taps the widget with [key] once its centre is free to take the tap: scrolled into view
  /// again while something moves it or lies on it for a moment (the cost notice appearing above
  /// the maker's Write button pushes it down, the keyboard closing, the review's "saved" note
  /// over a card's button on a phone until it goes). Fails, bounded by real time, if it never
  /// is. Doesn't wait for what the tap starts.
  Future<void> tapWhenFree(WidgetTester tester, String key) async {
    // A page's rarer actions are under "more"; a tile of the library is below the pages.
    await reach(tester, key);
    // The library tabs stay alive offscreen: the first match is the one on screen.
    await waitFor(tester, find.byKey(ValueKey(key)));
    final clock = Stopwatch()..start();
    final free = find.byKey(ValueKey(key)).hitTestable();
    while (true) {
      await bringIntoReach(tester, find.byKey(ValueKey(key)).first);
      await tester.pumpAndSettle();
      if (shows(free)) break;
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
          reason: '$key never took a tap');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    await tester.tap(free.first);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tapWhenFree(tester, key);
    await settle(tester);
  }

  Future<void> closeTheater(WidgetTester tester) async {
    await waitFor(tester, find.byKey(const ValueKey('close')));
    await tester.tap(find.byKey(const ValueKey('close')));
    await settle(tester);
    expect(find.byType(TheaterScreen), findsNothing);
  }

  Future<void> back(WidgetTester tester) async {
    await goBack(tester);
    await settle(tester);
  }

  late Directory root;
  late DriftDrawingLibrary library;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late Drawing withSet, withoutSet;
  late Figure fox;
  late _StoryGateway gateway;

  /// A drawing with the fox and its background plate, the stage set "Meadow" on that plate with
  /// the fox on it, and a second drawing without a stage set.
  Future<void> seed(WidgetTester tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    SharedPreferences.setMockInitialValues(ownAiAccountPrefs());
    root = await Directory.systemTemp.createTemp('make_story_test');
    addTearDown(() => root.delete(recursive: true));
    library = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    db = StoriesDatabase(NativeDatabase.memory());
    stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    gateway = _StoryGateway();
    await tester.runAsync(() async {
      final sheets = await separateSheets(width: 1000, height: 714);
      final png = await renderPng(paintFox, const ui.Size(200, 200));
      withSet = await library.addDrawing(sheets[0].jpeg);
      withoutSet = await library.addDrawing(sheets[1].jpeg);
      [fox] = await library.saveFigures(withSet.id, [
        FigureDraft(
          spritePng: png,
          maskPng: png,
          box: PixelBox(x: 50, y: 100, width: 200, height: 200),
          defaultRole: DefaultRole.actor,
          name: 'Fox',
        ),
      ]);
      final plate = await library.storePlate(
          withSet.id, sheets[0].jpeg, const AllCutOutsRemoved());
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
  }

  /// The app over the seeded libraries and [stories] (a fresh scope each time).
  Future<DriftStoryLibrary> startApp(WidgetTester tester) async {
    final stories = DriftStoryLibrary(db, closeDatabase: false);
    addTearDown(stories.close);
    await pumpKritzelApp(tester, key: UniqueKey(), overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
      aiGatewayProvider.overrideWithValue(gateway),
    ]);
    await tester.pumpAndSettle();
    await tapKey(tester, 'library');
    return stories;
  }

  Future<String> onlyStory(DriftStoryLibrary stories) async =>
      (await stories.stories()).single.id.value;

  testWidgets(
      'make a story from the Stories tab, review, play, change a scene, save '
      'and play it', (tester) async {
    await seed(tester);
    await binding.convertFlutterSurfaceToImage();
    final stories = await startApp(tester);
    await tapKey(tester, 'libraryTab-stories');
    // "Create a story" opens the chooser (plan one-tap-story); the library's way is the maker.
    await tapKey(tester, 'storiesMakeStory');
    await tapKey(tester, 'createFromLibrary');
    expect(find.byKey(const ValueKey('storyMaker')), findsOneWidget);
    // The library switch (plan story-types-b-c) starts off (owner, 2026-12-25).
    await waitFor(tester, find.byKey(const ValueKey('makerWithLibrary')));
    expect(
        tester
            .widget<SwitchListTile>(
                find.byKey(const ValueKey('makerWithLibrary')))
            .value,
        isFalse);
    await tapKey(tester, 'makerAddStageSet');
    await tapKey(tester, 'makerChooseStageSet-meadow');
    expect(find.byKey(const ValueKey('makerStageSet-meadow')), findsOneWidget);
    // Typed so the device's keyboard keeps it, and closed again (an open keyboard moves the
    // buttons below while a tap aims at them).
    await typeInto(tester, find.byKey(const ValueKey('makerPrompt')),
        'The fox looks for his ball.');
    // The ninth tone (plan new-cards): picked once on the device, then the walk's own.
    await tapKey(tester, 'maker-tone-sarcastic');
    await tapKey(tester, 'maker-tone-funny');
    await binding.takeScreenshot('make-story-maker');
    // The playbill (plan playbill): the play is written, its staging is held until the test
    // has seen the title and the first line (states, not a moment of an animation).
    gateway.holdStage = Completer<void>();
    await tapWhenFree(tester, 'makerWrite');
    Finder line(String kind) => find.byKey(ValueKey('playbill-$kind'));
    await waitFor(tester, line('title'));
    expect(tester.widget<PlaybillLine>(line('title')).text,
        'The fox and the ball');
    expect(
        tester
            .widget<PlaybillLine>(find.byKey(const ValueKey('playbillNames')))
            .text,
        'With Fox');
    expect(find.byKey(const ValueKey('playbillCards')), findsOneWidget);
    await waitFor(tester, line('firstLine'));
    expect(tester.widget<PlaybillLine>(line('firstLine')).text,
        'Once upon a time.');
    expect(find.byKey(const ValueKey('writingStop')).hitTestable(),
        findsOneWidget);
    // Taken twice: on Android the first capture after a row of frames is the frame kept since
    // the capture before it (the maker); the second is the screen as it is now.
    await binding.takeScreenshot('make-story-playbill');
    await tester.pump(const Duration(milliseconds: 200));
    await binding.takeScreenshot('make-story-playbill');
    gateway.holdStage!.complete();
    gateway.holdStage = null;
    await waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await settle(tester);
    expect(find.byKey(const ValueKey('writingBusy')), findsNothing);
    expect(gateway.writes, 1);
    final id = await onlyStory(stories);
    expect((await stories.stories()).single.isDraft, isTrue);
    expect((await stories.story(StoryId(id)))!.marks,
        isNot(contains(StoryMarks.withLibraryThings)));
    expect(find.byKey(const ValueKey('reviewScene-scene_1')), findsOneWidget);
    await binding.takeScreenshot('make-story-review');

    // The draft plays as it is.
    await tapWhenFree(tester, 'reviewPlay');
    await waitFor(tester, find.byType(TheaterScreen));
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).language,
        'en-US');
    await closeTheater(tester);

    // Scene 2 changes; scene 1 stays.
    final change = find.byKey(const ValueKey('reviewSceneChange-scene_2'));
    // The keyboard closes again after typing (on a tablet it moves the button while the tap
    // aims).
    await typeInto(tester, change, 'The ball is in the pond.');
    await settle(tester);
    expect(actionEnabled(tester, 'reviewSendChanges'), isTrue,
        reason: 'the change is typed');
    await binding.takeScreenshot('make-story-change');
    await tapKey(tester, 'reviewSendChanges');
    expect(find.byKey(const ValueKey('writingProblem')), findsNothing);
    expect(gateway.changes, 1);
    await waitFor(tester, find.textContaining('in the pond!'));
    expect(find.textContaining('Where is my ball?'), findsOneWidget);

    await tapKey(tester, 'reviewDone');
    expect(find.byKey(const ValueKey('libraryStories')), findsOneWidget);
    final saved = (await stories.stories()).single;
    expect((saved.id.value, saved.isDraft), (id, false));
    // The round button plays; the card opens the story's page.
    await tapWhenFree(tester, 'playStoryButton-$id');
    await waitFor(tester, find.byType(TheaterScreen));
    await closeTheater(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'own lines: each row gets its speaker first; the story says them by '
      'those speakers', (tester) async {
    await seed(tester);
    await binding.convertFlutterSurfaceToImage();
    final stories = await startApp(tester);
    await tapKey(tester, 'libraryTab-stories');
    await tapKey(tester, 'storiesMakeStory');
    await tapKey(tester, 'createFromLibrary');
    await tapKey(tester, 'makerAddStageSet');
    await tapKey(tester, 'makerChooseStageSet-meadow');
    await tapKey(tester, 'makerModeOwnLines');
    // No row yet, so nothing to write.
    expect(find.byKey(const ValueKey('makerOwnLinesEmpty')), findsOneWidget);
    expect(actionEnabled(tester, 'makerWrite'), isFalse);

    // The fox's line: the picker first (the stage set's figure, the narrator, anyone), then
    // the row.
    await tapKey(tester, 'ownLineAdd');
    await waitFor(tester, find.byKey(const ValueKey('speakerPickerList')));
    expect(find.byKey(const ValueKey('speakerNarrator')), findsOneWidget);
    expect(find.byKey(const ValueKey('speakerAnyone')), findsOneWidget);
    // One figure: nobody to choose between.
    expect(find.byKey(const ValueKey('speakerOneOf')), findsNothing);
    await binding.takeScreenshot('make-story-speaker-picker');
    await tapKey(tester, 'speakerFigure-${fox.id.value}');
    await waitFor(tester, find.byKey(const ValueKey('ownLineText-0')));
    await typeInto(tester, find.byKey(const ValueKey('ownLineText-0')),
        'Where is my ball?');
    // The narrator's line.
    await tapKey(tester, 'ownLineAdd');
    await waitFor(tester, find.byKey(const ValueKey('speakerPickerList')));
    await tapKey(tester, 'speakerNarrator');
    await waitFor(tester, find.byKey(const ValueKey('ownLineText-1')));
    await typeInto(tester, find.byKey(const ValueKey('ownLineText-1')),
        'Once upon a time.');
    await settle(tester);
    await binding.takeScreenshot('make-story-own-lines');

    await tapWhenFree(tester, 'makerWrite');
    await waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await settle(tester);
    expect(find.byKey(const ValueKey('writingProblem')), findsNothing);
    final story = (await stories.story(StoryId(await onlyStory(stories))))!;
    final foxRef = FigureRef(fox.id.value);
    expect(story.brief!.ownLines, [
      OwnLine(FigureSpeaks('Fox', ref: foxRef), 'Where is my ball?'),
      const OwnLine(NarratorSpeaks(), 'Once upon a time.'),
    ]);
    // The story says each line by the speaker picked for it.
    final script = (story.content as ScriptedStory).script;
    final says = {
      for (final step
          in script.scenes.expand((s) => s.timeline).whereType<SayStep>())
        step.text: step.speaker,
    };
    final role = script.cast.singleWhere((c) => c.figure == foxRef).id;
    expect((says['Where is my ball?']! as RoleSpeaker).role, role);
    expect(says['Once upon a time.'], isA<Narrator>());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the doors of the other tabs; a draft is kept; a new story from this; '
      'a German story in the English app', (tester) async {
    await seed(tester);
    var stories = await startApp(tester);

    // A stage set.
    await tapKey(tester, 'libraryTab-stageSets');
    await tapKey(tester, 'stageSet-meadow');
    await tapKey(tester, 'stageSetMakeStory');
    expect(find.byKey(const ValueKey('makerStageSet-meadow')), findsOneWidget);
    await back(tester);

    // Picked figures.
    await tapKey(tester, 'libraryTab-figures');
    await tapKey(tester, 'figuresPickForStory');
    await tapKey(tester, 'figure-${fox.id.value}');
    await tapKey(tester, 'figuresMakeStory');
    expect(find.byKey(ValueKey('makerFigure-${fox.id.value}')), findsOneWidget);
    await back(tester);

    // A picture without a stage set: "stage set from an image"; leaving it opens nothing.
    await tapKey(tester, 'libraryTab-images');
    await tapKey(tester, 'openDrawing-${withoutSet.id.value}');
    await tapKey(tester, 'drawingMakeStory');
    await waitFor(tester, find.byType(StageSetFromImageScreen));
    await back(tester);
    expect(find.byKey(const ValueKey('storyMaker')), findsNothing);

    // A picture with a stage set offers it; the story is written in German.
    await tapKey(tester, 'openDrawing-${withSet.id.value}');
    await tapKey(tester, 'drawingMakeStory');
    expect(find.byKey(const ValueKey('makerPictureStageSets')), findsOneWidget);
    expect(find.byKey(const ValueKey('makerNewStageSet')), findsOneWidget);
    await tapKey(tester, 'makerUseStageSet-meadow');
    expect(find.byKey(const ValueKey('makerStageSet-meadow')), findsOneWidget);
    await tapKey(tester, 'makerLanguage-de');
    await tapKey(tester, 'makerWrite');
    await waitFor(tester, find.byKey(const ValueKey('storyReview')));
    await settle(tester);
    final draft = (await stories.stories()).single;
    expect(draft.language, 'de');
    final story = await stories.story(draft.id);
    expect(story!.sources, contains(DrawingRef(withSet.id.value)));
    await tapWhenFree(tester, 'reviewPlay');
    await waitFor(tester, find.byType(TheaterScreen));
    expect(tester.widget<TheaterScreen>(find.byType(TheaterScreen)).language,
        'de-DE');
    await closeTheater(tester);

    // Leaving keeps the draft, also over a fresh app scope on the same database.
    await back(tester);
    stories = await startApp(tester);
    await tapKey(tester, 'libraryTab-stories');
    expect(find.byKey(ValueKey('storyMark-${draft.id.value}-draft')),
        findsOneWidget);
    await tapKey(tester, 'playStory-${draft.id.value}');
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    await tapKey(tester, 'reviewDone');

    // A new story from this: a new draft based on it, the original stays.
    await tapKey(tester, 'storyMenu-${draft.id.value}');
    await tapKey(tester, 'makeNewFromStory-${draft.id.value}');
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
    final all = await stories.stories();
    expect(all, hasLength(2));
    final copy = all.firstWhere((s) => s.id != draft.id);
    expect((copy.basedOn, copy.isDraft), (draft.id, true));
    expect(all.firstWhere((s) => s.id == draft.id).isDraft, isFalse);
    expect(tester.takeException(), isNull);
  });
}

/// Answers the writer's pipeline: the play of a story of two scenes, its lines in the request's
/// language, then that story in the LLM format on the first place with the first figure; a
/// change of the story revises the play (scene 2's line changes) and stages it again.
class _StoryGateway implements AiGateway {
  var writes = 0, changes = 0;
  var _changed = false;

  /// Holds the staging (the request after the play) until completed: the playbill shows.
  Completer<void>? holdStage;

  @override
  Future<CostEstimate?> estimate(AiRequest request) async =>
      const CostEstimate(minUsd: 0.001, maxUsd: 0.004);

  @override
  Future<AiResult> complete(AiRequest request) async {
    final text = request.parts.whereType<AiText>().map((t) => t.text).join();
    final german =
        text.contains('Language (German)') || text.contains('is in German');
    if (isReviseRequest(request)) {
      changes++;
      _changed = true;
    } else if (isPlayRequest(request)) {
      writes++;
      _changed = false;
    }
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
    Map<String, Object?> scene(int n, String id, List<Object?> steps) => {
          'scene': n,
          'id': id,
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
    final json = <String, Object?>{
      'title': german ? 'Der Ball des Fuchses' : 'The fox and the ball',
      'mood': 'cheerful',
      'look': 'crayon',
      'outline': [
        {
          'scene': 1,
          'id': '',
          'place': 'p1',
          'summary': 'The fox looks.',
        },
        {
          'scene': 2,
          'id': '',
          'place': 'p1',
          'summary': 'The fox finds it.',
        },
      ],
      'cast': [
        {'role': 'fox', 'name': 'Fox', 'figure': 'f1', 'voice': 'normal'},
      ],
      'scenes': [
        scene(1, '', [
          step('narrator', german ? 'Es war einmal.' : 'Once upon a time.'),
          step('fox', german ? 'Wo ist mein Ball?' : 'Where is my ball?'),
        ]),
        scene(2, '', [
          step(
              'fox',
              _changed
                  ? 'It is in the pond!'
                  : german
                      ? 'Da ist er!'
                      : 'There it is!'),
        ]),
      ],
    };
    if (isPlayRequest(request)) return playAnswerOf(json);
    final stage = holdStage;
    if (stage != null) await stage.future;
    return AiResult(
        json: json,
        model: 'fake/story',
        usage: const AiUsage(
            inputTokens: 1000, outputTokens: 500, costUsd: 0.001));
  }
}
