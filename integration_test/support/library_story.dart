// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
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

import 'busy.dart';
import '../../test/fixtures/drawings/synthetic.dart';
import 'item_pages.dart';
import 'own_ai_account.dart';
import 'pipeline_answers.dart';
import 'start_app.dart';

/// A library for the story types that take from it (plan story-types-b-c) on a device: the
/// drawing "room" with the fox, its background plate and the stage set "Meadow" with the fox on
/// it, and the drawing "sheet" with the owl and no stage set. The parent's consent is seeded;
/// [gateway] answers the writer (nothing leaves the device).
class LibraryStoryWorld {
  late Directory root;
  late DriftDrawingLibrary library;
  late StoriesDatabase db;
  late DriftStageSetLibrary stageSets;
  late DriftStoryLibrary stories;
  late Drawing room, sheet;
  late Figure fox, owl;

  /// A cut-out to add to a seeded drawing (the fox's picture, at the fox's place).
  late FigureDraft Function(String name) draftOf;
  final gateway = LibraryStoryGateway();

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Seeds the libraries; with [figures] false they stay empty.
  Future<void> seed(WidgetTester tester, {bool figures = true}) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    SharedPreferences.setMockInitialValues(ownAiAccountPrefs());
    root = await Directory.systemTemp.createTemp('library_story_test');
    addTearDown(() => root.delete(recursive: true));
    library = DriftDrawingLibrary(DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => root));
    addTearDown(library.close);
    db = StoriesDatabase(NativeDatabase.memory());
    stageSets =
        DriftStageSetLibrary(db, () async => Directory('${root.path}/stories'));
    addTearDown(stageSets.close);
    stories = DriftStoryLibrary(db, closeDatabase: false);
    addTearDown(stories.close);
    if (!figures) return;
    await tester.runAsync(() async {
      final sheets = await separateSheets(width: 1000, height: 714);
      final png = await renderPng(paintFox, const ui.Size(200, 200));
      FigureDraft draft(String name) => FigureDraft(
            spritePng: png,
            maskPng: png,
            box: PixelBox(x: 50, y: 100, width: 200, height: 200),
            defaultRole: DefaultRole.actor,
            name: name,
          );
      draftOf = draft;
      room = await library.addDrawing(sheets[0].jpeg);
      sheet = await library.addDrawing(sheets[1].jpeg);
      fox = (await library.saveFigures(room.id, [draft('Fox')])).single;
      owl = (await library.saveFigures(sheet.id, [draft('Owl')])).single;
      final plate = await library.storePlate(
          room.id, sheets[0].jpeg, const AllCutOutsRemoved());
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

  /// The app over the seeded libraries.
  Future<void> startApp(WidgetTester tester) async {
    await pumpKritzelApp(tester, key: UniqueKey(), overrides: [
      drawingLibraryProvider.overrideWithValue(library),
      stageSetLibraryProvider.overrideWithValue(stageSets),
      storyLibraryProvider.overrideWithValue(stories),
      aiGatewayProvider.overrideWithValue(gateway),
      aiAccountConnectedProvider.overrideWith((ref) async => true),
    ]);
    await tester.pumpAndSettle();
  }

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

  /// Waits (bounded by real time) until [finder] shows, pumping frames.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final clock = Stopwatch()..start();
    while (!shows(finder)) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
          reason: '$finder');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  /// Taps the widget with [key] once it is built (scrolled to in the screen's list if it isn't
  /// yet) and free to take the tap; then settles, unless [settled] is false (the theater's game
  /// loop never settles).
  Future<void> tapKey(WidgetTester tester, String key,
      {bool settled = true}) async {
    // A page's rarer actions are under "more"; a tile of the library is below the pages.
    await reach(tester, key);
    final finder = find.byKey(ValueKey(key));
    final clock = Stopwatch()..start();
    final free = finder.hitTestable();
    while (true) {
      if (!shows(finder)) {
        // Not built yet, or no longer: a keyboard that opens late shrinks the screen, and its
        // lazy list drops what is then far below the fold.
        expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
            reason: '$key never showed');
        final lists = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
        if (shows(lists)) {
          await tester.drag(lists.last, const Offset(0, -200));
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        continue;
      }
      await bringIntoReach(tester, finder.first);
      if (shows(free)) break;
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)),
          reason: '$key never took a tap');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    await tester.tap(free.first);
    if (settled) {
      await settle(tester);
    } else {
      await tester.pump();
    }
  }
}

/// Answers the writer in the LLM format with a story of two scenes that casts the figure named
/// [castName] when the request offers it (under the alias the request gives it) and plays on
/// the first place, or on paper without one. Records each request's text.
class LibraryStoryGateway implements AiGateway {
  final texts = <String>[];
  String castName = 'Owl';

  /// Each scene's look words (the LLM format's `look`); null: none written.
  String? sceneLook;

  @override
  Future<CostEstimate?> estimate(AiRequest request) async =>
      const CostEstimate(minUsd: 0.001, maxUsd: 0.004);

  @override
  Future<AiResult> complete(AiRequest request) async {
    final text = request.parts.whereType<AiText>().map((t) => t.text).join();
    // The pipeline: the playwright's request (the family's figures by name) is answered with
    // the story's play; the stager's (the figures by id, recorded in [texts]) with the story.
    final play = isPlayRequest(request);
    if (!play) texts.add(text);
    final alias = play
        ? (text.contains(castName) ? 'f1' : null)
        : RegExp('- (f\\d+): "$castName"').firstMatch(text)?.group(1);
    final place = text.contains('- p1:') ? 'p1' : 'paper';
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
    final hero = alias == null ? 'narrator' : 'hero';
    Map<String, Object?> scene(int n, List<Object?> steps) => {
          'scene': n,
          'id': '',
          'place': place,
          'transition': 'fade',
          'journey': false,
          'start': [
            if (alias != null)
              {
                'role': 'hero',
                'figure': alias,
                'x': 0.4,
                'y': 0.85,
                'size': 1,
                'looks': 'right',
              },
          ],
          'steps': steps,
          'stageWish': '',
          if (sceneLook != null) 'look': sceneLook,
        };
    final json = <String, Object?>{
      'title': 'The party in the library',
      'mood': 'cheerful',
      'look': 'crayon',
      'outline': [
        {'scene': 1, 'id': '', 'place': place, 'summary': 'It begins.'},
        {'scene': 2, 'id': '', 'place': place, 'summary': 'It ends.'},
      ],
      'cast': [
        if (alias != null)
          {
            'role': 'hero',
            'name': castName,
            'figure': alias,
            'voice': 'normal'
          },
      ],
      'scenes': [
        scene(1, [
          step('narrator', 'Once upon a time.'),
          step(hero, 'Let us have a party!'),
        ]),
        scene(2, [step(hero, 'What a party!')]),
      ],
    };
    if (play) return playAnswerOf(json);
    return AiResult(
        json: json,
        model: 'fake/story',
        usage: const AiUsage(
            inputTokens: 1000, outputTokens: 500, costUsd: 0.001));
  }
}
